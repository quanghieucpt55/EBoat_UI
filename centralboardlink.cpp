#include "centralboardlink.h"

#include <QDebug>
#include <QModbusReply>
#include <QModbusRtuSerialClient>
#include <QSerialPort>
#include <QVariant>

#include <algorithm>

namespace {

constexpr int kRescanDelayMs = 3000;
constexpr int kFailuresBeforeOffline = 3;
// The firmware needs 5 ms of silence to close a frame; stay above it.
constexpr int kInterFrameDelayUs = 6000;

} // namespace

CentralBoardLink::CentralBoardLink(const CentralBoardConfig &config, QObject *parent)
    : QObject(parent)
    , m_config(config)
    , m_client(new QModbusRtuSerialClient(this))
{
    using Map = QModbusDataUnit;
    m_blocks = {
        { Map::InputRegisters, 0,   38, false },  // sóng, BMS, pin
        { Map::InputRegisters, 40,  30, false },  // điện áp cell 1..30
        { Map::InputRegisters, 70,  19, false },  // cell min/max, cảnh báo BMS, GPS active, IMD
        { Map::InputRegisters, 102, 43, false },  // driver, event, cảnh báo, GPS, trạng thái MQTT/SD (102..144)
        { Map::InputRegisters, 160, 40, false },  // Đợt 1 (160..183) + Đợt 3 Hộp đen SD & Đồng bộ 4G (184..199)
        { Map::InputRegisters, 200, 28, false },  // Hành trình GPS VCU (ĐÃ ĐI, CÁCH ĐIỂM XUẤT PHÁT, THỜI GIAN)
        { Map::HoldingRegisters, CentralBoardMap::HoldingFirst, CentralBoardMap::HoldingSpan, true },
        { Map::Coils,          0,   CentralBoardMap::CoilCount, false },
    };

    m_client->setTimeout(m_config.responseTimeoutMs);
    m_client->setNumberOfRetries(0);
    m_client->setInterFrameDelay(kInterFrameDelayUs);

    connect(m_client, &QModbusDevice::errorOccurred, this, [this](QModbusDevice::Error error) {
        if (error == QModbusDevice::ConnectionError && m_state == State::Online) {
            qWarning() << "CentralBoardLink: serial port error on" << m_portName
                       << m_client->errorString();
            dropConnection();
        }
    });

    m_retryTimer.setSingleShot(true);
    connect(&m_retryTimer, &QTimer::timeout, this, &CentralBoardLink::searchNext);

    m_cycleTimer.setSingleShot(true);
    connect(&m_cycleTimer, &QTimer::timeout, this, &CentralBoardLink::beginCycle);
}

CentralBoardLink::~CentralBoardLink()
{
    if (m_client->state() != QModbusDevice::UnconnectedState)
        m_client->disconnectDevice();
}

void CentralBoardLink::start()
{
    m_candidates.clear();
    if (m_config.port.compare(QStringLiteral("auto"), Qt::CaseInsensitive) == 0) {
        if (!m_config.lastGoodPort.isEmpty())
            m_candidates << m_config.lastGoodPort;
        for (const QString &port : std::as_const(m_config.scanPorts)) {
            if (!m_candidates.contains(port, Qt::CaseInsensitive))
                m_candidates << port;
        }
    } else {
        m_candidates << m_config.port;
    }

    if (m_candidates.isEmpty()) {
        qWarning() << "CentralBoardLink: no serial port to try";
        return;
    }

    m_candidateIndex = -1;
    setState(State::Searching);
    searchNext();
}

void CentralBoardLink::queueHolding(int address, quint16 value)
{
    if (address < CentralBoardMap::HoldingFirst
        || address > CentralBoardMap::HrDriverThrSave) {
        emit writeFinished(address, false);
        return;
    }
    m_pendingWrites.push_back({ address, value });
    if (m_state == State::Online && !m_writeInFlight && m_blockIndex >= m_blocks.size())
        sendPendingWrite();
}

void CentralBoardLink::setState(State state)
{
    if (m_state == state)
        return;
    m_state = state;
    emit stateChanged();
}

void CentralBoardLink::searchNext()
{
    if (m_client->state() != QModbusDevice::UnconnectedState)
        m_client->disconnectDevice();

    ++m_candidateIndex;
    if (m_candidateIndex >= m_candidates.size()) {
        m_candidateIndex = -1;
        m_retryTimer.start(kRescanDelayMs);
        return;
    }
    openPort(m_candidates.at(m_candidateIndex));
}

void CentralBoardLink::openPort(const QString &portName)
{
    m_portName = portName;
    m_client->setConnectionParameter(QModbusDevice::SerialPortNameParameter, portName);
    m_client->setConnectionParameter(QModbusDevice::SerialBaudRateParameter, m_config.baudRate);
    m_client->setConnectionParameter(QModbusDevice::SerialDataBitsParameter, QSerialPort::Data8);
    m_client->setConnectionParameter(QModbusDevice::SerialParityParameter, QSerialPort::NoParity);
    m_client->setConnectionParameter(QModbusDevice::SerialStopBitsParameter, QSerialPort::OneStop);

    if (!m_client->connectDevice() || m_client->state() != QModbusDevice::ConnectedState) {
        if (m_client->state() != QModbusDevice::UnconnectedState)
            m_client->disconnectDevice();
        QTimer::singleShot(0, this, &CentralBoardLink::searchNext);
        return;
    }
    QTimer::singleShot(0, this, &CentralBoardLink::sendProbe);
}

