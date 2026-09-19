#ifndef MAINTENANCEMANAGER_H
#define MAINTENANCEMANAGER_H

#include <QByteArray>
#include <QDateTime>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QtQmlIntegration>

class QQmlEngine;
class QJSEngine;

/*!
    Technician access control behind the hidden maintenance entry point.

    Only a salted, iterated SHA-256 digest of the PIN is persisted, and
    neither the digest nor the salt is reachable from QML: the interface can
    submit a candidate PIN and read the resulting state, nothing more.

    This class is also the only place allowed to issue process and machine
    level actions. Putting the guards next to the session state means a
    change in the QML layer cannot reach shutdown.exe on its own.

    Scope note: the maintenance menu manages the HMI process only. It never
    touches contactor, motor, BMS or any safety interlock; those belong to
    the central controller and are not reachable from this panel.
*/
class MaintenanceManager : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Maintenance)
    QML_SINGLETON

    Q_PROPERTY(bool authenticated READ authenticated NOTIFY authenticatedChanged)
    Q_PROPERTY(bool lockedOut READ lockedOut NOTIFY lockoutChanged)
    Q_PROPERTY(int lockoutSecondsRemaining READ lockoutSecondsRemaining NOTIFY lockoutChanged)
    Q_PROPERTY(int failedAttempts READ failedAttempts NOTIFY failedAttemptsChanged)
    Q_PROPERTY(int remainingAttempts READ remainingAttempts NOTIFY failedAttemptsChanged)
    Q_PROPERTY(int sessionSecondsRemaining READ sessionSecondsRemaining NOTIFY sessionSecondsRemainingChanged)
    Q_PROPERTY(bool factoryPinInUse READ factoryPinInUse NOTIFY factoryPinInUseChanged)
    Q_PROPERTY(int maxAttempts READ maxAttempts CONSTANT)
    Q_PROPERTY(int minPinLength READ minPinLength CONSTANT)
    Q_PROPERTY(int maxPinLength READ maxPinLength CONSTANT)
    Q_PROPERTY(int sessionTimeoutSeconds READ sessionTimeoutSeconds CONSTANT)

public:
    /*! Outcome of a process or machine level request. Simulated is what a
        development machine reports for power commands. */
    enum ActionResult {
        Performed,
        Simulated,
        Denied,
        Failed,
    };
    Q_ENUM(ActionResult)

    enum PinResult {
        PinAccepted,
        PinWrong,
        PinMismatch,
        PinTooShort,
        PinTooLong,
        PinTooWeak,
        PinLocked,
    };
    Q_ENUM(PinResult)

    static MaintenanceManager *instance();
    static MaintenanceManager *create(QQmlEngine *engine, QJSEngine *jsEngine);

    /*! Redirects qDebug/qWarning into a bounded in-memory ring buffer so the
        maintenance page can show recent activity without a log file. Call
        once, early in main(). */
    static void installLogCapture();

    bool authenticated() const { return m_authenticated; }
    bool lockedOut() const;
    int lockoutSecondsRemaining() const;
    int failedAttempts() const { return m_failedAttempts; }
    int remainingAttempts() const;
    int sessionSecondsRemaining() const;
    bool factoryPinInUse() const { return m_factoryPinInUse; }
    int maxAttempts() const;
    int minPinLength() const;
    int maxPinLength() const;
    int sessionTimeoutSeconds() const;

    /*! Starts a technician session when the PIN matches. Counts the attempt
        and may start a lockout when it does not. The caller is expected to
        drop its own copy of the PIN immediately afterwards. */
    Q_INVOKABLE bool authenticate(const QString &pin);

    /*! Replaces the stored PIN. Returns a PinResult. A successful change
        ends the session, so the new secret has to be proven once. */
    Q_INVOKABLE int changePin(const QString &currentPin,
                              const QString &newPin,
                              const QString &confirmPin);

    /*! Pushes the session expiry back. Called on technician interaction. */
    Q_INVOKABLE void notifyActivity();

    /*! Drops the session. Used on timeout, on leaving maintenance mode and
        whenever the window loses focus or a dialog closes unexpectedly. */
    Q_INVOKABLE void endSession();

    Q_INVOKABLE QStringList recentLog() const;

    /*! Launches a fresh instance and only then quits this one. */
    Q_INVOKABLE int restartApplication();
    Q_INVOKABLE int exitApplication();
    Q_INVOKABLE int rebootMachine();
    Q_INVOKABLE int shutdownMachine();

signals:
    void authenticatedChanged();
    void lockoutChanged();
    void failedAttemptsChanged();
    void sessionSecondsRemainingChanged();
    void factoryPinInUseChanged();

    /*! The session ran out on its own rather than being closed. */
    void sessionExpired();

private:
    explicit MaintenanceManager(QObject *parent = nullptr);

    void ensureSeeded();
    void storePin(const QByteArray &pin, bool factoryDefault);
    bool verify(const QByteArray &pin) const;
    void registerFailure();
    void clearFailures();
    void beginSession();
    void setFactoryPinInUse(bool inUse);
    void updateTicker();
    void onTick();
    int performPowerAction(const QString &shutdownFlag, const QString &label);

    bool m_authenticated = false;
    bool m_factoryPinInUse = false;
    int m_failedAttempts = 0;
    int m_lastReportedSessionSeconds = 0;
    QDateTime m_sessionDeadline;
    QDateTime m_lockoutDeadline;
    QTimer m_ticker;
};

#endif // MAINTENANCEMANAGER_H
