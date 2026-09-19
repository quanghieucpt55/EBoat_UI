pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import EBoatHMI

/*!
    Application shell for the 1024 x 768 YPC operator panel: slim status bar,
    alarm strip, page area and touch navigation bar.

    One set of UI serves both presentations. Which one is active comes from
    the AppMode singleton, never from a local guess:

      development  a normal 1024 x 768 desktop window, closable, with the
                   design size as a resize floor
      kiosk        frameless fullscreen with no way out except an
                   authenticated technician session

    The scene is always laid out in a fixed 1024 x 768 area and scaled to fit
    whatever geometry the window ends up with.
*/
Window {
    id: window

    // Design resolution. Every page is authored against these numbers.
    readonly property int baseWidth: 1024
    readonly property int baseHeight: 768

    /*!
        True while the diagnostic page is shown as an overlay inside the
        fullscreen window. The window mode does NOT change when this is true.
    */
    property bool diagnosticOverlay: false

    /*!
        True while the window has been switched to windowed mode (via the
        "CHUYỂN VỀ CỬA SỔ" menu item). This is the only thing that takes
        a kiosk panel out of fullscreen — the diagnostic overlay does not.
    */
    property bool windowedMode: false

    readonly property bool kioskPresentation: AppMode.kioskMode && !windowedMode

    // Starting geometry; applyWindowMode() takes over once the scene exists.
    width: baseWidth
    height: baseHeight

    title: qsTr("EBoat HMI")
    color: Theme.background

    /*!
        Applies the frame, geometry and resize limits for the current mode.

        Window decoration is platform state rather than a binding: Windows
        ignores a flag change on a window that is already mapped, so every
        switch hides the window, swaps the frame and shows it again.
    */
    function applyWindowMode() {
        if (!AppMode.kioskMode) {
            // ── Development mode ──────────────────────────────────────────
            // Always a normal framed desktop window. No hide/show cycle
            // needed because the frame never changes in this mode.
            window.flags         = Qt.Window
            window.minimumWidth  = window.baseWidth
            window.minimumHeight = window.baseHeight
            window.visibility    = Window.Windowed
            return
        }

        // ── Kiosk mode (fullscreen ↔ windowed transition) ─────────────────
        // On Windows, a flag change is ignored on a visible window.
        // The reliable pattern is:
        //   1. Hide (synchronous property write, OS queues the event)
        //   2. Wait ~150 ms for the OS to process the hide
        //   3. Set new flags + size + visibility in the timer callback
        //
        // Suppress the inactiveSentinel for the whole transition so a brief
        // focus loss during the hide/show does not end the session.
        window.windowTransition = true
        transitionGuard.restart()

        window.minimumWidth  = 0
        window.minimumHeight = 0
        window.visibility    = Window.Hidden

        window._pendingMode  = window.kioskPresentation ? 1 : 2
        modeApplyTimer.restart()
    }

    // Show the diagnostic page as a fullscreen overlay. The window stays
    // in kiosk/fullscreen mode — no window-mode change happens here.
    function showDiagnostic() {
        window.diagnosticOverlay = true
        maintenanceOverlay.pingActivity()
    }

    // Close the diagnostic overlay and return to the normal operator view.
    // Does NOT end the technician session so the menu can be re-opened
    // without re-entering the PIN for the remaining session timeout.
    function hideDiagnostic() {
        window.diagnosticOverlay = false
    }

    // Switch the window from fullscreen/kiosk to a normal 1024×768 desktop
    // window. This is the only action that actually exits fullscreen.
    function enterWindowedMode() {
        window.windowedMode = true
        maintenanceOverlay.pingActivity()
    }

    // Return from windowed mode to kiosk fullscreen and end the session.
    function leaveWindowedMode() {
        window.windowedMode = false
        maintenanceOverlay.forceClose()
        // Back on the operator view the technician starts over: hold the
        // logo again and enter the PIN again.
        Maintenance.endSession()
    }

    property bool windowTransition: false
    // -1 = idle, 1 = pending fullscreen, 2 = pending windowed
    property int  _pendingMode: -1

    Timer {
        id: transitionGuard
        interval: 600
        onTriggered: window.windowTransition = false
    }

    // Deferred mode application — fires after the OS has had time to process
    // the Window.Hidden event so the flag swap takes effect reliably on Windows.
    Timer {
        id: modeApplyTimer
        interval: 150
        onTriggered: {
            if (window._pendingMode === 1) {
                // ── Kiosk fullscreen ────────────────────────────────────────
                window.flags      = Qt.Window | Qt.FramelessWindowHint
                window.visibility = Window.FullScreen
            } else if (window._pendingMode === 2) {
                // ── Windowed (maintenance access) ───────────────────────────
                // Always show the Windows title bar here — that is the only
                // visual signal the technician has that the window is no
                // longer fullscreen and they can access the taskbar.
                window.width  = window.baseWidth
                window.height = window.baseHeight
                window.x      = Math.round((Screen.width  - window.baseWidth)  / 2)
                window.y      = Math.round((Screen.height - window.baseHeight) / 2)
                window.flags          = Qt.Window      // title bar always on
                window.minimumWidth   = window.baseWidth
                window.minimumHeight  = window.baseHeight
                window.visibility     = Window.Windowed
            }
            window._pendingMode = -1
        }
    }

    onKioskPresentationChanged: applyWindowMode()
    Component.onCompleted: applyWindowMode()

    // A window that is no longer in front cannot be trusted to be the one a
    // technician is standing at, so the session and any open dialog go.
    // A short debounce (500 ms) lets the OS finish focus transitions such as
    // a SetForegroundWindow call from the same process without treating them
    // as a real "walked away" event.
    onActiveChanged: {
        if (window.active) {
            inactiveSentinel.stop()
            return
        }
        if (window.windowTransition)
            return
        inactiveSentinel.restart()
    }

    Timer {
        id: inactiveSentinel
        interval: 500
        repeat: false
        onTriggered: {
            if (!window.active) {
                maintenanceOverlay.forceClose()
                Maintenance.endSession()
            }
        }
    }

    // Escape is a development convenience only. On a kiosk panel it does
    // nothing at all: AppMode.escapeExitAllowed is false there.
    Shortcut {
        sequence: "Esc"
        enabled: AppMode.escapeExitAllowed && window.visibility !== Window.Windowed
        onActivated: window.visibility = Window.Windowed
    }

    property int currentPage: 0

    readonly property var pageTitles: [
        qsTr("VẬN HÀNH"),
        qsTr("BẢN ĐỒ"),
        qsTr("NĂNG LƯỢNG"),
        qsTr("CẢNH BÁO"),
        qsTr("CÀI ĐẶT")
    ]

    readonly property var pageIcons: ["gauge", "map", "battery", "warning", "settings"]

    property string timeText: ""
    property string dateText: ""

    function refreshClock() {
        const now = new Date()
        timeText = Qt.formatDateTime(now, "HH:mm:ss")
        dateText = Qt.formatDateTime(now, "dd/MM/yyyy")
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: window.refreshClock()
    }

    // Root layout item fills the full window — no scaling, no letterboxing.
    // DashboardPage was authored at 1024 x 768; its container applies a
    // per-page scale so it still looks correct on larger screens while the
    // four redesigned sub-pages reflow naturally with anchors.fill.
    Item {
        id: designArea

        anchors.fill: parent

        // ------------------------------------------------------ status bar
        Rectangle {
            id: statusBar
            height: Theme.statusBarHeight
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top

            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.panelAlt }
                GradientStop { position: 1.0; color: Theme.surface }
            }

            Rectangle {
                height: 1
                color: Theme.alpha(Theme.accent, 0.20)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
            }

            // The wordmark doubles as the hidden technician entry point.
            // Nothing about it looks different until a finger stays down.
            HoldToUnlockArea {
                id: logoUnlock
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacing - 8
                anchors.verticalCenter: parent.verticalCenter
                width: logoRow.width + 24
                height: 42
                armed: !maintenanceOverlay.busy
                onUnlockRequested: maintenanceOverlay.requestUnlock()

                // Logo + wordmark nằm trong Row, toàn bộ Row là vùng nhấn giữ
                Row {
                    id: logoRow
                    spacing: 10
                    anchors.centerIn: parent

                    Image {
                        id: logoImg
                        source: "qrc:/qt/qml/EBoatHMI/assets/logo/logo.png"
                        fillMode: Image.PreserveAspectFit
                        height: 36
                        width: status === Image.Ready && implicitHeight > 0
                               ? Math.round(implicitWidth * height / implicitHeight)
                               : 72
                        smooth: true
                        mipmap: true
                        asynchronous: false
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: qsTr("Cano Điện")
                        color: Theme.textPrimary
                        font.pixelSize: Theme.fontTitle
                        font.bold: true
                        font.letterSpacing: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Link states and clock share one right aligned row so that they
            // can never collide with the wordmark on the left.
            // height: parent.height ensures children can use anchors.verticalCenter
            // to align themselves with the E-BOAT wordmark on the left side.
            Row {
                spacing: 20
                height: parent.height
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacing + 4
                anchors.verticalCenter: parent.verticalCenter

                // Bộ điều khiển — icon gạch chéo + đỏ khi mất CAN
                ConnectionStatus {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName:  "chip"
                    valueText: qsTr("BĐK")
                    level:     Telemetry.canConnected ? "normal" : "danger"
                }

                // Màn hình HMI — icon gạch chéo + đỏ khi mất tín hiệu
                ConnectionStatus {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName:  "monitor"
                    valueText: qsTr("MH")
                    level:     Telemetry.displayConnected ? "normal" : "danger"
                }

                // GPS
                ConnectionStatus {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName:  "gps"
                    valueText: qsTr("GPS")
                    level:     Telemetry.gpsConnected ? "normal" : "danger"
                }

                // 4G / mạng di động — bars reflect actual signal strength
                ConnectionStatus {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName:    "signal"
                    valueText:   qsTr("4G")
                    signalLevel: Telemetry.networkSignalLevel
                    // 0 bar = no signal (red+cross), 1 bar = weak (orange), 2–4 = ok (green)
                    level: Telemetry.networkSignalLevel === 0 ? "danger"
                         : Telemetry.networkSignalLevel === 1 ? "warning"
                         :                                      "normal"
                }

                // Cảnh báo — warning (cam) khi có alarm, không gạch chéo
                ConnectionStatus {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName:  "warning"
                    valueText: String(Telemetry.alarmCount)
                    level:     Telemetry.alarmCount === 0 ? "normal" : "warning"
                }

                Rectangle {
                    width: 1
                    height: 24
                    color: Theme.alpha(Theme.textSecondary, 0.35)
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    spacing: 0
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.right: parent.right
                        text: window.timeText
                        color: Theme.textPrimary
                        font.pixelSize: Theme.fontBody
                        font.bold: true
                    }

                    Text {
                        anchors.right: parent.right
                        text: window.dateText
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                    }
                }
            }
        }

        // ----------------------------------------------------- alarm strip
        AlarmBanner {
            id: banner
            alarms: Telemetry.activeAlarms
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: statusBar.bottom
            anchors.leftMargin: Theme.spacing
            anchors.rightMargin: Theme.spacing
            anchors.topMargin: active ? 8 : 0
            // Chạm vào banner → chuyển ngay sang trang Cảnh Báo (index 3)
            onTapped: window.currentPage = 3
        }

        // --------------------------------------------------------- content
        // Pages cross fade instead of snapping, which keeps the page change in
        // the same short motion band as the rest of the interface.
        Item {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: banner.bottom
            anchors.bottom: navBar.top
            clip: true

            // DashboardPage is authored for 1024 × (content height).
            // A local scale keeps it pixel-perfect on larger displays while
            // the other four pages fill parent naturally.
            Item {
                anchors.fill: parent
                opacity: window.currentPage === 0 ? 1 : 0
                visible: opacity > 0.01
                clip: true
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                readonly property real dashScale: Math.min(
                    parent.width  / window.baseWidth,
                    parent.height / (window.baseHeight - Theme.statusBarHeight - Theme.navBarHeight))

                DashboardPage {
                    width:  window.baseWidth
                    height: window.baseHeight - Theme.statusBarHeight - Theme.navBarHeight
                    anchors.centerIn: parent
                    scale: parent.dashScale
                    onOpenMapRequested: window.currentPage = 1
                }
            }

            MapPage {
                anchors.fill: parent
                opacity: window.currentPage === 1 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }

            EnergyPage {
                anchors.fill: parent
                opacity: window.currentPage === 2 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }

            AlarmPage {
                anchors.fill: parent
                opacity: window.currentPage === 3 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }

            SettingsPage {
                anchors.fill: parent
                opacity: window.currentPage === 4 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }
        }

        // -------------------------------------------------- navigation bar
        Rectangle {
            id: navBar
            height: Theme.navBarHeight
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            color: Theme.surface

            Rectangle {
                height: 1
                color: Theme.alpha(Theme.textSecondary, 0.20)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
            }

            Row {
                id: navRow
                spacing: 6
                anchors.centerIn: parent

                readonly property int buttonWidth:
                    Math.floor((navBar.width - 2 * Theme.spacing - 4 * spacing) / 5)

                Repeater {
                    model: window.pageTitles

                    NavigationButton {
                        required property int index
                        required property string modelData

                        width: navRow.buttonWidth
                        height: Theme.navButtonHeight
                        text: modelData
                        iconName: window.pageIcons[index]
                        selected: window.currentPage === index
                        onClicked: window.currentPage = index
                    }
                }
            }
        }

        // ------------------------------------------------------ maintenance
        // Covers the operator view completely, so no navigation happens
        // behind the technician's back.
        // The diagnostic page is shown as a fullscreen overlay; it does not
        // change the window mode. The technician can open the menu from here
        // or close the overlay to return to the normal operator view.
        MaintenancePage {
            anchors.fill: parent
            visible: window.diagnosticOverlay
            onMenuRequested: maintenanceOverlay.requestMenu()
            onReturnRequested: window.hideDiagnostic()
            onActivity: maintenanceOverlay.pingActivity()
        }

        MaintenanceOverlay {
            id: maintenanceOverlay
            anchors.fill: parent
            diagnosticActive: window.diagnosticOverlay
            windowedModeActive: window.windowedMode
            onShowDiagnosticRequested: window.showDiagnostic()
            onSwitchToWindowedRequested: window.enterWindowedMode()
            onReturnToOperationRequested: window.leaveWindowedMode()
        }
    }
}
