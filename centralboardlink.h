#ifndef CENTRALBOARDLINK_H
#define CENTRALBOARDLINK_H

#include <QElapsedTimer>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVector>
#include <QModbusDataUnit>

#include <array>
#include <deque>

class QModbusReply;
class QModbusRtuSerialClient;

/*!
    Register addresses exposed by the central board firmware
    (Controller_Slider, Library_User/ModbusRTU/modbus_slave_define.h).
    Analog values are u16 scaled x10 even where the firmware comment
    still says "float - 2 thanh ghi".
*/
namespace CentralBoardMap {
constexpr int IrSignalQuality    = 0;    // % sóng SIM
constexpr int IrBmsStatus        = 1;    // 0 ok, 1 cảnh báo, 2 lỗi nghiêm trọng
constexpr int IrPackTempMask     = 2;    // bit0..4 = cảm biến T1..T5 tồn tại
constexpr int IrPackTemp1        = 3;    // s16 °C (0x7FFF = không có)
constexpr int IrPackTemp2        = 4;    // s16 °C
constexpr int IrPackTemp3        = 5;    // s16 °C
constexpr int IrPackTemp4        = 6;    // s16 °C
constexpr int IrPackTemp5        = 7;    // s16 °C (T5/MOS)
constexpr int IrPackCycleCount   = 8;    // u16 số chu kỳ sạc-xả (Cyc)
constexpr int IrSolarFault       = 10;   // 0=OK, 1=Mất kết nối RS485 MPPT (A2/B2), 2=Lỗi bảo vệ MPPT
constexpr int IrMpptLinkState    = 11;   // 0=Đang dò, 1=ONLINE, 2=Mất kết nối (Timeout)
constexpr int IrMpptStatusFlags  = 12;   // Raw bitmap 40004 (b0..5 lỗi/PV thấp, b6..9 chế độ sạc, b15 Standby)
constexpr int IrMpptPvVolt       = 13;   // V x10 (0.1 V)
constexpr int IrMpptChgVolt      = 14;   // V x10 (0.1 V)
constexpr int IrMpptChgCurr      = 15;   // A x10 (0.1 A)
constexpr int IrMpptPowerW       = 16;   // W (1 W)
constexpr int IrMpptBattVolt     = 17;   // V x10 (0.1 V)
constexpr int IrMpptLoadCurr     = 18;   // A x10 (0.1 A)
constexpr int IrMpptModuleTemp   = 19;   // °C int16
constexpr int IrMpptEnergyWhHi   = 20;   // u32 HI Wh
constexpr int IrMpptEnergyWhLo   = 21;   // u32 LO Wh
constexpr int IrMpptBattType     = 22;   // 0=Lead, 1=GEL, 2=LiFePO4, 3=Li-ion, 4=User
constexpr int IrMpptSetEqVolt    = 23;   // V x10
constexpr int IrMpptSetFloatVolt = 24;   // V x10
constexpr int IrMpptSetDischgV   = 25;   // V x10
constexpr int IrMpptSetCurrLim   = 26;   // A x10
constexpr int IrMpptSlaveDcInfo  = 27;   // (slave_id << 8) | dc_output_state
constexpr int IrMpptAgeMs        = 28;   // ms, 0xFFFF = chưa từng nhận
constexpr int IrPackCapRemainDAh = 29;   // Ah x10 (dung lượng còn lại từ BMS CAN 0x18F128F4)
constexpr int IrPackCapFullDAh   = 30;   // Ah x10 (dung lượng đầy thực tế của pack từ BMS CAN)
constexpr int IrPackSoh          = 31;   // % SOH từ BMS CAN 0x18F428F4
constexpr int IrPackVoltage      = 32;   // V x10
constexpr int IrPackCurrent      = 33;   // A x10, int16, dấu theo BMS JK
constexpr int IrPackSoc          = 34;   // %
constexpr int IrCellTemp         = 35;   // °C int16
constexpr int IrMosTemp          = 36;   // °C int16
constexpr int IrCellVoltBase     = 40;   // cell 1..30 mV
constexpr int IrCellCount        = 30;
constexpr int IrCellMaxIndex     = 70;
constexpr int IrCellMinIndex     = 71;
constexpr int IrCellMaxValue     = 72;
constexpr int IrCellMinValue     = 73;
constexpr int IrCellAveValue     = 74;
constexpr int IrBmsAlarmFirst    = 75;   // 75..83, mức 0..3
constexpr int IrBmsAlarmLast     = 83;
constexpr int IrBmsCommFault     = 83;   // lỗi truyền thông CAN2 BMS
constexpr int IrGpsActive        = 86;
constexpr int IrImdPosRisoKohm   = 87;
constexpr int IrImdNegRisoKohm   = 88;
constexpr int IrDriverVoltage    = 102;  // V x10
constexpr int IrDriverCurrent    = 103;  // A x10, int16
constexpr int IrGear             = 104;  // 0 N, 1 tiến, 2 lùi
constexpr int IrMotorRpm         = 105;
constexpr int IrMotorTemp        = 106;
constexpr int IrDriverTemp       = 107;
constexpr int IrBoatSpeed        = 108;  // tốc độ tàu, km/h x speedScale
constexpr int IrDriverFault      = 109;  // 0 ok, 1 cảnh báo, 2 lỗi
constexpr int IrEventPower       = 110;
constexpr int IrEventGear        = 111;
constexpr int IrEventSuddenAccel = 112;
constexpr int IrEventMotor       = 113;
constexpr int IrEventGps         = 114;
constexpr int IrEventVcu         = 115;
constexpr int IrDriverThrStatus  = 116;
constexpr int IrDriverWarnFirst  = 120;  // 120..124
constexpr int IrDriverWarnLast   = 124;
constexpr int IrGpsState         = 130;  // 0..3, 3 = fix hợp lệ
constexpr int IrGpsLatHi         = 131;  // int32 deg x1e7
constexpr int IrGpsLatLo         = 132;
constexpr int IrGpsLonHi         = 133;
constexpr int IrGpsLonLo         = 134;
constexpr int IrGpsSog           = 135;  // km/h x100
constexpr int IrGpsCog           = 136;  // deg x100
constexpr int IrSysMqttOk        = 140;  // 0=Offline, 1=Đã kết nối MQTT 4G
constexpr int IrSysGpsStatus     = 141;  // 0=Mất, 1=Chưa Fix, 2=Đã Fix
constexpr int IrSysSdStatus      = 142;  // 0=Chưa cắm thẻ, 1=Đang ghi OK, 2=Lỗi thẻ
constexpr int IrSysSdCsvCount    = 143;  // Số bản ghi CSV đã ghi SD
constexpr int IrSysSdOfflineCnt  = 144;  // Số gói chờ gửi bù 4G/MQTT
// Khối Đợt 1 của VCU (chỉ đọc, 160..183): cờ chất lượng + trạng thái lệnh VCU
constexpr int IrD1SnapSeqHi      = 160;
constexpr int IrD1SnapSeqLo      = 161;
constexpr int IrD1Ch180State     = 162;
constexpr int IrD1Ch280State     = 164;
constexpr int IrD1QualityFlags   = 166;  // bit10 = ga hợp lệ
constexpr int IrD1ThrRaw         = 167;  // ga THÔ 0..255, 0xFFFF = mất
constexpr int IrD1DirState       = 169;  // 0 N, 1 T, 2 L, 3 xung đột, 4 ngoài miền, 0xFFFF mất
constexpr int IrD1BrakeFb        = 171;
constexpr int IrD1VcuCmdStatus   = 172;  // b0 YPC b1 contactor b2 disable_motor b3 KSI b4 N1 b5 N2 b6 interlock ga b8-10 vcu_state
// Khối Đợt 3 của VCU (chỉ đọc, FC04 184..199): Hộp đen SD & Đồng bộ bù 4G/MQTT
constexpr int IrD3BootIdLo       = 184;  // mã phiên khởi động VCU
constexpr int IrD3ResetReason    = 185;  // cờ RCC->CSR
constexpr int IrD3SyncState      = 186;  // 0=IDLE, 1=WAIT_LINK, 2=IN_FLIGHT, 3=BACKOFF, 4=COMMIT_PENDING
constexpr int IrD3Flags          = 187;  // b0=SD_OK b2=QUEUE_FULL b3=HIGH_WATER b6=MQTT_UP b10=TEL_PENDING
constexpr int IrD3EvtGenerated   = 188;
constexpr int IrD3EvtPersisted   = 189;
constexpr int IrD3EvtAcked       = 190;  // tổng sự kiện đã đồng bộ thành công (khớp PUBACK)
constexpr int IrD3EvtPending     = 191;  // số sự kiện đang chờ đẩy bù trong EVT_Q.BIN
constexpr int IrD3EvtDropped     = 192;  // số sự kiện bị từ chối khi đầy (không ghi đè im lặng)
constexpr int IrD3RetryCnt       = 193;
constexpr int IrD3BadAckCnt      = 194;
constexpr int IrD3SdErrCnt       = 195;
constexpr int IrD3CsvEvtCnt      = 196;  // tổng dòng sự kiện đã ghi vào EVENTS.CSV
constexpr int IrD3TelPending     = 197;  // số gói telemetry 350B (30s/điểm) đang chờ trong TEL_Q.BIN
constexpr int IrD3TelAcked       = 198;  // tổng gói telemetry 350B đã đẩy bù lên scharge/backup/<ID>
constexpr int IrD3DropCycles     = 199;  // số lần mất kết nối 4G/MQTT trong phiên chạy
// Khối Hành trình GPS của VCU (chỉ đọc, FC04 200..227, u32/s32 HI word trước)
constexpr int IrTripSnapSeqHi    = 200;
constexpr int IrTripSnapSeqLo    = 201;
constexpr int IrTripIdHi         = 202;
constexpr int IrTripIdLo         = 203;
constexpr int IrTripState        = 204;  // 0=IDLE, 1=CONFIRMING_START, 2=ACTIVE_MOVING, 3=ACTIVE_PAUSED
constexpr int IrTripMotionState  = 205;  // 0=STATIONARY, 1=CONFIRMING_MOVE, 2=MOVING, 3=CONFIRMING_STOP, 4=GPS_LOST
constexpr int IrTripGpsQuality   = 206;  // 0=NO_DATA, 1=NO_FIX, 2=BAD_SAMPLE, 3=FIX_OK
constexpr int IrTripFlags        = 207;  // bit0=HAS_START bit1=DIST_START_VALID bit2=GPS_FRESH bit3=GPS_GAP ...
constexpr int IrTripDistMHi      = 208;  // u32, ĐÃ ĐI (m)
constexpr int IrTripDistMLo      = 209;
constexpr int IrTripDistStartHi  = 210;  // u32, CÁCH ĐIỂM XUẤT PHÁT (m), 0xFFFFFFFF nếu không hợp lệ
constexpr int IrTripDistStartLo  = 211;
constexpr int IrTripDurationSHi  = 212;  // u32, THỜI GIAN CHUYẾN (s)
constexpr int IrTripDurationSLo  = 213;
constexpr int IrTripMovingSHi    = 214;  // u32, thời gian di chuyển (s)
constexpr int IrTripMovingSLo    = 215;
constexpr int IrTripStartLatHi   = 216;  // s32 deg x1e7
constexpr int IrTripStartLatLo   = 217;
constexpr int IrTripStartLonHi   = 218;  // s32 deg x1e7
constexpr int IrTripStartLonLo   = 219;
constexpr int IrTripSogFilt      = 220;  // u16 km/h x100, 0xFFFF = không hợp lệ
constexpr int IrTripLastIdHi     = 221;
constexpr int IrTripLastIdLo     = 222;
constexpr int IrTripLastDistMHi  = 223;
constexpr int IrTripLastDistMLo  = 224;
constexpr int IrTripLastDurSHi   = 225;
constexpr int IrTripLastDurSLo   = 226;
constexpr int IrTripLastEndReason = 227; // 0=NONE, 1=IGN_OFF, 2=POWER_LOSS_INTERRUPTED
constexpr int InputCount         = 228;

constexpr int HrDriverTempHighC      = 150;
constexpr int HrMotorTempHighC       = 151;
constexpr int HrDriverUnderVoltV     = 152;
constexpr int HrDriverOverVoltV      = 153;
constexpr int HrDriverAlmTempHighC   = 154;
constexpr int HrDriverAlmMotorTempC  = 155;
constexpr int HrDriverAlmUnderVoltV  = 156;
constexpr int HrDriverAlmOverVoltV   = 157;
constexpr int HrDriverThrSave        = 160;
constexpr int HoldingFirst           = 150;
constexpr int HoldingSpan            = 11; // 150..160

constexpr int CoilLogoSolar      = 2;
constexpr int CoilBattery        = 3;
constexpr int CoilMotorPowered   = 4;
constexpr int CoilChargePlug     = 5;
constexpr int CoilMosCharge      = 6;
constexpr int CoilMosDischarge   = 7;
constexpr int CoilMosBalance     = 8;
constexpr int CoilMotorEnabled   = 9;
constexpr int CoilBmsErrFirst    = 10;   // 10..27
constexpr int CoilBmsErrLast     = 27;
constexpr int CoilDriverErrFirst = 28;   // 28..40
constexpr int CoilDriverCanError = 31;
constexpr int CoilDriverErrLast  = 40;
constexpr int CoilAccelInterlock = 37;   // cần ga/cần số chưa về 0/N khi khởi động
constexpr int CoilAccelCharge    = 38;
constexpr int CoilAccelError     = 39;
constexpr int CoilAccelInit      = 40;
constexpr int CoilImdFaultBoth   = 60;
constexpr int CoilImdFaultAny    = 81;
constexpr int CoilCount          = 82;
}

