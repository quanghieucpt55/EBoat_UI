#include "appmode.h"

#include <QCoreApplication>
#include <QJSEngine>

#ifdef Q_OS_LINUX
#include <QDir>
#include <QFile>
#include <QProcess>
#endif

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

#ifdef Q_OS_WIN
#include <windows.h>
#include <initguid.h>
#include <objbase.h>
#include <shellapi.h>

#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "ole32.lib")

DEFINE_GUID(CLSID_UIHostNoLaunch, 0x4CE576FA, 0x83DC, 0x4f88, 0x95, 0x1C, 0x9D, 0x07, 0x82, 0xB4, 0xE3, 0x76);
DEFINE_GUID(IID_ITipInvocation, 0x37C994E7, 0x432b, 0x4834, 0xa2, 0xf7, 0xdc, 0xe1, 0xf1, 0x3b, 0x83, 0x4b);

struct ITipInvocation : public IUnknown {
    virtual HRESULT STDMETHODCALLTYPE Toggle(HWND wnd) = 0;
};
#endif

void AppMode::openVirtualKeyboard()
{
#ifdef Q_OS_WIN
    // 1. Try ITipInvocation COM interface (toggles native Windows touch keyboard TabTip)
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    ITipInvocation *tip = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_UIHostNoLaunch, nullptr, CLSCTX_INPROC_HANDLER | CLSCTX_LOCAL_SERVER,
                                  IID_ITipInvocation, reinterpret_cast<void**>(&tip));
    if (SUCCEEDED(hr) && tip) {
        // Ưu tiên cửa sổ đang focus để TabTip gõ vào ô Qt; fallback desktop.
        HWND target = GetForegroundWindow();
        if (!target)
            target = GetDesktopWindow();
        tip->Toggle(target);
        tip->Release();
        return;
    }

    // 2. Try TabTip.exe directly via ShellExecuteW
    const wchar_t *tabTip = L"C:\\Program Files\\Common Files\\microsoft shared\\ink\\TabTip.exe";
    HINSTANCE hInst = ShellExecuteW(nullptr, L"open", tabTip, nullptr, nullptr, SW_SHOWDEFAULT);
    if (reinterpret_cast<INT_PTR>(hInst) > 32)
        return;

    // 3. Fallback to Windows On-Screen Keyboard (osk.exe)
    ShellExecuteW(nullptr, L"open", L"osk.exe", nullptr, nullptr, SW_SHOWDEFAULT);
#elif defined(Q_OS_LINUX)
    // Dùng bàn phím ảo Onboard trên X11 Linux (nếu chưa chạy thì khởi chạy nền)
    if (!QProcess::startDetached(QStringLiteral("dbus-send"), {
            QStringLiteral("--type=method_call"),
            QStringLiteral("--dest=org.onboard.Onboard"),
            QStringLiteral("/org/onboard/Onboard/Keyboard"),
            QStringLiteral("org.onboard.Onboard.Keyboard.Show") })) {
        QProcess::startDetached(QStringLiteral("onboard"), {});
    } else {
        // Đảm bảo tiến trình onboard đã được khởi chạy sẵn
        QProcess::startDetached(QStringLiteral("sh"), {
            QStringLiteral("-c"),
            QStringLiteral("pgrep -x onboard >/dev/null || (onboard & sleep 0.4; "
                           "dbus-send --type=method_call --dest=org.onboard.Onboard "
                           "/org/onboard/Onboard/Keyboard org.onboard.Onboard.Keyboard.Show)") });
    }
#endif
}

void AppMode::hideVirtualKeyboard()
{
#ifdef Q_OS_WIN
    HWND wKB = ::FindWindowW(L"IPTip_Main_Window", nullptr);
    if (wKB && ::IsWindowVisible(wKB)) {
        ::PostMessageW(wKB, WM_SYSCOMMAND, SC_CLOSE, 0);
    }
    HWND wOSK = ::FindWindowW(L"OSKMainClass", nullptr);
    if (wOSK && ::IsWindowVisible(wOSK)) {
        ::PostMessageW(wOSK, WM_SYSCOMMAND, SC_CLOSE, 0);
    }
#elif defined(Q_OS_LINUX)
    QProcess::startDetached(QStringLiteral("dbus-send"), {
        QStringLiteral("--type=method_call"),
        QStringLiteral("--dest=org.onboard.Onboard"),
        QStringLiteral("/org/onboard/Onboard/Keyboard"),
        QStringLiteral("org.onboard.Onboard.Keyboard.Hide") });
#endif
}

void AppMode::ensureDesktopShell()
{
#ifdef Q_OS_WIN
    // Đã có taskbar → desktop đầy đủ đang chạy.
    if (::FindWindowW(L"Shell_TrayWnd", nullptr) != nullptr)
        return;

    // Khi Shell ≠ explorer, start explorer.exe chỉ mở 1 cửa sổ thư mục.
    // Task elevated sẽ: đặt Shell=explorer + start desktop thật.
    HINSTANCE r = ShellExecuteW(nullptr, L"open", L"schtasks.exe",
                                L"/Run /TN EBoatOpenDesktop",
                                nullptr, SW_HIDE);
    if (reinterpret_cast<INT_PTR>(r) > 32)
        return;

    // Fallback (có thể chỉ ra cửa sổ thư mục nếu không elevated).
    ShellExecuteW(nullptr, L"open", L"explorer.exe", nullptr, nullptr, SW_SHOWNORMAL);
#elif defined(Q_OS_LINUX)
    // Đánh dấu cho script kiosk_session.sh dừng vòng tự khởi động lại app và thoát ra desktop
    QFile marker(QDir::homePath() + QStringLiteral("/.eboat_exit_to_desktop"));
    if (marker.open(QIODevice::WriteOnly | QIODevice::Truncate))
        marker.close();
#endif
}

void AppMode::restoreKioskShell()
{
#ifdef Q_OS_WIN
    ShellExecuteW(nullptr, L"open", L"schtasks.exe",
                  L"/Run /TN EBoatRestoreShell",
                  nullptr, SW_HIDE);
#elif defined(Q_OS_LINUX)
    QFile::remove(QDir::homePath() + QStringLiteral("/.eboat_exit_to_desktop"));
#endif
}
