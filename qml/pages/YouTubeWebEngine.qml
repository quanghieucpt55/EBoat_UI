pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtWebEngine
import EBoatHMI

/*!
    YouTube trong khung Qt HMI — không chỉnh CSS trang web bên trong.

    Tránh lag: debounce tín hiệu mạng mô phỏng, không về about:blank,
    freeze WebEngine khi rời trang, không reload khi resume nếu đã có nội dung.
*/
Item {
    id: root

    signal closeRequested()
    signal returnHomeRequested()

    property bool isFullScreen: false
    property bool pageReady: false
    property bool browsingPaused: false
    property bool loadFailed: false
    property bool hasLoadedOnce: false

    /*! Trạng thái ngoại tuyến đã ổn định (debounce) — tránh tear-down khi mạng sim nháy. */
    property bool offlineStable: !Telemetry.networkConnected

    readonly property bool showOffline: offlineStable || (loadFailed && !webView.loading)
    readonly property url homeUrl: "https://m.youtube.com/?app=m&persist_app=1"

    property url browseUrl: ""

    function pauseBrowsing() {
        browsingPaused = true
        if (webView.loading)
            webView.stop()
        // Freeze GPU/CPU của Chromium khi không xem trang
        webView.lifecycleState = WebEngineView.LifecycleStateFrozen
    }

    function resumeBrowsing() {
        browsingPaused = false
        webView.lifecycleState = WebEngineView.LifecycleStateActive
        syncOfflineFromTelemetry(true)
        if (offlineStable)
            return
        // Chỉ nạp lần đầu hoặc sau lỗi — không reload mỗi lần quay lại trang
        if (!hasLoadedOnce || loadFailed || browseUrl.toString().length === 0)
            root.reloadBrowse()
        else
            pageReady = true
    }

    function reloadBrowse() {
        if (browsingPaused)
            return
        loadFailed = false
        pageReady = false
        webView.lifecycleState = WebEngineView.LifecycleStateActive
        // Gán cùng URL không kích hoạt tải lại — dùng reload khi cần
        if (browseUrl === root.homeUrl) {
            if (webView.url === root.homeUrl)
                webView.reload()
            else
                browseUrl = root.homeUrl
        } else {
            browseUrl = root.homeUrl
        }
    }

    function enterOfflineUi() {
        if (webView.loading)
            webView.stop()
        pageReady = false
        // Giữ URL hiện tại — chỉ ẩn WebView, không about:blank (tránh thrash Chromium)
        webView.lifecycleState = WebEngineView.LifecycleStateFrozen
    }

    function leaveOfflineUi() {
        if (browsingPaused)
            return
        webView.lifecycleState = WebEngineView.LifecycleStateActive
        if (!hasLoadedOnce || loadFailed || browseUrl.toString().length === 0)
            root.reloadBrowse()
        else
            pageReady = true
    }

    function syncOfflineFromTelemetry(immediate) {
        if (immediate) {
            offlineDebounce.stop()
            const next = !Telemetry.networkConnected
            if (next === offlineStable)
                return
            offlineStable = next
            if (next)
                root.enterOfflineUi()
            else
                root.leaveOfflineUi()
            return
        }
        offlineDebounce.restart()
    }

    function forceRetry() {
        browsingPaused = false
        loadFailed = false
        pageReady = false
        // Thử tải dù telemetry còn báo mất mạng (mạng thật có thể vẫn OK)
        offlineStable = false
        offlineDebounce.stop()
        webView.lifecycleState = WebEngineView.LifecycleStateActive
        root.reloadBrowse()
        // Nếu telemetry vẫn mất mạng, debounce sẽ đưa về offline sau khi ổn định
        if (!Telemetry.networkConnected)
            offlineDebounce.restart()
    }

    Component.onCompleted: syncOfflineFromTelemetry(true)

    Connections {
        target: Telemetry
        function onNetworkConnectedChanged() {
            // Debounce 2s — chu kỳ sim mất mạng ~8s nhưng tránh nháy khi tick
            root.syncOfflineFromTelemetry(false)
        }
    }

    Timer {
        id: offlineDebounce
        interval: 2000
        repeat: false
        onTriggered: {
            const next = !Telemetry.networkConnected
            if (next === root.offlineStable)
                return
            root.offlineStable = next
            if (next)
                root.enterOfflineUi()
            else
                root.leaveOfflineUi()
        }
    }

    component ChromeIconButton: Item {
        id: chromeBtn
        property string iconName: ""
        property bool enabled: true
        property color iconTint: Theme.textPrimary
        signal triggered()

        width: 40
        height: 36
        opacity: enabled ? 1.0 : 0.35

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSmall
            color: touch.pressed ? Theme.alpha(Theme.cyan, 0.18)
                                 : (touch.containsMouse ? Theme.alpha(Theme.cyan, 0.08) : "transparent")
            border.width: touch.containsMouse ? 1 : 0
            border.color: Theme.alpha(Theme.cyan, 0.35)
        }

        HmiIcon {
            anchors.centerIn: parent
            name: chromeBtn.iconName
            tint: chromeBtn.enabled ? chromeBtn.iconTint : Theme.textSecondary
            width: 20
            height: 20
        }

        MouseArea {
            id: touch
            anchors.fill: parent
            hoverEnabled: true
            enabled: chromeBtn.enabled
            onClicked: chromeBtn.triggered()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.backgroundPrimary
    }

    Rectangle {
        id: controlBar
        height: root.isFullScreen ? 0 : 48
        visible: !root.isFullScreen
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        color: "#0A1824"
        z: 10

        Rectangle {
            height: 1
            color: Theme.alpha(Theme.cyan, 0.28)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            ChromeIconButton {
                iconName: "arrowLeft"
                enabled: webView.canGoBack && !root.showOffline
                onTriggered: webView.goBack()
            }
            ChromeIconButton {
                iconName: "arrowRight"
                enabled: webView.canGoForward && !root.showOffline
                onTriggered: webView.goForward()
            }
            ChromeIconButton {
                iconName: webView.loading ? "close" : "refresh"
                iconTint: Theme.cyan
                enabled: !root.offlineStable || webView.loading
                onTriggered: {
                    if (webView.loading)
                        webView.stop()
                    else
                        root.forceRetry()
                }
            }
            ChromeIconButton {
                iconName: "home"
                iconTint: Theme.cyan
                onTriggered: root.returnHomeRequested()
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 0

            Row {
                spacing: 8
                anchors.horizontalCenter: parent.horizontalCenter

                HmiIcon {
                    name: "youtube"
                    tint: Theme.red
                    width: 18
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: qsTr("YOUTUBE / GIẢI TRÍ")
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontMicro
                    font.bold: true
                    font.letterSpacing: 0.8
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    if (root.showOffline)
                        return qsTr("Ngoại tuyến")
                    if (webView.loading)
                        return qsTr("Đang tải…")
                    if (webView.title.length > 0)
                        return webView.title
                    return qsTr("Trình duyệt video")
                }
                color: Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNano
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 320)
            }
        }

        ChromeIconButton {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            iconName: "close"
            iconTint: Theme.textSecondary
            onTriggered: root.closeRequested()
        }

        // Không animate width theo từng % — tránh spam NumberAnimation
        Rectangle {
            height: 2
            color: Theme.cyan
            visible: webView.loading && !root.showOffline
            width: parent.width * Math.max(0.03, webView.loadProgress / 100.0)
            anchors.bottom: parent.bottom
            anchors.left: parent.left
        }
    }

    WebEngineView {
        id: webView
        anchors.top: controlBar.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        visible: !root.showOffline && !root.browsingPaused && root.browseUrl.toString().length > 0
        url: root.browseUrl
        backgroundColor: Theme.backgroundPrimary

        profile: WebEngineProfile {
            storageName: "EBoatHMI_YT"
            offTheRecord: true
            httpCacheType: WebEngineProfile.MemoryHttpCache
            httpUserAgent: "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
        }

        settings.fullScreenSupportEnabled: true
        settings.javascriptEnabled: true
        settings.pluginsEnabled: true
        settings.playbackRequiresUserGesture: false
        settings.localStorageEnabled: true
        settings.focusOnNavigationEnabled: true

        onLoadingChanged: function(request) {
            if (root.offlineStable && request.status === WebEngineLoadingInfo.LoadStartedStatus) {
                webView.stop()
                return
            }
            if (request.status === WebEngineLoadingInfo.LoadStartedStatus) {
                root.pageReady = false
                root.loadFailed = false
            } else if (request.status === WebEngineLoadingInfo.LoadSucceededStatus) {
                root.hasLoadedOnce = true
                root.loadFailed = false
                readyTimer.restart()
            } else if (request.status === WebEngineLoadingInfo.LoadStoppedStatus) {
                if (!root.offlineStable)
                    readyTimer.restart()
            } else if (request.status === WebEngineLoadingInfo.LoadFailedStatus) {
                // about:blank / dừng chủ động không coi là lỗi mạng
                const u = request.url.toString()
                if (u.length === 0 || u === "about:blank")
                    return
                root.loadFailed = true
                root.pageReady = true
            }
        }

        onFullScreenRequested: function(request) {
            root.isFullScreen = request.toggleOn
            request.accept()
        }
    }

    Timer {
        id: readyTimer
        interval: 280
        onTriggered: {
            if (!root.showOffline)
                root.pageReady = true
        }
    }

    Rectangle {
        id: bootCover
        anchors.top: controlBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: Theme.backgroundPrimary
        visible: !root.showOffline && !root.browsingPaused
                 && (!root.pageReady || webView.loading)
        z: 8

        Column {
            anchors.centerIn: parent
            spacing: 14

            LoadingSpinner {
                width: 48
                height: 48
                accent: Theme.cyan
                running: bootCover.visible
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                text: webView.loading
                      ? qsTr("Đang tải… %1%").arg(webView.loadProgress)
                      : qsTr("Đang kết nối YouTube…")
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLabel
                font.bold: true
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Rectangle {
                width: 220
                height: 4
                radius: 2
                color: Theme.alpha(Theme.cyan, 0.15)
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    height: parent.height
                    radius: 2
                    width: parent.width * (webView.loadProgress / 100.0)
                    color: Theme.cyan
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: bootCover.visible
        }
    }

    Rectangle {
        id: offlinePanel
        anchors.top: controlBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: Theme.backgroundPrimary
        visible: root.showOffline && !root.browsingPaused
        z: 20

        Column {
            anchors.centerIn: parent
            spacing: 16
            width: Math.min(parent.width - 48, 420)

            Rectangle {
                width: 56
                height: 56
                radius: 28
                color: Theme.alpha(Theme.danger, 0.12)
                border.width: 1
                border.color: Theme.alpha(Theme.danger, 0.45)
                anchors.horizontalCenter: parent.horizontalCenter

                HmiIcon {
                    anchors.centerIn: parent
                    name: "warning"
                    tint: Theme.danger
                    width: 28
                    height: 28
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Không có kết nối Internet")
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                font.bold: true
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Video sẽ tải lại khi mạng màn hình (MH) khả dụng.")
                color: Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMicro
            }

            Rectangle {
                width: retryRow.width + 32
                height: 44
                radius: Theme.radius
                color: touchRetry.pressed ? Theme.alpha(Theme.cyan, 0.22) : Theme.alpha(Theme.cyan, 0.12)
                border.width: 1
                border.color: Theme.alpha(Theme.cyan, 0.55)
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    id: retryRow
                    spacing: 8
                    anchors.centerIn: parent

                    HmiIcon {
                        name: "refresh"
                        tint: Theme.cyan
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: qsTr("THỬ LẠI")
                        color: Theme.cyan
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMicro
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: touchRetry
                    anchors.fill: parent
                    onClicked: root.forceRetry()
                }
            }
        }
    }

    Button {
        visible: root.isFullScreen
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 12
        z: 25
        height: 36
        width: 160
        onClicked: {
            root.isFullScreen = false
            webView.fullScreenCancelled()
        }
        background: Rectangle {
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.background, 0.88)
            border.width: 1
            border.color: Theme.cyan
        }
        contentItem: Text {
            text: qsTr("THOÁT TOÀN MÀN HÌNH")
            color: Theme.cyan
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNano
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
