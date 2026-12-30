#ifndef TELEMETRYMODEL_H
#define TELEMETRYMODEL_H

#include <QDateTime>
#include <QElapsedTimer>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QtQmlIntegration>
#include <array>

class CentralBoardLink;
struct CentralBoardSample;

/*!
    Single source of telemetry data for the QML layer.

    Values come either from the central board over RS485 Modbus RTU
    (CentralBoardLink) or from the built-in simulation driven by a QTimer.
*/
class TelemetryModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Telemetry)
    QML_SINGLETON

    Q_PROPERTY(double speedKmh READ speedKmh NOTIFY speedKmhChanged)
    Q_PROPERTY(double motorRpm READ motorRpm NOTIFY motorRpmChanged)
    Q_PROPERTY(double motorPowerKw READ motorPowerKw NOTIFY motorPowerKwChanged)
    Q_PROPERTY(bool motorPowerValid READ motorPowerValid NOTIFY motorPowerValidChanged)
    Q_PROPERTY(double motorTemperatureC READ motorTemperatureC NOTIFY motorTemperatureCChanged)
    Q_PROPERTY(double controllerTemperatureC READ controllerTemperatureC NOTIFY controllerTemperatureCChanged)
    Q_PROPERTY(double batterySoc READ batterySoc NOTIFY batterySocChanged)
    Q_PROPERTY(double batteryVoltage READ batteryVoltage NOTIFY batteryVoltageChanged)
    Q_PROPERTY(double batteryCurrent READ batteryCurrent NOTIFY batteryCurrentChanged)
    Q_PROPERTY(double batteryPowerKw READ batteryPowerKw NOTIFY batteryPowerKwChanged)
    Q_PROPERTY(double remainingRangeKm READ remainingRangeKm NOTIFY remainingRangeKmChanged)
    Q_PROPERTY(double latitude READ latitude NOTIFY latitudeChanged)
    Q_PROPERTY(double longitude READ longitude NOTIFY longitudeChanged)
    Q_PROPERTY(double headingDeg READ headingDeg NOTIFY headingDegChanged)
    Q_PROPERTY(QString gearMode READ gearMode NOTIFY gearModeChanged)
    Q_PROPERTY(bool gpsConnected READ gpsConnected NOTIFY gpsConnectedChanged)
    Q_PROPERTY(bool canConnected READ canConnected NOTIFY canConnectedChanged)
    Q_PROPERTY(bool displayConnected READ displayConnected NOTIFY displayConnectedChanged)
    /*! Mạng của mạch trung tâm (SIM/Wi‑Fi trên board, IrSignalQuality). */
    Q_PROPERTY(bool networkConnected READ networkConnected NOTIFY networkConnectedChanged)
    Q_PROPERTY(int  networkSignalLevel READ networkSignalLevel NOTIFY networkSignalLevelChanged)
    Q_PROPERTY(bool boardNetworkConnected READ networkConnected NOTIFY networkConnectedChanged)
    Q_PROPERTY(int  boardNetworkSignalLevel READ networkSignalLevel NOTIFY networkSignalLevelChanged)
    /*! Internet của màn hình (Wi‑Fi/Ethernet Windows trên panel). */
    Q_PROPERTY(bool panelNetworkConnected READ panelNetworkConnected NOTIFY panelNetworkConnectedChanged)
    /*! 0–4 vạch sóng Wi‑Fi màn hình; Ethernet online = 4; mất mạng = 0. */
    Q_PROPERTY(int panelNetworkSignalLevel READ panelNetworkSignalLevel NOTIFY panelNetworkSignalLevelChanged)
    Q_PROPERTY(int alarmCount READ alarmCount NOTIFY alarmsChanged)
    Q_PROPERTY(QStringList activeAlarms READ activeAlarms NOTIFY alarmsChanged)
    Q_PROPERTY(bool simulated READ simulated CONSTANT)
    Q_PROPERTY(bool boardOnline READ boardOnline NOTIFY boardLinkChanged)
    /*! Hướng dẫn thao tác khởi động cho người vận hành (Nấc 1 / Nấc 2 / khóa an toàn). */
    Q_PROPERTY(bool motorEnabled READ motorEnabled NOTIFY operatorStateChanged)
    Q_PROPERTY(int ignitionLevel READ ignitionLevel NOTIFY operatorStateChanged)
    Q_PROPERTY(QString operatorGuideTitle READ operatorGuideTitle NOTIFY operatorStateChanged)
    Q_PROPERTY(QString operatorGuideText READ operatorGuideText NOTIFY operatorStateChanged)
    Q_PROPERTY(QString operatorGuideTone READ operatorGuideTone NOTIFY operatorStateChanged)
    Q_PROPERTY(QString gearStatusBadge READ gearStatusBadge NOTIFY operatorStateChanged)
    Q_PROPERTY(QString dataSourceText READ dataSourceText NOTIFY boardLinkChanged)

    Q_PROPERTY(bool shoreChargePowerValid READ shoreChargePowerValid NOTIFY shoreChargePowerValidChanged)
    Q_PROPERTY(double shoreChargePowerKw READ shoreChargePowerKw NOTIFY shoreChargePowerKwChanged)
    Q_PROPERTY(bool solarPowerValid READ solarPowerValid NOTIFY solarPowerValidChanged)
    Q_PROPERTY(double solarPowerKw READ solarPowerKw NOTIFY solarPowerKwChanged)
    Q_PROPERTY(QString batteryChargeSource READ batteryChargeSource NOTIFY batteryChargeSourceChanged)
    Q_PROPERTY(bool regenSupported READ regenSupported NOTIFY regenSupportedChanged)
    Q_PROPERTY(bool regenActive READ regenActive NOTIFY regenActiveChanged)

    Q_PROPERTY(int imdPosRisoKohm READ imdPosRisoKohm NOTIFY imdChanged)
    Q_PROPERTY(int imdNegRisoKohm READ imdNegRisoKohm NOTIFY imdChanged)
    Q_PROPERTY(bool imdFault READ imdFault NOTIFY imdChanged)

    Q_PROPERTY(QVariantList cellVoltagesMv READ cellVoltagesMv NOTIFY cellsChanged)
    Q_PROPERTY(int cellCount READ cellCount NOTIFY cellsChanged)
    Q_PROPERTY(int cellMaxIndex READ cellMaxIndex NOTIFY cellsChanged)
    Q_PROPERTY(int cellMinIndex READ cellMinIndex NOTIFY cellsChanged)
    Q_PROPERTY(int cellMaxMv READ cellMaxMv NOTIFY cellsChanged)
    Q_PROPERTY(int cellMinMv READ cellMinMv NOTIFY cellsChanged)
    Q_PROPERTY(int cellAveMv READ cellAveMv NOTIFY cellsChanged)

    Q_PROPERTY(QVariantList historyEntries READ historyEntries NOTIFY historyChanged)
    Q_PROPERTY(int historyCount READ historyCount NOTIFY historyChanged)

    Q_PROPERTY(int driverTempHighC READ driverTempHighC NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int motorTempHighC READ motorTempHighC NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverUnderVoltV READ driverUnderVoltV NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverOverVoltV READ driverOverVoltV NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverAlmTempHighC READ driverAlmTempHighC NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverAlmMotorTempC READ driverAlmMotorTempC NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverAlmUnderVoltV READ driverAlmUnderVoltV NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverAlmOverVoltV READ driverAlmOverVoltV NOTIFY driverThresholdsChanged)
    Q_PROPERTY(int driverThrStatus READ driverThrStatus NOTIFY driverThresholdsChanged)
    Q_PROPERTY(QString driverThrStatusText READ driverThrStatusText NOTIFY driverThresholdsChanged)

    // Hành trình GPS chuẩn từ VCU (FC04 200..227)
    Q_PROPERTY(int tripId READ tripId NOTIFY tripChanged)
    Q_PROPERTY(int tripState READ tripState NOTIFY tripChanged)
    Q_PROPERTY(QString tripStateText READ tripStateText NOTIFY tripChanged)
    Q_PROPERTY(int tripMotionState READ tripMotionState NOTIFY tripChanged)
    Q_PROPERTY(int tripGpsQuality READ tripGpsQuality NOTIFY tripChanged)
    Q_PROPERTY(int tripFlags READ tripFlags NOTIFY tripChanged)
    Q_PROPERTY(double tripDistanceM READ tripDistanceM NOTIFY tripChanged)
    Q_PROPERTY(double tripDistFromStartM READ tripDistFromStartM NOTIFY tripChanged)
    Q_PROPERTY(bool tripDistFromStartValid READ tripDistFromStartValid NOTIFY tripChanged)
    Q_PROPERTY(int tripDurationSec READ tripDurationSec NOTIFY tripChanged)
    Q_PROPERTY(int tripMovingSec READ tripMovingSec NOTIFY tripChanged)
    Q_PROPERTY(bool tripHasStartPoint READ tripHasStartPoint NOTIFY tripChanged)
    Q_PROPERTY(double tripStartLat READ tripStartLat NOTIFY tripChanged)
    Q_PROPERTY(double tripStartLon READ tripStartLon NOTIFY tripChanged)
    Q_PROPERTY(double tripSogFiltKmh READ tripSogFiltKmh NOTIFY tripChanged)
    Q_PROPERTY(int lastTripId READ lastTripId NOTIFY tripChanged)
    Q_PROPERTY(double lastTripDistanceM READ lastTripDistanceM NOTIFY tripChanged)
    Q_PROPERTY(int lastTripDurationSec READ lastTripDurationSec NOTIFY tripChanged)
    Q_PROPERTY(int lastTripEndReason READ lastTripEndReason NOTIFY tripChanged)

    // Chi tiết BMS / Driver / ước tính thời gian cho trang Năng lượng
    Q_PROPERTY(double cellTemperatureC READ cellTemperatureC NOTIFY bmsDetailChanged)
    Q_PROPERTY(double mosTemperatureC READ mosTemperatureC NOTIFY bmsDetailChanged)
    Q_PROPERTY(bool mosChargeOn READ mosChargeOn NOTIFY bmsDetailChanged)
    Q_PROPERTY(bool mosDischargeOn READ mosDischargeOn NOTIFY bmsDetailChanged)
    Q_PROPERTY(bool mosBalanceOn READ mosBalanceOn NOTIFY bmsDetailChanged)
    Q_PROPERTY(bool chargePlugConnected READ chargePlugConnected NOTIFY bmsDetailChanged)
    Q_PROPERTY(double batteryCapFullAh READ batteryCapFullAh NOTIFY bmsDetailChanged)
    Q_PROPERTY(double batteryCapRemainAh READ batteryCapRemainAh NOTIFY bmsDetailChanged)
    Q_PROPERTY(int batterySoh READ batterySoh NOTIFY bmsDetailChanged)
    Q_PROPERTY(int batteryCycleCount READ batteryCycleCount NOTIFY bmsDetailChanged)
    Q_PROPERTY(QVariantList cellZoneTemps READ cellZoneTemps NOTIFY bmsDetailChanged)
    Q_PROPERTY(int cellDeltaMv READ cellDeltaMv NOTIFY cellsChanged)
    Q_PROPERTY(double driverVoltage READ driverVoltage NOTIFY driverDetailChanged)
    Q_PROPERTY(double driverCurrent READ driverCurrent NOTIFY driverDetailChanged)
    Q_PROPERTY(bool contactorOn READ contactorOn NOTIFY driverDetailChanged)
    Q_PROPERTY(QString energyRuntimeText READ energyRuntimeText NOTIFY runtimeEstimateChanged)

    // Đa giao thức, độ tin cậy dữ liệu (LIVE/STALE), lưu đệm 4G/SD & chỉ số chuyển đổi xanh
    Q_PROPERTY(bool bmsCanConnected READ bmsCanConnected NOTIFY protocolDetailChanged)
    Q_PROPERTY(bool mpptConnected READ mpptConnected NOTIFY protocolDetailChanged)
    Q_PROPERTY(bool mqttConnected READ mqttConnected NOTIFY protocolDetailChanged)
    Q_PROPERTY(int sdCardStatus READ sdCardStatus NOTIFY protocolDetailChanged)
    Q_PROPERTY(int sdCsvCount READ sdCsvCount NOTIFY protocolDetailChanged)
    Q_PROPERTY(int sdOfflineQueueCount READ sdOfflineQueueCount NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3BootId READ d3BootId NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3Flags READ d3Flags NOTIFY protocolDetailChanged)
    Q_PROPERTY(bool sdQueueFull READ sdQueueFull NOTIFY protocolDetailChanged)
    Q_PROPERTY(bool sdQueueHighWater READ sdQueueHighWater NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3EvtAcked READ d3EvtAcked NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3EvtPending READ d3EvtPending NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3EvtDropped READ d3EvtDropped NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3CsvEvtCount READ d3CsvEvtCount NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3TelPending READ d3TelPending NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3TelAcked READ d3TelAcked NOTIFY protocolDetailChanged)
    Q_PROPERTY(int d3DropCycles READ d3DropCycles NOTIFY protocolDetailChanged)
    Q_PROPERTY(bool dataFresh READ dataFresh NOTIFY protocolDetailChanged)
    Q_PROPERTY(double consumptionWhPerKm READ consumptionWhPerKm NOTIFY ecoMetricsChanged)
    Q_PROPERTY(bool consumptionMeasured READ consumptionMeasured NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double driveEnergyKwh READ driveEnergyKwh NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double solarEnergyKwh READ solarEnergyKwh NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double shoreEnergyKwh READ shoreEnergyKwh NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double solarOffsetPercent READ solarOffsetPercent NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double fuelSavedLiters READ fuelSavedLiters NOTIFY ecoMetricsChanged)
    Q_PROPERTY(double co2SavedKg READ co2SavedKg NOTIFY ecoMetricsChanged)

    // Chi tiết bộ sạc năng lượng mặt trời MPPT (RS485 Cổng 2 — Header A2/B2, FC04 10..28)
    Q_PROPERTY(int mpptLinkState READ mpptLinkState NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptFaultCode READ mpptFaultCode NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptStatusFlags READ mpptStatusFlags NOTIFY mpptDetailChanged)
    Q_PROPERTY(QString mpptModeText READ mpptModeText NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptPvVoltage READ mpptPvVoltage NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptChargeVoltage READ mpptChargeVoltage NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptChargeCurrent READ mpptChargeCurrent NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptPowerW READ mpptPowerW NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptBatteryVoltage READ mpptBatteryVoltage NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptLoadCurrent READ mpptLoadCurrent NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptModuleTempC READ mpptModuleTempC NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptTotalEnergyKwh READ mpptTotalEnergyKwh NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptTotalEnergyWh READ mpptTotalEnergyWh NOTIFY mpptDetailChanged)
    Q_PROPERTY(QString mpptBatteryTypeText READ mpptBatteryTypeText NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptSetEqualizeV READ mpptSetEqualizeV NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptSetFloatV READ mpptSetFloatV NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptSetDischargeV READ mpptSetDischargeV NOTIFY mpptDetailChanged)
    Q_PROPERTY(double mpptSetCurrentLimitA READ mpptSetCurrentLimitA NOTIFY mpptDetailChanged)
    Q_PROPERTY(int mpptSlaveId READ mpptSlaveId NOTIFY mpptDetailChanged)
    Q_PROPERTY(bool mpptDcOutputOn READ mpptDcOutputOn NOTIFY mpptDetailChanged)