void CentralBoardLink::sendProbe()
{
    const QModbusDataUnit unit(QModbusDataUnit::InputRegisters, CentralBoardMap::IrSignalQuality, 1);
    QModbusReply *reply = m_client->sendReadRequest(unit, m_config.slaveId);
    if (!reply) {
        searchNext();
        return;
    }
    const auto finish = [this, reply]() {
        reply->deleteLater();
        if (reply->error() != QModbusDevice::NoError) {
            searchNext();
            return;
        }
        qInfo() << "CentralBoardLink: central board answered on" << m_portName
                << "at" << m_config.baudRate << "baud, slave" << m_config.slaveId;
        m_consecutiveFailures = 0;
        setState(State::Online);
        emit portDetected(m_portName);
        beginCycle();
    };
    if (reply->isFinished())
        finish();
    else
        connect(reply, &QModbusReply::finished, this, finish);
}

void CentralBoardLink::beginCycle()
{
    if (m_state != State::Online)
        return;
    if (!m_pendingWrites.empty()) {
        sendPendingWrite();
        return;
    }
    m_blockIndex = 0;
    m_cycleClock.start();
    sendNextBlock();
}

void CentralBoardLink::sendPendingWrite()
{
    if (m_state != State::Online || m_pendingWrites.empty() || m_writeInFlight)
        return;

    const PendingWrite write = m_pendingWrites.front();
    m_pendingWrites.pop_front();
    m_writeInFlight = true;

    QModbusDataUnit unit(QModbusDataUnit::HoldingRegisters, write.address, 1);
    unit.setValue(0, write.value);
    QModbusReply *reply = m_client->sendWriteRequest(unit, m_config.slaveId);
    if (!reply) {
        m_writeInFlight = false;
        emit writeFinished(write.address, false);
        beginCycle();
        return;
    }
    if (reply->isFinished())
        handleWriteReply(reply, write.address);
    else
        connect(reply, &QModbusReply::finished, this, [this, reply, address = write.address]() {
            handleWriteReply(reply, address);
        });
}

void CentralBoardLink::handleWriteReply(QModbusReply *reply, int address)
{
    reply->deleteLater();
    m_writeInFlight = false;
    const bool ok = reply->error() == QModbusDevice::NoError;
    if (ok) {
        const int offset = address - CentralBoardMap::HoldingFirst;
        if (offset >= 0 && offset < CentralBoardMap::HoldingSpan)
            m_sample.holding[size_t(offset)] = reply->result().value(0);
    }
    emit writeFinished(address, ok);
    if (!m_pendingWrites.empty())
        sendPendingWrite();
    else
        beginCycle();
}

void CentralBoardLink::sendNextBlock()
{
    if (m_state != State::Online)
        return;

    if (m_blockIndex >= m_blocks.size()) {
        emit sampleReady(m_sample);
        const int elapsed = int(m_cycleClock.elapsed());
        m_cycleTimer.start(std::max(20, m_config.pollIntervalMs - elapsed));
        return;
    }

    const Block &block = m_blocks.at(m_blockIndex);
    const QModbusDataUnit unit(block.type, block.start, quint16(block.count));
    QModbusReply *reply = m_client->sendReadRequest(unit, m_config.slaveId);
    if (!reply) {
        dropConnection();
        return;
    }
    if (reply->isFinished())
        handleBlockReply(reply);
    else
        connect(reply, &QModbusReply::finished, this, [this, reply]() { handleBlockReply(reply); });
}

void CentralBoardLink::handleBlockReply(QModbusReply *reply)
{
    reply->deleteLater();
    if (m_state != State::Online)
        return;

    if (reply->error() != QModbusDevice::NoError) {
        if (++m_consecutiveFailures >= kFailuresBeforeOffline) {
            qWarning() << "CentralBoardLink: central board stopped answering on" << m_portName
                       << reply->errorString();
            dropConnection();
            return;
        }
    } else {
        m_consecutiveFailures = 0;
        const QModbusDataUnit unit = reply->result();
        for (qsizetype i = 0; i < unit.valueCount(); ++i) {
            const int address = unit.startAddress() + int(i);
            if (unit.registerType() == QModbusDataUnit::Coils) {
                if (address < CentralBoardMap::CoilCount)
                    m_sample.coils[size_t(address)] = unit.value(i) != 0;
            } else if (unit.registerType() == QModbusDataUnit::HoldingRegisters) {
                const int offset = address - CentralBoardMap::HoldingFirst;
                if (offset >= 0 && offset < CentralBoardMap::HoldingSpan)
                    m_sample.holding[size_t(offset)] = unit.value(i);
            } else if (address < CentralBoardMap::InputCount) {
                m_sample.input[size_t(address)] = unit.value(i);
            }
        }
    }

    ++m_blockIndex;
    sendNextBlock();
}

void CentralBoardLink::dropConnection()
{
    m_cycleTimer.stop();
    m_writeInFlight = false;
    m_pendingWrites.clear();
    m_sample = {};
    setState(State::Searching);
    // Retry the port that just worked first; it is usually a brief dropout.
    m_candidateIndex = std::max(-1, int(m_candidates.indexOf(m_portName)) - 1);
    QTimer::singleShot(0, this, &CentralBoardLink::searchNext);
}
