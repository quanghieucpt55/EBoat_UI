#include "telemetrymodel.h"

#include "appmode.h"
#include "centralboardlink.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkInformation>
#include <QSettings>
#include <QtMath>

#include <algorithm>

#ifdef Q_OS_WIN
#  ifndef NOMINMAX
#    define NOMINMAX
#  endif
#  include <windows.h>
#  include <wlanapi.h>
#  pragma comment(lib, "wlanapi.lib")
#endif

namespace {

constexpr int kTickMs = 500;

constexpr double kTopSpeedKmh = 26.0;
constexpr double kHullDragFactor = 45.2;
constexpr double kVesselMassKg = 1400.0;
constexpr double kHotelLoadKw = 0.9;
constexpr double kGearRatioRpmPerKmh = 148.0;
constexpr double kPackCapacityKwh = 12.0;
constexpr double kSocDemoSpeedUp = 12.0;

// Demo energy-scenario cycle (seconds).
constexpr double kScenarioPeriodS = 50.0;

double roundTo(double value, int decimals)
{
    const double factor = std::pow(10.0, decimals);
    return std::round(value * factor) / factor;
}

bool assignRounded(double &field, double value, int decimals)
{
    const double rounded = roundTo(value, decimals);
    if (qFuzzyCompare(field + 1.0, rounded + 1.0))
        return false;
    field = rounded;
    return true;
}

double approach(double current, double target, double tauS, double dtS)
{
    return current + (target - current) * (dtS / (tauS + dtS));
}

enum class EnergyScenario {
    Drive,          // motor consuming
    ShoreCharge,    // external charger → pack
    SolarCharge,    // PV → MPPT → pack
    DriveAndSolar,  // both branches active
    UnknownCharge,  // BMS charging, source unknown
    Idle
};

EnergyScenario scenarioAt(double elapsedS)
{
    const double t = std::fmod(elapsedS, kScenarioPeriodS);
    if (t < 10.0)
        return EnergyScenario::Drive;
    if (t < 18.0)
        return EnergyScenario::ShoreCharge;
    if (t < 26.0)
        return EnergyScenario::SolarCharge;
    if (t < 34.0)
        return EnergyScenario::DriveAndSolar;
    if (t < 42.0)
        return EnergyScenario::UnknownCharge;
    return EnergyScenario::Idle;
}

template <typename T, typename Signal>
void assignValue(TelemetryModel *model, T &field, const T &value, Signal signal)
{
    if (field == value)
        return;
    field = value;
    emit (model->*signal)();
}

template <typename Signal>
void assignRoundedValue(TelemetryModel *model, double &field, double value, int decimals, Signal signal)
{
    if (assignRounded(field, value, decimals))
        emit (model->*signal)();
}

QString alarmLevelText(quint16 level)
{
    switch (level) {
    case 1:  return QCoreApplication::translate("TelemetryModel", "cảnh báo");
    case 2:  return QCoreApplication::translate("TelemetryModel", "báo động");
    default: return QCoreApplication::translate("TelemetryModel", "nghiêm trọng");
    }
}

QString boardIniPath()
{
    return QCoreApplication::applicationDirPath() + QStringLiteral("/eboathmi.ini");
}

QString historyPath()
{
    return QCoreApplication::applicationDirPath() + QStringLiteral("/eboathmi_history.json");
}

// Ước tính thời gian chạy còn lại (đang xả) hoặc thời gian sạc đầy (đang nạp).
// Ưu tiên tính trực tiếp bằng dung lượng Ah thực từ BMS CAN (0x18F128F4); fallback theo kWh danh định.
QString formatEnergyRuntime(double packCapacityKwh, double soc, double batteryCurrent, double batteryPowerKw,
                            double capFullAh = 0.0, double capRemainAh = 0.0)
{
    const double absKw = std::abs(batteryPowerKw);
    const double absA = std::abs(batteryCurrent);
    const bool hasBmsAh = capFullAh >= 5.0;

    if (batteryCurrent < -0.25) {
        if (soc >= 99.5 || (hasBmsAh && capRemainAh >= capFullAh - 0.2))
            return QCoreApplication::translate("TelemetryModel", "Pin đã đầy");

        double hours = 0.0;
        if (hasBmsAh) {
            const double remainAh = (capRemainAh > 0.0 && capRemainAh <= capFullAh)
                                    ? (capFullAh - capRemainAh)
                                    : (capFullAh * std::clamp(100.0 - soc, 0.0, 100.0) / 100.0);
            hours = remainAh / absA;
        } else if (absKw >= 0.03) {
            const double remainKwh = packCapacityKwh * std::clamp(100.0 - soc, 0.0, 100.0) / 100.0;
            hours = remainKwh / absKw;
        }

        if (hours > 0.01 && hours <= 240.0) {
            const int mins = int(std::round(hours * 60.0));
            if (hours >= 48.0)
                return QCoreApplication::translate("TelemetryModel", "Đầy ~%1g").arg(int(std::round(hours)));
            if (mins >= 60)
                return QCoreApplication::translate("TelemetryModel", "Đầy ~%1g %2p").arg(mins / 60).arg(mins % 60);
            return QCoreApplication::translate("TelemetryModel", "Đầy ~%1 phút").arg(std::max(1, mins));
        }
        if (hours > 240.0)
            return QCoreApplication::translate("TelemetryModel", "Đầy >240g");
    } else if (batteryCurrent > 0.5) {
        double hours = 0.0;
        if (hasBmsAh) {
            const double availAh = (capRemainAh > 0.0 && capRemainAh <= capFullAh)
                                   ? capRemainAh
                                   : (capFullAh * std::clamp(soc, 0.0, 100.0) / 100.0);
            hours = availAh / absA;
        } else if (absKw >= 0.08) {
            const double usableKwh = packCapacityKwh * std::clamp(soc, 0.0, 100.0) / 100.0;
            hours = usableKwh / absKw;
        }

        if (hours > 0.01 && hours <= 48.0) {
            const int mins = int(std::round(hours * 60.0));
            if (mins >= 60)
                return QCoreApplication::translate("TelemetryModel", "Còn ~%1g %2p").arg(mins / 60).arg(mins % 60);
            return QCoreApplication::translate("TelemetryModel", "Còn ~%1 phút").arg(std::max(1, mins));
        }
    }
    return QString();
}

} // namespace

