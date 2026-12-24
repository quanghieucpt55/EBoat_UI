#include "maintenancemanager.h"
#include "maptileprovider.h"

#ifdef EBOATHMI_HAVE_WEBENGINE
#include <QtWebEngineQuick/qtwebenginequickglobal.h>
#include <QByteArray>
#endif

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QSGRendererInterface>

int main(int argc, char *argv[])
{
#ifdef Q_OS_WIN
    // D3D11 — mượt hơn cho Qt Quick + WebEngine trên Windows
    QQuickWindow::setGraphicsApi(QSGRendererInterface::Direct3D11);
#else
    // OpenGL (Mesa Intel HD 620) — bắt buộc cho Qt Quick + WebEngine WebGL trên Linux
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
#endif

#ifdef EBOATHMI_HAVE_WEBENGINE
    // Bật GPU raster cho Chromium nhúng (tránh chậm hơn Chrome desktop nhiều lần)
    if (qEnvironmentVariableIsEmpty("QTWEBENGINE_CHROMIUM_FLAGS")) {
#ifdef Q_OS_WIN
        qputenv("QTWEBENGINE_CHROMIUM_FLAGS",
                "--enable-gpu-rasterization "
                "--enable-zero-copy "
                "--ignore-gpu-blocklist "
                "--enable-features=CanvasOopRasterization");
#else
        qputenv("QTWEBENGINE_CHROMIUM_FLAGS",
                "--enable-gpu-rasterization "
                "--ignore-gpu-blocklist "
                "--enable-features=CanvasOopRasterization "
                "--autoplay-policy=no-user-gesture-required");
#endif
    }
    QtWebEngineQuick::initialize();
#endif
    QGuiApplication app(argc, argv);

    QGuiApplication::setApplicationName(QStringLiteral("EBoat HMI"));
    QGuiApplication::setOrganizationName(QStringLiteral("EBoat"));
    QGuiApplication::setApplicationVersion(QStringLiteral(EBOATHMI_VERSION));

    // Mirrors qDebug/qWarning into a ring buffer the maintenance page reads.
    // Installed before the engine so start-up messages are captured too.
    MaintenanceManager::installLogCapture();

    // Kho ô bản đồ phải được tạo trên luồng GUI (sau khi đã đặt tên ứng dụng).
    MapTileCache::instance();

    // The window mode comes from the AppMode singleton, which reads the
    // command line itself, so nothing needs to be injected here.
    QQmlApplicationEngine engine;
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.addImageProvider(QStringLiteral("maptile"), new MapTileProvider());
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    engine.loadFromModule("EBoatHMI", "Main");
#else
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/EBoatHMI/Main.qml")));
#endif

    return QGuiApplication::exec();
}