struct CentralBoardConfig
{
    /*! A COM port name, or "auto" to probe scanPorts in order. */
    QString port = QStringLiteral("auto");
    QStringList scanPorts;
    QString lastGoodPort;
    int baudRate = 9600;
    int slaveId = 1;
    int pollIntervalMs = 300;
    int responseTimeoutMs = 300;
};

struct CentralBoardSample
{
    std::array<quint16, CentralBoardMap::InputCount> input{};
    std::array<bool, CentralBoardMap::CoilCount> coils{};
    std::array<quint16, CentralBoardMap::HoldingSpan> holding{};
};

/*!
    Modbus RTU master for the central board on the RS485 line.

    The firmware detects the end of a request after 5 ms of line silence and
    answers one request at a time, so requests are strictly sequential. At
    9600 baud one full poll cycle takes roughly 300–450 ms.
*/
class CentralBoardLink : public QObject
{
    Q_OBJECT

public:
    enum class State { Stopped, Searching, Online };

    explicit CentralBoardLink(const CentralBoardConfig &config, QObject *parent = nullptr);
    ~CentralBoardLink() override;

    void start();

    State state() const { return m_state; }
    bool online() const { return m_state == State::Online; }
    QString portName() const { return m_portName; }
    int baudRate() const { return m_config.baudRate; }

