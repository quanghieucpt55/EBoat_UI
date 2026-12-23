pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtWebEngine
import EBoatHMI

/*!
    Trình duyệt web trong vùng Giải trí.
    Hàng đợi URL + cờ navigating rõ ràng — không để khung đen trống vô hạn.
*/
Item {
    id: root

    signal entertainmentHomeRequested()
    signal closeRequested()

    property bool isFullScreen: false
    property bool pageReady: false
    property bool browsingPaused: false
    property bool backgroundPlaying: false
    property bool loadFailed: false
    property bool hasContent: false
    property bool engineReady: false
    property bool navigating: false
    property bool loadStartedSeen: false
    property bool warming: false
    property int watchdogExtensions: 0
    property int displayProgress: 0
    property string statusMessage: ""
    property string queuedUrl: ""
    property url currentUrl: ""

    /*! GPS thuyền (Modbus) — WebEngine không có GPS Windows, bơm vào navigator.geolocation. */
    property real boatLatitude: 0
    property real boatLongitude: 0
    property bool boatGpsValid: false

    readonly property bool onYouTube: /^https?:\/\/([^\/?#]*\.)?(youtube\.com|youtu\.be)([\/?#:]|$)/i
                                      .test(currentUrl.toString())

    readonly property string boatGeoHookJs:
        "(function(){try{"
        + "if(window.__eboatGeoHooked)return;"
        + "window.__eboatGeoHooked=true;"
        + "window.__eboatGeo=window.__eboatGeo||{lat:0,lon:0,valid:false};"
        + "function fix(){var g=window.__eboatGeo;return{"
        + "coords:{latitude:+g.lat||0,longitude:+g.lon||0,accuracy:g.valid?12:9999,"
        + "altitude:null,altitudeAccuracy:null,heading:null,speed:null},"
        + "timestamp:Date.now()};}"
        + "var W={};var n=1;"
        + "if(!navigator.geolocation)navigator.geolocation={};"
        + "navigator.geolocation.getCurrentPosition=function(ok,err){"
        + "var g=window.__eboatGeo;if(!g||!g.valid){if(err)err({code:2,message:'Boat GPS unavailable'});return;}"
        + "if(ok)setTimeout(function(){ok(fix());},0);};"
        + "navigator.geolocation.watchPosition=function(ok,err){"
        + "var id=n++;W[id]=setInterval(function(){var g=window.__eboatGeo;"
        + "if(g&&g.valid&&ok)ok(fix());},1500);"
        + "var g=window.__eboatGeo;if(g&&g.valid&&ok)setTimeout(function(){ok(fix());},0);"
        + "return id;};"
        + "navigator.geolocation.clearWatch=function(id){if(W[id]){clearInterval(W[id]);delete W[id];}};"
        + "}catch(e){}})();"

    function boatGeoUpdateJs() {
        return "window.__eboatGeo={lat:" + Number(boatLatitude).toFixed(7)
                + ",lon:" + Number(boatLongitude).toFixed(7)
                + ",valid:" + (boatGpsValid ? "true" : "false") + "};"
    }

    function pushBoatGeo() {
        if (!webView || !engineReady)
            return
        try {
            webView.runJavaScript(boatGeoUpdateJs() + boatGeoHookJs)
        } catch (e) {
        }
    }

    onBoatLatitudeChanged: pushBoatGeo()
    onBoatLongitudeChanged: pushBoatGeo()
    onBoatGpsValidChanged: pushBoatGeo()

    // Che spinner CSS của YouTube/Web (hay bị nét đôi) trong lúc Chromium còn loading
    readonly property bool showLoadingUi: !warming && !browsingPaused && !loadFailed
                                         && ((navigating && !pageReady) || webView.loading)

    // Spinner Polymer của YouTube ghép từ hai nửa vòng; trên WebEngine hay lệch thành hai bán nguyệt đè nhau
    readonly property string hideWebSpinnerJs:
        "(function(){try{"
        + "var id='eboat-hide-web-spinner';"
        + "var css='tp-yt-paper-spinner,tp-yt-paper-spinner-lite,paper-spinner,paper-spinner-lite,"
        + "yt-spinner,ytm-spinner,ytd-spinner,.spinner-container,#spinner-container,"
        + ".ytp-spinner,#spinner,.circle-container{display:none!important}';"
        // Khung web ~720 px: YouTube desktop bóp ô tìm kiếm còn ~190 px — bỏ mic/bàn phím ảo,
        // thu nút Đăng nhập thành icon để ô tìm kiếm giãn hết phần giữa
        + "if(/(^|\\.)youtube\\.com$/.test(location.hostname)){css+="
        + "'ytd-masthead #voice-search-button,ytd-masthead ytd-text-input-assistant,"
        + "ytd-masthead #country-code{display:none!important}"
        + "ytd-masthead #center{flex:1 1 auto!important;min-width:0!important;margin:0 12px!important}"
        + "ytd-masthead #center yt-searchbox{flex:1 1 auto!important;max-width:none!important;margin:0!important}"
        + "ytd-masthead #end{min-width:0!important}"
        + "ytd-masthead #end ytd-button-renderer [class*=ButtonTextContent]{display:none!important}"
        + "ytd-masthead #end ytd-button-renderer [class*=IconLeading]{margin:0!important}"
        + "ytd-masthead #end ytd-button-renderer a{padding:0 8px!important}';}"
        + "function add(){if(document.getElementById(id))return true;"
        + "var p=document.head||document.documentElement;if(!p)return false;"
        + "var s=document.createElement('style');s.id=id;s.textContent=css;p.appendChild(s);return true;}"
        + "if(!add()){new MutationObserver(function(m,o){if(add())o.disconnect();})"
        + ".observe(document,{childList:true,subtree:true});}"
        + "document.addEventListener('DOMContentLoaded',add);"
        + "}catch(e){}})();"

    // Qt 6 WebEngine LifecycleState — gán số tránh enum undefined trong Loader/Component
    readonly property int lifeActive: 0
    readonly property int lifeFrozen: 1

    function setLifecycle(active) {
        if (!webView)
            return
        try {
            webView.lifecycleState = active ? root.lifeActive : root.lifeFrozen
        } catch (e) {
            // Một số bản build không expose lifecycleState — bỏ qua
        }
    }

    function navigateTo(urlString) {
        const u = (urlString || "").toString().trim()
        if (u.length === 0)
            return
        warming = false
        queuedUrl = u
        loadFailed = false
        pageReady = false
        hasContent = false
        loadStartedSeen = false
        watchdogExtensions = 0
        navigating = true
        displayProgress = 0
        statusMessage = ""
        browsingPaused = false
        webView.visible = true
        setLifecycle(true)
        softRetry.stop()
        geometryWait.stop()
        if (width >= 40 && height >= 40)
            flushNavigate.restart()
        else
            geometryWait.restart()
        loadWatchdog.restart()
    }

    /*! Khởi tạo Chromium nền (about:blank) rồi Frozen — gọi khi preload trên hub. */
    function warmEngine() {
        if (queuedUrl.length > 0 || navigating)
            return
        if (hasContent && !loadFailed) {
            pauseBrowsing()
            return
        }
        warming = true
        loadFailed = false
        pageReady = false
        loadStartedSeen = false
        navigating = false
        browsingPaused = false
        webView.visible = true
        setLifecycle(true)
        softRetry.stop()
        loadWatchdog.stop()
        flushNavigate.stop()
        webView.url = "about:blank"
        warmFreeze.restart()
    }

    function pauseBrowsing() {
        warming = false
        browsingPaused = true
        navigating = false
        loadWatchdog.stop()
        softRetry.stop()
        flushNavigate.stop()
        geometryWait.stop()
        warmFreeze.stop()
        // Frozen dừng cả JS lẫn media — giữ Active khi trang đang phát âm thanh để nhạc chạy nền
        if (webView.recentlyAudible && hasContent && !loadFailed) {
            backgroundPlaying = true
            backgroundFreeze.stop()
            return
        }
        backgroundPlaying = false
        setLifecycle(false)
    }

    function resumeBrowsing() {
        warming = false
        browsingPaused = false
        backgroundPlaying = false
        backgroundFreeze.stop()
        webView.visible = true
        setLifecycle(true)
        if (queuedUrl.length > 0) {
            navigating = true
            pageReady = false
            loadFailed = false
            flushNavigate.restart()
            loadWatchdog.restart()
        } else if (hasContent && !loadFailed) {
            pageReady = true
            navigating = false
            softRetry.stop()
        }
    }

    function retryLoad() {
        const u = queuedUrl.length > 0 ? queuedUrl : currentUrl.toString()
        if (u.length === 0)
            return
        navigateTo(u)
    }

    function applyUrl(u) {
        root.currentUrl = u
        root.pageReady = false
        root.loadFailed = false
        if (webView.url.toString() === u) {
            // Không reload nếu đang tải — tránh spike CPU
            if (webView.loading)
                return
            webView.reload()
        } else {
            webView.url = u
        }
    }

    // Nhạc nền im lặng đủ lâu (hết bài, người dùng tạm dừng) mới Frozen để tiết kiệm CPU
    Timer {
        id: backgroundFreeze
        interval: 20000
        repeat: false
        onTriggered: {
            if (!root.browsingPaused || webView.recentlyAudible)
                return
            root.backgroundPlaying = false
            root.setLifecycle(false)
        }
    }

    Timer {
        id: warmFreeze
        interval: 800
        repeat: false
        onTriggered: {
            if (!root.warming)
                return
            root.warming = false
            root.pauseBrowsing()
        }
    }

    Timer {
        id: geometryWait
        interval: 50
        repeat: true
        property int ticks: 0
        onTriggered: {
            ticks++
            if ((root.width >= 40 && root.height >= 40) || ticks > 40) {
                stop()
                ticks = 0
                if (!root.browsingPaused && root.queuedUrl.length > 0)
                    flushNavigate.restart()
            }
        }
        onRunningChanged: if (running) ticks = 0
    }

    Timer {
        id: flushNavigate
        interval: 30
        repeat: false
        onTriggered: {
            if (root.browsingPaused || root.queuedUrl.length === 0 || root.warming)
                return
            root.applyUrl(root.queuedUrl)
            // Chỉ softRetry nếu chưa thấy LoadStarted
            if (!root.loadStartedSeen)
                softRetry.restart()
        }
    }

    Timer {
        id: softRetry
        interval: 3000
        repeat: false
        onTriggered: {
            if (root.browsingPaused || root.loadFailed || root.pageReady || root.warming)
                return
            if (root.loadStartedSeen)
                return
            if (webView.loading)
                return
            if (root.queuedUrl.length === 0)
                return
            root.applyUrl(root.queuedUrl)
        }
    }

    Timer {
        id: engineReadyTimer
        interval: 80
        running: true
        repeat: false
        onTriggered: {
            root.engineReady = true
            if (root.queuedUrl.length > 0 && !root.browsingPaused && !root.warming)
                flushNavigate.restart()
        }
    }

    // Throttle % tiến độ — tránh rebuild chrome mỗi frame Chromium
    Timer {
        id: progressThrottle
        interval: 250
        repeat: true
        running: webView.loading && !root.browsingPaused
        onTriggered: root.displayProgress = webView.loadProgress
        onRunningChanged: {
            if (running)
                root.displayProgress = webView.loadProgress
            else if (!webView.loading && root.pageReady)
                root.displayProgress = 100
        }
    }

    Timer {
        id: loadWatchdog
        interval: 28000
        repeat: false
        onTriggered: {
            if (root.pageReady || root.loadFailed || root.browsingPaused || root.warming)
                return
            if (webView.loading && webView.loadProgress > 0 && root.watchdogExtensions < 1) {
                root.watchdogExtensions++
                loadWatchdog.interval = 15000
                loadWatchdog.restart()
                loadWatchdog.interval = 28000
                return
            }
            if (webView.loading)
                webView.stop()
            root.loadFailed = true
            root.navigating = false
            root.pageReady = false
            root.statusMessage = qsTr("Tải trang quá lâu hoặc mất mạng. Nhấn Thử lại.")
        }
    }

    component ChromeIconButton: Item {
        id: chromeBtn
        property string iconName: ""
        property bool buttonEnabled: true
        property color iconTint: Theme.textPrimary
        signal triggered()

        width: 40
        height: 36
        opacity: buttonEnabled ? 1.0 : 0.35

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
            tint: chromeBtn.buttonEnabled ? chromeBtn.iconTint : Theme.textSecondary
            width: 22
            height: 22
            strokeWidth: 2.2
        }

        MouseArea {
            id: touch
            anchors.fill: parent
            hoverEnabled: true
            enabled: chromeBtn.buttonEnabled
            onClicked: chromeBtn.triggered()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.backgroundPrimary
    }

    WebEngineProfile {
        id: browserProfile
        storageName: "EBoatHMI_Entertainment"
        // Cache đĩa + phiên bền — YouTube/Chrome nhúng mượt hơn offTheRecord+Memory
        offTheRecord: false
        httpCacheType: WebEngineProfile.DiskHttpCache
        httpCacheMaximumSize: 128 * 1024 * 1024
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
        httpUserAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        httpAcceptLanguage: "vi-VN,vi;q=0.9,en;q=0.6"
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
                buttonEnabled: webView.canGoBack
                onTriggered: webView.goBack()
            }
            ChromeIconButton {
                iconName: "arrowRight"
                buttonEnabled: webView.canGoForward
                onTriggered: webView.goForward()
            }
            ChromeIconButton {
                iconName: webView.loading ? "close" : "refresh"
                iconTint: Theme.cyan
                onTriggered: {
                    if (webView.loading) {
                        webView.stop()
                        softRetry.stop()
                        loadWatchdog.stop()
                        root.loadFailed = true
                        root.navigating = false
                        root.statusMessage = qsTr("Đã dừng tải.")
                    } else {
                        root.retryLoad()
                    }
                }
            }
            ChromeIconButton {
                iconName: "entertainment"
                iconTint: Theme.cyan
                onTriggered: root.entertainmentHomeRequested()
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 0
            width: Math.min(parent.width - 220, 360)

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !root.onYouTube
                text: qsTr("TRÌNH DUYỆT")
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMicro
                font.bold: true
                font.letterSpacing: 0.8
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (root.loadFailed)
                        return qsTr("Lỗi tải trang")
                    if (webView.loading)
                        return qsTr("Đang tải… %1%").arg(root.displayProgress)
                    if (root.navigating)
                        return qsTr("Đang kết nối…")
                    if (webView.title.length > 0) {
                        if (!root.onYouTube)
                            return webView.title
                        const t = webView.title.replace(/\s+-\s+YouTube$/, "").trim()
                        return t.length > 0 ? t : "YouTube"
                    }
                    if (root.currentUrl.toString().length > 0)
                        return root.currentUrl.toString()
                    return qsTr("Chờ kết nối…")
                }
                color: root.onYouTube ? Theme.textPrimary : Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: root.onYouTube ? Theme.fontMicro : Theme.fontNano
                font.bold: root.onYouTube
                elide: root.onYouTube ? Text.ElideRight : Text.ElideMiddle
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            ChromeIconButton {
                iconName: "keyboard"
                iconTint: Theme.cyan
                onTriggered: AppMode.openVirtualKeyboard()
            }

            Rectangle {
                width: 88
                height: 34
                radius: Theme.radiusSmall
                color: closeTouch.pressed ? Theme.alpha(Theme.danger, 0.35)
                                          : Theme.alpha(Theme.danger, 0.20)
                border.width: 1
                border.color: Theme.alpha(Theme.danger, 0.70)

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    HmiIcon {
                        name: "close"
                        tint: Theme.danger
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: qsTr("THOÁT")
                        color: "#FFA8A8"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMicro
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: closeTouch
                    anchors.fill: parent
                    onClicked: {
                        if (webView.loading)
                            webView.stop()
                        root.entertainmentHomeRequested()
                    }
                }
            }
        }

        Rectangle {
            height: 2
            color: Theme.cyan
            visible: (webView.loading || root.navigating) && !root.warming
            width: parent.width * Math.max(0.03, webView.loading ? (root.displayProgress / 100.0) : 0.08)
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
        visible: !root.browsingPaused
        backgroundColor: "#0A1824"
        profile: browserProfile

        settings.fullScreenSupportEnabled: true
        settings.javascriptEnabled: true
        settings.pluginsEnabled: true
        settings.playbackRequiresUserGesture: false
        settings.localStorageEnabled: true
        settings.focusOnNavigationEnabled: true
        settings.webGLEnabled: true
        settings.accelerated2dCanvasEnabled: true
        settings.dnsPrefetchEnabled: true
        settings.autoLoadImages: true
        settings.javascriptCanAccessClipboard: false

        Component.onCompleted: {
            try {
                const s = WebEngine.script()
                s.name = "eboat-hide-web-spinner"
                s.sourceCode = root.hideWebSpinnerJs
                s.injectionPoint = WebEngineScript.DocumentCreation
                s.worldId = WebEngineScript.MainWorld
                s.runsOnSubFrames = true
                webView.userScripts.insert(s)
            } catch (e) {
                console.warn("EntertainmentBrowser: không chèn được user script ẩn spinner:", e)
            }
            try {
                const g = WebEngine.script()
                g.name = "eboat-boat-geolocation"
                g.sourceCode = root.boatGeoUpdateJs() + root.boatGeoHookJs
                g.injectionPoint = WebEngineScript.DocumentCreation
                g.worldId = WebEngineScript.MainWorld
                g.runsOnSubFrames = true
                webView.userScripts.insert(g)
            } catch (e) {
                console.warn("EntertainmentBrowser: không chèn được geolocation hook:", e)
            }
            root.engineReady = true
            root.pushBoatGeo()
            if (root.queuedUrl.length > 0 && !root.browsingPaused && !root.warming)
                flushNavigate.restart()
        }

        onPermissionRequested: function(permissionRequest) {
            // Maps / trình duyệt xin định vị — luôn cấp; tọa độ lấy từ GPS thuyền.
            try {
                permissionRequest.grant()
            } catch (e) {
                console.warn("EntertainmentBrowser: grant permission failed:", e)
            }
        }

        onLoadingChanged: function(request) {
            if (root.warming) {
                if (request.status === WebEngineLoadingInfo.LoadSucceededStatus
                        || request.status === WebEngineLoadingInfo.LoadStoppedStatus) {
                    warmFreeze.stop()
                    root.warming = false
                    root.pauseBrowsing()
                }
                return
            }
            if (request.status === WebEngineLoadingInfo.LoadStartedStatus) {
                root.loadStartedSeen = true
                root.pageReady = false
                root.loadFailed = false
                root.navigating = true
                root.statusMessage = ""
                softRetry.stop()
                loadWatchdog.restart()
            } else if (request.status === WebEngineLoadingInfo.LoadSucceededStatus) {
                root.hasContent = true
                root.loadFailed = false
                root.queuedUrl = ""
                softRetry.stop()
                loadWatchdog.stop()
                webView.runJavaScript(root.hideWebSpinnerJs)
                root.pushBoatGeo()
                readyTimer.restart()
            } else if (request.status === WebEngineLoadingInfo.LoadStoppedStatus) {
                if (webView.loadProgress >= 95 && !root.loadFailed) {
                    root.hasContent = true
                    softRetry.stop()
                    loadWatchdog.stop()
                    readyTimer.restart()
                }
            } else if (request.status === WebEngineLoadingInfo.LoadFailedStatus) {
                softRetry.stop()
                loadWatchdog.stop()
                const u = request.url.toString()
                if (u.length === 0 || u === "about:blank")
                    return
                if (request.errorDomain === WebEngineLoadingInfo.HttpStatusCodeDomain
                        && request.errorCode >= 100) {
                    if (webView.loadProgress >= 90)
                        return
                }
                root.loadFailed = true
                root.navigating = false
                const detail = (request.errorString || "").toString()
                root.statusMessage = detail.length > 0
                        ? qsTr("Lỗi: %1").arg(detail)
                        : qsTr("Không tải được trang. Kiểm tra mạng rồi thử lại.")
            }
        }

        onFullScreenRequested: function(request) {
            root.isFullScreen = request.toggleOn
            request.accept()
        }

        onUrlChanged: {
            if (url.toString().length > 0 && url.toString() !== "about:blank")
                root.currentUrl = url
        }

        onRecentlyAudibleChanged: {
            if (!root.backgroundPlaying)
                return
            if (recentlyAudible)
                backgroundFreeze.stop()
            else
                backgroundFreeze.restart()
        }
    }

    Timer {
        id: readyTimer
        interval: 120
        onTriggered: {
            if (!root.loadFailed) {
                root.pageReady = true
                root.navigating = false
            }
        }
    }

    Rectangle {
        id: bootCover
        anchors.top: controlBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: "#071624"
        visible: root.showLoadingUi
        z: 8

        MouseArea { anchors.fill: parent; enabled: bootCover.visible }

        Column {
            anchors.centerIn: parent
            spacing: 16

            LoadingSpinner {
                width: 48
                height: 48
                accent: Theme.cyan
                running: bootCover.visible
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                text: webView.loading
                      ? qsTr("Đang tải… %1%").arg(root.displayProgress)
                      : qsTr("Đang kết nối YouTube / web…")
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
                    width: parent.width * Math.max(0.08, root.displayProgress / 100.0)
                    color: Theme.cyan
                }
            }

            Item { width: 1; height: 8 }

            Rectangle {
                width: cancelRow.width + 28
                height: 38
                radius: Theme.radiusSmall
                color: cancelTouch.pressed ? Theme.alpha(Theme.danger, 0.35) : Theme.alpha(Theme.danger, 0.18)
                border.width: 1
                border.color: Theme.alpha(Theme.danger, 0.6)
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    id: cancelRow
                    spacing: 8
                    anchors.centerIn: parent

                    HmiIcon {
                        name: "close"
                        tint: Theme.danger
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: qsTr("HỦY / VỀ GIẢI TRÍ")
                        color: "#FFA8A8"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMicro
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: cancelTouch
                    anchors.fill: parent
                    onClicked: {
                        if (webView.loading)
                            webView.stop()
                        root.entertainmentHomeRequested()
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.top: controlBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: "#071624"
        visible: root.loadFailed && !root.browsingPaused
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
                text: qsTr("Không tải được nội dung")
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                font.bold: true
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: root.statusMessage.length > 0
                      ? root.statusMessage
                      : qsTr("Kiểm tra kết nối mạng rồi thử lại.")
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
                    onClicked: root.retryLoad()
                }
            }

            Rectangle {
                width: hubRow.width + 32
                height: 40
                radius: Theme.radius
                color: Theme.alpha(Theme.textSecondary, 0.1)
                border.width: 1
                border.color: Theme.alpha(Theme.textSecondary, 0.35)
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    id: hubRow
                    spacing: 8
                    anchors.centerIn: parent
                    HmiIcon {
                        name: "entertainment"
                        tint: Theme.textSecondary
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: qsTr("VỀ GIẢI TRÍ")
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMicro
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.entertainmentHomeRequested()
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
            text: qsTr("THU NHỎ VIDEO")
            color: Theme.cyan
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNano
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
