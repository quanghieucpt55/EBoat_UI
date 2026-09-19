#include "telemetrymodel.h"

#include <QtMath>

#include <algorithm>

namespace {

constexpr int kTickMs = 500;

// Simulated vessel / pack characteristics.
constexpr double kTopSpeedKmh = 26.0;
constexpr double kHullDragFactor = 45.2;   // W per (m/s)^3
constexpr double kVesselMassKg = 1400.0;
constexpr double kHotelLoadKw = 0.9;
constexpr double kGearRatioRpmPerKmh = 148.0;
constexpr double kPackCapacityKwh = 12.0;
constexpr double kShoreChargeKw = -2.2;    // negative power == charging
// Battery drain is accelerated so that SOC visibly moves during a short demo.
constexpr double kSocDemoSpeedUp = 12.0;

double roundTo(double value, int decimals)
{
    const double factor = std::pow(10.0, decimals);
    return std::round(value * factor) / factor;
}

// Returns true when the rounded value actually changed, so that notify
// signals are only emitted when the displayed number differs.
bool assignRounded(double &field, double value, int decimals)
{
    const double rounded = roundTo(value, decimals);
    if (qFuzzyCompare(field + 1.0, rounded + 1.0))
        return false;
    field = rounded;
    return true;
}

// First order lag, used for the thermal models.
double approach(double current, double target, double tauS, double dtS)
{
    return current + (target - current) * (dtS / (tauS + dtS));
}

} // namespace

TelemetryModel::TelemetryModel(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(kTickMs);
    m_timer.setTimerType(Qt::CoarseTimer);
    connect(&m_timer, &QTimer::timeout, this, &TelemetryModel::advance);
    updateAlarms();
    m_timer.start();
}

