#include "maintenancemanager.h"

#include "appmode.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QJSEngine>
#include <QLatin1StringView>
#include <QMutex>
#include <QMutexLocker>
#include <QProcess>
#include <QRandomGenerator>
#include <QSettings>
#include <QTime>

#include <cstring>

namespace {

// Stretching a four to eight digit secret does not make it strong, but it
// does make an offline guess against a stolen registry hive cost something.
constexpr int kHashIterations = 60000;
constexpr int kSaltBytes = 16;

constexpr int kMaxAttempts = 5;
constexpr int kLockoutSeconds = 60;
constexpr int kSessionTimeoutSeconds = 120;
constexpr int kMinPinLength = 4;
constexpr int kMaxPinLength = 8;

/*!
    Development seed for the technician PIN.

    DO NOT DELIVER A PANEL RUNNING THIS PIN. It exists so a fresh checkout is
    testable; the first successful login reports factoryPinInUse and the
    interface then forces a change before anything else can be used. The
    value is never shown anywhere in the application.
*/
constexpr QLatin1StringView kFactoryPin("2580");

constexpr QLatin1StringView kSaltKey("maintenance/salt");
constexpr QLatin1StringView kHashKey("maintenance/digest");
constexpr QLatin1StringView kFactoryKey("maintenance/factoryPin");
constexpr QLatin1StringView kAttemptsKey("maintenance/failedAttempts");
constexpr QLatin1StringView kLockoutKey("maintenance/lockoutUntil");

QMutex g_logMutex;
QStringList g_logLines;
QtMessageHandler g_previousHandler = nullptr;
constexpr int kMaxLogLines = 300;

void wipe(QByteArray &data)
{
    if (!data.isEmpty())
        std::memset(data.data(), 0, size_t(data.size()));
    data.clear();
}

QByteArray derive(const QByteArray &salt, const QByteArray &pin)
{
    QByteArray digest = QCryptographicHash::hash(salt + pin, QCryptographicHash::Sha256);
    for (int i = 1; i < kHashIterations; ++i)
        digest = QCryptographicHash::hash(digest + salt, QCryptographicHash::Sha256);
    return digest;
}

/*! Comparison that does not return early, so a wrong digest costs the same
    time whatever its first differing byte is. */
bool constantTimeEquals(const QByteArray &left, const QByteArray &right)
{
    if (left.size() != right.size())
        return false;
    quint8 difference = 0;
    for (qsizetype i = 0; i < left.size(); ++i)
        difference |= quint8(left.at(i)) ^ quint8(right.at(i));
    return difference == 0;
}

bool isAllDigits(const QString &pin)
{
    if (pin.isEmpty())
        return false;
    for (const QChar character : pin) {
        if (character < QLatin1Char('0') || character > QLatin1Char('9'))
            return false;
    }
    return true;
}

/*! Rejects the codes a technician would try first: one repeated digit, a
    straight run in either direction, and the factory default itself. */
bool isWeakPin(const QString &pin)
{
    if (pin == QString(kFactoryPin))
        return true;

    bool allSame = true;
    bool ascending = true;
    bool descending = true;
    for (qsizetype i = 1; i < pin.size(); ++i) {
        const int previous = pin.at(i - 1).digitValue();
        const int current = pin.at(i).digitValue();
        if (current != previous)
            allSame = false;
        if (current != previous + 1)
            ascending = false;
        if (current != previous - 1)
            descending = false;
    }
    return allSame || ascending || descending;
}

void captureMessage(QtMsgType type, const QMessageLogContext &context, const QString &message)
{
    const char *level = "INFO";
    switch (type) {
    case QtDebugMsg:    level = "DEBUG"; break;
    case QtInfoMsg:     level = "INFO";  break;
    case QtWarningMsg:  level = "WARN";  break;
    case QtCriticalMsg: level = "ERROR"; break;
    case QtFatalMsg:    level = "FATAL"; break;
    }

    {
        const QMutexLocker locker(&g_logMutex);
        g_logLines.append(QStringLiteral("%1  %2  %3")
                              .arg(QTime::currentTime().toString(QStringLiteral("HH:mm:ss")),
                                   QString::fromLatin1(level),
                                   message));
        while (g_logLines.size() > kMaxLogLines)
            g_logLines.removeFirst();
    }

    if (g_previousHandler)
        g_previousHandler(type, context, message);
}

} // namespace

