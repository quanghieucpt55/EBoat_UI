#include "maintenancemanager.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QGuiApplication::setApplicationName(QStringLiteral("EBoat HMI"));
    QGuiApplication::setOrganizationName(QStringLiteral("EBoat"));
    QGuiApplication::setApplicationVersion(QStringLiteral(EBOATHMI_VERSION));

    // Mirrors qDebug/qWarning into a ring buffer the maintenance page reads.
    // Installed before the engine so start-up messages are captured too.
    MaintenanceManager::installLogCapture();

    // The window mode comes from the AppMode singleton, which reads the
    // command line itself, so nothing needs to be injected here.
    QQmlApplicationEngine engine;
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.loadFromModule("EBoatHMI", "Main");

    return QGuiApplication::exec();
}
