#include "appmode.h"

#include <QCoreApplication>
#include <QJSEngine>

AppMode::AppMode(QObject *parent)
    : QObject(parent)
{
    const QStringList arguments = QCoreApplication::arguments();
    m_relaunchArguments = arguments.mid(1);

#ifdef EBOATHMI_KIOSK_DEFAULT
    // Set by -DEBOATHMI_PRODUCTION_MODE=ON so a panel image needs no
    // launcher arguments. Development builds default to the desktop window.
    m_kioskMode = true;
#endif

    for (const QString &argument : m_relaunchArguments) {
        if (argument == QStringLiteral("--kiosk")
            || argument == QStringLiteral("--production")
            || argument == QStringLiteral("--ypc")) {
            m_kioskMode = true;
        } else if (argument == QStringLiteral("--development")
                   || argument == QStringLiteral("--dev")) {
            m_kioskMode = false;
        } else if (argument == QStringLiteral("--allow-system-power")) {
            m_systemPowerOptIn = true;
        }
    }
}

AppMode *AppMode::instance()
{
    static AppMode *mode = new AppMode(QCoreApplication::instance());
    return mode;
}

AppMode *AppMode::create(QQmlEngine *, QJSEngine *)
{
    AppMode *mode = instance();
    QJSEngine::setObjectOwnership(mode, QJSEngine::CppOwnership);
    return mode;
}

bool AppMode::debugBuild() const
{
#ifdef QT_DEBUG
    return true;
#else
    return false;
#endif
}

QString AppMode::modeName() const
{
    return m_kioskMode ? QStringLiteral("KIOSK MODE") : QStringLiteral("DEVELOPMENT MODE");
}

QString AppMode::buildName() const
{
    return debugBuild() ? QStringLiteral("DEBUG") : QStringLiteral("RELEASE");
}

QString AppMode::commandLine() const
{
    return m_relaunchArguments.isEmpty() ? QStringLiteral("(none)")
                                         : m_relaunchArguments.join(QLatin1Char(' '));
}
