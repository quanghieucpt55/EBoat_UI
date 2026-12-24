#include "displaybrightness.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJSEngine>
#include <QWindow>
#include <QtMath>

#include <new>

#ifdef Q_OS_WIN
#  ifndef NOMINMAX
#    define NOMINMAX
#  endif
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#  include <comdef.h>
#  include <Wbemidl.h>
#  include <physicalmonitorenumerationapi.h>
#  include <highlevelmonitorconfigurationapi.h>
#  pragma comment(lib, "wbemuuid.lib")
#  pragma comment(lib, "ole32.lib")
#  pragma comment(lib, "oleaut32.lib")
#  pragma comment(lib, "Dxva2.lib")
#endif

DisplayBrightness::DisplayBrightness(QObject *parent)
    : QObject(parent)
{
    setStatus(QStringLiteral("Đang khởi tạo độ sáng…"));
    apply(m_level);
}

DisplayBrightness *DisplayBrightness::instance()
{
    static DisplayBrightness *obj = new DisplayBrightness(QCoreApplication::instance());
    return obj;
}

DisplayBrightness *DisplayBrightness::create(QQmlEngine *, QJSEngine *)
{
    DisplayBrightness *obj = instance();
    QJSEngine::setObjectOwnership(obj, QJSEngine::CppOwnership);
    return obj;
}

void DisplayBrightness::setLevel(int value)
{
    const int clamped = qBound(minimum(), value, maximum());
    if (clamped == m_level)
        return;
    m_level = clamped;
    emit levelChanged();
    apply(m_level);
}

void DisplayBrightness::nudge(int delta)
{
    setLevel(m_level + delta);
}

void DisplayBrightness::apply(int value)
{
    const bool hw = tryApplyHardware(value);
    if (hw != m_hardwareControl) {
        m_hardwareControl = hw;
        emit hardwareControlChanged();
    }
    updateOverlay(value, hw);
    if (hw) {
        setStatus(QStringLiteral("Điều khiển độ sáng phần cứng."));
    } else {
        setStatus(QStringLiteral("Màn hình không hỗ trợ chỉnh sáng phần cứng — dùng làm mờ phần mềm."));
    }
}

void DisplayBrightness::updateOverlay(int value, bool hardwareOk)
{
    // Khi đã chỉnh được phần cứng thì không phủ overlay.
    // Nếu không: tối đa phủ ~72% để UI vẫn đọc được ở mức minimum.
    const qreal next = hardwareOk
            ? 0.0
            : qBound(0.0, (100.0 - double(value)) / 100.0 * 0.72, 0.72);
    if (!qFuzzyCompare(next, m_overlayOpacity)) {
        m_overlayOpacity = next;
        emit overlayOpacityChanged();
    }
}

void DisplayBrightness::setStatus(const QString &text)
{
    if (m_statusText == text)
        return;
    m_statusText = text;
    emit statusTextChanged();
}