MaintenanceManager::MaintenanceManager(QObject *parent)
    : QObject(parent)
{
    ensureSeeded();

    const QSettings settings;
    m_factoryPinInUse = settings.value(QString(kFactoryKey), true).toBool();
    m_failedAttempts = settings.value(QString(kAttemptsKey), 0).toInt();

    // A lockout outlives a restart, otherwise closing the application would
    // be a way to clear it.
    const qint64 lockoutUntil = settings.value(QString(kLockoutKey), 0).toLongLong();
    if (lockoutUntil > 0)
        m_lockoutDeadline = QDateTime::fromMSecsSinceEpoch(lockoutUntil, QTimeZone::UTC);

    m_ticker.setInterval(1000);
    connect(&m_ticker, &QTimer::timeout, this, &MaintenanceManager::onTick);
    updateTicker();
}

MaintenanceManager *MaintenanceManager::instance()
{
    static MaintenanceManager *manager = new MaintenanceManager(QCoreApplication::instance());
    return manager;
}

MaintenanceManager *MaintenanceManager::create(QQmlEngine *, QJSEngine *)
{
    MaintenanceManager *manager = instance();
    QJSEngine::setObjectOwnership(manager, QJSEngine::CppOwnership);
    return manager;
}

void MaintenanceManager::installLogCapture()
{
    if (g_previousHandler)
        return;
    g_previousHandler = qInstallMessageHandler(captureMessage);
}

int MaintenanceManager::maxAttempts() const { return kMaxAttempts; }
int MaintenanceManager::minPinLength() const { return kMinPinLength; }
int MaintenanceManager::maxPinLength() const { return kMaxPinLength; }
int MaintenanceManager::sessionTimeoutSeconds() const { return kSessionTimeoutSeconds; }

bool MaintenanceManager::lockedOut() const
{
    return m_lockoutDeadline.isValid()
           && QDateTime::currentDateTimeUtc() < m_lockoutDeadline;
}

int MaintenanceManager::lockoutSecondsRemaining() const
{
    if (!lockedOut())
        return 0;
    const qint64 msecs = QDateTime::currentDateTimeUtc().msecsTo(m_lockoutDeadline);
    return int((msecs + 999) / 1000);
}

int MaintenanceManager::remainingAttempts() const
{
    return qMax(0, kMaxAttempts - m_failedAttempts);
}

int MaintenanceManager::sessionSecondsRemaining() const
{
    if (!m_authenticated || !m_sessionDeadline.isValid())
        return 0;
    const qint64 msecs = QDateTime::currentDateTimeUtc().msecsTo(m_sessionDeadline);
    return int(qMax(qint64(0), (msecs + 999) / 1000));
}

void MaintenanceManager::ensureSeeded()
{
    const QSettings settings;
    if (settings.contains(QString(kSaltKey)) && settings.contains(QString(kHashKey)))
        return;

    QByteArray seed = QByteArray(kFactoryPin.data(), kFactoryPin.size());
    storePin(seed, true);
    wipe(seed);
    qInfo("Maintenance: PIN store initialised with the development default, change required");
}

void MaintenanceManager::storePin(const QByteArray &pin, bool factoryDefault)
{
    QByteArray salt(kSaltBytes, '\0');
    QRandomGenerator *random = QRandomGenerator::system();
    for (qsizetype i = 0; i < salt.size(); ++i)
        salt[i] = char(random->bounded(256));

    QByteArray digest = derive(salt, pin);

    QSettings settings;
    settings.setValue(QString(kSaltKey), QString::fromLatin1(salt.toHex()));
    settings.setValue(QString(kHashKey), QString::fromLatin1(digest.toHex()));
    settings.setValue(QString(kFactoryKey), factoryDefault);
    settings.sync();

    wipe(digest);
    wipe(salt);
}