public:
    explicit TelemetryModel(QObject *parent = nullptr);

    double speedKmh() const { return m_speedKmh; }
    double motorRpm() const { return m_motorRpm; }
    double motorPowerKw() const { return m_motorPowerKw; }
    bool motorPowerValid() const { return m_motorPowerValid; }
    double motorTemperatureC() const { return m_motorTemperatureC; }
    double controllerTemperatureC() const { return m_controllerTemperatureC; }
    double batterySoc() const { return m_batterySoc; }
    double batteryVoltage() const { return m_batteryVoltage; }
    double batteryCurrent() const { return m_batteryCurrent; }
    double batteryPowerKw() const { return m_batteryPowerKw; }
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
    bool panelNetworkConnected() const { return m_panelNetworkConnected; }
    int panelNetworkSignalLevel() const { return m_panelNetworkSignalLevel; }
    int alarmCount() const { return int(m_activeAlarms.size()); }
    QStringList activeAlarms() const { return m_activeAlarms; }
    bool simulated() const { return m_board == nullptr; }
    bool boardOnline() const;
    bool motorEnabled() const { return m_motorEnabled; }
    int ignitionLevel() const { return m_ignitionLevel; }
    QString operatorGuideTitle() const { return m_operatorGuideTitle; }
    QString operatorGuideText() const { return m_operatorGuideText; }
    QString operatorGuideTone() const { return m_operatorGuideTone; }
    QString gearStatusBadge() const { return m_gearStatusBadge; }
    QString dataSourceText() const;

    bool shoreChargePowerValid() const { return m_shoreChargePowerValid; }
    double shoreChargePowerKw() const { return m_shoreChargePowerKw; }
    bool solarPowerValid() const { return m_solarPowerValid; }
    double solarPowerKw() const { return m_solarPowerKw; }
    QString batteryChargeSource() const { return m_batteryChargeSource; }
    bool regenSupported() const { return m_regenSupported; }
    bool regenActive() const { return m_regenActive; }

    int imdPosRisoKohm() const { return m_imdPosRisoKohm; }
    int imdNegRisoKohm() const { return m_imdNegRisoKohm; }
    bool imdFault() const { return m_imdFault; }

    QVariantList cellVoltagesMv() const;
    int cellCount() const { return m_cellCount; }
    int cellMaxIndex() const { return m_cellMaxIndex; }
    int cellMinIndex() const { return m_cellMinIndex; }
    int cellMaxMv() const { return m_cellMaxMv; }
    int cellMinMv() const { return m_cellMinMv; }
    int cellAveMv() const { return m_cellAveMv; }

    QVariantList historyEntries() const;
    int historyCount() const { return int(m_history.size()); }

    int driverTempHighC() const { return m_driverTempHighC; }
    int motorTempHighC() const { return m_motorTempHighC; }
    int driverUnderVoltV() const { return m_driverUnderVoltV; }
    int driverOverVoltV() const { return m_driverOverVoltV; }
    int driverAlmTempHighC() const { return m_driverAlmTempHighC; }
    int driverAlmMotorTempC() const { return m_driverAlmMotorTempC; }
    int driverAlmUnderVoltV() const { return m_driverAlmUnderVoltV; }
    int driverAlmOverVoltV() const { return m_driverAlmOverVoltV; }
    int driverThrStatus() const { return m_driverThrStatus; }
    QString driverThrStatusText() const;

    int tripId() const { return m_tripId; }
    int tripState() const { return m_tripState; }
    QString tripStateText() const;
    int tripMotionState() const { return m_tripMotionState; }
    int tripGpsQuality() const { return m_tripGpsQuality; }
    int tripFlags() const { return m_tripFlags; }
    double tripDistanceM() const { return m_tripDistanceM; }
    double tripDistFromStartM() const { return m_tripDistFromStartM; }
    bool tripDistFromStartValid() const { return m_tripDistFromStartValid; }
    int tripDurationSec() const { return m_tripDurationSec; }
    int tripMovingSec() const { return m_tripMovingSec; }
    bool tripHasStartPoint() const { return m_tripHasStartPoint; }
    double tripStartLat() const { return m_tripStartLat; }
    double tripStartLon() const { return m_tripStartLon; }
    double tripSogFiltKmh() const { return m_tripSogFiltKmh; }
    int lastTripId() const { return m_lastTripId; }
    double lastTripDistanceM() const { return m_lastTripDistanceM; }
    int lastTripDurationSec() const { return m_lastTripDurationSec; }
    int lastTripEndReason() const { return m_lastTripEndReason; }

    double cellTemperatureC() const { return m_cellTemperatureC; }
    double mosTemperatureC() const { return m_mosTemperatureC; }
    bool mosChargeOn() const { return m_mosChargeOn; }
    bool mosDischargeOn() const { return m_mosDischargeOn; }
    bool mosBalanceOn() const { return m_mosBalanceOn; }
    bool chargePlugConnected() const { return m_chargePlugConnected; }
    double batteryCapFullAh() const { return m_batteryCapFullAh; }
    double batteryCapRemainAh() const { return m_batteryCapRemainAh; }
    int batterySoh() const { return m_batterySoh; }
    int batteryCycleCount() const { return m_batteryCycleCount; }
    QVariantList cellZoneTemps() const;
    int cellDeltaMv() const { return (m_cellCount > 0 && m_cellMaxMv >= m_cellMinMv) ? (m_cellMaxMv - m_cellMinMv) : 0; }
    double driverVoltage() const { return m_driverVoltage; }
    double driverCurrent() const { return m_driverCurrent; }
    bool contactorOn() const { return m_contactorOn; }
    QString energyRuntimeText() const { return m_energyRuntimeText; }

    bool bmsCanConnected() const { return m_bmsCanConnected; }
    bool mpptConnected() const { return m_mpptConnected; }
    bool mqttConnected() const { return m_mqttConnected; }
    int sdCardStatus() const { return m_sdCardStatus; }
    int sdCsvCount() const { return m_sdCsvCount; }
    int sdOfflineQueueCount() const { return m_sdOfflineQueueCount; }
    int d3BootId() const { return m_d3BootId; }
    int d3Flags() const { return m_d3Flags; }
    bool sdQueueFull() const { return m_sdQueueFull; }
    bool sdQueueHighWater() const { return m_sdQueueHighWater; }
    int d3EvtAcked() const { return m_d3EvtAcked; }
    int d3EvtPending() const { return m_d3EvtPending; }
    int d3EvtDropped() const { return m_d3EvtDropped; }
    int d3CsvEvtCount() const { return m_d3CsvEvtCount; }
    int d3TelPending() const { return m_d3TelPending; }
    int d3TelAcked() const { return m_d3TelAcked; }
    int d3DropCycles() const { return m_d3DropCycles; }
    bool dataFresh() const { return m_dataFresh; }
    double consumptionWhPerKm() const { return std::round(m_consumptionKwhPerKm * 1000.0); }
    bool consumptionMeasured() const { return m_consumptionMeasured; }
    double driveEnergyKwh() const { return m_driveEnergyKwh; }
    double solarEnergyKwh() const { return m_solarEnergyKwh; }
    double shoreEnergyKwh() const { return m_shoreEnergyKwh; }
    double solarOffsetPercent() const;
    double fuelSavedLiters() const;
    double co2SavedKg() const;

    int mpptLinkState() const { return m_mpptLinkState; }
    int mpptFaultCode() const { return m_mpptFaultCode; }
    int mpptStatusFlags() const { return m_mpptStatusFlags; }
    QString mpptModeText() const;
    double mpptPvVoltage() const { return m_mpptPvVoltage; }
    double mpptChargeVoltage() const { return m_mpptChargeVoltage; }
    double mpptChargeCurrent() const { return m_mpptChargeCurrent; }
    int mpptPowerW() const { return m_mpptPowerW; }
    double mpptBatteryVoltage() const { return m_mpptBatteryVoltage; }
    double mpptLoadCurrent() const { return m_mpptLoadCurrent; }
    int mpptModuleTempC() const { return m_mpptModuleTempC; }
    double mpptTotalEnergyKwh() const { return m_mpptTotalEnergyWh / 1000.0; }
    int mpptTotalEnergyWh() const { return m_mpptTotalEnergyWh; }
    QString mpptBatteryTypeText() const;
    double mpptSetEqualizeV() const { return m_mpptSetEqualizeV; }
    double mpptSetFloatV() const { return m_mpptSetFloatV; }
    double mpptSetDischargeV() const { return m_mpptSetDischargeV; }
    double mpptSetCurrentLimitA() const { return m_mpptSetCurrentLimitA; }
    int mpptSlaveId() const { return m_mpptSlaveId; }
    bool mpptDcOutputOn() const { return m_mpptDcOutputOn; }

    Q_INVOKABLE void setGearMode(const QString &mode);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void setDriverThreshold(const QString &key, int value);
    Q_INVOKABLE void saveDriverThresholds();
    Q_INVOKABLE void resetEcoCounters();