#ifdef Q_OS_WIN
namespace {

bool setWmiBrightness(int percent)
{
    HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    const bool needUninit = SUCCEEDED(hr);
    if (hr == RPC_E_CHANGED_MODE)
        hr = S_OK;
    if (FAILED(hr))
        return false;

    bool ok = false;
    IWbemLocator *locator = nullptr;
    IWbemServices *services = nullptr;
    IEnumWbemClassObject *enumerator = nullptr;

    do {
        hr = CoCreateInstance(CLSID_WbemLocator, nullptr, CLSCTX_INPROC_SERVER,
                              IID_IWbemLocator, reinterpret_cast<void **>(&locator));
        if (FAILED(hr) || !locator)
            break;

        hr = locator->ConnectServer(_bstr_t(L"ROOT\\WMI"), nullptr, nullptr, nullptr,
                                    0, nullptr, nullptr, &services);
        if (FAILED(hr) || !services)
            break;

        hr = CoSetProxyBlanket(services, RPC_C_AUTHN_WINNT, RPC_C_AUTHZ_NONE, nullptr,
                               RPC_C_AUTHN_LEVEL_CALL, RPC_C_IMP_LEVEL_IMPERSONATE,
                               nullptr, EOAC_NONE);
        if (FAILED(hr))
            break;

        hr = services->CreateInstanceEnum(_bstr_t(L"WmiMonitorBrightnessMethods"),
                                          WBEM_FLAG_FORWARD_ONLY | WBEM_FLAG_RETURN_IMMEDIATELY,
                                          nullptr, &enumerator);
        if (FAILED(hr) || !enumerator)
            break;

        IWbemClassObject *methodClass = nullptr;
        hr = services->GetObject(_bstr_t(L"WmiMonitorBrightnessMethods"), 0, nullptr,
                                 &methodClass, nullptr);
        if (FAILED(hr) || !methodClass)
            break;

        IWbemClassObject *inParamsDef = nullptr;
        hr = methodClass->GetMethod(L"WmiSetBrightness", 0, &inParamsDef, nullptr);
        methodClass->Release();
        if (FAILED(hr) || !inParamsDef)
            break;

        while (true) {
            IWbemClassObject *inst = nullptr;
            ULONG returned = 0;
            hr = enumerator->Next(WBEM_INFINITE, 1, &inst, &returned);
            if (FAILED(hr) || returned == 0 || !inst)
                break;

            VARIANT path;
            VariantInit(&path);
            if (FAILED(inst->Get(L"__PATH", 0, &path, nullptr, nullptr))) {
                inst->Release();
                continue;
            }

            IWbemClassObject *inParams = nullptr;
            if (FAILED(inParamsDef->SpawnInstance(0, &inParams)) || !inParams) {
                VariantClear(&path);
                inst->Release();
                continue;
            }

            VARIANT timeout;
            VARIANT brightness;
            VariantInit(&timeout);
            VariantInit(&brightness);
            timeout.vt = VT_UI1;
            timeout.bVal = 1;
            brightness.vt = VT_UI1;
            brightness.bVal = static_cast<BYTE>(qBound(0, percent, 100));
            inParams->Put(L"Timeout", 0, &timeout, 0);
            inParams->Put(L"Brightness", 0, &brightness, 0);

            IWbemClassObject *outParams = nullptr;
            const HRESULT execHr = services->ExecMethod(path.bstrVal, _bstr_t(L"WmiSetBrightness"),
                                                        0, nullptr, inParams, &outParams, nullptr);
            if (SUCCEEDED(execHr))
                ok = true;

            if (outParams)
                outParams->Release();
            VariantClear(&timeout);
            VariantClear(&brightness);
            inParams->Release();
            VariantClear(&path);
            inst->Release();
            if (ok)
                break;
        }

        inParamsDef->Release();
    } while (false);

    if (enumerator)
        enumerator->Release();
    if (services)
        services->Release();
    if (locator)
        locator->Release();
    if (needUninit)
        CoUninitialize();
    return ok;
}

HWND primaryWindowHandle()
{
    const auto windows = QGuiApplication::allWindows();
    for (QWindow *window : windows) {
        if (!window || !window->isVisible())
            continue;
        const WId wid = window->winId();
        if (wid)
            return reinterpret_cast<HWND>(wid);
    }
    return nullptr;
}

bool setDdcBrightness(int percent)
{
    HWND hwnd = primaryWindowHandle();
    if (!hwnd)
        hwnd = GetDesktopWindow();

    HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTOPRIMARY);
    if (!monitor)
        return false;

    DWORD count = 0;
    if (!GetNumberOfPhysicalMonitorsFromHMONITOR(monitor, &count) || count == 0)
        return false;

    PHYSICAL_MONITOR *physical = new (std::nothrow) PHYSICAL_MONITOR[count];
    if (!physical)
        return false;

    bool ok = false;
    if (GetPhysicalMonitorsFromHMONITOR(monitor, count, physical)) {
        for (DWORD i = 0; i < count; ++i) {
            DWORD minB = 0, curB = 0, maxB = 0;
            if (!GetMonitorBrightness(physical[i].hPhysicalMonitor, &minB, &curB, &maxB)
                || maxB <= minB) {
                continue;
            }
            const DWORD target = minB + DWORD(qRound((maxB - minB) * (percent / 100.0)));
            if (SetMonitorBrightness(physical[i].hPhysicalMonitor, target))
                ok = true;
        }
        DestroyPhysicalMonitors(count, physical);
    }

    delete[] physical;
    return ok;
}

} // namespace
#elif defined(Q_OS_LINUX)
namespace {

bool setLinuxBacklightBrightness(int percent)
{
    QDir root(QStringLiteral("/sys/class/backlight"));
    if (!root.exists())
        return false;

    QStringList entries = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    if (entries.isEmpty())
        return false;

    // Ưu tiên intel_backlight trên phần cứng Intel HD 620
    const int intelIdx = entries.indexOf(QStringLiteral("intel_backlight"));
    if (intelIdx > 0)
        entries.move(intelIdx, 0);

    for (const QString &name : entries) {
        const QString base = root.filePath(name);
        QFile maxFile(base + QStringLiteral("/max_brightness"));
        if (!maxFile.open(QIODevice::ReadOnly))
            continue;
        bool okMax = false;
        const int maxVal = QString::fromLatin1(maxFile.readAll()).trimmed().toInt(&okMax);
        maxFile.close();
        if (!okMax || maxVal <= 0)
            continue;

        const int target = qBound(1, qRound(maxVal * (qBound(5, percent, 100) / 100.0)), maxVal);
        QFile curFile(base + QStringLiteral("/brightness"));
        if (curFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            const QByteArray payload = QByteArray::number(target);
            const bool wrote = curFile.write(payload) == payload.size();
            curFile.close();
            if (wrote)
                return true;
        }
    }
    return false;
}

} // namespace
#endif // Q_OS_WIN / Q_OS_LINUX

bool DisplayBrightness::tryApplyHardware(int value)
{
#ifdef Q_OS_WIN
    if (setWmiBrightness(value))
        return true;
    if (setDdcBrightness(value))
        return true;
#elif defined(Q_OS_LINUX)
    if (setLinuxBacklightBrightness(value))
        return true;
#else
    Q_UNUSED(value);
#endif
    return false;
}