TelemetryModel::TelemetryModel(QObject *parent)
    : QObject(parent)
{
    loadHistory();
    loadEcoMetrics();
    setupPanelNetwork();

    if (startBoardLink()) {
        applyBoardOffline();
        return;
    }

    // Chỉ chế độ mô phỏng nội bộ mới có dữ liệu cell/IMD giả.
    m_cellCount = 16;
    for (int i = 0; i < m_cellCount; ++i)
        m_cellMv[size_t(i)] = 3280 + (i % 5) * 8 - (i % 3) * 5;
    m_cellMaxIndex = 1;
    m_cellMinIndex = 16;
    m_cellMaxMv = m_cellMv[0];
    m_cellMinMv = m_cellMv[15];
    m_cellAveMv = 3290;
    m_imdPosRisoKohm = 1850;
    m_imdNegRisoKohm = 1720;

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

    const EnergyScenario scenario = scenarioAt(m_elapsedS);

    // --- Motion profile (used when drive branch is active) ----------------
    const double profile = 0.5 + 0.55 * std::sin(m_elapsedS / 26.0)
                           + 0.06 * std::sin(m_elapsedS / 7.3);
    const bool wantDrive = scenario == EnergyScenario::Drive
                           || scenario == EnergyScenario::DriveAndSolar;
    const double throttle = wantDrive ? std::clamp(profile, 0.15, 1.0) : 0.0;
    const double targetSpeed = throttle * kTopSpeedKmh;

    const double previousSpeed = m_speedKmh;
    const double delta = targetSpeed - previousSpeed;
    const double maxStep = (delta > 0.0 ? 0.9 : 1.8) * dt;
    const double speed = std::max(0.0, previousSpeed + std::clamp(delta, -maxStep, maxStep));

    const double speedMs = speed / 3.6;
    const double accelMs2 = (speed - previousSpeed) / 3.6 / dt;

    // --- Gear -------------------------------------------------------------
    const bool reverseManoeuvre = std::fmod(m_elapsedS, 150.0) < 12.0;
    QString gear = QStringLiteral("N");
    if (wantDrive && speed >= 0.6)
        gear = reverseManoeuvre && speed < 3.0 ? QStringLiteral("R") : QStringLiteral("D");
    else if (wantDrive)
        gear = QStringLiteral("D");
    if (m_gearLocked)
        gear = m_gearMode;

    const double rpm = (gear == QStringLiteral("N") || !wantDrive)
                           ? 0.0
                           : speed * kGearRatioRpmPerKmh + 18.0 * std::sin(m_elapsedS * 1.7);

    // --- Branch powers (demo only — real CAN would set these independently)
    bool motorValid = false;
    double motorKw = 0.0;
    bool shoreValid = false;
    double shoreKw = 0.0;
    bool solarValid = false;
    double solarKw = 0.0;
    QString chargeSource = QStringLiteral("none");

    if (wantDrive) {
        const double dragW = kHullDragFactor * speedMs * speedMs * speedMs;
        const double inertiaW = kVesselMassKg * speedMs * accelMs2;
        motorKw = kHotelLoadKw + (dragW + inertiaW) / 1000.0;
        motorKw = std::clamp(motorKw, 0.0, 24.0);
        motorValid = true;
    }

    switch (scenario) {
    case EnergyScenario::ShoreCharge:
        shoreValid = true;
        shoreKw = 2.4 + 0.15 * std::sin(m_elapsedS * 0.4);
        chargeSource = QStringLiteral("shore");
        break;
    case EnergyScenario::SolarCharge:
        solarValid = true;
        solarKw = 0.85 + 0.2 * std::sin(m_elapsedS * 0.25);
        chargeSource = QStringLiteral("solar");
        break;
    case EnergyScenario::DriveAndSolar:
        solarValid = true;
        solarKw = 0.7 + 0.15 * std::sin(m_elapsedS * 0.3);
        chargeSource = QStringLiteral("solar"); // solar still feeding while driving
        break;
    case EnergyScenario::UnknownCharge:
        // BMS net charging but no shore/solar/regen channel identified
        chargeSource = QStringLiteral("unknown");
        break;
    case EnergyScenario::Drive:
    case EnergyScenario::Idle:
        break;
    }

    // Pack net power (kW): >0 xả, <0 nạp — from branch sum, not inferred later in UI
    double packKw = 0.0;
    if (motorValid)
        packKw += motorKw;
    if (shoreValid)
        packKw -= shoreKw;
    if (solarValid)
        packKw -= solarKw;
    if (scenario == EnergyScenario::UnknownCharge)
        packKw = -1.8; // nạp tổng tại pin, nguồn chưa xác định

    packKw = std::clamp(packKw, -6.0, 24.0);

    // Regen: demo deliberately keeps unsupported / inactive
    const bool regenSupported = false;
    const bool regenActive = false;

    // --- Temperatures -----------------------------------------------------
    const double motorTempTarget = 38.0 + 2.45 * std::max(0.0, motorValid ? motorKw : 0.0);
    const double controllerTempTarget = 34.0 + 1.5 * std::max(0.0, motorValid ? motorKw : 0.0);
    const double motorTemp = approach(m_motorTemperatureC, motorTempTarget, 25.0, dt);
    const double controllerTemp = approach(m_controllerTemperatureC, controllerTempTarget, 18.0, dt);

    // --- Battery from pack net power --------------------------------------
    const double socDelta = packKw * (dt / 3600.0) / kPackCapacityKwh * 100.0 * kSocDemoSpeedUp;
    const double soc = std::clamp(m_batterySoc - socDelta, 3.0, 100.0);
    const double openCircuitV = 60.0 + 0.24 * soc;
    const double voltage = std::clamp(openCircuitV - 0.11 * packKw, 54.0, 86.0);
    const double current = packKw * 1000.0 / voltage; // same sign as packKw

    if (speed > 2.0 && motorValid && motorKw > 0.2) {
        m_consumptionKwhPerKm = approach(m_consumptionKwhPerKm, std::max(0.05, motorKw / speed), 20.0, dt);
        m_consumptionMeasured = true;
        emit ecoMetricsChanged();
    }
    accumulateEcoEnergy(dt, motorValid ? motorKw : 0.0, solarValid ? solarKw : 0.0, shoreValid ? shoreKw : 0.0);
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
    const int signalRaw = networkConnected
        ? qBound(1, static_cast<int>(std::round(2.5 + 1.5 * std::sin(m_elapsedS * 0.09))), 4)
        : 0;

    if (!m_bmsCanConnected || !m_mpptConnected || m_dataFresh != canConnected) {
        m_bmsCanConnected = canConnected;
        m_mpptConnected = true;
        m_mqttConnected = networkConnected;
        m_sdCardStatus = 1;
        m_sdCsvCount = int(m_elapsedS / 2.0);
        m_sdOfflineQueueCount = networkConnected ? 0 : 4;
        m_dataFresh = canConnected;
        emit protocolDetailChanged();
    }

    // Demo chi tiết MPPT Solar (chỉ khi chạy mô phỏng không có VCU)
    {
        m_mpptLinkState = 1;
        m_mpptFaultCode = 0;
        m_mpptStatusFlags = solarValid ? 0x0200 : 0x8000;
        m_mpptPvVoltage = solarValid ? roundTo(118.0 + 6.0 * std::sin(m_elapsedS * 0.2), 1) : 0.0;
        m_mpptChargeVoltage = roundTo(voltage + (solarValid ? 0.4 : 0.0), 1);
        m_mpptChargeCurrent = solarValid ? roundTo(solarKw * 1000.0 / std::max(1.0, m_mpptChargeVoltage), 1) : 0.0;
        m_mpptPowerW = solarValid ? int(std::round(solarKw * 1000.0)) : 0;
        m_mpptBatteryVoltage = roundTo(voltage, 1);
        m_mpptModuleTempC = 28 + (solarValid ? 6 : 0);
        m_mpptTotalEnergyWh = int(std::round(m_solarEnergyKwh * 1000.0));
        m_mpptBatteryType = 2;
        m_mpptSetEqualizeV = 87.6;
        m_mpptSetFloatV = 87.6;
        m_mpptSetDischargeV = 68.4;
        m_mpptSetCurrentLimitA = 40.0;
        m_mpptSlaveId = 1;
        m_mpptDcOutputOn = false;
        emit mpptDetailChanged();
    }

    // --- Publish ----------------------------------------------------------
    if (assignRounded(m_speedKmh, speed, 1))
        emit speedKmhChanged();
    if (assignRounded(m_motorRpm, rpm, 0))
        emit motorRpmChanged();
    if (m_motorPowerValid != motorValid) {
        m_motorPowerValid = motorValid;
        emit motorPowerValidChanged();
    }
    if (assignRounded(m_motorPowerKw, motorValid ? motorKw : 0.0, 1))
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
    if (assignRounded(m_batteryPowerKw, packKw, 1))
        emit batteryPowerKwChanged();
    if (assignRounded(m_remainingRangeKm, rangeKm, 1))
        emit remainingRangeKmChanged();
    if (assignRounded(m_latitude, latitude, 6))
        emit latitudeChanged();
    if (assignRounded(m_longitude, longitude, 6))
        emit longitudeChanged();
    if (assignRounded(m_headingDeg, heading, 1))
        emit headingDegChanged();

    if (m_shoreChargePowerValid != shoreValid) {
        m_shoreChargePowerValid = shoreValid;
        emit shoreChargePowerValidChanged();
    }
    if (assignRounded(m_shoreChargePowerKw, shoreValid ? shoreKw : 0.0, 1))
        emit shoreChargePowerKwChanged();
    if (m_solarPowerValid != solarValid) {
        m_solarPowerValid = solarValid;
        emit solarPowerValidChanged();
    }
    if (assignRounded(m_solarPowerKw, solarValid ? solarKw : 0.0, 1))
        emit solarPowerKwChanged();
    if (m_batteryChargeSource != chargeSource) {
        m_batteryChargeSource = chargeSource;
        emit batteryChargeSourceChanged();
    }
    if (m_regenSupported != regenSupported) {
        m_regenSupported = regenSupported;
        emit regenSupportedChanged();
    }
    if (m_regenActive != regenActive) {
        m_regenActive = regenActive;
        emit regenActiveChanged();
    }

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

    // Demo IMD + cell ripple
    const int imdPos = 1600 + int(80 * std::sin(m_elapsedS * 0.07));
    const int imdNeg = 1550 + int(70 * std::cos(m_elapsedS * 0.06));
    if (m_imdPosRisoKohm != imdPos || m_imdNegRisoKohm != imdNeg || m_imdFault) {
        m_imdPosRisoKohm = imdPos;
        m_imdNegRisoKohm = imdNeg;
        m_imdFault = false;
        emit imdChanged();
    }
    for (int i = 0; i < m_cellCount; ++i)
        m_cellMv[size_t(i)] = 3280 + (i % 5) * 8 - (i % 3) * 5
                               + int(6 * std::sin(m_elapsedS * 0.2 + i * 0.3));
    m_cellMaxMv = *std::max_element(m_cellMv.begin(), m_cellMv.begin() + m_cellCount);
    m_cellMinMv = *std::min_element(m_cellMv.begin(), m_cellMv.begin() + m_cellCount);
    m_cellAveMv = (m_cellMaxMv + m_cellMinMv) / 2;
    emit cellsChanged();

    // Demo chi tiết BMS / Driver (mô phỏng nội bộ)
    {
        const double cellT = roundTo(31.0 + 0.3 * std::abs(packKw), 1);
        const double mosT = roundTo(33.5 + 0.45 * std::abs(packKw), 1);
        const bool balance = (scenario == EnergyScenario::ShoreCharge);
        if (m_cellTemperatureC != cellT || m_mosTemperatureC != mosT || !m_mosChargeOn || !m_mosDischargeOn
            || m_mosBalanceOn != balance || m_chargePlugConnected != shoreValid) {
            m_cellTemperatureC = cellT;
            m_mosTemperatureC = mosT;
            m_mosChargeOn = true;
            m_mosDischargeOn = true;
            m_mosBalanceOn = balance;
            m_chargePlugConnected = shoreValid;
            emit bmsDetailChanged();
        }
        const double drvV = roundTo(voltage - 0.2, 1);
        const double drvA = roundTo(motorValid ? (motorKw * 1000.0 / std::max(1.0, voltage)) : 0.0, 1);
        if (m_driverVoltage != drvV || m_driverCurrent != drvA || !m_contactorOn) {
            m_driverVoltage = drvV;
            m_driverCurrent = drvA;
            m_contactorOn = true;
            emit driverDetailChanged();
        }
        assignValue(this, m_energyRuntimeText, formatEnergyRuntime(kPackCapacityKwh, soc, current, packKw),
                    &TelemetryModel::runtimeEstimateChanged);
    }

    // Demo trip metrics (chỉ dùng khi chạy mô phỏng nội bộ không có board)
    if (speed > 1.0 && !m_tripHasStartPoint) {
        m_tripId = 1;
        m_tripHasStartPoint = true;
        m_tripStartLat = latitude;
        m_tripStartLon = longitude;
    }
    if (m_tripHasStartPoint) {
        m_tripState = (speed >= 0.5) ? 2 : 3;
        m_tripMotionState = (speed >= 0.5) ? 2 : 0;
        m_tripGpsQuality = gpsConnected ? 3 : 0;
        m_tripDistanceM += (speed >= 0.5) ? travelledM : 0.0;
        m_tripDurationSec = int(m_elapsedS);
        if (speed >= 0.5)
            m_tripMovingSec = int(m_elapsedS);
        m_tripDistFromStartValid = gpsConnected;
        if (gpsConnected) {
            const double p1 = qDegreesToRadians(m_tripStartLat);
            const double p2 = qDegreesToRadians(latitude);
            const double dp = p2 - p1;
            const double dl = qDegreesToRadians(longitude - m_tripStartLon);
            const double a = std::sin(dp / 2.0) * std::sin(dp / 2.0)
                             + std::cos(p1) * std::cos(p2) * std::sin(dl / 2.0) * std::sin(dl / 2.0);
            m_tripDistFromStartM = 6371008.8 * 2.0 * std::asin(std::sqrt(std::clamp(a, 0.0, 1.0)));
        }
        m_tripSogFiltKmh = speed;
        emit tripChanged();
    }

    updateAlarms();
}

void TelemetryModel::setGearMode(const QString &mode)
{
    // On the boat the gear comes from the throttle lever via the board.
    if (m_board)
        return;
    const QString m = mode.trimmed().toUpper();
    if (m != QLatin1String("R") && m != QLatin1String("N") && m != QLatin1String("D"))
        return;
    m_gearLocked = true;
    if (m_gearMode != m) {
        m_gearMode = m;
        emit gearModeChanged();
    }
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

    setAlarms(alarms);
}

void TelemetryModel::setAlarms(const QStringList &alarms)
{
    if (alarms != m_activeAlarms) {
        trackAlarmsForHistory(alarms);
        m_activeAlarms = alarms;
        emit alarmsChanged();
    }
}

bool TelemetryModel::boardOnline() const
{
    return m_board && m_board->online();
}

QString TelemetryModel::dataSourceText() const
{
    if (!m_board)
        return tr("Mô phỏng nội bộ");
    if (m_board->online())
        return tr("Mạch trung tâm · %1 · %2 baud").arg(m_board->portName()).arg(m_board->baudRate());
    return tr("Đang tìm mạch trung tâm (RS485)…");
}

namespace {

#ifdef Q_OS_WIN
int queryWlanSignalQualityPercent()
{
    HANDLE client = nullptr;
    DWORD negotiated = 0;
    if (WlanOpenHandle(2, nullptr, &negotiated, &client) != ERROR_SUCCESS)
        return -1;

    int quality = -1;
    PWLAN_INTERFACE_INFO_LIST ifaces = nullptr;
    if (WlanEnumInterfaces(client, nullptr, &ifaces) == ERROR_SUCCESS && ifaces) {
        for (DWORD i = 0; i < ifaces->dwNumberOfItems; ++i) {
            if (ifaces->InterfaceInfo[i].isState != wlan_interface_state_connected)
                continue;

            DWORD dataSize = 0;
            PWLAN_CONNECTION_ATTRIBUTES attrs = nullptr;
            const DWORD qr = WlanQueryInterface(client,
                                                &ifaces->InterfaceInfo[i].InterfaceGuid,
                                                wlan_intf_opcode_current_connection,
                                                nullptr,
                                                &dataSize,
                                                reinterpret_cast<PVOID *>(&attrs),
                                                nullptr);
            if (qr == ERROR_SUCCESS && attrs) {
                quality = int(attrs->wlanAssociationAttributes.wlanSignalQuality);
                WlanFreeMemory(attrs);
                break;
            }
        }
        WlanFreeMemory(ifaces);
    }
    WlanCloseHandle(client, nullptr);
    return quality;
}
#endif

int signalBarsFromQuality(int qualityPercent)
{
    if (qualityPercent <= 0)
        return 0;
    if (qualityPercent <= 25)
        return 1;
    if (qualityPercent <= 50)
        return 2;
    if (qualityPercent <= 75)
        return 3;
    return 4;
}

#ifdef Q_OS_LINUX
bool queryLinuxNetworkState(int &barsOut)
{
    // Kiểm tra bảng định tuyến mặc định (/proc/net/route) + trạng thái interface vật lý
    QFile routeFile(QStringLiteral("/proc/net/route"));
    bool hasDefaultRoute = false;
    QString defaultIface;
    if (routeFile.open(QIODevice::ReadOnly)) {
        const QList<QByteArray> lines = routeFile.readAll().split('\n');
        for (int i = 1; i < lines.size(); ++i) {
            const QList<QByteArray> cols = lines[i].trimmed().split('\t');
            if (cols.size() < 4)
                continue;
            const QString iface = QString::fromLatin1(cols[0]).trimmed();
            if (iface.isEmpty() || iface == QLatin1String("lo"))
                continue;
            if (cols[1].trimmed() == "00000000") {
                QFile stFile(QStringLiteral("/sys/class/net/%1/operstate").arg(iface));
                QString st;
                if (stFile.open(QIODevice::ReadOnly))
                    st = QString::fromLatin1(stFile.readAll()).trimmed().toLower();
                // Ethernet/Wi-Fi báo "up"; modem 4G/PPP/WWAN có thể báo "unknown" khi đang chạy
                if (st == QLatin1String("up") || st == QLatin1String("unknown")) {
                    hasDefaultRoute = true;
                    defaultIface = iface;
                    break;
                }
            }
        }
    }

    if (!hasDefaultRoute) {
        barsOut = 0;
        return false;
    }

    // Đọc cường độ sóng Wi-Fi trực tiếp từ /proc/net/wireless (không spawn tiến trình)
    QFile wifiFile(QStringLiteral("/proc/net/wireless"));
    if (wifiFile.open(QIODevice::ReadOnly)) {
        const QList<QByteArray> lines = wifiFile.readAll().split('\n');
        for (int i = 2; i < lines.size(); ++i) {
            const QString line = QString::fromLatin1(lines[i]).trimmed();
            const int colon = line.indexOf(QLatin1Char(':'));
            if (colon <= 0)
                continue;
            const QString iface = line.left(colon).trimmed();
            if (!defaultIface.isEmpty() && iface != defaultIface)
                continue;
            const QStringList parts = line.mid(colon + 1).split(QLatin1Char(' '), Qt::SkipEmptyParts);
            if (parts.size() >= 2) {
                QString linkStr = parts[1];
                if (linkStr.endsWith(QLatin1Char('.')))
                    linkStr.chop(1);
                bool ok = false;
                const double linkVal = linkStr.toDouble(&ok);
                if (ok && linkVal > 0.0) {
                    const int pct = qBound(1, qRound(linkVal * 100.0 / 70.0), 100);
                    barsOut = signalBarsFromQuality(pct);
                    return true;
                }
            }
        }
    }

    // Mạng dây LAN hoặc modem 4G USB Quectel
    barsOut = 4;
    return true;
}
#endif

} // namespace

