pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Sân khấu trung tâm Trang chủ — tự chuyển ngữ cảnh theo trạng thái vận hành:
    - "charging": nhấn mạnh màu xanh lá, phóng nhẹ vào khoang pin, sóng năng lượng nạp + chip sạc.
    - "driving" : đẩy góc thể thao, vệt sóng rẽ đuôi (wake) theo tốc độ thật & chiều số D/R.
    - "idle"    : góc nhìn showroom cân đối với vòng sóng nhẹ trên mặt nước.
*/
Item {
    id: root

    property real speedRatio: 0
    property real speedKmh: 0
    property string gearMode: "N"
    property bool isCharging: false
    property bool chargePlugConnected: false
    property real batterySoc: 0
    property real batteryPowerKw: 0
    property string runtimeText: ""
    property real headingDeg: 0
    property bool contactorOn: false
    property color tint: Theme.cyan
    property real compactScale: 1.0

    signal openMapRequested()
    signal openEnergyRequested()

    readonly property string stageMode: (isCharging || chargePlugConnected) ? "charging"
                                      : ((gearMode === "D" || gearMode === "R")
                                         && (speedKmh >= 0.5 || speedRatio > 0.02)) ? "driving"
                                      : "idle"

    readonly property bool reverseDrive: stageMode === "driving" && gearMode === "R"

    readonly property color modeAccent: stageMode === "charging" ? Theme.green
                                      : reverseDrive ? Theme.warning
                                      : root.tint

    readonly property string modeBadgeText: {
        if (stageMode === "charging")
            return isCharging ? qsTr("ĐANG SẠC PIN") : qsTr("ĐÃ CẮM SẠC")
        if (stageMode === "driving")
            return reverseDrive ? qsTr("ĐANG LÙI · SỐ R") : qsTr("VẬN HÀNH · SỐ D")
        return contactorOn ? qsTr("SẴN SÀNG VẬN HÀNH") : qsTr("CHẾ ĐỘ CHỜ")
    }

    readonly property color modeBadgeColor: stageMode === "charging" ? Theme.green
                                          : reverseDrive ? Theme.warning
                                          : (stageMode === "driving" || contactorOn) ? Theme.cyan
                                          : Theme.cardLabel

    readonly property int headingNorm: ((Math.round(headingDeg) % 360) + 360) % 360
    readonly property string headingCardinal: [
        qsTr("BẮC"), qsTr("Đ.BẮC"), qsTr("ĐÔNG"), qsTr("Đ.NAM"),
        qsTr("NAM"), qsTr("T.NAM"), qsTr("TÂY"), qsTr("T.BẮC")
    ][Math.round(headingNorm / 45) % 8]

    // Zoom & dịch khung nhẹ theo ngữ cảnh vận hành
    property real contextScale: stageMode === "charging" ? 1.06
                              : stageMode === "driving"  ? 1.04
                              : 1.0
    property real contextOffsetY: stageMode === "driving" ? -6
                                : stageMode === "charging" ? 2
                                : 0

    Behavior on contextScale {
        NumberAnimation { duration: 550; easing.type: Easing.InOutCubic }
    }
    Behavior on contextOffsetY {
        NumberAnimation { duration: 550; easing.type: Easing.InOutCubic }
    }

    readonly property real sternU: 0.15
    readonly property real sternV: 0.80
    readonly property real bowU: 0.95
    readonly property real bowV: 0.44

    readonly property real artAspect: art.implicitWidth > 0 && art.implicitHeight > 0
                                      ? art.implicitWidth / art.implicitHeight
                                      : 4 / 3

    readonly property real artWidth: Math.min(width * 0.82,
                                              height * 0.76 * artAspect) * root.compactScale * root.contextScale
    readonly property real artHeight: artWidth / artAspect
    readonly property real artX: Math.round((width - artWidth) / 2)
    readonly property real artY: Math.round((height - artHeight) / 2 + height * 0.01 + root.contextOffsetY)

    readonly property real hullAxisRad: Math.atan2((bowV - sternV) * artHeight,
                                                  (bowU - sternU) * artWidth)

    readonly property real glowMajor: artWidth * 0.43
    readonly property real glowMinor: artWidth * 0.105

    onWidthChanged: waveStage.requestPaint()
    onHeightChanged: waveStage.requestPaint()
    onArtWidthChanged: waveStage.requestPaint()
    onModeAccentChanged: waveStage.requestPaint()
    onStageModeChanged: waveStage.requestPaint()
    onSpeedRatioChanged: waveStage.requestPaint()

    // Khung CardFrame đồng bộ với Bản đồ & Năng lượng
    Rectangle {
        anchors.fill: parent
        radius: 10
        border.width: 1
        border.color: Theme.alpha(root.modeAccent, 0.38)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0D2434" }
            GradientStop { position: 0.55; color: "#081A27" }
            GradientStop { position: 1.0; color: "#06131C" }
        }

        Behavior on border.color {
            ColorAnimation { duration: Theme.animNormal }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        height: 2
        radius: 1
        color: Theme.alpha(root.modeAccent, 0.55)
        z: 3

        Behavior on color {
            ColorAnimation { duration: Theme.animNormal }
        }
    }

    // ── Hiệu ứng mặt nước, sóng rẽ đuôi (driving) & xung năng lượng (charging) ──
    Canvas {
        id: waveStage
        anchors.fill: parent
        antialiasing: true
        z: 0

        property real wavePhase: 0
        onWavePhaseChanged: requestPaint()

        NumberAnimation on wavePhase {
            from: 0; to: 1
            duration: root.stageMode === "driving"
                      ? Math.max(1100, Math.round(2400 - Math.min(1, root.speedRatio) * 1100))
                      : (root.stageMode === "charging" ? 2200 : 3200)
            loops: Animation.Infinite
            running: root.visible
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            if (root.glowMajor <= 1)
                return

            const cx = root.artX + root.artWidth * 0.48
            const cy = root.artY + root.artHeight * 0.74
            const accent = root.modeAccent

            // Ánh sáng phản chiếu mềm dưới thân tàu
            const glowR = root.artWidth * 0.46
            const grad = ctx.createRadialGradient(cx, cy - 10, glowR * 0.1, cx, cy - 10, glowR)
            grad.addColorStop(0.0, Theme.alpha(accent, root.stageMode === "charging" ? 0.22 : 0.12))
            grad.addColorStop(1.0, Theme.alpha(accent, 0.0))
            ctx.fillStyle = grad
            ctx.beginPath()
            ctx.arc(cx, cy - 10, glowR, 0, Math.PI * 2)
            ctx.fill()

            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(root.hullAxisRad)

            // Vòng sóng tĩnh nền
            const staticRings = [
                { scale: 0.85, alpha: 0.22, w: 1.3 },
                { scale: 1.06, alpha: 0.16, w: 1.2 },
                { scale: 1.28, alpha: 0.12, w: 1.1 },
                { scale: 1.52, alpha: 0.08, w: 1.0 }
            ]
            for (let i = 0; i < staticRings.length; ++i) {
                const rw = root.glowMajor * staticRings[i].scale
                const rh = root.glowMinor * staticRings[i].scale
                ctx.lineWidth = staticRings[i].w
                ctx.strokeStyle = Theme.alpha(accent, staticRings[i].alpha)
                ctx.beginPath()
                ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                ctx.stroke()
            }

            if (root.stageMode === "charging") {
                // Xung năng lượng nạp chạy tụ vào thân pin (xanh lá)
                for (let c = 0; c < 3; ++c) {
                    const p = (waveStage.wavePhase + c / 3) % 1.0
                    const inv = 1.0 - p
                    const scale = 0.78 + inv * 0.95
                    const alpha = Math.sin(p * Math.PI) * 0.34
                    if (alpha < 0.02)
                        continue
                    const rw = root.glowMajor * scale
                    const rh = root.glowMinor * scale
                    ctx.lineWidth = 1.8
                    ctx.strokeStyle = Theme.alpha(Theme.green, alpha)
                    ctx.beginPath()
                    ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                    ctx.stroke()
                }
            } else if (root.stageMode === "driving") {
                // Vệt sóng rẽ đuôi (Wake) chạy dọc theo tốc độ và hướng D/R
                const spd = Math.max(0.15, Math.min(1.0, root.speedRatio))
                const dir = root.reverseDrive ? 1.0 : -1.0
                for (let s = 0; s < 5; ++s) {
                    const p = (waveStage.wavePhase + s / 5) % 1.0
                    const travel = root.glowMajor * (0.45 + p * (0.85 + spd * 0.45)) * dir
                    const spread = root.glowMinor * (0.55 + p * (1.35 + spd * 0.6))
                    const alpha = (1.0 - p) * (0.22 + spd * 0.25)
                    if (alpha < 0.02)
                        continue
                    ctx.lineWidth = 1.6 + (1.0 - p) * 1.0
                    ctx.strokeStyle = Theme.alpha(accent, alpha)
                    ctx.beginPath()
                    ctx.moveTo(travel * 0.55, -spread * 0.42)
                    ctx.quadraticCurveTo(travel * 0.95, -spread * 0.95, travel * 1.25, -spread * 1.15)
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.moveTo(travel * 0.55, spread * 0.42)
                    ctx.quadraticCurveTo(travel * 0.95, spread * 0.95, travel * 1.25, spread * 1.15)
                    ctx.stroke()
                }

                // Vòng sóng lan rộng nhanh hơn khi đang chạy
                for (let w = 0; w < 3; ++w) {
                    const p = (waveStage.wavePhase + w / 3) % 1.0
                    const scale = 1.12 + p * 0.95
                    const alpha = (1.0 - p) * (0.16 + spd * 0.14)
                    if (alpha < 0.015)
                        continue
                    const rw = root.glowMajor * scale
                    const rh = root.glowMinor * scale
                    ctx.lineWidth = 1.2
                    ctx.strokeStyle = Theme.alpha(accent, alpha)
                    ctx.beginPath()
                    ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                    ctx.stroke()
                }
            } else {
                // Chế độ chờ showroom: vòng sóng lan êm
                for (let w = 0; w < 3; ++w) {
                    const p = (waveStage.wavePhase + w / 3) % 1.0
                    const scale = 1.18 + p * 0.85
                    const alpha = (1.0 - p) * 0.12
                    if (alpha < 0.015)
                        continue
                    const rw = root.glowMajor * scale
                    const rh = root.glowMinor * scale
                    ctx.lineWidth = 1.0
                    ctx.strokeStyle = Theme.alpha(accent, alpha)
                    ctx.beginPath()
                    ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                    ctx.stroke()
                }
            }
            ctx.restore()
        }
    }

    // Hình cano trung tâm — bập bềnh rất nhẹ theo sóng khi đang chạy
    Image {
        id: art
        x: root.artX
        y: root.artY + (root.stageMode === "driving"
                        ? Math.sin(waveStage.wavePhase * Math.PI * 2) * 2.5
                        : 0)
        width: root.artWidth
        height: root.artHeight
        z: 1
        source: "../../assets/boat/boat_hero.png"
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true

        onStatusChanged: {
            if (status === Image.Error)
                console.warn("BoatHero: không tải được", source)
            if (status === Image.Ready)
                waveStage.requestPaint()
        }
    }

    // ── HUD Ngữ cảnh góc trên-trái: trạng thái hoạt động hiện tại ──────────
    Rectangle {
        id: modePill
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: 12
        anchors.topMargin: 12
        height: 28
        radius: 14
        width: modeRow.width + 22
        z: 4
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(root.modeBadgeColor, 0.6)

        Row {
            id: modeRow
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 8
                height: 8
                radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: root.modeBadgeColor
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.modeBadgeText
                color: Theme.cardValue
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.8
            }
        }
    }

    // ── HUD Ngữ cảnh góc trên-phải: Sạc pin / Ước tính chạy / La bàn gọn ──
    Row {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 12
        anchors.topMargin: 12
        spacing: 8
        z: 4

        // Thẻ thông tin sạc nổi bật khi cắm sạc
        Rectangle {
            visible: root.stageMode === "charging"
            height: 28
            radius: 14
            width: chgRow.width + 22
            color: "#07141F"
            border.width: 1
            border.color: Theme.alpha(Theme.green, 0.7)

            Row {
                id: chgRow
                anchors.centerIn: parent
                spacing: 7

                HmiIcon {
                    name: "bolt"
                    tint: Theme.green
                    width: 14
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.batterySoc) + "% · "
                          + Math.abs(root.batteryPowerKw).toFixed(1) + " kW"
                          + (root.runtimeText.length > 0 ? (" · " + root.runtimeText) : "")
                    color: Theme.green
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.openEnergyRequested()
            }
        }

        // Chip ước tính thời gian chạy còn lại khi đang chạy
        Rectangle {
            visible: root.stageMode === "driving" && root.runtimeText.length > 0
            height: 28
            radius: 14
            width: runTxt.implicitWidth + 22
            color: "#07141F"
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.65)

            Text {
                id: runTxt
                anchors.centerIn: parent
                text: root.runtimeText
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.openEnergyRequested()
            }
        }

        // Chip hướng mũi tàu nhanh (chạm mở Bản đồ)
        Rectangle {
            visible: root.stageMode !== "charging"
            height: 28
            radius: 14
            width: hdgRow.width + 20
            color: "#07141F"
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
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.openMapRequested()
            }
        }
    }
}