bool MaintenanceManager::verify(const QByteArray &pin) const
{
    const QSettings settings;
    const QByteArray salt =
        QByteArray::fromHex(settings.value(QString(kSaltKey)).toString().toLatin1());
    const QByteArray stored =
        QByteArray::fromHex(settings.value(QString(kHashKey)).toString().toLatin1());
    if (salt.isEmpty() || stored.isEmpty())
        return false;

    QByteArray candidate = derive(salt, pin);
    const bool matches = constantTimeEquals(candidate, stored);
    wipe(candidate);
    return matches;
}

bool MaintenanceManager::authenticate(const QString &pin)
{
    if (lockedOut())
        return false;

    QByteArray candidate = pin.toUtf8();
    const bool matches = verify(candidate);
    wipe(candidate);

    if (!matches) {
        registerFailure();
        return false;
    }

    clearFailures();
    beginSession();
    qInfo("Maintenance: technician session opened");
    return true;
}

int MaintenanceManager::changePin(const QString &currentPin,
                                  const QString &newPin,
                                  const QString &confirmPin)
{
    if (lockedOut())
        return PinLocked;

    QByteArray current = currentPin.toUtf8();
    const bool currentMatches = verify(current);
    wipe(current);

    if (!currentMatches) {
        registerFailure();
        return PinWrong;
    }
    clearFailures();

    if (newPin != confirmPin)
        return PinMismatch;
    if (newPin.size() < kMinPinLength)
        return PinTooShort;
    if (newPin.size() > kMaxPinLength)
        return PinTooLong;
    if (!isAllDigits(newPin) || isWeakPin(newPin))
        return PinTooWeak;

    QByteArray replacement = newPin.toUtf8();
    storePin(replacement, false);
    wipe(replacement);

    setFactoryPinInUse(false);
    // The old session proved the old secret; the new one has to be proven.
    endSession();
    qInfo("Maintenance: technician PIN changed, re-authentication required");
    return PinAccepted;
}

void MaintenanceManager::registerFailure()
{
    ++m_failedAttempts;
    QSettings settings;
    settings.setValue(QString(kAttemptsKey), m_failedAttempts);

    qWarning("Maintenance: authentication failed (%d of %d)", m_failedAttempts, kMaxAttempts);

    if (m_failedAttempts >= kMaxAttempts) {
        m_lockoutDeadline = QDateTime::currentDateTimeUtc().addSecs(kLockoutSeconds);
        settings.setValue(QString(kLockoutKey), m_lockoutDeadline.toMSecsSinceEpoch());
        qWarning("Maintenance: entry locked for %d seconds", kLockoutSeconds);
        emit lockoutChanged();
    }
    settings.sync();

    emit failedAttemptsChanged();
    updateTicker();
}

void MaintenanceManager::clearFailures()
{
    m_lockoutDeadline = QDateTime();
    if (m_failedAttempts == 0) {
        emit lockoutChanged();
        return;
    }
    m_failedAttempts = 0;

    QSettings settings;
    settings.remove(QString(kAttemptsKey));
    settings.remove(QString(kLockoutKey));
    settings.sync();

    emit failedAttemptsChanged();
    emit lockoutChanged();
}

void MaintenanceManager::beginSession()
{
    m_sessionDeadline = QDateTime::currentDateTimeUtc().addSecs(kSessionTimeoutSeconds);
    if (!m_authenticated) {
        m_authenticated = true;
        emit authenticatedChanged();
    }
    updateTicker();
    emit sessionSecondsRemainingChanged();
}

void MaintenanceManager::notifyActivity()
{
    if (!m_authenticated)
        return;
    m_sessionDeadline = QDateTime::currentDateTimeUtc().addSecs(kSessionTimeoutSeconds);
}

void MaintenanceManager::endSession()
{
    m_sessionDeadline = QDateTime();
    if (!m_authenticated) {
        updateTicker();
        return;
    }
    m_authenticated = false;
    emit authenticatedChanged();
    emit sessionSecondsRemainingChanged();
    updateTicker();
    qInfo("Maintenance: technician session closed");
}

void MaintenanceManager::setFactoryPinInUse(bool inUse)
{
    if (m_factoryPinInUse == inUse)
        return;
    m_factoryPinInUse = inUse;
    emit factoryPinInUseChanged();
}

void MaintenanceManager::updateTicker()
{
    const bool needed = m_authenticated || lockedOut();
    if (needed && !m_ticker.isActive())
        m_ticker.start();
    else if (!needed && m_ticker.isActive())
        m_ticker.stop();
}