void TelemetryModel::setupPanelNetwork()
{
    QNetworkInformation::loadDefaultBackend();
    if (QNetworkInformation *info = QNetworkInformation::instance()) {
        connect(info, &QNetworkInformation::reachabilityChanged,
                this, &TelemetryModel::refreshPanelNetwork);
    }

    m_panelNetTimer.setInterval(3000);
    m_panelNetTimer.setTimerType(Qt::CoarseTimer);
    connect(&m_panelNetTimer, &QTimer::timeout, this, &TelemetryModel::refreshPanelNetwork);
    m_panelNetTimer.start();
    refreshPanelNetwork();
}

void TelemetryModel::refreshPanelNetwork()
{
    bool online = false;
    int bars = 0;
#ifdef Q_OS_LINUX
    online = queryLinuxNetworkState(bars);
    if (!online) {
        if (QNetworkInformation *info = QNetworkInformation::instance()) {
            const auto r = info->reachability();
            if (r == QNetworkInformation::Reachability::Online
                || r == QNetworkInformation::Reachability::Site) {
                online = true;
                bars = 4;
            }
        }
    }
#else
    if (QNetworkInformation *info = QNetworkInformation::instance()) {
        switch (info->reachability()) {
        case QNetworkInformation::Reachability::Online:
        case QNetworkInformation::Reachability::Site:
            online = true;
            break;
        default:
            online = false;
            break;
        }
    }

    if (online) {
#ifdef Q_OS_WIN
        const int wifiQuality = queryWlanSignalQualityPercent();
        if (wifiQuality >= 0)
            bars = signalBarsFromQuality(wifiQuality);
        else
            bars = 4; // Ethernet / không đọc được WLAN → coi như full
#else
        bars = 4;
#endif
    }
#endif

    assignValue(this, m_panelNetworkConnected, online, &TelemetryModel::panelNetworkConnectedChanged);
    assignValue(this, m_panelNetworkSignalLevel, bars, &TelemetryModel::panelNetworkSignalLevelChanged);
}

bool TelemetryModel::startBoardLink()
{
    QSettings ini(boardIniPath(), QSettings::IniFormat);
    ini.beginGroup(QStringLiteral("centralBoard"));

    QString port = ini.value(QStringLiteral("port")).toString().trimmed();
    const QStringList arguments = QCoreApplication::arguments();
    for (const QString &argument : arguments) {
        if (argument.startsWith(QStringLiteral("--board=")))
            port = argument.mid(8).trimmed();
    }
    if (port.isEmpty())
        port = AppMode::instance()->kioskMode() ? QStringLiteral("auto") : QStringLiteral("off");
    if (port.compare(QStringLiteral("off"), Qt::CaseInsensitive) == 0)
        return false;

    CentralBoardConfig config;
    config.port = port;
#ifdef Q_OS_WIN
    const QStringList defaultScanPorts = {
        QStringLiteral("COM1"), QStringLiteral("COM2"), QStringLiteral("COM3"),
        QStringLiteral("COM4"), QStringLiteral("COM5"), QStringLiteral("COM6")
    };
#else
    const QStringList defaultScanPorts = {
        QStringLiteral("/dev/ttyS0"), QStringLiteral("/dev/ttyS1"),
        QStringLiteral("/dev/ttyS2"), QStringLiteral("/dev/ttyS3"),
        QStringLiteral("/dev/ttyS4"), QStringLiteral("/dev/ttyS5"),
        QStringLiteral("/dev/ttyUSB0"), QStringLiteral("/dev/ttyUSB1")
    };
#endif
    config.scanPorts = ini.value(QStringLiteral("scanPorts"), defaultScanPorts).toStringList();
    for (QString &candidate : config.scanPorts)
        candidate = candidate.trimmed();
    config.lastGoodPort = ini.value(QStringLiteral("lastPort")).toString().trimmed();
    config.baudRate = ini.value(QStringLiteral("baudRate"), config.baudRate).toInt();
    config.slaveId = ini.value(QStringLiteral("slaveId"), config.slaveId).toInt();
    config.pollIntervalMs = ini.value(QStringLiteral("pollIntervalMs"), config.pollIntervalMs).toInt();
    config.responseTimeoutMs = ini.value(QStringLiteral("responseTimeoutMs"), config.responseTimeoutMs).toInt();
    // BMS PKG/Jikong (0x02F4) sau khi giải mã trên VCU: âm = đang sạc, dương = đang xả (khớp quy ước HMI).
    m_packCurrentChargePositive = ini.value(QStringLiteral("packCurrentChargePositive"), false).toBool();
    m_packCapacityKwh = ini.value(QStringLiteral("packCapacityKwh"), m_packCapacityKwh).toDouble();
    m_speedScale = std::max(1.0, ini.value(QStringLiteral("speedScale"), m_speedScale).toDouble());
    ini.endGroup();

    m_board = new CentralBoardLink(config, this);
    connect(m_board, &CentralBoardLink::sampleReady, this, &TelemetryModel::applyBoardSample);
    connect(m_board, &CentralBoardLink::stateChanged, this, [this]() {
        if (!m_board->online())
            applyBoardOffline();
        emit boardLinkChanged();
    });
    connect(m_board, &CentralBoardLink::portDetected, this, [](const QString &portName) {
        QSettings ini(boardIniPath(), QSettings::IniFormat);
        ini.setValue(QStringLiteral("centralBoard/lastPort"), portName);
    });
    QTimer::singleShot(0, m_board, &CentralBoardLink::start);
    return true;
}

void TelemetryModel::setOperatorState(bool motorEnabled, int ignitionLevel, const QString &title,
                                      const QString &text, const QString &tone, const QString &badge)
{
    if (m_motorEnabled == motorEnabled && m_ignitionLevel == ignitionLevel
        && m_operatorGuideTitle == title && m_operatorGuideText == text
        && m_operatorGuideTone == tone && m_gearStatusBadge == badge)
        return;
    m_motorEnabled = motorEnabled;
    m_ignitionLevel = ignitionLevel;
    m_operatorGuideTitle = title;
    m_operatorGuideText = text;
    m_operatorGuideTone = tone;
    m_gearStatusBadge = badge;
    emit operatorStateChanged();
}

void TelemetryModel::applyBoardOffline()
{
    // Mất kết nối trung tâm đã có dải cảnh báo riêng; không hiện hướng dẫn thao tác.
    setOperatorState(false, 0, QString(), QString(), QStringLiteral("none"), QString());
    assignRoundedValue(this, m_speedKmh, 0.0, 1, &TelemetryModel::speedKmhChanged);
    assignRoundedValue(this, m_motorRpm, 0.0, 0, &TelemetryModel::motorRpmChanged);
    assignValue(this, m_motorPowerValid, false, &TelemetryModel::motorPowerValidChanged);
    assignRoundedValue(this, m_motorPowerKw, 0.0, 1, &TelemetryModel::motorPowerKwChanged);
    assignRoundedValue(this, m_batterySoc, 0.0, 1, &TelemetryModel::batterySocChanged);
    assignRoundedValue(this, m_batteryVoltage, 0.0, 1, &TelemetryModel::batteryVoltageChanged);
    assignRoundedValue(this, m_batteryCurrent, 0.0, 1, &TelemetryModel::batteryCurrentChanged);
    assignRoundedValue(this, m_batteryPowerKw, 0.0, 1, &TelemetryModel::batteryPowerKwChanged);
    assignRoundedValue(this, m_remainingRangeKm, 0.0, 1, &TelemetryModel::remainingRangeKmChanged);
    assignValue(this, m_shoreChargePowerValid, false, &TelemetryModel::shoreChargePowerValidChanged);
    assignValue(this, m_solarPowerValid, false, &TelemetryModel::solarPowerValidChanged);
    assignValue(this, m_batteryChargeSource, QStringLiteral("none"), &TelemetryModel::batteryChargeSourceChanged);
    assignValue(this, m_regenSupported, false, &TelemetryModel::regenSupportedChanged);
    assignValue(this, m_regenActive, false, &TelemetryModel::regenActiveChanged);
    assignValue(this, m_gearMode, QStringLiteral("N"), &TelemetryModel::gearModeChanged);
    assignValue(this, m_gpsConnected, false, &TelemetryModel::gpsConnectedChanged);
    assignValue(this, m_canConnected, false, &TelemetryModel::canConnectedChanged);
    assignValue(this, m_displayConnected, false, &TelemetryModel::displayConnectedChanged);
    assignValue(this, m_networkConnected, false, &TelemetryModel::networkConnectedChanged);
    assignValue(this, m_networkSignalLevel, 0, &TelemetryModel::networkSignalLevelChanged);

    // Không giữ số cell/IMD demo khi chưa giao tiếp mạch trung tâm.
    m_cellMv.fill(0);
    if (m_cellCount != 0 || m_cellMaxMv != 0 || m_cellMinMv != 0 || m_cellAveMv != 0
        || m_cellMaxIndex != 0 || m_cellMinIndex != 0) {
        m_cellCount = 0;
        m_cellMaxIndex = 0;
        m_cellMinIndex = 0;
        m_cellMaxMv = 0;
        m_cellMinMv = 0;
        m_cellAveMv = 0;
        emit cellsChanged();
    }
    if (m_imdPosRisoKohm != 0 || m_imdNegRisoKohm != 0 || m_imdFault) {
        m_imdPosRisoKohm = 0;
        m_imdNegRisoKohm = 0;
        m_imdFault = false;
        emit imdChanged();
    }

    if (m_tripId != 0 || m_tripState != 0 || m_tripDistanceM != 0.0 || m_tripDistFromStartValid
        || m_tripDurationSec != 0 || m_tripHasStartPoint) {
        m_tripId = 0;
        m_tripState = 0;
        m_tripMotionState = 0;
        m_tripGpsQuality = 0;
        m_tripFlags = 0;
        m_tripDistanceM = 0.0;
        m_tripDistFromStartM = 0.0;
        m_tripDistFromStartValid = false;
        m_tripDurationSec = 0;
        m_tripMovingSec = 0;
        m_tripHasStartPoint = false;
        m_tripStartLat = 0.0;
        m_tripStartLon = 0.0;
        m_tripSogFiltKmh = -1.0;
        emit tripChanged();
    }

    {
        bool bmsChanged = false;
        if (m_cellTemperatureC != 0.0 || m_mosTemperatureC != 0.0 || m_mosChargeOn || m_mosDischargeOn
            || m_mosBalanceOn || m_chargePlugConnected)
            bmsChanged = true;
        m_cellTemperatureC = 0.0;
        m_mosTemperatureC = 0.0;
        m_mosChargeOn = false;
        m_mosDischargeOn = false;
        m_mosBalanceOn = false;
        m_chargePlugConnected = false;
        if (bmsChanged)
            emit bmsDetailChanged();

        if (m_driverVoltage != 0.0 || m_driverCurrent != 0.0 || m_contactorOn) {
            m_driverVoltage = 0.0;
            m_driverCurrent = 0.0;
            m_contactorOn = false;
            emit driverDetailChanged();
        }

        if (!m_energyRuntimeText.isEmpty()) {
            m_energyRuntimeText.clear();
            emit runtimeEstimateChanged();
        }

        if (m_bmsCanConnected || m_mpptConnected || m_mqttConnected || m_dataFresh
            || m_sdQueueFull || m_sdQueueHighWater) {
            m_bmsCanConnected = false;
            m_mpptConnected = false;
            m_mqttConnected = false;
            m_sdQueueFull = false;
            m_sdQueueHighWater = false;
            m_dataFresh = false;
            m_sampleDtClock.invalidate();
            emit protocolDetailChanged();
        }

        if (m_mpptLinkState != 0 || m_mpptPowerW != 0 || m_mpptPvVoltage != 0.0) {
            m_mpptLinkState = 0;
            m_mpptFaultCode = 0;
            m_mpptStatusFlags = 0;
            m_mpptPvVoltage = 0.0;
            m_mpptChargeVoltage = 0.0;
            m_mpptChargeCurrent = 0.0;
            m_mpptPowerW = 0;
            m_mpptBatteryVoltage = 0.0;
            m_mpptLoadCurrent = 0.0;
            m_mpptModuleTempC = 0;
            emit mpptDetailChanged();
        }
    }

    setAlarms({ tr("Mất kết nối trung tâm") });
}

