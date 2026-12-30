pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Sơ đồ dòng năng lượng trong khung CardFrame:
    Sạc ngoài (trên-trái), Năng lượng mặt trời (dưới-trái),
    Pin (giữa), Động lực: Bộ điều khiển + Động cơ (phải).
    Thanh tiêu đề: trạng thái dòng năng lượng + ước tính thời gian + cách điện IMD.
*/
Item {
    id: root

    property bool driveActive: false
    property bool shoreActive: false
    property bool solarActive: false
    property bool regenActive: false
    property bool batteryCharging: false
    property bool unknownCharge: false
    property string chargeSource: "none"
    property string statusNote: ""

    property real motorPowerKw: 0
    property bool motorPowerValid: false
    property real shorePowerKw: 0
    property bool shorePowerValid: false
    property real solarPowerKw: 0
    property bool solarPowerValid: false
    property bool mpptOnline: false
    property bool mpptFault: false
    property string mpptModeText: ""
    property real mpptPvVoltage: 0
    property real mpptChargeCurrent: 0
    property int mpptPowerW: 0
    property int mpptTempC: 0
    property real batteryPowerKw: 0
    property real batterySoc: 0

    property bool chargePlugConnected: false
    property bool contactorOn: false
    property real driverVoltage: 0
    property real driverCurrent: 0
    property real motorRpm: 0
    property bool mosChargeOn: false
    property bool mosDischargeOn: false
    property bool mosBalanceOn: false
    property int cellCount: 0
    property int cellDeltaMv: 0
    property real batteryCapFullAh: 0
    property real batteryCapRemainAh: 0
    property string runtimeText: ""
    property int imdPosKohm: 0
    property int imdNegKohm: 0
    property bool imdFault: false

    property real phase: 0
    signal batteryTapped()
    signal mpptTapped()

    readonly property color ivory: "#F1EEE6"
    readonly property color subtle: "#9FB3C2"
    readonly property color idleArt: "#A7B9C6"
    readonly property color driveColor: Theme.cyan
    readonly property color chargeColor: Theme.green

    // Chỉ truyền dòng năng lượng Pin → BĐK khi Contactor chính đã ĐÓNG (Khóa Nấc 2) hoặc động cơ đang chạy/tái sinh
    readonly property bool busEnergized: contactorOn || driveActive || regenActive
    readonly property bool anyFlow: busEnergized || shoreActive || solarActive
    readonly property bool discharging: !batteryCharging && Telemetry.batteryCurrent > 0.5

    readonly property color socColor: batterySoc < 10 ? Theme.danger
                                    : batterySoc < 20 ? Theme.warning
                                    : Theme.green

    readonly property string packStatus: {
        if (batteryCharging)
            return qsTr("ĐANG NẠP")
        if (discharging)
            return qsTr("ĐANG XẢ")
        return qsTr("SẴN SÀNG")
    }

    readonly property color packStatusColor: batteryCharging ? chargeColor
                                           : discharging ? driveColor
                                           : subtle

    // ── Khung thẻ đồng bộ với trang Bản đồ ───────────────────────────────
    Rectangle {
        anchors.fill: parent
        radius: 10
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.38)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0F2637" }
            GradientStop { position: 1.0; color: "#0A1B28" }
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
        color: Theme.alpha(Theme.cyan, 0.55)
    }

    Timer {
        interval: 40
        running: root.anyFlow && root.visible
        repeat: true
        onTriggered: {
            root.phase = (root.phase + 0.012) % 1.0
            wires.requestPaint()
        }
        onRunningChanged: wires.requestPaint()
    }

    onDriveActiveChanged: wires.requestPaint()
    onShoreActiveChanged: wires.requestPaint()
    onSolarActiveChanged: wires.requestPaint()
    onRegenActiveChanged: wires.requestPaint()
    onUnknownChargeChanged: wires.requestPaint()

    // Chip tròn nhỏ (tiêu đề)
    component Chip: Rectangle {
        id: chip
        property string text: ""
        property color tone: Theme.green

        height: 26
        radius: 13
        width: chipRow.width + 22
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(chip.tone, 0.65)

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: chip.tone
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                color: Theme.cardValue
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
            }
        }
    }

    // Đèn trạng thái MOS BMS
    component MosChip: Rectangle {
        id: mos
        property string text: ""
        property bool on: false

        height: 18
        radius: 9
        width: mosRow.width + 14
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(mos.on ? Theme.green : root.idleArt, mos.on ? 0.65 : 0.35)

        Row {
            id: mosRow
            anchors.centerIn: parent
            spacing: 4

            Rectangle {
                width: 6
                height: 6
                radius: 3
                color: mos.on ? Theme.green : Theme.alpha(root.idleArt, 0.5)
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: mos.text
                color: mos.on ? Theme.cardValue : root.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
            }
        }
    }

    // Một thiết bị: hình 3D Isometric nền trong suốt + vòng phát sáng trạng thái + nhãn bên dưới
    component Device: Item {
        id: dev
        property string iconName: ""
        property real iconSize: 60
        property real iconOffsetY: 0
        property string label: ""
        property string valueText: ""
        property string subText: ""
        property color subColor: root.subtle
        property bool active: false
        property color accent: root.driveColor

        readonly property real iconCenterY: 32
        readonly property real iconLeft: (width - iconSize) / 2
        readonly property real iconRight: (width + iconSize) / 2

        height: labelCol.y + labelCol.implicitHeight

        // Quầng sáng mềm 2 lớp phía sau thiết bị khi đang hoạt động
        Rectangle {
            visible: dev.active
            x: (dev.width - width) / 2
            y: dev.iconCenterY - height / 2
            width: dev.iconSize * 1.24
            height: width
            radius: width / 2
            color: Theme.alpha(dev.accent, 0.06)
        }
        Rectangle {
            visible: dev.active
            x: (dev.width - width) / 2
            y: dev.iconCenterY - height / 2
            width: dev.iconSize * 0.88
            height: width
            radius: width / 2
            color: Theme.alpha(dev.accent, 0.10)
        }

        EnergyFlowIcon {
            x: dev.iconLeft
            y: dev.iconCenterY - dev.iconSize / 2 + dev.iconOffsetY
            width: dev.iconSize
            height: dev.iconSize
            name: dev.iconName
            active: dev.active
            tint: dev.active ? dev.accent : root.idleArt
            fillAlpha: dev.active ? 0.18 : 0.10
        }

        Column {
            id: labelCol
            x: 2
            y: 66
            width: dev.width - 4
            spacing: 2

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: dev.label
                color: root.ivory
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                lineHeight: 0.96
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
                elide: Text.ElideRight
                visible: dev.valueText.length > 0
                text: dev.valueText
                color: dev.active ? dev.accent : root.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 9
                elide: Text.ElideRight
                visible: dev.subText.length > 0
                text: dev.subText
                color: dev.subColor
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    // ── Thanh tiêu đề ─────────────────────────────────────────────────────
    Item {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 14
        anchors.topMargin: 12
        height: 42

        Column {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(80, parent.width - chipRow.width - 16)
            spacing: 3

            Text {
                width: parent.width
                text: qsTr("DÒNG NĂNG LƯỢNG")
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.2
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.statusNote.length > 0 ? root.statusNote : root.packStatus
                color: Theme.cardValue
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
            }
        }

        Row {
            id: chipRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Chip {
                visible: root.runtimeText.length > 0
                text: root.runtimeText
                tone: root.batteryCharging ? Theme.green : Theme.cyan
            }

            Chip {
                tone: root.imdFault ? Theme.danger : Theme.green
                text: root.imdFault ? qsTr("IMD LỖI")
                      : ((root.imdPosKohm >= 65535 && root.imdNegKohm >= 65535)
                         ? qsTr("IMD OK · > 50 MΩ")
                         : ((root.imdPosKohm > 0 || root.imdNegKohm > 0)
                            ? (Math.min(root.imdPosKohm, root.imdNegKohm) >= 1000
                               ? qsTr("IMD OK · %1 MΩ").arg((Math.min(root.imdPosKohm, root.imdNegKohm) / 1000.0).toFixed(1))
                               : qsTr("IMD OK · %1 kΩ").arg(Math.min(root.imdPosKohm, root.imdNegKohm)))
                            : qsTr("IMD OK")))
            }
        }
    }

    // ── Vùng sơ đồ (lưới 5 cột đối xứng gương + trục dọc căn giữa thẻ) ────
    Item {
        id: stage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.topMargin: 58
        anchors.bottomMargin: 8

        readonly property real batHalf: 92
        readonly property real artW: 136
        readonly property real artH: 68
        readonly property real artDepth: 2

        // Trục giữa căn thoáng đều trên/dưới
        readonly property real axisY: height * 0.44
        readonly property real srcSpread: height * 0.255
        readonly property real iconCy: 32

        // Tận dụng trọn chiều ngang (lề ngoài đối xứng 0.088 ↔ 0.912), Pin đúng tâm 0.495
        // giúp cả 2 bên khối Pin (dây MPPT bên trái & Bộ điều khiển bên phải) đều thoáng rộng >35 px
        readonly property real col1Cx: width * 0.088
        readonly property real col2Cx: width * 0.232
        readonly property real batCx:  width * 0.495
        readonly property real col5Cx: width * 0.912
        readonly property real col4Cx: {
            const artR = batCx + artW / 2
            const motorIconL = col5Cx - 60 / 2
            return (artR + motorIconL) / 2
        }

        readonly property real srcW: Math.max(94, width * 0.140)
        readonly property real subW: Math.max(88, width * 0.128)
        readonly property real driveW: Math.max(96, width * 0.142)

        onWidthChanged: wires.requestPaint()
        onHeightChanged: wires.requestPaint()

        Canvas {
            id: wires
            anchors.fill: parent
            z: 0
            antialiasing: true

            function polyLen(p) {
                let total = 0
                for (let i = 0; i < p.length - 1; i++)
                    total += Math.hypot(p[i + 1].x - p[i].x, p[i + 1].y - p[i].y)
                return total
            }

            function pointAt(p, d) {
                for (let i = 0; i < p.length - 1; i++) {
                    const len = Math.hypot(p[i + 1].x - p[i].x, p[i + 1].y - p[i].y)
                    if (d <= len || i === p.length - 2) {
                        const u = len > 0 ? Math.min(1, d / len) : 0
                        return { x: p[i].x + (p[i + 1].x - p[i].x) * u,
                                 y: p[i].y + (p[i + 1].y - p[i].y) * u }
                    }
                    d -= len
                }
                return p[p.length - 1]
            }

            function arrowHead(ctx, p, color) {
                const a = p[p.length - 2], b = p[p.length - 1]
                const ang = Math.atan2(b.y - a.y, b.x - a.x)
                const L = 8, W = 4.5
                ctx.fillStyle = color
                ctx.beginPath()
                ctx.moveTo(b.x, b.y)
                ctx.lineTo(b.x - L * Math.cos(ang) + W * Math.sin(ang),
                           b.y - L * Math.sin(ang) - W * Math.cos(ang))
                ctx.lineTo(b.x - L * Math.cos(ang) - W * Math.sin(ang),
                           b.y - L * Math.sin(ang) + W * Math.cos(ang))
                ctx.closePath()
                ctx.fill()
            }

            function tracePath(ctx, body) {
                ctx.beginPath()
                ctx.moveTo(body[0].x, body[0].y)
                const rMax = 10
                for (let i = 1; i < body.length - 1; i++) {
                    const prev = body[i - 1], cur = body[i], next = body[i + 1]
                    const v1x = prev.x - cur.x, v1y = prev.y - cur.y
                    const v2x = next.x - cur.x, v2y = next.y - cur.y
                    const l1 = Math.hypot(v1x, v1y), l2 = Math.hypot(v2x, v2y)
                    const r = Math.min(rMax, l1 * 0.4, l2 * 0.4)
                    if (r > 1) {
                        ctx.lineTo(cur.x + (v1x / l1) * r, cur.y + (v1y / l1) * r)
                        ctx.quadraticCurveTo(cur.x, cur.y, cur.x + (v2x / l2) * r, cur.y + (v2y / l2) * r)
                    } else {
                        ctx.lineTo(cur.x, cur.y)
                    }
                }
                const last = body[body.length - 1]
                ctx.lineTo(last.x, last.y)
            }

            // state: "active" | "idle" | "unknown"
            function link(ctx, p, state, color) {
                const active = state === "active"
                const lineColor = active ? Theme.alpha(color, 0.9)
                                         : Theme.alpha(root.idleArt, state === "unknown" ? 0.42 : 0.48)
                const total = polyLen(p)
                const body = p.slice(0, p.length - 1)
                body.push(pointAt(p, Math.max(0, total - 6)))
                body.reverse()

                if (active) {
                    // Quầng sáng mờ phía dưới nét chính
                    ctx.setLineDash([])
                    ctx.strokeStyle = Theme.alpha(color, 0.18)
                    ctx.lineWidth = 7
                    tracePath(ctx, body)
                    ctx.stroke()
                }

                ctx.strokeStyle = lineColor
                ctx.lineWidth = active ? 2.6 : 2.0
                ctx.setLineDash(state === "unknown" ? [5, 5] : [])
                tracePath(ctx, body)
                ctx.stroke()
                ctx.setLineDash([])
                arrowHead(ctx, p, lineColor)

                if (!active || total < 20)
                    return
                for (let k = 0; k < 3; k++) {
                    const t = (root.phase * Math.max(1, total / 90) + k / 3) % 1.0
                    const q = pointAt(p, t * (total - 10))
                    ctx.globalAlpha = 0.9 * Math.sin(t * Math.PI)
                    ctx.fillStyle = color
                    ctx.beginPath()
                    ctx.arc(q.x, q.y, 3, 0, Math.PI * 2)
                    ctx.fill()
                }
                ctx.globalAlpha = 1.0
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.lineCap = "round"
                ctx.lineJoin = "round"

                const pad = 6
                const artL = battery.x + (battery.width - stage.artW) / 2
                const artR = artL + stage.artW
                const faceTop = battery.y + stage.artDepth
                const faceH = stage.artH - stage.artDepth
                const inShoreY = faceTop + faceH * 0.32
                const inSolarY = faceTop + faceH * 0.68
                const outY = faceTop + faceH * 0.5
                const subIconR = shoreSub.x + shoreSub.iconRight
                // Đặt trục đứng gom nhánh gần phía Bộ sạc/MPPT hơn (28% khoảng hở) để cách hẳn dải MOS dưới Pin
                const elbowL = subIconR + (artL - subIconR) * 0.28
                const srcState = function(active) {
                    return root.unknownCharge ? "unknown" : (active ? "active" : "idle")
                }

                // Sạc ngoài: nguồn → bộ sạc → cạnh trái pin
                const sy = shoreMain.y + shoreMain.iconCenterY
                link(ctx, [{ x: shoreMain.x + shoreMain.iconRight + pad, y: sy },
                           { x: shoreSub.x + shoreSub.iconLeft - pad, y: sy }],
                     srcState(root.shoreActive), root.chargeColor)
                link(ctx, [{ x: shoreSub.x + shoreSub.iconRight + pad, y: sy },
                           { x: elbowL, y: sy },
                           { x: elbowL, y: inShoreY },
                           { x: artL - pad, y: inShoreY }],
                     srcState(root.shoreActive), root.chargeColor)

                // Năng lượng mặt trời: tấm PV → MPPT → cạnh trái pin
                const ly = solarMain.y + solarMain.iconCenterY
                link(ctx, [{ x: solarMain.x + solarMain.iconRight + pad, y: ly },
                           { x: solarSub.x + solarSub.iconLeft - pad, y: ly }],
                     srcState(root.solarActive), root.chargeColor)
                link(ctx, [{ x: solarSub.x + solarSub.iconRight + pad, y: ly },
                           { x: elbowL, y: ly },
                           { x: elbowL, y: inSolarY },
                           { x: artL - pad, y: inSolarY }],
                     srcState(root.solarActive), root.chargeColor)

                // Động lực:
                // - Pin → Bộ điều khiển: luôn sáng/chảy khi contactor đóng hoặc BĐK có áp (kể cả chưa kéo ga)
                // - Bộ điều khiển → Động cơ: chỉ sáng/chảy khi đang kéo ga chạy hoặc tái sinh
                const dy = driveCtrl.y + driveCtrl.iconCenterY
                const busState = root.busEnergized ? "active" : "idle"
                const motorState = (root.driveActive || root.regenActive) ? "active" : "idle"
                const p1 = [{ x: artR + pad, y: outY },
                            { x: driveCtrl.x + driveCtrl.iconLeft - pad, y: dy }]
                const p2 = [{ x: driveCtrl.x + driveCtrl.iconRight + pad, y: dy },
                            { x: driveMotor.x + driveMotor.iconLeft - pad, y: dy }]
                if (root.regenActive) {
                    link(ctx, p2.slice().reverse(), motorState, root.driveColor)
                    link(ctx, p1.slice().reverse(), busState, root.driveColor)
                } else {
                    link(ctx, p1, busState, root.driveColor)
                    link(ctx, p2, motorState, root.driveColor)
                }
            }
        }

        // ── Nhánh Sạc ngoài (Hàng trên - Trái) ────────────────────────────
        Device {
            id: shoreMain
            z: 2
            width: stage.srcW
            x: stage.col1Cx - width / 2
            y: stage.axisY - stage.srcSpread - stage.iconCy
            iconSize: 60
            iconName: "shore"
            label: qsTr("Nguồn sạc ngoài")
            active: root.shoreActive || root.chargePlugConnected
            accent: root.chargeColor
            onYChanged: wires.requestPaint()
        }

        Device {
            id: shoreSub
            z: 2
            width: stage.subW
            x: stage.col2Cx - width / 2
            y: stage.axisY - stage.srcSpread - stage.iconCy
            iconSize: 54
            iconName: "charger"
            label: qsTr("Bộ sạc")
            valueText: (root.shorePowerValid && root.shorePowerKw >= 0.03)
                       ? (root.shorePowerKw.toFixed(1) + " kW")
                       : (root.chargePlugConnected ? qsTr("Đã cắm sạc") : qsTr("Chưa cắm"))
            subText: (root.shorePowerValid && root.shorePowerKw >= 0.03)
                     ? qsTr("Đang nạp")
                     : ""
            subColor: Theme.green
            active: root.shoreActive || root.chargePlugConnected
            accent: root.chargeColor
        }

        // ── Nhánh Năng lượng mặt trời (Hàng dưới - Trái, chạm để mở MPPT) ──
        Device {
            id: solarMain
            z: 2
            width: stage.srcW
            x: stage.col1Cx - width / 2
            y: stage.axisY + stage.srcSpread - stage.iconCy
            iconSize: 60
            iconName: "pv"
            label: qsTr("Pin mặt trời")
            valueText: root.mpptOnline
                       ? qsTr("PV %1 V").arg(root.mpptPvVoltage.toFixed(1))
                       : ""
            active: root.solarActive || (root.mpptOnline && root.mpptPvVoltage > 5.0)
            accent: root.chargeColor
            onYChanged: wires.requestPaint()
        }

        Device {
            id: solarSub
            z: 2
            width: stage.subW
            x: stage.col2Cx - width / 2
            y: stage.axisY + stage.srcSpread - stage.iconCy
            iconSize: 54
            iconName: "mppt"
            label: qsTr("MPPT ▸")
            valueText: root.mpptFault
                       ? qsTr("Lỗi bảo vệ")
                       : (!root.mpptOnline
                          ? qsTr("Chờ kết nối")
                          : (root.mpptPowerW >= 20
                             ? (root.mpptPowerW >= 1000
                                ? (root.solarPowerKw.toFixed(2) + " kW")
                                : (root.mpptPowerW + " W"))
                             : root.mpptModeText))
            subText: root.mpptOnline
                     ? (root.mpptPowerW >= 20
                        ? (root.mpptChargeCurrent.toFixed(1) + " A · " + root.mpptTempC + "°C")
                        : (root.mpptTempC + " °C"))
                     : ""
            subColor: root.solarActive ? Theme.green : root.subtle
            active: root.solarActive || root.mpptOnline
            accent: root.mpptFault ? Theme.danger
                  : (root.solarActive ? root.chargeColor : Theme.cyan)
        }

        MouseArea {
            z: 3
            x: solarMain.x - 4
            y: solarMain.y - 4
            width: (solarSub.x + solarSub.width) - solarMain.x + 8
            height: Math.max(solarMain.height, solarSub.height) + 8
            onClicked: root.mpptTapped()
        }

        // ── Pin trung tâm ─────────────────────────────────────────────────
        Item {
            id: battery
            z: 2
            width: stage.batHalf * 2
            height: batText.y + batText.height
            x: stage.batCx - width / 2
            y: stage.axisY - stage.artDepth - (stage.artH - stage.artDepth) / 2
            onYChanged: wires.requestPaint()
            onHeightChanged: wires.requestPaint()

            // Hào quang nhẹ khi đang nạp/xả
            Rectangle {
                visible: root.batteryCharging || root.discharging
                x: (parent.width - stage.artW) / 2 - 7
                y: -6
                width: stage.artW + 14
                height: stage.artH + 12
                radius: 16
                color: Theme.alpha(root.packStatusColor, 0.10)
            }

            MouseArea {
                x: 0
                y: 0
                width: parent.width
                height: stage.artH
                onClicked: root.batteryTapped()
            }

            Canvas {
                id: batteryArt
                x: (parent.width - stage.artW) / 2
                y: 0
                width: stage.artW
                height: stage.artH
                antialiasing: true

                readonly property real soc: Math.max(0, Math.min(100, root.batterySoc))
                onSocChanged: requestPaint()
                Connections {
                    target: root
                    function onSocColorChanged() { batteryArt.requestPaint() }
                }

                function rr(ctx, x, y, w, h, r) {
                    ctx.beginPath()
                    ctx.moveTo(x + r, y)
                    ctx.arcTo(x + w, y, x + w, y + h, r)
                    ctx.arcTo(x + w, y + h, x, y + h, r)
                    ctx.arcTo(x, y + h, x, y, r)
                    ctx.arcTo(x, y, x + w, y, r)
                    ctx.closePath()
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const d = stage.artDepth
                    const term = 10
                    const bw = width - term - 3
                    const bh = height - d - 4
                    const x0 = 2
                    const y0 = d + 1

                    // 1. Bóng đổ mềm phía dưới tạo chiều sâu 3D
                    ctx.fillStyle = "rgba(2, 9, 15, 0.55)"
                    rr(ctx, x0 + 3, y0 + 5, bw, bh, 11)
                    ctx.fill()

                    // 2. Đầu cực dương kim loại phay xước bên phải
                    const termGrad = ctx.createLinearGradient(0, y0 + bh * 0.28, 0, y0 + bh * 0.72)
                    termGrad.addColorStop(0.0, "#DDEAF4")
                    termGrad.addColorStop(0.45, "#8EA7BA")
                    termGrad.addColorStop(1.0, "#3D5568")
                    ctx.fillStyle = termGrad
                    rr(ctx, x0 + bw - 2, y0 + bh * 0.28, term + 2, bh * 0.44, 3.5)
                    ctx.fill()
                    ctx.lineWidth = 1
                    ctx.strokeStyle = "rgba(235, 248, 255, 0.55)"
                    ctx.stroke()

                    // 3. Thân vỏ hợp kim nhôm phay trắng-bạc 3D (đồng bộ 6 icon 3D Isometric)
                    const shellGrad = ctx.createLinearGradient(0, y0, 0, y0 + bh)
                    shellGrad.addColorStop(0.0, "#DCEAF4")
                    shellGrad.addColorStop(0.18, "#9EB4C5")
                    shellGrad.addColorStop(0.55, "#4E687C")
                    shellGrad.addColorStop(1.0, "#243A4B")
                    ctx.fillStyle = shellGrad
                    rr(ctx, x0, y0, bw, bh, 11)
                    ctx.fill()

                    // Viền sáng cạnh trên (specular rim)
                    ctx.lineWidth = 1.4
                    ctx.strokeStyle = "rgba(232, 247, 255, 0.72)"
                    rr(ctx, x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 10.5)
                    ctx.stroke()

                    // 4. Khoang kính âm màu xanh navy sâu bên trong
                    const pad = 5
                    const winX = x0 + pad
                    const winY = y0 + pad
                    const winW = bw - pad * 2
                    const winH = bh - pad * 2
                    const winGrad = ctx.createLinearGradient(0, winY, 0, winY + winH)
                    winGrad.addColorStop(0.0, "#06131E")
                    winGrad.addColorStop(0.5, "#0B1E2E")
                    winGrad.addColorStop(1.0, "#0E263A")
                    ctx.fillStyle = winGrad
                    rr(ctx, winX, winY, winW, winH, 7)
                    ctx.fill()
                    ctx.lineWidth = 1
                    ctx.strokeStyle = "rgba(36, 199, 217, 0.25)"
                    ctx.stroke()

                    // 5. 8 thanh cell Lithium phát sáng động theo % SOC
                    const n = 8
                    const inset = 5
                    const gap = 3.5
                    const segW = (winW - 2 * inset - (n - 1) * gap) / n
                    const segH = winH - 2 * inset
                    const exactFill = (soc / 100.0) * n
                    const c = root.socColor

                    for (let i = 0; i < n; i++) {
                        const sx = winX + inset + i * (segW + gap)
                        const sy = winY + inset
                        const frac = Math.max(0, Math.min(1, exactFill - i))

                        if (frac > 0.08) {
                            // Quầng phát sáng nhẹ quanh mỗi thanh cell sáng
                            ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.22 * frac).toString()
                            rr(ctx, sx - 1.2, sy - 1.2, segW + 2.4, segH + 2.4, 3.5)
                            ctx.fill()

                            // Gradient 3D cho thân cell (sáng lấp lánh trên → đậm dần dưới)
                            const cellGrad = ctx.createLinearGradient(0, sy, 0, sy + segH)
                            cellGrad.addColorStop(0.0, Qt.rgba(Math.min(1, c.r + 0.35), Math.min(1, c.g + 0.35), Math.min(1, c.b + 0.35), 0.98 * frac).toString())
                            cellGrad.addColorStop(0.32, Qt.rgba(c.r, c.g, c.b, 0.95 * frac).toString())
                            cellGrad.addColorStop(1.0, Qt.rgba(c.r * 0.58, c.g * 0.58, c.b * 0.58, 0.92 * frac).toString())
                            ctx.fillStyle = cellGrad
                            rr(ctx, sx, sy, segW, segH, 2.8)
                            ctx.fill()
                        } else {
                            // Rãnh cell trống chìm trong kính
                            ctx.fillStyle = "rgba(150, 185, 210, 0.12)"
                            rr(ctx, sx, sy, segW, segH, 2.8)
                            ctx.fill()
                        }
                    }

                    // 6. Lớp phản chiếu kính xéo tinh tế ở nửa trên khoang pin
                    ctx.save()
                    rr(ctx, winX + 1, winY + 1, winW - 2, winH - 2, 6)
                    ctx.clip()
                    const glassGrad = ctx.createLinearGradient(winX, winY, winX, winY + winH * 0.52)
                    glassGrad.addColorStop(0.0, "rgba(255, 255, 255, 0.18)")
                    glassGrad.addColorStop(1.0, "rgba(255, 255, 255, 0.0)")
                    ctx.fillStyle = glassGrad
                    ctx.fillRect(winX, winY, winW, winH * 0.52)
                    ctx.restore()
                }
            }

            Column {
                id: batText
                y: stage.artH + 8
                x: (parent.width - width) / 2
                width: 250
                spacing: 4

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(root.batterySoc) + "%"
                        color: root.ivory
                        font.family: Theme.fontFamily
                        font.pixelSize: 26
                        font.bold: true
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 20
                        radius: 10
                        width: statusTxt.implicitWidth + 16
                        color: Theme.alpha(root.packStatusColor, 0.16)
                        border.width: 1
                        border.color: Theme.alpha(root.packStatusColor, 0.6)

                        Text {
                            id: statusTxt
                            anchors.centerIn: parent
                            text: root.packStatus
                            color: root.packStatusColor
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 0.6
                        }
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.unknownCharge
                          ? qsTr("Chưa xác định nguồn nạp")
                          : (root.batteryCapFullAh >= 5.0
                             ? qsTr("Công suất %1 kW · %2/%3 Ah")
                               .arg(Math.abs(root.batteryPowerKw).toFixed(1))
                               .arg(Math.round(root.batteryCapRemainAh))
                               .arg(Math.round(root.batteryCapFullAh))
                             : qsTr("Công suất %1 kW").arg(Math.abs(root.batteryPowerKw).toFixed(1)))
                    color: root.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                // Thanh trạng thái MOS gọn (gom chung 1 khung kính để thoáng đều cả trái lẫn phải)
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 20
                    radius: 10
                    width: mosGroupRow.implicitWidth + 16
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.28)

                    Row {
                        id: mosGroupRow
                        anchors.centerIn: parent
                        spacing: 7

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("MOS")
                            color: Theme.alpha(root.subtle, 0.85)
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 0.5
                        }

                        Row {
                            spacing: 3
                            anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: root.mosChargeOn ? Theme.green : Theme.alpha(root.idleArt, 0.45)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("NẠP")
                                color: root.mosChargeOn ? Theme.cardValue : root.subtle
                                font.family: Theme.fontFamily; font.pixelSize: 10; font.bold: true
                            }
                        }

                        Row {
                            spacing: 3
                            anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: root.mosDischargeOn ? Theme.green : Theme.alpha(root.idleArt, 0.45)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("XẢ")
                                color: root.mosDischargeOn ? Theme.cardValue : root.subtle
                                font.family: Theme.fontFamily; font.pixelSize: 10; font.bold: true
                            }
                        }

                        Row {
                            spacing: 3
                            anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: root.mosBalanceOn ? Theme.green : Theme.alpha(root.idleArt, 0.45)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("CÂN BẰNG")
                                color: root.mosBalanceOn ? Theme.cardValue : root.subtle
                                font.family: Theme.fontFamily; font.pixelSize: 10; font.bold: true
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 24
                    radius: 12
                    width: cellBtnTxt.implicitWidth + 24
                    color: cellBtnArea.pressed ? Theme.alpha(Theme.cyan, 0.30) : "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.65)

                    Text {
                        id: cellBtnTxt
                        anchors.centerIn: parent
                        text: root.cellCount > 0
                              ? qsTr("Xem %1 cell · ΔV %2 mV ▸").arg(root.cellCount).arg(root.cellDeltaMv)
                              : qsTr("Xem chi tiết cell ▸")
                        color: Theme.cyan
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        id: cellBtnArea
                        anchors.fill: parent
                        onClicked: root.batteryTapped()
                    }
                }
            }
        }

        // ── Nhánh Động lực (Cột 4 & Cột 5 đối xứng gương với Cột 1 & 2) ──
        Device {
            id: driveCtrl
            z: 2
            width: stage.driveW
            x: stage.col4Cx - width / 2
            y: stage.axisY - stage.iconCy
            iconSize: 54
            iconName: "controller"
            label: qsTr("Bộ điều khiển")
            valueText: root.driverVoltage.toFixed(1) + " V"
            subText: root.contactorOn
                     ? (Math.abs(root.driverCurrent).toFixed(1) + " A · ĐÓNG")
                     : qsTr("Contactor NGẮT")
            subColor: root.contactorOn ? Theme.green : root.subtle
            active: root.busEnergized
            accent: root.driveColor
            onXChanged: wires.requestPaint()
            onYChanged: wires.requestPaint()
        }

        Device {
            id: driveMotor
            z: 2
            width: stage.driveW
            x: stage.col5Cx - width / 2
            y: stage.axisY - stage.iconCy
            iconSize: 60
            iconOffsetY: 2
            iconName: "motor"
            label: qsTr("Động cơ")
            valueText: (root.motorPowerValid ? root.motorPowerKw.toFixed(1) : "0.0") + " kW"
            subText: Math.round(root.motorRpm) + " RPM"
            active: root.driveActive || root.regenActive
            accent: root.driveColor
            onXChanged: wires.requestPaint()
            onYChanged: wires.requestPaint()
        }
    }
}
