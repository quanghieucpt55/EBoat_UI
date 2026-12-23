#ifndef APPMODE_H
#define APPMODE_H

#include <QObject>
#include <QString>
#include <QStringList>
#include <QtQmlIntegration>

class QQmlEngine;
class QJSEngine;

/*!
    Single owner of the application presentation mode.

    The mode is decided once, from the command line, and every other part of
    the program reads it from here. Keeping it in one C++ object means there
    is no second opinion anywhere about whether this instance is an operator
    panel or a developer desktop, which matters because the maintenance menu
    uses that answer to decide whether machine power commands are allowed.

    Recognised arguments:
      --kiosk                 operator panel: frameless fullscreen, no exit
      --production, --ypc     aliases of --kiosk, kept for existing scripts
      --development, --dev    force the desktop window even in a kiosk build
      --allow-system-power    permit reboot/shutdown, only honoured in kiosk
*/
class AppMode : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(AppMode)
    QML_SINGLETON

    Q_PROPERTY(bool kioskMode READ kioskMode CONSTANT)
    Q_PROPERTY(bool developmentMode READ developmentMode CONSTANT)
    Q_PROPERTY(bool systemPowerAllowed READ systemPowerAllowed CONSTANT)
    Q_PROPERTY(bool escapeExitAllowed READ escapeExitAllowed CONSTANT)
    Q_PROPERTY(bool titleBarInMaintenance READ titleBarInMaintenance CONSTANT)
    Q_PROPERTY(bool debugBuild READ debugBuild CONSTANT)
    Q_PROPERTY(QString modeName READ modeName CONSTANT)
    Q_PROPERTY(QString buildName READ buildName CONSTANT)
    Q_PROPERTY(QString commandLine READ commandLine CONSTANT)
    Q_PROPERTY(bool webEngineAvailable READ webEngineAvailable CONSTANT)
    Q_PROPERTY(bool multimediaAvailable READ multimediaAvailable CONSTANT)

public:
    static AppMode *instance();
    static AppMode *create(QQmlEngine *engine, QJSEngine *jsEngine);

    bool webEngineAvailable() const {
#ifdef EBOATHMI_HAVE_WEBENGINE
        return true;
#else
        return false;
#endif
    }

    bool multimediaAvailable() const {
#ifdef EBOATHMI_HAVE_MULTIMEDIA
        return true;
#else
        return false;
#endif
    }

    bool kioskMode() const { return m_kioskMode; }
    bool developmentMode() const { return !m_kioskMode; }

    /*! Machine power commands need an explicit opt-in on top of kiosk mode,
        so a development desktop can never actually be shut down from the
        maintenance menu however the QML is edited. */
    bool systemPowerAllowed() const { return m_kioskMode && m_systemPowerOptIn; }

    /*! Escape may only drop out of fullscreen while developing. On a panel
        the single way out is an authenticated maintenance session. */
    bool escapeExitAllowed() const { return !m_kioskMode; }

    /*! Maintenance mode shows the Windows title bar while developing; a
        delivered panel stays frameless so there is nothing to drag. */
    bool titleBarInMaintenance() const { return !m_kioskMode || debugBuild(); }

    bool debugBuild() const;
    QString modeName() const;
    QString buildName() const;
    QString commandLine() const;

    Q_INVOKABLE void openVirtualKeyboard();
    Q_INVOKABLE void hideVirtualKeyboard();

    /*! Khi Winlogon Shell = EBoat (không có Explorer), thoát kiosk ra cửa sổ
        sẽ chỉ thấy nền đen / cửa sổ File Explorer lẻ. Gọi để mở desktop đầy đủ. */
    Q_INVOKABLE void ensureDesktopShell();

    /*! Trả lại Shell = EBoat cho lần khởi động sau (sau khi bảo trì xong). */
    Q_INVOKABLE void restoreKioskShell();

    /*! Arguments to hand to a relaunch, so a restarted panel comes back up
        in the same mode it was running in. */
    QStringList relaunchArguments() const { return m_relaunchArguments; }

private:
    explicit AppMode(QObject *parent = nullptr);

    bool m_kioskMode = false;
    bool m_systemPowerOptIn = false;
    QStringList m_relaunchArguments;
};

#endif // APPMODE_H