void TelemetryModel::applyBoardSample(const CentralBoardSample &sample)
{
    namespace M = CentralBoardMap;
    const auto &in = sample.input;
    const auto &coil = sample.coils;
    const auto s16 = [&in](int address) { return double(qint16(in[size_t(address)])); };
    const auto u32 = [&in](int hi, int lo) {
        return (quint32(in[size_t(hi)]) << 16) | quint32(in[size_t(lo)]);
    };
    const auto s32 = [&in](int hi, int lo) {
        return double(qint32((quint32(in[size_t(hi)]) << 16) | in[size_t(lo)]));
    };

    // --- Battery ----------------------------------------------------------
    const double voltage = in[size_t(M::IrPackVoltage)] / 10.0;
    const double bmsCurrent = s16(M::IrPackCurrent) / 10.0;
    const double current = m_packCurrentChargePositive ? -bmsCurrent : bmsCurrent;
    const double packKw = voltage * current / 1000.0;
    const double soc = std::clamp(double(in[size_t(M::IrPackSoc)]), 0.0, 100.0);

    // --- Drive ------------------------------------------------------------
    const bool motorValid = coil[size_t(M::CoilMotorPowered)];
    const double motorKw = motorValid
        ? in[size_t(M::IrDriverVoltage)] / 10.0 * s16(M::IrDriverCurrent) / 10.0 / 1000.0
        : 0.0;
    QString gear = QStringLiteral("N");
    if (in[size_t(M::IrGear)] == 1)
        gear = QStringLiteral("D");
    else if (in[size_t(M::IrGear)] == 2)
        gear = QStringLiteral("R");

    // --- Hướng dẫn thao tác khởi động (Nấc 1 / Nấc 2 / khóa an toàn) ----------------
    // Tay ga tàu KHÔNG tự bật về khi thả như bàn đạp => dùng "kéo tay ga về vị trí 0".
    const quint16 vcuCmd = in[size_t(M::IrD1VcuCmdStatus)];
    const bool d1Available = in[size_t(M::IrD1SnapSeqHi)] != 0 || in[size_t(M::IrD1SnapSeqLo)] != 0
                             || vcuCmd != 0;
    int ignLevel = 2;
    bool contactorOn = true;
    bool motorEnabled = coil[size_t(M::CoilMotorEnabled)];
    bool accelInterlock = coil[size_t(M::CoilAccelInterlock)];
    int vcuState = motorEnabled ? 2 : 0;
    if (d1Available) {
        const bool lvl1 = (vcuCmd & 0x0010u) != 0;
        const bool lvl2 = (vcuCmd & 0x0020u) != 0;
        ignLevel = (lvl1 && lvl2) ? 2 : (lvl1 ? 1 : (lvl2 ? 3 : 0));
        contactorOn = (vcuCmd & 0x0002u) != 0;
        motorEnabled = ((vcuCmd & 0x0004u) == 0) && coil[size_t(M::CoilMotorEnabled)];
        accelInterlock = ((vcuCmd & 0x0040u) != 0) || coil[size_t(M::CoilAccelInterlock)];
        vcuState = int((vcuCmd >> 8) & 0x7u);
    }
    const bool thrValid = d1Available
                          && ((in[size_t(M::IrD1QualityFlags)] & (1u << 10)) != 0)
                          && in[size_t(M::IrD1ThrRaw)] != 0xFFFFu;
    const int thrRaw = thrValid ? int(in[size_t(M::IrD1ThrRaw)]) : 0;
    const bool dirConflict = d1Available && in[size_t(M::IrD1DirState)] == 3u;

    QString guideTitle, guideText, guideBadge;
    QString guideTone = QStringLiteral("none");
    if (ignLevel <= 1) {
        guideTone = QStringLiteral("info");
        guideTitle = tr("KHÓA NẤC 1");
        guideText = tr("Khóa điện Nấc 1 (chế độ chờ) — Vặn khóa sang Nấc 2 để cấp nguồn động cơ");
        guideBadge = tr("KHÓA NẤC 1");
    } else if (ignLevel == 3) {
        guideTone = QStringLiteral("warning");
        guideTitle = tr("KHÓA ĐIỆN");
        guideText = tr("Tín hiệu ổ khóa không hợp lệ (mất Nấc 1) — Kiểm tra lại chìa khóa");
        guideBadge = tr("LỖI KHÓA");
    } else if (vcuState == 3 || coil[size_t(M::CoilChargePlug)]) {
        const bool chargeThrottle = coil[size_t(M::CoilAccelCharge)];
        guideTone = chargeThrottle ? QStringLiteral("warning") : QStringLiteral("info");
        guideTitle = tr("ĐANG SẠC");
        guideText = chargeThrottle ? tr("Đang cắm sạc (khóa động cơ) — Kéo tay ga về vị trí 0")
                                   : tr("Đang cắm sạc — Động cơ tạm khóa an toàn");
        guideBadge = tr("ĐANG SẠC");
    } else if (!contactorOn && vcuState != 4) {
        guideTone = QStringLiteral("info");
        guideTitle = tr("KHỞI ĐỘNG");
        guideText = tr("Đang đóng nguồn động lực — Giữ cần số ở N và tay ga ở vị trí 0");
        guideBadge = tr("CHỜ NGUỒN");
    } else if (contactorOn && !motorEnabled && vcuState == 0) {
        const bool gearNotNeutral = (gear != QLatin1String("N")) || dirConflict;
        const bool throttleNotZero = accelInterlock || (thrValid && thrRaw >= 1)
                                     || coil[size_t(M::CoilAccelInit)];
        guideTitle = tr("KHÓA AN TOÀN");
        guideTone = QStringLiteral("warning");
        if (dirConflict) {
            guideText = tr("Khóa an toàn khởi động: Xung đột tín hiệu Tiến/Lùi — Đưa cần số về N");
            guideBadge = tr("LỖI CẦN SỐ");
        } else if (gearNotNeutral && throttleNotZero) {
            guideText = tr("Khóa an toàn khởi động: Đưa cần số về N và kéo tay ga về vị trí 0");
            guideBadge = tr("VỀ N & GA=0");
        } else if (throttleNotZero) {
            guideText = tr("Khóa an toàn khởi động: Kéo tay ga về vị trí 0 để mở khóa động cơ");
            guideBadge = tr("KÉO GA VỀ 0");
        } else if (gearNotNeutral) {
            guideText = tr("Khóa an toàn khởi động: Đưa cần số về vị trí N để mở khóa động cơ");
            guideBadge = tr("ĐƯA SỐ VỀ N");
        } else {
            guideTone = QStringLiteral("info");
            guideTitle = tr("KHỞI ĐỘNG");
            guideText = tr("Đang mở khóa bộ điều khiển — Giữ cần số ở N và tay ga ở vị trí 0");
            guideBadge = tr("CHỜ MỞ KHÓA");
        }
    } else if (contactorOn && !motorEnabled && vcuState != 4) {
        // Đã qua bước khởi động (PHYSICAL/CAN): VCU chỉ yêu cầu kéo tay ga về 0, không cần về số N.
        const bool throttleNotZero = accelInterlock || (thrValid && thrRaw >= 1);
        guideTitle = tr("KHÓA AN TOÀN");
        guideTone = QStringLiteral("warning");
        if (dirConflict) {
            guideText = tr("Khóa an toàn cần số: Xung đột tín hiệu Tiến/Lùi — Đưa cần số về N");
            guideBadge = tr("LỖI CẦN SỐ");
        } else if (throttleNotZero) {
            guideText = tr("Khóa an toàn tay ga: Kéo tay ga về vị trí 0 để mở khóa động cơ");
            guideBadge = tr("KÉO GA VỀ 0");
        } else {
            guideTone = QStringLiteral("info");
            guideTitle = tr("MỞ KHÓA");
            guideText = tr("Đang mở khóa động cơ — Giữ tay ga ở vị trí 0");
            guideBadge = tr("CHỜ MỞ KHÓA");
        }
    } else if (!motorEnabled && vcuState == 4) {
        if (accelInterlock || coil[size_t(M::CoilAccelError)]) {
            guideTone = QStringLiteral("warning");
            guideTitle = tr("KHÓA AN TOÀN");
            guideText = tr("Động cơ đang khóa do lỗi — Kéo tay ga về vị trí 0");
            guideBadge = tr("KÉO GA VỀ 0");
        } else {
            guideBadge = tr("KHÓA DO LỖI");
        }
    }
    setOperatorState(motorEnabled, ignLevel, guideTitle, guideText, guideTone, guideBadge);

    // --- GPS --------------------------------------------------------------
    const bool gpsFix = in[size_t(M::IrGpsState)] == 3 || in[size_t(M::IrGpsActive)] == 1;
    const double latitude = s32(M::IrGpsLatHi, M::IrGpsLatLo) / 1e7;
    const double longitude = s32(M::IrGpsLonHi, M::IrGpsLonLo) / 1e7;
    const bool positionValid = gpsFix && (latitude != 0.0 || longitude != 0.0);
    const double speed = in[size_t(M::IrBoatSpeed)] / m_speedScale;
    const int tripMotionPre = int(in[size_t(M::IrTripMotionState)]);

    // Chỉ học định mức tiêu thụ kWh/km khi tàu thực sự di chuyển ổn định ngoài nước
    // (tripMotion == 2 MOVING, GPS fix, tốc độ >= 4 km/h) để tránh nhiễu GPS drift lúc test trên bờ.
    if (gpsFix && tripMotionPre == 2 && speed >= 4.0 && motorValid && motorKw >= 0.3) {
        const double instKwhPerKm = std::clamp(motorKw / speed, 0.15, 0.90);
        m_consumptionKwhPerKm = approach(m_consumptionKwhPerKm, instKwhPerKm, 60.0, 0.35);
        m_consumptionMeasured = true;
        emit ecoMetricsChanged();
    }
    // --- MPPT Solar thực tế từ VCU (FC04 10..28, RS485 Header A2/B2) ------
    const int mpptFault = int(in[size_t(M::IrSolarFault)]);
    const int mpptLink  = int(in[size_t(M::IrMpptLinkState)]);
    const bool mpptOnline = (mpptLink == 1);
    const int mpptFlags = mpptOnline ? int(in[size_t(M::IrMpptStatusFlags)]) : 0;
    const double mpptPvV = mpptOnline ? (in[size_t(M::IrMpptPvVolt)] / 10.0) : 0.0;
    const double mpptChgV = mpptOnline ? (in[size_t(M::IrMpptChgVolt)] / 10.0) : 0.0;
    const double mpptChgA = mpptOnline ? (in[size_t(M::IrMpptChgCurr)] / 10.0) : 0.0;
    const int mpptPwrW = mpptOnline ? int(in[size_t(M::IrMpptPowerW)]) : 0;
    const double mpptBatV = mpptOnline ? (in[size_t(M::IrMpptBattVolt)] / 10.0) : 0.0;
    const double mpptLoadA = mpptOnline ? (in[size_t(M::IrMpptLoadCurr)] / 10.0) : 0.0;
    const int mpptTempC = mpptOnline ? int(qint16(in[size_t(M::IrMpptModuleTemp)])) : 0;
    const int mpptWh = int(u32(M::IrMpptEnergyWhHi, M::IrMpptEnergyWhLo));
    const int mpptBatType = int(in[size_t(M::IrMpptBattType)]);
    const double mpptEqV = in[size_t(M::IrMpptSetEqVolt)] / 10.0;
    const double mpptFltV = in[size_t(M::IrMpptSetFloatVolt)] / 10.0;
    const double mpptDisV = in[size_t(M::IrMpptSetDischgV)] / 10.0;
    const double mpptLimA = in[size_t(M::IrMpptSetCurrLim)] / 10.0;
    const quint16 slaveDc = in[size_t(M::IrMpptSlaveDcInfo)];
    const int mpptId = (slaveDc >> 8) > 0 ? int(slaveDc >> 8) : 1;
    const bool mpptDcOn = (slaveDc & 0x01u) != 0;

    if (m_mpptLinkState != mpptLink || m_mpptFaultCode != mpptFault || m_mpptStatusFlags != mpptFlags
        || !qFuzzyCompare(m_mpptPvVoltage + 1.0, mpptPvV + 1.0)
        || !qFuzzyCompare(m_mpptChargeVoltage + 1.0, mpptChgV + 1.0)
        || !qFuzzyCompare(m_mpptChargeCurrent + 1.0, mpptChgA + 1.0)
        || m_mpptPowerW != mpptPwrW
        || !qFuzzyCompare(m_mpptBatteryVoltage + 1.0, mpptBatV + 1.0)
        || !qFuzzyCompare(m_mpptLoadCurrent + 1.0, mpptLoadA + 1.0)
        || m_mpptModuleTempC != mpptTempC
        || m_mpptTotalEnergyWh != mpptWh
        || m_mpptBatteryType != mpptBatType
        || !qFuzzyCompare(m_mpptSetEqualizeV + 1.0, mpptEqV + 1.0)
        || !qFuzzyCompare(m_mpptSetCurrentLimitA + 1.0, mpptLimA + 1.0)
        || m_mpptSlaveId != mpptId || m_mpptDcOutputOn != mpptDcOn) {
        m_mpptLinkState = mpptLink;
        m_mpptFaultCode = mpptFault;
        m_mpptStatusFlags = mpptFlags;
        m_mpptPvVoltage = mpptPvV;
        m_mpptChargeVoltage = mpptChgV;
        m_mpptChargeCurrent = mpptChgA;
        m_mpptPowerW = mpptPwrW;
        m_mpptBatteryVoltage = mpptBatV;
        m_mpptLoadCurrent = mpptLoadA;
        m_mpptModuleTempC = mpptTempC;
        m_mpptTotalEnergyWh = mpptWh;
        m_mpptBatteryType = mpptBatType;
        m_mpptSetEqualizeV = mpptEqV;
        m_mpptSetFloatV = mpptFltV;
        m_mpptSetDischargeV = mpptDisV;
        m_mpptSetCurrentLimitA = mpptLimA;
        m_mpptSlaveId = mpptId;
        m_mpptDcOutputOn = mpptDcOn;
        emit mpptDetailChanged();
    }

    const bool mpptActivelyCharging = mpptOnline
        && (mpptPwrW >= 20 || (mpptFlags & 0x03C0) != 0 || coil[size_t(M::CoilLogoSolar)]);
    const double liveSolarKw = mpptOnline ? (mpptPwrW / 1000.0) : 0.0;
    assignValue(this, m_solarPowerValid, mpptOnline, &TelemetryModel::solarPowerValidChanged);
    assignRoundedValue(this, m_solarPowerKw, liveSolarKw, 2, &TelemetryModel::solarPowerKwChanged);

    // Đồng bộ sản lượng tích lũy thực từ thanh ghi 40019..40020 của bộ MPPT nếu lớn hơn bộ đếm phiên
    if ((mpptOnline || mpptWh > 0) && (mpptWh / 1000.0) > m_solarEnergyKwh + 0.005) {
        m_solarEnergyKwh = mpptWh / 1000.0;
        emit ecoMetricsChanged();
    }

    const double dtBoard = m_sampleDtClock.isValid()
                               ? std::clamp(m_sampleDtClock.restart() / 1000.0, 0.05, 3.0)
                               : (m_sampleDtClock.start(), 0.35);
    const double effectiveDriveKw = motorValid ? std::max(0.0, motorKw) : std::max(0.0, packKw);
    const double effectiveSolarKw = mpptOnline ? liveSolarKw
                                               : ((!coil[size_t(M::CoilChargePlug)] && packKw < -0.05) ? std::abs(packKw) : 0.0);
    const bool shoreCharging = coil[size_t(M::CoilChargePlug)] && (current < -0.2 || packKw < -0.02);
    const double effectiveShoreKw = shoreCharging ? std::abs(packKw) : 0.0;
    assignValue(this, m_shoreChargePowerValid, shoreCharging, &TelemetryModel::shoreChargePowerValidChanged);
    assignRoundedValue(this, m_shoreChargePowerKw, effectiveShoreKw, 2, &TelemetryModel::shoreChargePowerKwChanged);
    accumulateEcoEnergy(dtBoard, effectiveDriveKw, effectiveSolarKw, effectiveShoreKw);

    const double capRemainAh = in[size_t(M::IrPackCapRemainDAh)] / 10.0;
    const double capFullAh = in[size_t(M::IrPackCapFullDAh)] / 10.0;
    const int packSoh = int(in[size_t(M::IrPackSoh)]);
    // Dùng điện áp danh định ổn định theo số cell (24S LiFePO4 = 76.8V) thay vì áp tức thời đang dao động
    // để Tầm xa giảm đều theo Ah/SOC, không bị sụt ảo theo áp bề mặt sau sạc hay sụt áp khi kéo ga.
    const int nomCells = (m_cellCount >= 10) ? m_cellCount : 24;
    const double cellNomV = (m_cellMaxMv > 3700) ? 3.7 : 3.2;
    const double nominalV = nomCells * cellNomV;
    const double effectivePackKwh = (capFullAh >= 5.0)
                                    ? (capFullAh * nominalV / 1000.0)
                                    : m_packCapacityKwh;
    const double usableKwh = (capFullAh >= 5.0 && capRemainAh > 0.0)
                             ? (std::min(capRemainAh, capFullAh) * nominalV / 1000.0)
                             : (effectivePackKwh * soc / 100.0);
    const double rangeKm = std::clamp(usableKwh / std::max(0.15, m_consumptionKwhPerKm), 0.0, 199.0);

    QString chargeSource = QStringLiteral("none");
    if (shoreCharging)
        chargeSource = QStringLiteral("shore");
    else if (mpptActivelyCharging)
        chargeSource = QStringLiteral("solar");
    else if (current < -0.5 || packKw < -0.05)
        chargeSource = QStringLiteral("unknown");

    const int signalPercent = in[size_t(M::IrSignalQuality)];
    const int signalLevel = signalPercent <= 0 ? 0 : qBound(1, (signalPercent + 24) / 25, 4);

    // --- IMD / cells / thresholds -----------------------------------------
    const int imdPos = int(in[size_t(M::IrImdPosRisoKohm)]);
    const int imdNeg = int(in[size_t(M::IrImdNegRisoKohm)]);
    const bool imdFault = coil[size_t(M::CoilImdFaultAny)] || coil[size_t(M::CoilImdFaultBoth)];
    if (m_imdPosRisoKohm != imdPos || m_imdNegRisoKohm != imdNeg || m_imdFault != imdFault) {
        m_imdPosRisoKohm = imdPos;
        m_imdNegRisoKohm = imdNeg;
        m_imdFault = imdFault;
        emit imdChanged();
    }

    int liveCells = 0;
    for (int i = 0; i < kMaxCells; ++i) {
        const int mv = int(in[size_t(M::IrCellVoltBase + i)]);
        m_cellMv[size_t(i)] = mv;
        if (mv > 0)
            ++liveCells;
    }
    m_cellCount = std::max(0, liveCells > 0 ? liveCells : int(in[size_t(M::IrCellMaxIndex)]));
    m_cellMaxIndex = int(in[size_t(M::IrCellMaxIndex)]);
    m_cellMinIndex = int(in[size_t(M::IrCellMinIndex)]);
    m_cellMaxMv = int(in[size_t(M::IrCellMaxValue)]);
    m_cellMinMv = int(in[size_t(M::IrCellMinValue)]);
    m_cellAveMv = int(in[size_t(M::IrCellAveValue)]);
    emit cellsChanged();

    const auto hold = [&sample](int address) {
        return int(sample.holding[size_t(address - CentralBoardMap::HoldingFirst)]);
    };
    const int thrStatus = int(in[size_t(M::IrDriverThrStatus)]);
    if (m_driverTempHighC != hold(M::HrDriverTempHighC)
        || m_motorTempHighC != hold(M::HrMotorTempHighC)
        || m_driverUnderVoltV != hold(M::HrDriverUnderVoltV)
        || m_driverOverVoltV != hold(M::HrDriverOverVoltV)
        || m_driverAlmTempHighC != hold(M::HrDriverAlmTempHighC)
        || m_driverAlmMotorTempC != hold(M::HrDriverAlmMotorTempC)
        || m_driverAlmUnderVoltV != hold(M::HrDriverAlmUnderVoltV)
        || m_driverAlmOverVoltV != hold(M::HrDriverAlmOverVoltV)
        || m_driverThrStatus != thrStatus) {
        m_driverTempHighC = hold(M::HrDriverTempHighC);
        m_motorTempHighC = hold(M::HrMotorTempHighC);
        m_driverUnderVoltV = hold(M::HrDriverUnderVoltV);
        m_driverOverVoltV = hold(M::HrDriverOverVoltV);
        m_driverAlmTempHighC = hold(M::HrDriverAlmTempHighC);
        m_driverAlmMotorTempC = hold(M::HrDriverAlmMotorTempC);
        m_driverAlmUnderVoltV = hold(M::HrDriverAlmUnderVoltV);
        m_driverAlmOverVoltV = hold(M::HrDriverAlmOverVoltV);
        m_driverThrStatus = thrStatus;
        emit driverThresholdsChanged();
    }

    // --- Hành trình GPS chuẩn từ VCU (FC04 200..227) ----------------------
    const int tripId = int(u32(M::IrTripIdHi, M::IrTripIdLo));
    const int tripState = int(in[size_t(M::IrTripState)]);
    const int tripMotion = int(in[size_t(M::IrTripMotionState)]);
    const int tripGpsQ = int(in[size_t(M::IrTripGpsQuality)]);
    const int tripFlags = int(in[size_t(M::IrTripFlags)]);
    const double tripDistM = double(u32(M::IrTripDistMHi, M::IrTripDistMLo));
    const quint32 rawDistStart = u32(M::IrTripDistStartHi, M::IrTripDistStartLo);
    const bool tripHasStart = (tripFlags & 0x0001) != 0;
    const bool tripDistStartValid = ((tripFlags & 0x0002) != 0) && (rawDistStart != 0xFFFFFFFFu);
    const double tripDistStartM = tripDistStartValid ? double(rawDistStart) : -1.0;
    const int tripDurS = int(u32(M::IrTripDurationSHi, M::IrTripDurationSLo));
    const int tripMovS = int(u32(M::IrTripMovingSHi, M::IrTripMovingSLo));
    const double tripStartLat = tripHasStart ? (s32(M::IrTripStartLatHi, M::IrTripStartLatLo) / 1e7) : 0.0;
    const double tripStartLon = tripHasStart ? (s32(M::IrTripStartLonHi, M::IrTripStartLonLo) / 1e7) : 0.0;
    const quint16 rawSogFilt = in[size_t(M::IrTripSogFilt)];
    const double tripSogFilt = (rawSogFilt == 0xFFFFu) ? -1.0 : (double(rawSogFilt) / 100.0);
    const int lastTripId = int(u32(M::IrTripLastIdHi, M::IrTripLastIdLo));
    const double lastTripDistM = double(u32(M::IrTripLastDistMHi, M::IrTripLastDistMLo));
    const int lastTripDurS = int(u32(M::IrTripLastDurSHi, M::IrTripLastDurSLo));
    const int lastTripReason = int(in[size_t(M::IrTripLastEndReason)]);

    if (m_tripId != tripId || m_tripState != tripState || m_tripMotionState != tripMotion
        || m_tripGpsQuality != tripGpsQ || m_tripFlags != tripFlags
        || !qFuzzyCompare(m_tripDistanceM + 1.0, tripDistM + 1.0)
        || !qFuzzyCompare(m_tripDistFromStartM + 2.0, tripDistStartM + 2.0)
        || m_tripDistFromStartValid != tripDistStartValid
        || m_tripDurationSec != tripDurS || m_tripMovingSec != tripMovS
        || m_tripHasStartPoint != tripHasStart
        || !qFuzzyCompare(m_tripStartLat + 1000.0, tripStartLat + 1000.0)
        || !qFuzzyCompare(m_tripStartLon + 1000.0, tripStartLon + 1000.0)
        || !qFuzzyCompare(m_tripSogFiltKmh + 2.0, tripSogFilt + 2.0)
        || m_lastTripId != lastTripId
        || !qFuzzyCompare(m_lastTripDistanceM + 1.0, lastTripDistM + 1.0)
        || m_lastTripDurationSec != lastTripDurS
        || m_lastTripEndReason != lastTripReason) {
        m_tripId = tripId;
        m_tripState = tripState;
        m_tripMotionState = tripMotion;
        m_tripGpsQuality = tripGpsQ;
        m_tripFlags = tripFlags;
        m_tripDistanceM = tripDistM;
        m_tripDistFromStartM = tripDistStartM;
        m_tripDistFromStartValid = tripDistStartValid;
        m_tripDurationSec = tripDurS;
        m_tripMovingSec = tripMovS;
        m_tripHasStartPoint = tripHasStart;
        m_tripStartLat = tripStartLat;
        m_tripStartLon = tripStartLon;
        m_tripSogFiltKmh = tripSogFilt;
        m_lastTripId = lastTripId;
        m_lastTripDistanceM = lastTripDistM;
        m_lastTripDurationSec = lastTripDurS;
        m_lastTripEndReason = lastTripReason;
        emit tripChanged();
    }

    const quint16 d1Qf = in[size_t(M::IrD1QualityFlags)];
    const bool ch180Fresh = (d1Qf & (1u << 1)) != 0; // SLIDER_QF_CH180_FRESH
    const bool ch280Fresh = (d1Qf & (1u << 4)) != 0; // SLIDER_QF_CH280_FRESH
    const bool drvCanEverRx = (d1Qf & ((1u << 0) | (1u << 3))) != 0;
    const bool drvCanLive = d1Available
        ? (ch180Fresh && ch280Fresh && !coil[size_t(M::CoilDriverCanError)])
        : !coil[size_t(M::CoilDriverCanError)];

    // --- Chi tiết BMS / Driver / ước tính thời gian (trang Năng lượng) ----------
    {
        const double cellTemp = roundTo(s16(M::IrCellTemp), 1);
        const double mosTemp = roundTo(s16(M::IrMosTemp), 1);
        const bool mosChg = coil[size_t(M::CoilMosCharge)];
        const bool mosDchg = coil[size_t(M::CoilMosDischarge)];
        const bool mosBal = coil[size_t(M::CoilMosBalance)];
        const bool chgPlug = coil[size_t(M::CoilChargePlug)];
        const int packCycles = int(in[size_t(M::IrPackCycleCount)]);
        const quint16 tMask = in[size_t(M::IrPackTempMask)];
        std::array<int, 4> zoneTemps{{-999, -999, -999, -999}};
        for (int zi = 0; zi < 4; ++zi) {
            const quint16 rawT = in[size_t(M::IrPackTemp1 + zi)];
            if (((tMask >> zi) & 0x01u) && rawT != 0x7FFFu)
                zoneTemps[size_t(zi)] = int(qint16(rawT));
        }

        if (m_cellTemperatureC != cellTemp || m_mosTemperatureC != mosTemp || m_mosChargeOn != mosChg
            || m_mosDischargeOn != mosDchg || m_mosBalanceOn != mosBal || m_chargePlugConnected != chgPlug
            || !qFuzzyCompare(m_batteryCapFullAh + 1.0, capFullAh + 1.0)
            || !qFuzzyCompare(m_batteryCapRemainAh + 1.0, capRemainAh + 1.0)
            || m_batterySoh != packSoh || m_batteryCycleCount != packCycles
            || m_cellZoneTemps != zoneTemps) {
            m_cellTemperatureC = cellTemp;
            m_mosTemperatureC = mosTemp;
            m_mosChargeOn = mosChg;
            m_mosDischargeOn = mosDchg;
            m_mosBalanceOn = mosBal;
            m_chargePlugConnected = chgPlug;
            m_batteryCapFullAh = capFullAh;
            m_batteryCapRemainAh = capRemainAh;
            m_batterySoh = packSoh;
            m_batteryCycleCount = packCycles;
            m_cellZoneTemps = zoneTemps;
            emit bmsDetailChanged();
        }

        const double drvVolt = drvCanLive ? roundTo(in[size_t(M::IrDriverVoltage)] / 10.0, 1) : 0.0;
        const double drvCurr = drvCanLive ? roundTo(s16(M::IrDriverCurrent) / 10.0, 1) : 0.0;
        const bool contactorState = d1Available ? contactorOn : motorValid;
        if (m_driverVoltage != drvVolt || m_driverCurrent != drvCurr || m_contactorOn != contactorState) {
            m_driverVoltage = drvVolt;
            m_driverCurrent = drvCurr;
            m_contactorOn = contactorState;
            emit driverDetailChanged();
        }

        assignValue(this, m_energyRuntimeText,
                    formatEnergyRuntime(effectivePackKwh, soc, current, packKw, capFullAh, capRemainAh),
                    &TelemetryModel::runtimeEstimateChanged);

        const bool bmsCanOk = (in[size_t(M::IrBmsCommFault)] == 0) && (voltage > 5.0 || m_cellCount > 0 || soc > 0.0);
        const bool mpptOk = mpptOnline && (mpptFault == 0);
        const bool mqttOk = (in[size_t(M::IrSysMqttOk)] != 0);
        const int sdStat = int(in[size_t(M::IrSysSdStatus)]);
        const int sdCsv = int(in[size_t(M::IrSysSdCsvCount)]);
        const int sdOff = int(in[size_t(M::IrSysSdOfflineCnt)]);
        const int d3Boot = int(in[size_t(M::IrD3BootIdLo)]);
        const int d3Flg = int(in[size_t(M::IrD3Flags)]);
        const bool qFull = (d3Flg & (1 << 2)) != 0;      // EVT_SYNC_FLAG_QUEUE_FULL
        const bool qHighWater = (d3Flg & (1 << 3)) != 0; // EVT_SYNC_FLAG_QUEUE_HIGH_WATER (>= 80%)
        const int d3Ack = int(in[size_t(M::IrD3EvtAcked)]);
        const int d3Pend = int(in[size_t(M::IrD3EvtPending)]);
        const int d3Drop = int(in[size_t(M::IrD3EvtDropped)]);
        const int d3CsvEvt = int(in[size_t(M::IrD3CsvEvtCnt)]);
        const int d3TelPend = int(in[size_t(M::IrD3TelPending)]);
        const int d3TelAck = int(in[size_t(M::IrD3TelAcked)]);
        const int d3Drops = int(in[size_t(M::IrD3DropCycles)]);
        const bool fresh = drvCanLive && (in[size_t(M::IrBmsCommFault)] == 0);

        if (m_bmsCanConnected != bmsCanOk || m_mpptConnected != mpptOk || m_mqttConnected != mqttOk
            || m_sdCardStatus != sdStat || m_sdCsvCount != sdCsv || m_sdOfflineQueueCount != sdOff
            || m_d3BootId != d3Boot || m_d3Flags != d3Flg || m_sdQueueFull != qFull
            || m_sdQueueHighWater != qHighWater || m_d3EvtAcked != d3Ack || m_d3EvtPending != d3Pend
            || m_d3EvtDropped != d3Drop || m_d3CsvEvtCount != d3CsvEvt
            || m_d3TelPending != d3TelPend || m_d3TelAcked != d3TelAck || m_d3DropCycles != d3Drops
            || m_dataFresh != fresh) {
            m_bmsCanConnected = bmsCanOk;
            m_mpptConnected = mpptOk;
            m_mqttConnected = mqttOk;
            m_sdCardStatus = sdStat;
            m_sdCsvCount = sdCsv;
            m_sdOfflineQueueCount = sdOff;
            m_d3BootId = d3Boot;
            m_d3Flags = d3Flg;
            m_sdQueueFull = qFull;
            m_sdQueueHighWater = qHighWater;
            m_d3EvtAcked = d3Ack;
            m_d3EvtPending = d3Pend;
            m_d3EvtDropped = d3Drop;
            m_d3CsvEvtCount = d3CsvEvt;
            m_d3TelPending = d3TelPend;
            m_d3TelAcked = d3TelAck;
            m_d3DropCycles = d3Drops;
            m_dataFresh = fresh;
            emit protocolDetailChanged();
        }
    }

    trackEvents(sample);

    // --- Publish ----------------------------------------------------------
    assignRoundedValue(this, m_batteryVoltage, voltage, 1, &TelemetryModel::batteryVoltageChanged);
    assignRoundedValue(this, m_batteryCurrent, current, 1, &TelemetryModel::batteryCurrentChanged);
    assignRoundedValue(this, m_batteryPowerKw, packKw, 1, &TelemetryModel::batteryPowerKwChanged);
    assignRoundedValue(this, m_batterySoc, soc, 1, &TelemetryModel::batterySocChanged);
    assignRoundedValue(this, m_remainingRangeKm, rangeKm, 1, &TelemetryModel::remainingRangeKmChanged);

    assignValue(this, m_motorPowerValid, drvCanLive && motorValid, &TelemetryModel::motorPowerValidChanged);
    assignRoundedValue(this, m_motorPowerKw, drvCanLive ? motorKw : 0.0, 1, &TelemetryModel::motorPowerKwChanged);
    assignRoundedValue(this, m_motorRpm, drvCanLive ? double(in[size_t(M::IrMotorRpm)]) : 0.0, 0, &TelemetryModel::motorRpmChanged);
    assignRoundedValue(this, m_motorTemperatureC, s16(M::IrMotorTemp), 1, &TelemetryModel::motorTemperatureCChanged);
    assignRoundedValue(this, m_controllerTemperatureC, s16(M::IrDriverTemp), 1, &TelemetryModel::controllerTemperatureCChanged);
    assignValue(this, m_gearMode, drvCanLive ? gear : QStringLiteral("N"), &TelemetryModel::gearModeChanged);

    assignRoundedValue(this, m_speedKmh, speed, 1, &TelemetryModel::speedKmhChanged);
    if (positionValid) {
        assignRoundedValue(this, m_latitude, latitude, 6, &TelemetryModel::latitudeChanged);
        assignRoundedValue(this, m_longitude, longitude, 6, &TelemetryModel::longitudeChanged);
    }
    if (gpsFix && speed > 1.5) {
        double cog = in[size_t(M::IrGpsCog)] / 100.0;
        if (gear == QLatin1String("R"))
            cog += 180.0;
        cog = std::fmod(std::fmod(cog, 360.0) + 360.0, 360.0);
        assignRoundedValue(this, m_headingDeg, cog, 1, &TelemetryModel::headingDegChanged);
    }

    assignValue(this, m_batteryChargeSource, chargeSource, &TelemetryModel::batteryChargeSourceChanged);
    assignValue(this, m_gpsConnected, gpsFix, &TelemetryModel::gpsConnectedChanged);
    assignValue(this, m_canConnected, drvCanLive, &TelemetryModel::canConnectedChanged);
    assignValue(this, m_displayConnected, true, &TelemetryModel::displayConnectedChanged);
    assignValue(this, m_networkConnected, signalPercent > 0, &TelemetryModel::networkConnectedChanged);
    assignValue(this, m_networkSignalLevel, signalLevel, &TelemetryModel::networkSignalLevelChanged);

    static const char *const bmsAlarmNames[] = {
        QT_TR_NOOP("Cell quá áp"), QT_TR_NOOP("Cell thấp áp"), QT_TR_NOOP("Chênh áp cell lớn"),
        QT_TR_NOOP("Quá dòng xả"), QT_TR_NOOP("Quá dòng sạc"), QT_TR_NOOP("Nhiệt độ pin cao"),
        QT_TR_NOOP("Nhiệt độ pin thấp"), QT_TR_NOOP("SOC thấp"), QT_TR_NOOP("BMS lỗi truyền thông"),
    };
    static const char *const bmsErrorNames[] = {
        QT_TR_NOOP("Điện trở dây cao"), QT_TR_NOOP("MOS quá nhiệt"),
        QT_TR_NOOP("Số lượng cell không khớp"), QT_TR_NOOP("Lỗi cảm biến dòng"),
        QT_TR_NOOP("Cell quá áp"), QT_TR_NOOP("Tổng áp pack cao"),
        QT_TR_NOOP("Dòng sạc quá mức"), QT_TR_NOOP("Ngắn mạch khi sạc"),
        QT_TR_NOOP("Nhiệt độ sạc cao"), QT_TR_NOOP("Nhiệt độ sạc thấp"),
        QT_TR_NOOP("Lỗi truyền thông nội bộ"), QT_TR_NOOP("Cell thấp áp"),
        QT_TR_NOOP("Pack thấp áp"), QT_TR_NOOP("Dòng xả quá mức"),
        QT_TR_NOOP("Ngắn mạch khi xả"), QT_TR_NOOP("Nhiệt độ xả cao"),
        QT_TR_NOOP("Lỗi MOS sạc"), QT_TR_NOOP("Lỗi MOS xả"),
    };
    static const char *const driverErrorNames[] = {
        QT_TR_NOOP("Quá dòng"), QT_TR_NOOP("Nhiệt độ bộ điều khiển cao"),
        QT_TR_NOOP("Lỗi bộ mã hóa động cơ"), QT_TR_NOOP("Lỗi truyền thông CAN"),
        QT_TR_NOOP("Điện áp quá thấp"), QT_TR_NOOP("Điện áp quá cao"),
        QT_TR_NOOP("Nhiệt độ động cơ cao"), QT_TR_NOOP("Lỗi cảm biến nhiệt độ động cơ"),
        QT_TR_NOOP("Lỗi chân ga"), QT_TR_NOOP("Kéo tay ga về vị trí 0 để mở khóa động cơ"),
        QT_TR_NOOP("Đang sạc: Kéo tay ga về vị trí 0"), QT_TR_NOOP("Đang có lỗi: Kéo tay ga về vị trí 0"),
        QT_TR_NOOP("Đưa cần số về N và kéo tay ga về vị trí 0"),
    };
    static const char *const driverWarningNames[] = {
        QT_TR_NOOP("Nhiệt độ bộ điều khiển cao"), QT_TR_NOOP("Nhiệt độ động cơ cao"),
        QT_TR_NOOP("Điện áp thấp"), QT_TR_NOOP("Điện áp cao"),
        QT_TR_NOOP("IMD lỗi phép đo cách điện"),
    };

    QStringList alarms;
    for (int a = M::IrBmsAlarmFirst; a <= M::IrBmsAlarmLast; ++a) {
        if (in[size_t(a)] != 0)
            alarms << tr("BMS: %1 (%2)").arg(tr(bmsAlarmNames[a - M::IrBmsAlarmFirst]),
                                             alarmLevelText(in[size_t(a)]));
    }
    for (int c = M::CoilBmsErrFirst; c <= M::CoilBmsErrLast; ++c) {
        if (coil[size_t(c)])
            alarms << tr("Lỗi BMS: %1").arg(tr(bmsErrorNames[c - M::CoilBmsErrFirst]));
    }
    for (int c = M::CoilDriverErrFirst; c <= M::CoilDriverErrLast; ++c) {
        if (c >= M::CoilAccelInterlock && c <= M::CoilAccelInit && guideTone != QLatin1String("none"))
            continue; // đã có dải hướng dẫn thao tác riêng, tránh trùng dải cảnh báo đỏ
        if (coil[size_t(c)])
            alarms << tr("Bộ điều khiển: %1").arg(tr(driverErrorNames[c - M::CoilDriverErrFirst]));
    }
    // Báo mất CAN1 ngay cả ở Khóa Nấc 1 (hoặc trong thời gian ân hạn contactor) khi khung 0x180/0x280 đã quá hạn/chưa nhận
    if (!drvCanLive && (drvCanEverRx || ignLevel >= 1)) {
        const QString canAlm = tr("Bộ điều khiển: %1").arg(tr(driverErrorNames[M::CoilDriverCanError - M::CoilDriverErrFirst]));
        if (!alarms.contains(canAlm))
            alarms << canAlm;
    }
    for (int a = M::IrDriverWarnFirst; a <= M::IrDriverWarnLast; ++a) {
        if (in[size_t(a)] != 0)
            alarms << tr("Cảnh báo: %1").arg(tr(driverWarningNames[a - M::IrDriverWarnFirst]));
    }
    if (coil[size_t(M::CoilImdFaultBoth)])
        alarms << tr("IMD: lỗi cách điện cả hai cực");
    else if (coil[size_t(M::CoilImdFaultAny)])
        alarms << tr("IMD: lỗi cách điện");
    if (!gpsFix)
        alarms << tr("Mất tín hiệu GPS");
    if (m_sdCardStatus == 2)
        alarms << tr("Thẻ nhớ VCU: Lỗi thẻ MicroSD");
    else if (m_sdCardStatus == 0)
        alarms << tr("Thẻ nhớ VCU: Chưa gắn thẻ MicroSD");
    if (m_sdQueueFull)
        alarms << tr("Thẻ nhớ VCU: Bộ đệm đồng bộ 4G đã đầy (32.768 bản ghi)");
    else if (m_sdQueueHighWater)
        alarms << tr("Thẻ nhớ VCU: Bộ đệm đồng bộ 4G sắp đầy (≥ 80%)");

    // Cảnh báo bộ sạc năng lượng mặt trời MPPT
    if (mpptFault == 1 || mpptLink == 2) {
        alarms << tr("Sạc MPPT: Mất kết nối bộ sạc mặt trời");
    } else if (mpptOnline && (mpptFlags & 0x002F) != 0) {
        if (mpptFlags & (1 << 0))
            alarms << tr("Sạc MPPT: Quá nhiệt bộ sạc (%1 °C)").arg(mpptTempC);
        if (mpptFlags & (1 << 1))
            alarms << tr("Sạc MPPT: Nhiệt độ cảm biến pin cao");
        if (mpptFlags & (1 << 2))
            alarms << tr("Sạc MPPT: Quá dòng ngõ ra tải DC");
        if (mpptFlags & (1 << 3))
            alarms << tr("Sạc MPPT: Quá áp tấm pin mặt trời PV (%1 V)").arg(mpptPvV, 0, 'f', 1);
        if (mpptFlags & (1 << 5))
            alarms << tr("Sạc MPPT: Điện áp ngõ sạc quá cao (%1 V)").arg(mpptChgV, 0, 'f', 1);
    }

    setAlarms(alarms);
}

