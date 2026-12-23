pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtCore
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
    visible: true

    title: qsTr("EBoat HMI")
    color: Theme.background

    Settings {
        id: displaySettings
        category: "display"
        property bool useKnots: false
        property int brightness: 100
    }

    Connections {
        target: Theme
        function onUseKnotsChanged() { displaySettings.useKnots = Theme.useKnots }
    }

    Connections {
        target: DisplayBrightness
        function onLevelChanged() { displaySettings.brightness = DisplayBrightness.level }
    }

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
            window.requestActivate()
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
        // Shell kiosk thay Explorer → không có desktop; mở Explorer trước khi
        // chuyển cửa sổ để kỹ thuật viên không thấy màn hình đen.
        AppMode.ensureDesktopShell()
        window.windowedMode = true
        maintenanceOverlay.pingActivity()
    }

    // Return from windowed mode to kiosk fullscreen and end the session.
    function leaveWindowedMode() {
        window.windowedMode = false
        maintenanceOverlay.forceClose()
        // Trả Shell về EBoat cho boot sau; Explorer có thể còn chạy phía sau.
        AppMode.restoreKioskShell()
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
    Component.onCompleted: {
        Theme.useKnots = displaySettings.useKnots
        DisplayBrightness.level = displaySettings.brightness
        applyWindowMode()
        window.requestActivate()
    }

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

    // Development shortcuts for fast testing and automated QA
    Shortcut { sequence: "1"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 0 }
    Shortcut { sequence: "2"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 1 }
    Shortcut { sequence: "3"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 2 }
    Shortcut { sequence: "4"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 3 }
    Shortcut { sequence: "5"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 4 }
    Shortcut { sequence: "6"; enabled: AppMode.developmentMode; onActivated: window.currentPage = 5 }
    Shortcut { sequence: "M"; enabled: AppMode.developmentMode; onActivated: maintenanceOverlay.requestUnlock() }

    property int currentPage: {
        // Tham số dòng lệnh --page=N (0..5) để kiểm thử nhanh từng trang
        const args = Qt.application.arguments
        for (let i = 0; i < args.length; ++i) {
            if (args[i].indexOf("--page=") === 0) {
                const n = parseInt(args[i].substring(7))
                if (n >= 0 && n <= 5)
                    return n
            }
        }
        return 0
    }

    readonly property var pageTitles: [
        qsTr("TRANG CHỦ"),
        qsTr("BẢN ĐỒ"),
        qsTr("NĂNG LƯỢNG"),
        qsTr("CẢNH BÁO"),
        qsTr("TIỆN ÍCH"),
        qsTr("CÀI ĐẶT")
    ]

    readonly property var pageIcons: ["home", "map", "battery", "warning", "layers", "settings"]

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

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ── 1. GLOBAL STATUS BAR (Full width at top) ───────────────────────
            Rectangle {
                id: statusBar
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.statusBarHeight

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
                            color: "#F4FAFF"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontTitle
                            font.bold: true
                            font.letterSpacing: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // Link states and clock share one right aligned row so that they
                // can never collide with the wordmark on the left.
                Row {
                    spacing: 20
                    height: parent.height
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacing + 4
                    anchors.verticalCenter: parent.verticalCenter

                    // Bộ điều khiển — icon gạch chéo + đỏ khi mất CAN
                    ConnectionStatus {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName:  "can"
                        valueText: qsTr("BĐK")
                        level:     Telemetry.canConnected ? "normal" : "danger"
                    }

                    // Màn hình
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

                    // Mạng mạch trung tâm (SIM/Wi‑Fi trên board)
                    ConnectionStatus {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName:    "signal"
                        valueText:   qsTr("NET TT")
                        signalLevel: Telemetry.boardNetworkSignalLevel
                        level: Telemetry.boardNetworkSignalLevel === 0 ? "danger"
                             : Telemetry.boardNetworkSignalLevel === 1 ? "warning"
                             :                                           "normal"
                    }

                    // Internet màn hình — vạch theo cường độ Wi‑Fi thật (0–4)
                    ConnectionStatus {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName:    "wifi"
                        valueText:   qsTr("NET MH")
                        signalLevel: Telemetry.panelNetworkSignalLevel
                        level: Telemetry.panelNetworkSignalLevel === 0 ? "danger"
                             : Telemetry.panelNetworkSignalLevel === 1 ? "warning"
                             :                                           "normal"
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
                            color: "#F4FAFF"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontBody
                            font.bold: true
                        }

                        Text {
                            anchors.right: parent.right
                            text: window.dateText
                            color: "#9CB2C2"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            // ── 2. ROWLAYOUT (Vùng nội dung giữa) ──────────────────────────────
            RowLayout {
                id: mainWorkspace
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Cột trái giữ nguyên kích thước trên mọi trang (kể cả Giải trí)
                readonly property int sidebarWidth: Math.min(380, Math.max(286, Math.round(designArea.width * 0.285)))

                // ── A. OPERATIONAL SIDEBAR (28-30% left, permanently visible) ──
                OperationalSidebar {
                    id: operationalSidebar
                    Layout.preferredWidth: mainWorkspace.sidebarWidth
                    Layout.minimumWidth: 280
                    Layout.maximumWidth: 380
                    Layout.fillHeight: true
                    // Giữ đầy đủ thông tin vận hành trên mọi trang (kể cả Giải trí)
                    compactEssentialsOnly: false
                    z: 10
                }

                // ── B. INFOTAINMENT AREA (70-72% right) ────────────────────────
                Item {
                    id: infotainmentArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    // Nền đồng bộ sidebar — tránh khe đen giữa page / banner / map
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.sidebarTop }
                            GradientStop { position: 0.55; color: Theme.sidebarMid }
                            GradientStop { position: 1.0; color: Theme.sidebarBottom }
                        }
                    }

                    // Alarm strip — nổi trên nội dung (không resize WebEngine mỗi khung)
                    AlarmBanner {
                        id: banner
                        alarms: Telemetry.activeAlarms
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        z: 30
                        onTapped: window.currentPage = 3
                    }

                    // Hướng dẫn thao tác khởi động (Nấc 1 / Nấc 2 / khóa an toàn) — khác dải cảnh báo lỗi
                    Item {
                        id: guideBanner

                        readonly property bool active: Telemetry.operatorGuideTone !== "none"
                                                       && Telemetry.operatorGuideText.length > 0
                        readonly property bool isWarn: Telemetry.operatorGuideTone === "warning"
                        readonly property color tone: isWarn ? Theme.warning : Theme.cyan

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: banner.active ? banner.bottom : parent.top
                        anchors.margins: 8
                        anchors.topMargin: banner.active ? 6 : 8
                        height: active ? 36 : 0
                        visible: active
                        z: 29

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: guideBanner.isWarn ? Qt.rgba(0.36, 0.21, 0.03, 0.94)
                                                      : Qt.rgba(0.04, 0.22, 0.30, 0.94)
                            border.width: 1
                            border.color: Theme.alpha(guideBanner.tone, 0.65)
                            clip: true

                            Rectangle {
                                width: 3
                                radius: 1.5
                                color: guideBanner.tone
                                anchors.left: parent.left
                                anchors.leftMargin: 1
                                anchors.top: parent.top
                                anchors.topMargin: 4
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                            }
                        }

                        HmiIcon {
                            id: guideIcon
                            name: "lock"
                            tint: guideBanner.tone
                            width: 16
                            height: 16
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            id: guideTag
                            text: Telemetry.operatorGuideTitle
                            color: guideBanner.tone
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 1.2
                            font.family: Theme.fontFamily
                            anchors.left: guideIcon.right
                            anchors.leftMargin: 7
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: Telemetry.operatorGuideText
                            color: Theme.textPrimary
                            font.pixelSize: 14
                            font.bold: true
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                            anchors.left: guideTag.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // Page stack: luôn chừa chỗ cho banner cảnh báo để không che thanh công cụ
                    Item {
                        id: contentStack
                        anchors.fill: parent
                        anchors.topMargin: (banner.active ? (banner.height + 8) : 0)
                                           + (guideBanner.active ? (guideBanner.height + (banner.active ? 6 : 8)) : 0)
                        clip: true

                        // 0: TRANG CHỦ
                        // Dùng WebGL 3D (WebEngine) — không dùng opacity < 1 để tránh treo khung đen
                        HomePage {
                            anchors.fill: parent
                            visible: window.currentPage === 0
                            enabled: window.currentPage === 0
                            onOpenMapRequested: window.currentPage = 1
                            onOpenEnergyRequested: window.currentPage = 2
                            onOpenAlarmsRequested: window.currentPage = 3
                            onOpenYouTubeRequested: window.currentPage = 4
                        }

                        // 1: BẢN ĐỒ
                        MapPage {
                            anchors.fill: parent
                            opacity: window.currentPage === 1 ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        }

                        // 2: NĂNG LƯỢNG
                        EnergyPage {
                            anchors.fill: parent
                            opacity: window.currentPage === 2 ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        }

                        // 3: CẢNH BÁO
                        AlarmPage {
                            anchors.fill: parent
                            opacity: window.currentPage === 3 ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        }

                        // 4: YOUTUBE / GIẢI TRÍ
                        // Không dùng opacity/Behavior — Qt WebEngine treo khung đen khi tổ tiên opacity < 1
                        EntertainmentPage {
                            anchors.fill: parent
                            visible: window.currentPage === 4
                            enabled: window.currentPage === 4
                            onReturnHomeRequested: window.currentPage = 0
                        }

                        // 5: CÀI ĐẶT
                        SettingsPage {
                            anchors.fill: parent
                            opacity: window.currentPage === 5 ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        }
                    }
                }
            }

            // ── 3. GLOBAL BOTTOM NAVIGATION (Full width across window) ─────────
            Rectangle {
                id: globalBottomNav
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.navBarHeight
                color: Theme.surface
                z: 10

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
                        Math.floor((globalBottomNav.width - 2 * Theme.spacing - (window.pageTitles.length - 1) * spacing) / window.pageTitles.length)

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

        // Làm mờ phần mềm khi panel không hỗ trợ WMI/DDC brightness
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: DisplayBrightness.overlayOpacity
            visible: opacity > 0.001
            z: 1000
            enabled: false
        }
    }
}