signals:
    void speedKmhChanged();
    void motorRpmChanged();
    void motorPowerKwChanged();
    void motorPowerValidChanged();
    void motorTemperatureCChanged();
    void controllerTemperatureCChanged();
    void batterySocChanged();
    void batteryVoltageChanged();
    void batteryCurrentChanged();
    void batteryPowerKwChanged();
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
    void panelNetworkConnectedChanged();
    void panelNetworkSignalLevelChanged();
    void alarmsChanged();
    void shoreChargePowerValidChanged();
    void shoreChargePowerKwChanged();
    void solarPowerValidChanged();
    void solarPowerKwChanged();
    void batteryChargeSourceChanged();
    void regenSupportedChanged();
    void regenActiveChanged();
    void boardLinkChanged();
    void operatorStateChanged();
    void imdChanged();
    void cellsChanged();
    void historyChanged();
    void driverThresholdsChanged();
    void tripChanged();
    void bmsDetailChanged();
    void driverDetailChanged();
    void runtimeEstimateChanged();
    void protocolDetailChanged();
    void ecoMetricsChanged();
    void mpptDetailChanged();

private:
    struct HistoryItem {
        QDateTime when;
        QString kind;
        QString text;
    };

    void advance();
    void updateAlarms();
    void setAlarms(const QStringList &alarms);

    bool startBoardLink();
    void applyBoardSample(const CentralBoardSample &sample);
    void applyBoardOffline();
    void setOperatorState(bool motorEnabled, int ignitionLevel, const QString &title,
                          const QString &text, const QString &tone, const QString &badge);
    void setupPanelNetwork();
    void refreshPanelNetwork();
    void pushHistory(const QString &kind, const QString &text);
    void trackEvents(const CentralBoardSample &sample);
    void trackAlarmsForHistory(const QStringList &alarms);
    void trimHistory();
    void loadHistory();
    void saveHistory() const;
    void loadEcoMetrics();
    void saveEcoMetrics() const;
    void accumulateEcoEnergy(double dtSec, double driveKw, double solarKw, double shoreKw);

    QTimer m_timer;
    CentralBoardLink *m_board = nullptr;
    bool m_packCurrentChargePositive = false;
    double m_packCapacityKwh = 12.0;
    double m_speedScale = 10.0;

    double m_elapsedS = 0.0;
    double m_consumptionKwhPerKm = 0.45;
    bool m_consumptionMeasured = false;

    double m_speedKmh = 0.0;
    double m_motorRpm = 0.0;
    double m_motorPowerKw = 0.0;
    bool m_motorPowerValid = false;
    double m_motorTemperatureC = 32.0;
    double m_controllerTemperatureC = 30.0;
    double m_batterySoc = 84.0;
    double m_batteryVoltage = 79.0;
    double m_batteryCurrent = 0.0;
    double m_batteryPowerKw = 0.0;
    double m_remainingRangeKm = 26.0;
    double m_latitude = 10.776890;
    double m_longitude = 106.700980;
    double m_headingDeg = 42.0;
    QString m_gearMode = QStringLiteral("N");
    bool m_gearLocked = false;
    bool m_motorEnabled = true;
    int m_ignitionLevel = 2;
    QString m_operatorGuideTitle;
    QString m_operatorGuideText;
    QString m_operatorGuideTone = QStringLiteral("none");
    QString m_gearStatusBadge;
    bool m_gpsConnected = true;
    bool m_canConnected = true;
    bool m_displayConnected = true;
    bool m_networkConnected = true;
    int  m_networkSignalLevel = 4;
    bool m_panelNetworkConnected = true;
    int m_panelNetworkSignalLevel = 4;
    QTimer m_panelNetTimer;
    QStringList m_activeAlarms;
    QStringList m_knownAlarms;

    bool m_shoreChargePowerValid = false;
    double m_shoreChargePowerKw = 0.0;
    bool m_solarPowerValid = false;
    double m_solarPowerKw = 0.0;
    QString m_batteryChargeSource = QStringLiteral("none");
    bool m_regenSupported = false;
    bool m_regenActive = false;

    int m_imdPosRisoKohm = 0;
    int m_imdNegRisoKohm = 0;
    bool m_imdFault = false;

    static constexpr int kMaxCells = 30;
    std::array<int, kMaxCells> m_cellMv{};
    int m_cellCount = 0;
    int m_cellMaxIndex = 0;
    int m_cellMinIndex = 0;
    int m_cellMaxMv = 0;
    int m_cellMinMv = 0;
    int m_cellAveMv = 0;

    QList<HistoryItem> m_history;
    static constexpr int kMaxHistoryEntries = 200;
    static constexpr int kHistoryKeepDays = 7;
    bool m_eventsSeeded = false;
    std::array<quint16, 6> m_lastEvents{};

    int m_driverTempHighC = 80;
    int m_motorTempHighC = 120;
    int m_driverUnderVoltV = 72;
    int m_driverOverVoltV = 128;
    int m_driverAlmTempHighC = 75;
    int m_driverAlmMotorTempC = 110;
    int m_driverAlmUnderVoltV = 74;
    int m_driverAlmOverVoltV = 126;
    int m_driverThrStatus = 0;

    int m_tripId = 0;
    int m_tripState = 0;
    int m_tripMotionState = 0;
    int m_tripGpsQuality = 0;
    int m_tripFlags = 0;
    double m_tripDistanceM = 0.0;
    double m_tripDistFromStartM = 0.0;
    bool m_tripDistFromStartValid = false;
    int m_tripDurationSec = 0;
    int m_tripMovingSec = 0;
    bool m_tripHasStartPoint = false;
    double m_tripStartLat = 0.0;
    double m_tripStartLon = 0.0;
    double m_tripSogFiltKmh = -1.0;
    int m_lastTripId = 0;
    double m_lastTripDistanceM = 0.0;
    int m_lastTripDurationSec = 0;
    int m_lastTripEndReason = 0;

    double m_cellTemperatureC = 0.0;
    double m_mosTemperatureC = 0.0;
    bool m_mosChargeOn = false;
    bool m_mosDischargeOn = false;
    bool m_mosBalanceOn = false;
    bool m_chargePlugConnected = false;
    double m_batteryCapFullAh = 0.0;
    double m_batteryCapRemainAh = 0.0;
    int m_batterySoh = 0;
    int m_batteryCycleCount = 0;
    std::array<int, 4> m_cellZoneTemps{{-999, -999, -999, -999}};
    double m_driverVoltage = 0.0;
    double m_driverCurrent = 0.0;
    bool m_contactorOn = false;
    QString m_energyRuntimeText;

    bool m_bmsCanConnected = false;
    bool m_mpptConnected = false;
    bool m_mqttConnected = false;
    int m_sdCardStatus = 0;
    int m_sdCsvCount = 0;
    int m_sdOfflineQueueCount = 0;
    int m_d3BootId = 0;
    int m_d3Flags = 0;
    bool m_sdQueueFull = false;
    bool m_sdQueueHighWater = false;
    int m_d3EvtAcked = 0;
    int m_d3EvtPending = 0;
    int m_d3EvtDropped = 0;
    int m_d3CsvEvtCount = 0;
    int m_d3TelPending = 0;
    int m_d3TelAcked = 0;
    int m_d3DropCycles = 0;
    bool m_dataFresh = false;
    double m_driveEnergyKwh = 0.0;
    double m_solarEnergyKwh = 0.0;
    double m_shoreEnergyKwh = 0.0;
    QElapsedTimer m_sampleDtClock;
    int m_ecoSaveTick = 0;

    int m_mpptLinkState = 0;
    int m_mpptFaultCode = 0;
    int m_mpptStatusFlags = 0;
    double m_mpptPvVoltage = 0.0;
    double m_mpptChargeVoltage = 0.0;
    double m_mpptChargeCurrent = 0.0;
    int m_mpptPowerW = 0;
    double m_mpptBatteryVoltage = 0.0;
    double m_mpptLoadCurrent = 0.0;
    int m_mpptModuleTempC = 0;
    int m_mpptTotalEnergyWh = 0;
    int m_mpptBatteryType = 2;
    double m_mpptSetEqualizeV = 0.0;
    double m_mpptSetFloatV = 0.0;
    double m_mpptSetDischargeV = 0.0;
    double m_mpptSetCurrentLimitA = 0.0;
    int m_mpptSlaveId = 1;
    bool m_mpptDcOutputOn = false;
};

#endif // TELEMETRYMODEL_H