QVariantList TelemetryModel::cellZoneTemps() const
{
    QVariantList out;
    out.reserve(4);
    for (int t : m_cellZoneTemps)
        out.append(t);
    return out;
}

QVariantList TelemetryModel::cellVoltagesMv() const
{
    QVariantList list;
    list.reserve(m_cellCount);
    for (int i = 0; i < m_cellCount && i < kMaxCells; ++i)
        list << m_cellMv[size_t(i)];
    return list;
}

QVariantList TelemetryModel::historyEntries() const
{
    QVariantList list;
    list.reserve(m_history.size());
    for (const HistoryItem &item : m_history) {
        QVariantMap row;
        row.insert(QStringLiteral("when"), item.when.toString(QStringLiteral("dd/MM HH:mm:ss")));
        row.insert(QStringLiteral("kind"), item.kind);
        row.insert(QStringLiteral("text"), item.text);
        list << row;
    }
    return list;
}

QString TelemetryModel::driverThrStatusText() const
{
    switch (m_driverThrStatus) {
    case 1: return tr("Giá trị ngoài phạm vi");
    case 2: return tr("Quan hệ ngưỡng không hợp lệ");
    case 3: return tr("Đã lưu thành công");
    case 4: return tr("Lưu thất bại");
    default: return tr("Sẵn sàng");
    }
}