void MaintenanceManager::onTick()
{
    if (m_lockoutDeadline.isValid() && !lockedOut()) {
        // The lockout ran out; the attempt counter starts again from zero.
        clearFailures();
    } else if (lockedOut()) {
        emit lockoutChanged();
    }

    if (m_authenticated) {
        const int remaining = sessionSecondsRemaining();
        if (remaining != m_lastReportedSessionSeconds) {
            m_lastReportedSessionSeconds = remaining;
            emit sessionSecondsRemainingChanged();
        }
        if (remaining <= 0) {
            qInfo("Maintenance: technician session expired after inactivity");
            endSession();
            emit sessionExpired();
        }
    }

    updateTicker();
}

QStringList MaintenanceManager::recentLog() const
{
    const QMutexLocker locker(&g_logMutex);
    return g_logLines;
}

int MaintenanceManager::restartApplication()
{
    if (!m_authenticated) {
        qWarning("Maintenance: relaunch refused, no technician session");
        return Denied;
    }

    const QString executable = QCoreApplication::applicationFilePath();
    qint64 pid = 0;
    const bool started = QProcess::startDetached(executable,
                                                 AppMode::instance()->relaunchArguments(),
                                                 QDir::currentPath(),
                                                 &pid);
    if (!started) {
        qWarning("Maintenance: relaunch failed, keeping the running instance");
        return Failed;
    }

    qInfo("Maintenance: relaunched as pid %lld, closing this instance", pid);
    // Only now is it safe to go; the replacement is already running.
    QTimer::singleShot(600, QCoreApplication::instance(), &QCoreApplication::quit);
    return Performed;
}

int MaintenanceManager::exitApplication()
{
    if (!m_authenticated) {
        qWarning("Maintenance: exit refused, no technician session");
        return Denied;
    }
    qInfo("Maintenance: exit to desktop confirmed");
    AppMode::instance()->ensureDesktopShell();
#ifdef Q_OS_WIN
    // Kiosk thay Explorer làm Winlogon shell — chờ Explorer dựng xong rồi thoát.
    QTimer::singleShot(4000, QCoreApplication::instance(), &QCoreApplication::quit);
#else
    QTimer::singleShot(300, QCoreApplication::instance(), &QCoreApplication::quit);
#endif
    return Performed;
}

int MaintenanceManager::rebootMachine()
{
    return performPowerAction(QStringLiteral("/r"), QStringLiteral("reboot"));
}

int MaintenanceManager::shutdownMachine()
{
    return performPowerAction(QStringLiteral("/s"), QStringLiteral("shutdown"));
}

int MaintenanceManager::performPowerAction(const QString &shutdownFlag, const QString &label)
{
    if (!m_authenticated) {
        qWarning("Maintenance: %s refused, no technician session", qUtf8Printable(label));
        return Denied;
    }

    // Both --kiosk and --allow-system-power are required. Anything else only
    // reports what it would have done.
    if (!AppMode::instance()->systemPowerAllowed()) {
        qInfo("System power action disabled in development mode (%s)", qUtf8Printable(label));
        return Simulated;
    }

#ifdef Q_OS_WIN
    const bool started = QProcess::startDetached(
        QStringLiteral("shutdown"),
        { shutdownFlag, QStringLiteral("/t"), QStringLiteral("0") });
#elif defined(Q_OS_LINUX)
    const QString action = (shutdownFlag == QLatin1String("/r"))
                               ? QStringLiteral("reboot")
                               : QStringLiteral("poweroff");
    bool started = QProcess::startDetached(QStringLiteral("systemctl"), { action });
    if (!started) {
        started = QProcess::startDetached(
            QStringLiteral("sudo"),
            { QStringLiteral("-n"), QStringLiteral("/bin/systemctl"), action });
    }
#else
    Q_UNUSED(shutdownFlag)
    const bool started = false;
#endif

    if (!started) {
        qWarning("Maintenance: %s command could not be issued", qUtf8Printable(label));
        return Failed;
    }

    qInfo("Maintenance: %s requested from the operator panel", qUtf8Printable(label));
    return Performed;
}
