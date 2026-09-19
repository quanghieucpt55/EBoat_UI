#ifndef TELEMETRYMODEL_H
#define TELEMETRYMODEL_H

#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QtQmlIntegration>

/*!
    Single source of telemetry data for the QML layer.

    In this MVP every value comes from a software simulation driven by a
    QTimer. The QML side only reads Q_PROPERTYs, so replacing the simulation
    with real CAN / RS485 / GPS sources later means rewriting advance() and
    the private members, without touching the user interface.
*/
class TelemetryModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Telemetry)
    QML_SINGLETON

    Q_PROPERTY(double speedKmh READ speedKmh NOTIFY speedKmhChanged)
    Q_PROPERTY(double motorRpm READ motorRpm NOTIFY motorRpmChanged)
    Q_PROPERTY(double motorPowerKw READ motorPowerKw NOTIFY motorPowerKwChanged)
    Q_PROPERTY(double motorTemperatureC READ motorTemperatureC NOTIFY motorTemperatureCChanged)
    Q_PROPERTY(double controllerTemperatureC READ controllerTemperatureC NOTIFY controllerTemperatureCChanged)
    Q_PROPERTY(double batterySoc READ batterySoc NOTIFY batterySocChanged)
    Q_PROPERTY(double batteryVoltage READ batteryVoltage NOTIFY batteryVoltageChanged)
    Q_PROPERTY(double batteryCurrent READ batteryCurrent NOTIFY batteryCurrentChanged)
    Q_PROPERTY(double remainingRangeKm READ remainingRangeKm NOTIFY remainingRangeKmChanged)
    Q_PROPERTY(double latitude READ latitude NOTIFY latitudeChanged)
    Q_PROPERTY(double longitude READ longitude NOTIFY longitudeChanged)
    Q_PROPERTY(double headingDeg READ headingDeg NOTIFY headingDegChanged)
    // Range selector, one of "D", "N" or "R".
    Q_PROPERTY(QString gearMode READ gearMode NOTIFY gearModeChanged)
    Q_PROPERTY(bool gpsConnected READ gpsConnected NOTIFY gpsConnectedChanged)
    Q_PROPERTY(bool canConnected READ canConnected NOTIFY canConnectedChanged)
    Q_PROPERTY(bool displayConnected READ displayConnected NOTIFY displayConnectedChanged)
    Q_PROPERTY(bool networkConnected READ networkConnected NOTIFY networkConnectedChanged)
    // 0 = no signal, 1–4 = weak→excellent
    Q_PROPERTY(int  networkSignalLevel READ networkSignalLevel NOTIFY networkSignalLevelChanged)
    Q_PROPERTY(int alarmCount READ alarmCount NOTIFY alarmsChanged)
    Q_PROPERTY(QStringList activeAlarms READ activeAlarms NOTIFY alarmsChanged)
    Q_PROPERTY(bool simulated READ simulated CONSTANT)

public:
    explicit TelemetryModel(QObject *parent = nullptr);

    double speedKmh() const { return m_speedKmh; }
    double motorRpm() const { return m_motorRpm; }
    double motorPowerKw() const { return m_motorPowerKw; }
    double motorTemperatureC() const { return m_motorTemperatureC; }
    double controllerTemperatureC() const { return m_controllerTemperatureC; }
    double batterySoc() const { return m_batterySoc; }
    double batteryVoltage() const { return m_batteryVoltage; }
    double batteryCurrent() const { return m_batteryCurrent; }
    double remainingRangeKm() const { return m_remainingRangeKm; }
    double latitude() const { return m_latitude; }
    double longitude() const { return m_longitude; }
    double headingDeg() const { return m_headingDeg; }
    QString gearMode() const { return m_gearMode; }
    bool gpsConnected() const { return m_gpsConnected; }
    bool canConnected() const { return m_canConnected; }
    bool displayConnected() const { return m_displayConnected; }
    bool networkConnected() const { return m_networkConnected; }
    int  networkSignalLevel() const { return m_networkSignalLevel; }
    int alarmCount() const { return int(m_activeAlarms.size()); }
    QStringList activeAlarms() const { return m_activeAlarms; }
    bool simulated() const { return true; }

signals:
    void speedKmhChanged();
    void motorRpmChanged();
    void motorPowerKwChanged();
    void motorTemperatureCChanged();
    void controllerTemperatureCChanged();
    void batterySocChanged();
    void batteryVoltageChanged();
    void batteryCurrentChanged();
    void remainingRangeKmChanged();
    void latitudeChanged();
    void longitudeChanged();
    void headingDegChanged();
    void gearModeChanged();
    void gpsConnectedChanged();
    void canConnectedChanged();
    void displayConnectedChanged();
    void networkConnectedChanged();
    void networkSignalLevelChanged();
    void alarmsChanged();

private:
    void advance();
    void updateAlarms();

    QTimer m_timer;

    // Simulation state, not exposed to QML.
    double m_elapsedS = 0.0;
    double m_consumptionKwhPerKm = 0.45;

    double m_speedKmh = 0.0;
    double m_motorRpm = 0.0;
    double m_motorPowerKw = 0.0;
    double m_motorTemperatureC = 32.0;
    double m_controllerTemperatureC = 30.0;
    double m_batterySoc = 84.0;
    double m_batteryVoltage = 79.0;
    double m_batteryCurrent = 0.0;
    double m_remainingRangeKm = 26.0;
    double m_latitude = 10.776890;
    double m_longitude = 106.700980;
    double m_headingDeg = 42.0;
    QString m_gearMode = QStringLiteral("N");
    bool m_gpsConnected = true;
    bool m_canConnected = true;
    bool m_displayConnected = true;
    bool m_networkConnected = true;
    int  m_networkSignalLevel = 4;
    QStringList m_activeAlarms;
};

#endif // TELEMETRYMODEL_H