QString TelemetryModel::tripStateText() const
{
    switch (m_tripState) {
    case 1: return tr("XÁC NHẬN");
    case 2: return tr("ĐANG ĐI");
    case 3: return tr("TẠM DỪNG");
    default: return tr("CHỜ CHẠY");
    }
}

QString TelemetryModel::mpptModeText() const
{
    if (m_mpptLinkState == 2 || m_mpptFaultCode == 1)
        return tr("Mất kết nối");
    if (m_mpptLinkState == 0)
        return tr("Đang dò");
    if ((m_mpptStatusFlags & 0x002F) != 0 || m_mpptFaultCode == 2)
        return tr("Lỗi bảo vệ");
    if (m_mpptStatusFlags & (1 << 9))
        return tr("Dò MPPT");
    if (m_mpptStatusFlags & (1 << 6))
        return tr("Sạc nhanh");
    if (m_mpptStatusFlags & (1 << 7))
        return tr("Sạc cân bằng");
    if (m_mpptStatusFlags & (1 << 8))
        return tr("Sạc thả nổi");
    if (m_mpptPowerW >= 20)
        return tr("Đang sạc");
    if (m_mpptStatusFlags & (1 << 4))
        return tr("Áp PV thấp");
    return tr("Chờ nắng");
}

QString TelemetryModel::mpptBatteryTypeText() const
{
    switch (m_mpptBatteryType) {
    case 0:  return tr("Ắc quy chì (Lead-acid)");
    case 1:  return tr("Ắc quy GEL");
    case 2:  return tr("Pin LiFePO4");
    case 3:  return tr("Pin Li-ion Ternary");
    case 4:  return tr("Tùy chỉnh");
    default: return tr("Mã %1").arg(m_mpptBatteryType);
    }
}