void TelemetryModel::advance()
{
    const double dt = kTickMs / 1000.0;
    m_elapsedS += dt;

    // --- Throttle / speed -------------------------------------------------
    // Slow "mission profile" that also brings the boat to a full stop
    // periodically, so both discharging and charging can be demonstrated.
    const double profile = 0.5 + 0.55 * std::sin(m_elapsedS / 26.0)
                           + 0.06 * std::sin(m_elapsedS / 7.3);
    const double throttle = std::clamp(profile, 0.0, 1.0);
    const double targetSpeed = throttle * kTopSpeedKmh;

    const double previousSpeed = m_speedKmh;
    const double delta = targetSpeed - previousSpeed;
    const double maxStep = (delta > 0.0 ? 0.9 : 1.4) * dt; // km/h per tick
    const double speed = std::max(0.0, previousSpeed + std::clamp(delta, -maxStep, maxStep));

    const double speedMs = speed / 3.6;
    const double accelMs2 = (speed - previousSpeed) / 3.6 / dt;

    // --- Gear -------------------------------------------------------------
    // Automotive style range selector: D (drive ahead), N, R.
    const bool reverseManoeuvre = std::fmod(m_elapsedS, 150.0) < 12.0;
    QString gear = QStringLiteral("D");
    if (speed < 0.6)
        gear = reverseManoeuvre ? QStringLiteral("R") : QStringLiteral("N");

    // --- Drive train ------------------------------------------------------
    const double rpm = gear == QStringLiteral("N")
                           ? 0.0
                           : speed * kGearRatioRpmPerKmh + 18.0 * std::sin(m_elapsedS * 1.7);

    const bool charging = speed < 0.3 && gear == QStringLiteral("N");
    double powerKw = kShoreChargeKw;
    if (!charging) {
        const double dragW = kHullDragFactor * speedMs * speedMs * speedMs;
        const double inertiaW = kVesselMassKg * speedMs * accelMs2;
        powerKw = kHotelLoadKw + (dragW + inertiaW) / 1000.0;
    }
    powerKw = std::clamp(powerKw, -4.0, 24.0);

    // --- Temperatures -----------------------------------------------------
    const double motorTempTarget = 38.0 + 2.45 * std::max(0.0, powerKw);
    const double controllerTempTarget = 34.0 + 1.5 * std::max(0.0, powerKw);
    const double motorTemp = approach(m_motorTemperatureC, motorTempTarget, 25.0, dt);
    const double controllerTemp = approach(m_controllerTemperatureC, controllerTempTarget, 18.0, dt);

    // --- Battery ----------------------------------------------------------
    const double socDelta = powerKw * (dt / 3600.0) / kPackCapacityKwh * 100.0 * kSocDemoSpeedUp;
    const double soc = std::clamp(m_batterySoc - socDelta, 3.0, 100.0);

    // 20S LiFePO4-like pack: ~60 V empty, ~84 V full, minus sag under load.
    const double openCircuitV = 60.0 + 0.24 * soc;
    const double voltage = std::clamp(openCircuitV - 0.11 * powerKw, 54.0, 86.0);
    const double current = powerKw * 1000.0 / voltage;

    if (speed > 2.0)
        m_consumptionKwhPerKm = approach(m_consumptionKwhPerKm, std::max(0.05, powerKw / speed), 20.0, dt);
    const double usableKwh = kPackCapacityKwh * soc / 100.0;
    const double rangeKm = std::clamp(usableKwh / std::max(0.05, m_consumptionKwhPerKm), 0.0, 199.0);

    // --- Navigation -------------------------------------------------------
    const double turnRateDegS = 5.5 * std::sin(m_elapsedS / 19.0);
    double heading = std::fmod(m_headingDeg + turnRateDegS * dt, 360.0);
    if (heading < 0.0)
        heading += 360.0;

    const double travelledM = speedMs * dt;
    const double headingRad = qDegreesToRadians(heading);
    const double latitude = m_latitude + travelledM * std::cos(headingRad) / 111320.0;
    const double longitude = m_longitude
                             + travelledM * std::sin(headingRad)
                                   / (111320.0 * std::cos(qDegreesToRadians(m_latitude)));

    // --- Link states ------------------------------------------------------
    const bool canConnected     = std::fmod(m_elapsedS,        97.0) >= 3.5;
    const bool gpsConnected     = std::fmod(m_elapsedS + 40.0, 71.0) >= 5.0;
    const bool displayConnected = std::fmod(m_elapsedS + 20.0, 113.0) >= 4.0;
    const bool networkConnected = std::fmod(m_elapsedS + 15.0, 43.0) >= 8.0;
    // Signal strength 0–4: 0 when no network, 1–4 varying via slow sine
    const int signalRaw = networkConnected
        ? qBound(1, static_cast<int>(std::round(2.5 + 1.5 * std::sin(m_elapsedS * 0.09))), 4)
        : 0;

    // --- Publish ----------------------------------------------------------
    if (assignRounded(m_speedKmh, speed, 1))
        emit speedKmhChanged();
    if (assignRounded(m_motorRpm, rpm, 0))
        emit motorRpmChanged();
    if (assignRounded(m_motorPowerKw, powerKw, 1))
        emit motorPowerKwChanged();
    if (assignRounded(m_motorTemperatureC, motorTemp, 1))
        emit motorTemperatureCChanged();
    if (assignRounded(m_controllerTemperatureC, controllerTemp, 1))
        emit controllerTemperatureCChanged();
    if (assignRounded(m_batterySoc, soc, 1))
        emit batterySocChanged();
    if (assignRounded(m_batteryVoltage, voltage, 1))
        emit batteryVoltageChanged();
    if (assignRounded(m_batteryCurrent, current, 1))
        emit batteryCurrentChanged();
    if (assignRounded(m_remainingRangeKm, rangeKm, 1))
        emit remainingRangeKmChanged();
    if (assignRounded(m_latitude, latitude, 6))
        emit latitudeChanged();
    if (assignRounded(m_longitude, longitude, 6))
        emit longitudeChanged();
    if (assignRounded(m_headingDeg, heading, 1))
        emit headingDegChanged();

    if (m_gearMode != gear) {
        m_gearMode = gear;
        emit gearModeChanged();
    }
    if (m_canConnected != canConnected) {
        m_canConnected = canConnected;
        emit canConnectedChanged();
    }
    if (m_gpsConnected != gpsConnected) {
        m_gpsConnected = gpsConnected;
        emit gpsConnectedChanged();
    }
    if (m_displayConnected != displayConnected) {
        m_displayConnected = displayConnected;
        emit displayConnectedChanged();
    }
    if (m_networkConnected != networkConnected) {
        m_networkConnected = networkConnected;
        emit networkConnectedChanged();
    }
    if (m_networkSignalLevel != signalRaw) {
        m_networkSignalLevel = signalRaw;
        emit networkSignalLevelChanged();
    }

    updateAlarms();
}

void TelemetryModel::updateAlarms()
{
    QStringList alarms;
    if (m_batterySoc < 20.0)
        alarms << tr("Pin yếu - SOC dưới 20%");
    if (m_motorTemperatureC > 80.0)
        alarms << tr("Nhiệt độ động cơ vượt 80 °C");
    if (!m_canConnected)
        alarms << tr("Mất kết nối CAN với bộ điều khiển");
    if (!m_gpsConnected)
        alarms << tr("Mất tín hiệu GPS");

    if (alarms != m_activeAlarms) {
        m_activeAlarms = alarms;
        emit alarmsChanged();
    }
}
