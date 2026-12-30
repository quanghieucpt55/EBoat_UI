pragma ComponentBehavior: Bound

import QtQuick
import QtWebEngine
import EBoatHMI

/*!
    Sân khấu Cano 3D ETOUR chạy 100% offline trên nền tối đồng bộ HMI:
    - Tự động hoàn toàn chuyển góc camera 3D theo trạng thái hệ thống (VCU):
      + Đứng yên / Chờ (N): góc 3/4 showroom, vuốt xoay tự do 360°.
      + Đang chạy (D / R): camera tự hạ ra phía sau đuôi tàu (hoặc góc lùi R), mở rộng vòng la bàn & vệt sóng.
      + Đang cắm sạc: camera tự zoom vào khoang pin với hiệu ứng xung năng lượng xanh lá + % Pin & ETA.
*/
Item {
    id: root

    property real speedKmh: 0
    property real motorRpm: 0
    property string gearMode: "N"
    property bool motorEnabled: false
    property bool isCharging: false
    property bool chargePlugConnected: false
    property real batterySoc: 0
    property real batteryPowerKw: 0
    property string runtimeText: ""
    property real headingDeg: 0
    property bool contactorOn: false
    property bool hasStartPoint: false
    property real bearingToStartDeg: -1
    property bool stageActive: true

    signal openMapRequested()
    signal openEnergyRequested()

    property bool xrayMode: false
    property bool webReady: false

    // Chuyển chế độ hoàn toàn tự động theo tín hiệu thật từ hệ thống VCU
    readonly property string liveMode: {
        if (isCharging || chargePlugConnected)
            return "charging"
        if ((gearMode === "D" || gearMode === "R")
            && (motorEnabled || speedKmh >= 0.5 || motorRpm >= 30))
            return "driving"
        return "idle"
    }

    readonly property color modeAccent: liveMode === "charging" ? Theme.green
                                      : (liveMode === "driving" && gearMode === "R") ? Theme.warning
                                      : Theme.cyan

    readonly property string modeBadgeText: {
        if (liveMode === "charging")
            return isCharging ? qsTr("ĐANG SẠC PIN") : qsTr("ĐÃ CẮM SẠC")
        if (liveMode === "driving")
            return gearMode === "R" ? qsTr("ĐANG LÙI · SỐ R") : qsTr("ĐANG VẬN HÀNH · SỐ D")
        return contactorOn ? qsTr("SẴN SÀNG · XOAY 360°") : qsTr("CHẾ ĐỘ CHỜ · XOAY 360°")
    }

    readonly property int headingNorm: ((Math.round(headingDeg) % 360) + 360) % 360
    readonly property string headingCardinal: [
        qsTr("BẮC"), qsTr("Đ.BẮC"), qsTr("ĐÔNG"), qsTr("Đ.NAM"),
        qsTr("NAM"), qsTr("T.NAM"), qsTr("TÂY"), qsTr("T.BẮC")
    ][Math.round(headingNorm / 45) % 8]

    function pushState() {
        if (!webReady || !webView)
            return
        const payload = JSON.stringify({
            mode: liveMode,
            speedKmh: speedKmh,
            rpm: motorRpm,
            gear: gearMode,
            headingDeg: headingDeg,
            soc: batterySoc,
            powerKw: batteryPowerKw,
            isCharging: isCharging,
            chargePlug: chargePlugConnected,
            contactorOn: contactorOn,
            hasStart: hasStartPoint,
            bearingToStart: bearingToStartDeg,
            runtimeText: runtimeText,
            xray: xrayMode
        })
        webView.runJavaScript("if(window.updateBoatState)window.updateBoatState(" + payload + ");")
    }

    function syncLifecycle() {
        try {
            webView.lifecycleState = (root.stageActive && root.visible) ? 0 : 1
        } catch (e) {
        }
    }

    Timer {
        id: syncTimer
        interval: 150
        repeat: true
        running: root.webReady && root.stageActive && root.visible
        onTriggered: root.pushState()
    }

    onLiveModeChanged: pushState()
    onGearModeChanged: pushState()
    onXrayModeChanged: pushState()
    onStageActiveChanged: syncLifecycle()
    onVisibleChanged: syncLifecycle()

    // Khung CardFrame nền tối #081824 hòa liền mạch với sân khấu 3D
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: "#081824"
        border.width: 1
        border.color: Theme.alpha(root.modeAccent, 0.38)
        clip: true

        WebEngineView {
            id: webView
            anchors.fill: parent
            anchors.margins: 1
            backgroundColor: "#081824"
            url: "qrc:/qt/qml/EBoatHMI/assets/boat3d/boat_stage.html"

            settings.javascriptEnabled: true
            settings.webGLEnabled: true
            settings.accelerated2dCanvasEnabled: true
            settings.localContentCanAccessFileUrls: true

            onLoadingChanged: function(req) {
                if (req.status === WebEngineView.LoadSucceededStatus) {
                    root.webReady = true
                    root.pushState()
                    root.syncLifecycle()
                }
            }
        }

        // Vạch nhấn màu ngữ cảnh ở mép trên
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 2
            radius: 1
            z: 5
            color: Theme.alpha(root.modeAccent, 0.55)
        }

        // ── Góc trên-trái: trạng thái ngữ cảnh tự động từ VCU ─────────────
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 12
            anchors.topMargin: 12
            height: 28
            radius: 14
            width: modeRow.width + 22
            z: 6
            color: Qt.rgba(0.027, 0.078, 0.122, 0.85)
            border.width: 1
            border.color: Theme.alpha(root.modeAccent, 0.60)

            Row {
                id: modeRow
                anchors.centerIn: parent
                spacing: 7

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.modeAccent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.modeBadgeText
                    color: Theme.cardValue
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.7
                }
            }
        }

        // ── Góc trên-phải: Ước tính chạy & La bàn nhanh ──────────────────
        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 12
            anchors.topMargin: 12
            spacing: 8
            z: 6

            Rectangle {
                visible: (root.liveMode === "driving" || root.liveMode === "charging") && root.runtimeText.length > 0
                height: 28
                radius: 14
                width: runTxt.implicitWidth + 20
                color: Qt.rgba(0.027, 0.078, 0.122, 0.85)
                border.width: 1
                border.color: Theme.alpha(root.liveMode === "charging" ? Theme.green : Theme.cyan, 0.65)

                Text {
                    id: runTxt
                    anchors.centerIn: parent
                    text: root.runtimeText
                    color: root.liveMode === "charging" ? Theme.green : Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.openEnergyRequested()
                }
            }

            Rectangle {
                height: 28
                radius: 14
                width: hdgRow.width + 20
                color: Qt.rgba(0.027, 0.078, 0.122, 0.85)
                border.width: 1
                border.color: Theme.alpha(Theme.cyan, 0.45)

                Row {
                    id: hdgRow
                    anchors.centerIn: parent
                    spacing: 6

                    HmiIcon {
                        name: "compass"
                        tint: Theme.cyan
                        width: 14
                        height: 14
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(root.headingNorm).padStart(3, "0") + "° " + root.headingCardinal
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.openMapRequested()
                }
            }
        }

        // ── Góc dưới-phải gọn nhẹ: chế độ xuyên thấu hệ đẩy & đặt lại góc ──
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 12
            anchors.bottomMargin: 12
            spacing: 6
            z: 6

            Rectangle {
                height: 26
                radius: 13
                width: xrayTxt.implicitWidth + 18
                color: root.xrayMode ? Theme.alpha(Theme.green, 0.24) : Qt.rgba(0.027, 0.078, 0.122, 0.82)
                border.width: 1
                border.color: Theme.alpha(root.xrayMode ? Theme.green : Theme.cyan, 0.50)

                Text {
                    id: xrayTxt
                    anchors.centerIn: parent
                    text: qsTr("XUYÊN THẤU")
                    color: root.xrayMode ? Theme.green : Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.xrayMode = !root.xrayMode
                }
            }

            Rectangle {
                height: 26
                radius: 13
                width: rstTxt.implicitWidth + 16
                color: Qt.rgba(0.027, 0.078, 0.122, 0.82)
                border.width: 1
                border.color: Theme.alpha(Theme.cyan, 0.42)

                Text {
                    id: rstTxt
                    anchors.centerIn: parent
                    text: qsTr("GÓC CHUẨN")
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.webReady)
                            webView.runJavaScript("if(window.resetCameraView)window.resetCameraView();")
                    }
                }
            }
        }
    }
}