void TelemetryModel::clearHistory()
{
    if (m_history.isEmpty())
        return;
    m_history.clear();
    m_knownAlarms.clear();
    saveHistory();
    emit historyChanged();
}

void TelemetryModel::setDriverThreshold(const QString &key, int value)
{
    if (value < 0 || value > 200)
        return;

    int *field = nullptr;
    int address = -1;
    if (key == QLatin1String("driverTempHighC")) {
        field = &m_driverTempHighC; address = CentralBoardMap::HrDriverTempHighC;
    } else if (key == QLatin1String("motorTempHighC")) {
        field = &m_motorTempHighC; address = CentralBoardMap::HrMotorTempHighC;
    } else if (key == QLatin1String("driverUnderVoltV")) {
        field = &m_driverUnderVoltV; address = CentralBoardMap::HrDriverUnderVoltV;
    } else if (key == QLatin1String("driverOverVoltV")) {
        field = &m_driverOverVoltV; address = CentralBoardMap::HrDriverOverVoltV;
    } else if (key == QLatin1String("driverAlmTempHighC")) {
        field = &m_driverAlmTempHighC; address = CentralBoardMap::HrDriverAlmTempHighC;
    } else if (key == QLatin1String("driverAlmMotorTempC")) {
        field = &m_driverAlmMotorTempC; address = CentralBoardMap::HrDriverAlmMotorTempC;
    } else if (key == QLatin1String("driverAlmUnderVoltV")) {
        field = &m_driverAlmUnderVoltV; address = CentralBoardMap::HrDriverAlmUnderVoltV;
    } else if (key == QLatin1String("driverAlmOverVoltV")) {
        field = &m_driverAlmOverVoltV; address = CentralBoardMap::HrDriverAlmOverVoltV;
    } else {
        return;
    }

    if (*field == value)
        return;
    *field = value;
    emit driverThresholdsChanged();
    if (m_board && address >= 0)
        m_board->queueHolding(address, quint16(value));
}