    /*! Queue a holding-register write (FC6). Processed between poll cycles. */
    void queueHolding(int address, quint16 value);

signals:
    void stateChanged();
    void portDetected(const QString &portName);
    void sampleReady(const CentralBoardSample &sample);
    void writeFinished(int address, bool ok);

private:
    struct Block {
        QModbusDataUnit::RegisterType type;
        int start;
        int count;
        bool isHolding = false;
    };

    struct PendingWrite {
        int address = 0;
        quint16 value = 0;
    };

    void setState(State state);
    void searchNext();
    void openPort(const QString &portName);
    void sendProbe();
    void beginCycle();
    void sendNextBlock();
    void handleBlockReply(QModbusReply *reply);
    void sendPendingWrite();
    void handleWriteReply(QModbusReply *reply, int address);
    void dropConnection();

    CentralBoardConfig m_config;
    QModbusRtuSerialClient *m_client = nullptr;
    State m_state = State::Stopped;
    QString m_portName;

    QStringList m_candidates;
    int m_candidateIndex = -1;
    QTimer m_retryTimer;

    QVector<Block> m_blocks;
    int m_blockIndex = 0;
    int m_consecutiveFailures = 0;
    CentralBoardSample m_sample;
    QElapsedTimer m_cycleClock;
    QTimer m_cycleTimer;
    std::deque<PendingWrite> m_pendingWrites;
    bool m_writeInFlight = false;
};

#endif // CENTRALBOARDLINK_H