void TelemetryModel::saveDriverThresholds()
{
    if (!m_board)
        return;
    m_board->queueHolding(CentralBoardMap::HrDriverThrSave, 1);
}

void TelemetryModel::pushHistory(const QString &kind, const QString &text)
{
    HistoryItem item;
    item.when = QDateTime::currentDateTime();
    item.kind = kind;
    item.text = text;
    m_history.prepend(item);
    trimHistory();
    saveHistory();
    emit historyChanged();
}

void TelemetryModel::trackEvents(const CentralBoardSample &sample)
{
    namespace M = CentralBoardMap;
    const auto &in = sample.input;
    const int addresses[6] = {
        M::IrEventPower, M::IrEventGear, M::IrEventSuddenAccel,
        M::IrEventMotor, M::IrEventGps, M::IrEventVcu
    };

    for (int i = 0; i < 6; ++i) {
        const quint16 value = in[size_t(addresses[i])];
        if (!m_eventsSeeded) {
            m_lastEvents[size_t(i)] = value;
            continue;
        }
        if (m_lastEvents[size_t(i)] == value)
            continue;
        m_lastEvents[size_t(i)] = value;

        QString detail;
        switch (addresses[i]) {
        case M::IrEventPower:
            detail = tr("Nguồn chính: %1").arg(value ? tr("Đã đóng") : tr("Đã ngắt"));
            break;
        case M::IrEventGear:
            detail = tr("Cần số: %1").arg(value == 1 ? tr("Tiến (D)")
                                        : value == 2 ? tr("Lùi (R)")
                                                     : tr("Số N"));
            break;
        case M::IrEventSuddenAccel:
            detail = tr("Tăng ga nhanh (+%1 RPM)").arg(value);
            break;
        case M::IrEventMotor:
            detail = tr("Động cơ: %1").arg(value ? tr("Mở khóa") : tr("Đã khóa"));
            break;
        case M::IrEventGps:
            detail = tr("GPS: %1").arg(value == 3 ? tr("Đã định vị")
                                     : (value == 2 || value == 1) ? tr("Đang dò")
                                                                  : tr("Mất sóng"));
            break;
        case M::IrEventVcu: {
            switch (value) {
            case 0: detail = tr("Hệ thống: Chế độ chờ"); break;
            case 1: detail = tr("Hệ thống: Điều khiển số"); break;
            case 2: detail = tr("Hệ thống: Sẵn sàng lái"); break;
            case 3: detail = tr("Hệ thống: Đang sạc pin"); break;
            case 4: detail = tr("Hệ thống: Ngắt bảo vệ"); break;
            default: detail = tr("Hệ thống: Mã %1").arg(value); break;
            }
            break;
        }
        default:
            break;
        }
        if (!detail.isEmpty())
            pushHistory(QStringLiteral("event"), detail);
    }
    m_eventsSeeded = true;
}

void TelemetryModel::trackAlarmsForHistory(const QStringList &alarms)
{
    for (const QString &alarm : alarms) {
        if (m_knownAlarms.contains(alarm))
            continue;
        m_knownAlarms << alarm;
        pushHistory(QStringLiteral("alarm"), alarm);
    }
    QStringList stillActive;
    for (const QString &known : m_knownAlarms) {
        if (alarms.contains(known))
            stillActive << known;
    }
    m_knownAlarms = stillActive;
}

void TelemetryModel::trimHistory()
{
    const QDateTime cutoff = QDateTime::currentDateTime().addDays(-kHistoryKeepDays);
    while (!m_history.isEmpty() && m_history.last().when < cutoff)
        m_history.removeLast();
    while (m_history.size() > kMaxHistoryEntries)
        m_history.removeLast();
}

namespace {

QString migrateLegacyEventText(const QString &t)
{
    if (t == QStringLiteral("VCU → INIT") || t == QStringLiteral("VCU - INIT"))
        return QStringLiteral("Hệ thống: Chế độ chờ");
    if (t == QStringLiteral("VCU → CAN") || t == QStringLiteral("VCU - CAN"))
        return QStringLiteral("Hệ thống: Điều khiển số");
    if (t == QStringLiteral("VCU → PHYSICAL") || t == QStringLiteral("VCU - PHYSICAL"))
        return QStringLiteral("Hệ thống: Sẵn sàng lái");
    if (t == QStringLiteral("VCU → CHARGE") || t == QStringLiteral("VCU - CHARGE"))
        return QStringLiteral("Hệ thống: Đang sạc pin");
    if (t == QStringLiteral("VCU → ERROR") || t == QStringLiteral("VCU - ERROR"))
        return QStringLiteral("Hệ thống: Ngắt bảo vệ");
    if (t == QStringLiteral("Công suất → ON"))
        return QStringLiteral("Nguồn chính: Đã đóng");
    if (t == QStringLiteral("Công suất → OFF"))
        return QStringLiteral("Nguồn chính: Đã ngắt");
    if (t == QStringLiteral("Cần số → D"))
        return QStringLiteral("Cần số: Tiến (D)");
    if (t == QStringLiteral("Cần số → R"))
        return QStringLiteral("Cần số: Lùi (R)");
    if (t == QStringLiteral("Cần số → N"))
        return QStringLiteral("Cần số: Số N");
    if (t == QStringLiteral("Động cơ → Bật"))
        return QStringLiteral("Động cơ: Mở khóa");
    if (t == QStringLiteral("Động cơ → Tắt"))
        return QStringLiteral("Động cơ: Đã khóa");
    if (t == QStringLiteral("GPS → Fix hợp lệ"))
        return QStringLiteral("GPS: Đã định vị");
    if (t == QStringLiteral("GPS → Có thời gian") || t == QStringLiteral("GPS → Có dữ liệu"))
        return QStringLiteral("GPS: Đang dò");
    if (t == QStringLiteral("GPS → Lỗi"))
        return QStringLiteral("GPS: Mất sóng");
    const QString accelPrefix = QStringLiteral("Tăng tốc đột ngột → ");
    if (t.startsWith(accelPrefix))
        return QStringLiteral("Tăng ga nhanh (+%1 RPM)").arg(t.mid(accelPrefix.size()));
    return t;
}

} // namespace

void TelemetryModel::loadHistory()
{
    QFile file(historyPath());
    if (!file.open(QIODevice::ReadOnly))
        return;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    file.close();
    if (!doc.isArray())
        return;
    m_history.clear();
    bool migrated = false;
    for (const QJsonValue &value : doc.array()) {
        const QJsonObject obj = value.toObject();
        HistoryItem item;
        item.when = QDateTime::fromString(obj.value(QStringLiteral("when")).toString(), Qt::ISODate);
        item.kind = obj.value(QStringLiteral("kind")).toString();
        const QString rawText = obj.value(QStringLiteral("text")).toString();
        item.text = migrateLegacyEventText(rawText);
        if (item.text != rawText)
            migrated = true;
        if (item.when.isValid() && !item.text.isEmpty())
            m_history.append(item);
    }
    trimHistory();
    if (migrated)
        saveHistory();
}

void TelemetryModel::saveHistory() const
{
    QJsonArray array;
    for (const HistoryItem &item : m_history) {
        QJsonObject obj;
        obj.insert(QStringLiteral("when"), item.when.toString(Qt::ISODate));
        obj.insert(QStringLiteral("kind"), item.kind);
        obj.insert(QStringLiteral("text"), item.text);
        array.append(obj);
    }
    QFile file(historyPath());
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return;
    file.write(QJsonDocument(array).toJson(QJsonDocument::Compact));
}

double TelemetryModel::solarOffsetPercent() const
{
    if (m_solarEnergyKwh <= 0.0001)
        return 0.0;
    if (m_driveEnergyKwh <= 0.005)
        return 100.0;
    return std::clamp(std::round(m_solarEnergyKwh / m_driveEnergyKwh * 1000.0) / 10.0, 0.0, 100.0);
}

double TelemetryModel::fuelSavedLiters() const
{
    // Theo Bảng 3 Thuyết minh: thuyền xăng 15-20HP tiêu thụ ~3.5 L/giờ so với ~6.0 kWh/giờ thuyền điện
    // (~0.583 L xăng / kWh điện hệ đẩy, hoặc ~0.195 L/km khi đối chiếu theo quãng đường chuyến).
    const double byEnergy = m_driveEnergyKwh * (3.5 / 6.0);
    const double byTripKm = (m_tripDistanceM / 1000.0) * 0.195;
    return roundTo(std::max(byEnergy, byTripKm), 2);
}

double TelemetryModel::co2SavedKg() const
{
    // Hệ số phát thải xăng tiêu chuẩn: ~2.31 kg CO2 / lít xăng tiết kiệm được.
    return roundTo(fuelSavedLiters() * 2.31, 2);
}

void TelemetryModel::resetEcoCounters()
{
    m_driveEnergyKwh = 0.0;
    m_solarEnergyKwh = 0.0;
    m_shoreEnergyKwh = 0.0;
    m_consumptionKwhPerKm = 0.33;
    m_consumptionMeasured = false;
    saveEcoMetrics();
    emit ecoMetricsChanged();
}

void TelemetryModel::loadEcoMetrics()
{
    QSettings ini(boardIniPath(), QSettings::IniFormat);
    ini.beginGroup(QStringLiteral("ecoMetrics"));
    m_driveEnergyKwh = std::max(0.0, ini.value(QStringLiteral("driveKwh"), 0.0).toDouble());
    m_solarEnergyKwh = std::max(0.0, ini.value(QStringLiteral("solarKwh"), 0.0).toDouble());
    m_shoreEnergyKwh = std::max(0.0, ini.value(QStringLiteral("shoreKwh"), 0.0).toDouble());
    m_consumptionKwhPerKm = std::clamp(ini.value(QStringLiteral("kwhPerKm"), 0.33).toDouble(), 0.15, 0.90);
    m_consumptionMeasured = ini.value(QStringLiteral("consumptionMeasured"), false).toBool();
    ini.endGroup();
}

void TelemetryModel::saveEcoMetrics() const
{
    QSettings ini(boardIniPath(), QSettings::IniFormat);
    ini.beginGroup(QStringLiteral("ecoMetrics"));
    ini.setValue(QStringLiteral("driveKwh"), roundTo(m_driveEnergyKwh, 4));
    ini.setValue(QStringLiteral("solarKwh"), roundTo(m_solarEnergyKwh, 4));
    ini.setValue(QStringLiteral("shoreKwh"), roundTo(m_shoreEnergyKwh, 4));
    ini.setValue(QStringLiteral("kwhPerKm"), roundTo(m_consumptionKwhPerKm, 3));
    ini.setValue(QStringLiteral("consumptionMeasured"), m_consumptionMeasured);
    ini.endGroup();
}

void TelemetryModel::accumulateEcoEnergy(double dtSec, double driveKw, double solarKw, double shoreKw)
{
    if (dtSec <= 0.0 || dtSec > 5.0)
        return;
    const double dtH = dtSec / 3600.0;
    bool changed = false;
    if (driveKw > 0.03) {
        const double prev = roundTo(m_driveEnergyKwh, 2);
        m_driveEnergyKwh += driveKw * dtH;
        if (!qFuzzyCompare(prev + 1.0, roundTo(m_driveEnergyKwh, 2) + 1.0))
            changed = true;
    }
    if (solarKw > 0.02) {
        const double prev = roundTo(m_solarEnergyKwh, 2);
        m_solarEnergyKwh += solarKw * dtH;
        if (!qFuzzyCompare(prev + 1.0, roundTo(m_solarEnergyKwh, 2) + 1.0))
            changed = true;
    }
    if (shoreKw > 0.03) {
        const double prev = roundTo(m_shoreEnergyKwh, 2);
        m_shoreEnergyKwh += shoreKw * dtH;
        if (!qFuzzyCompare(prev + 1.0, roundTo(m_shoreEnergyKwh, 2) + 1.0))
            changed = true;
    }
    if (++m_ecoSaveTick >= 40) {
        m_ecoSaveTick = 0;
        saveEcoMetrics();
    }
    if (changed)
        emit ecoMetricsChanged();
}
