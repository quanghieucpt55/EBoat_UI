pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import EBoatHMI

/*!
    Trang BẢN ĐỒ — bản đồ hàng hải thật (trái) + cột thông số hành trình (phải):
    LA BÀN · TỐC ĐỘ & HÀNH TRÌNH · VỊ TRÍ GPS.
*/
Item {
    id: root

    readonly property int pad: 10
    readonly property int gap: 10
    readonly property int rightW: Math.max(216, Math.min(264, Math.round((width - 2 * pad - gap) * 0.285)))
    readonly property int mapW: width - 2 * pad - gap - rightW

    readonly property real maxSpeed: Theme.displaySpeedMax(30)
    readonly property real headingNorm: ((Math.round(Telemetry.headingDeg) % 360) + 360) % 360

    readonly property color rangeTone: Telemetry.batterySoc < 10 ? Theme.danger
                                     : Telemetry.batterySoc < 20 ? Theme.warning
                                     : Theme.green

    readonly property color tripTone: Telemetry.tripState === 2 ? Theme.green
                                    : Telemetry.tripState === 3 ? Theme.warning
                                    : Telemetry.tripState === 1 ? Theme.cyan
                                    : Theme.cardLabel

    function formatDistanceM(meters) {
        if (meters < 1000)
            return Math.round(meters) + " m"
        return (meters / 1000).toFixed(2) + " km"
    }

    function formatDurationS(totalSec) {
        const s = Math.max(0, Math.floor(totalSec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const sec = s % 60
        if (h > 0)
            return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
        return String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
    }

    // ── Thành phần dùng lại ───────────────────────────────────────────────
    component CardFrame: Rectangle {
        default property alias content: inner.data

        radius: 10
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.38)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0F2637" }
            GradientStop { position: 1.0; color: "#0A1B28" }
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

        Item {
            id: inner
            anchors.fill: parent
        }
    }

    component CardHeader: Item {
        id: head

        property string iconName: ""
        property string title: ""
        property string badge: ""
        property color badgeColor: Theme.cyan

        height: 24

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            HmiIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: head.iconName
                tint: Theme.cyan
                width: 16
                height: 16
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, (badgePill.visible ? badgePill.x : head.width) - 16 - 5 - 6)
                elide: Text.ElideRight
                text: head.title
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.7
            }
        }

        Rectangle {
            id: badgePill
            visible: head.badge.length > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            radius: 10
            width: badgeText.implicitWidth + 12
            color: Theme.alpha(head.badgeColor, 0.16)
            border.width: 1
            border.color: Theme.alpha(head.badgeColor, 0.65)

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: head.badge
                color: head.badgeColor
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.3
            }
        }
    }

    component InsetBox: Rectangle {
        id: box
        property string label: ""
        property string value: ""
        property color valueColor: Theme.cardValue

        radius: 7
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.18)

        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            spacing: 2

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: box.label
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.4
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: box.value
                color: box.valueColor
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.bold: true
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebarMid
    }

    // ═════════════════════════ BẢN ĐỒ (trái) ═════════════════════════
    Rectangle {
        id: mapCard
        x: root.pad
        y: root.pad
        width: root.mapW
        height: root.height - 2 * root.pad
        radius: 8
        color: "#071822"
        clip: true

        MarineMapCanvas {
            id: marineMap
            anchors.fill: parent
            boatLatitude: Telemetry.latitude
            boatLongitude: Telemetry.longitude
            headingDeg: Telemetry.headingDeg
            speedKmh: Telemetry.speedKmh
            gpsConnected: Telemetry.gpsConnected
            networkConnected: Telemetry.panelNetworkConnected
            simulated: Telemetry.simulated
            tripId: Telemetry.tripId
            tripActive: Telemetry.tripState >= 2
            hasStartPoint: Telemetry.tripHasStartPoint
            startLat: Telemetry.tripStartLat
            startLon: Telemetry.tripStartLon
        }

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: "transparent"
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.38)
        }
    }

    // ═════════════════════════ CỘT THÔNG SỐ (phải) ═════════════════════════
    ColumnLayout {
        x: root.pad + root.mapW + root.gap
        y: root.pad
        width: root.rightW
        height: root.height - 2 * root.pad
        spacing: 8

        // ── LA BÀN ────────────────────────────────────────────────────
        CardFrame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 196

            CardHeader {
                id: compassHeader
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                anchors.topMargin: 14
                iconName: "compass"
                title: qsTr("LA BÀN")
                badge: [qsTr("BẮC"), qsTr("Đ.BẮC"), qsTr("ĐÔNG"), qsTr("Đ.NAM"),
                        qsTr("NAM"), qsTr("T.NAM"), qsTr("TÂY"), qsTr("T.BẮC")][
                           Math.round(root.headingNorm / 45) % 8]
            }

            Canvas {
                id: compass

                readonly property real dia: Math.max(112, Math.min(parent.width - 24,
                                                                   parent.height - 26 - 14 - 6 - 38 - 12))
                property real heading: Telemetry.headingDeg

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: compassHeader.bottom
                anchors.topMargin: 8
                width: dia
                height: dia
                antialiasing: true

                onHeadingChanged: requestPaint()
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const cx = width / 2
                    const cy = height / 2
                    const R = width / 2 - 3

                    // Mặt số
                    const g = ctx.createRadialGradient(cx, cy, R * 0.45, cx, cy, R)
                    g.addColorStop(0, "#0B2233")
                    g.addColorStop(1, "#051019")
                    ctx.fillStyle = g
                    ctx.beginPath(); ctx.arc(cx, cy, R, 0, 2 * Math.PI); ctx.fill()

                    ctx.strokeStyle = "rgba(36,199,217,0.30)"
                    ctx.lineWidth = 5
                    ctx.beginPath(); ctx.arc(cx, cy, R, 0, 2 * Math.PI); ctx.stroke()
                    ctx.strokeStyle = "rgba(36,199,217,0.85)"
                    ctx.lineWidth = 1.6
                    ctx.beginPath(); ctx.arc(cx, cy, R, 0, 2 * Math.PI); ctx.stroke()
                    ctx.strokeStyle = "rgba(36,199,217,0.22)"
                    ctx.lineWidth = 1
                    ctx.beginPath(); ctx.arc(cx, cy, R - 17, 0, 2 * Math.PI); ctx.stroke()

                    // Vạch chia 5°
                    for (let i = 0; i < 72; ++i) {
                        const a = (i * 5 - 90) * Math.PI / 180
                        const cardinal = (i % 18 === 0)
                        const major = (i % 6 === 0)
                        const len = cardinal ? 12 : (major ? 9 : 5)
                        ctx.strokeStyle = cardinal ? "rgba(244,250,255,0.95)"
                                        : major ? "rgba(156,178,194,0.85)"
                                        : "rgba(120,146,165,0.45)"
                        ctx.lineWidth = cardinal ? 2 : 1
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(a) * (R - 3), cy + Math.sin(a) * (R - 3))
                        ctx.lineTo(cx + Math.cos(a) * (R - 3 - len), cy + Math.sin(a) * (R - 3 - len))
                        ctx.stroke()
                    }

                    // Nhãn B / Đ / N / T
                    const labels = [
                        { a: -90, t: "B", c: "#FF5D6C" },
                        { a: 0,   t: "Đ", c: "#DCE8F0" },
                        { a: 90,  t: "N", c: "#DCE8F0" },
                        { a: 180, t: "T", c: "#DCE8F0" }
                    ]
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "bold " + Math.max(11, Math.round(R * 0.15)) + "px Segoe UI"
                    for (let k = 0; k < labels.length; ++k) {
                        const la = labels[k].a * Math.PI / 180
                        ctx.fillStyle = labels[k].c
                        ctx.fillText(labels[k].t, cx + Math.cos(la) * (R - 29), cy + Math.sin(la) * (R - 29))
                    }

                    // Dấu Bắc đỏ ở 12 giờ
                    ctx.fillStyle = "#FF5D6C"
                    ctx.beginPath()
                    ctx.moveTo(cx, cy - R + 14)
                    ctx.lineTo(cx - 6, cy - R + 2)
                    ctx.lineTo(cx + 6, cy - R + 2)
                    ctx.closePath(); ctx.fill()

                    // Kim hướng mũi tàu
                    const h = (compass.heading - 90) * Math.PI / 180
                    const L = R - 24
                    const w = 6
                    const nx = Math.cos(h)
                    const ny = Math.sin(h)
                    const px = -ny
                    const py = nx

                    ctx.strokeStyle = "rgba(36,199,217,0.25)"
                    ctx.lineWidth = 9
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.moveTo(cx, cy); ctx.lineTo(cx + nx * L, cy + ny * L); ctx.stroke()

                    // đuôi kim (tối)
                    ctx.fillStyle = "#17394D"
                    ctx.beginPath()
                    ctx.moveTo(cx + px * w, cy + py * w)
                    ctx.lineTo(cx - nx * L * 0.42, cy - ny * L * 0.42)
                    ctx.lineTo(cx - px * w, cy - py * w)
                    ctx.closePath(); ctx.fill()

                    // đầu kim (sáng)
                    ctx.fillStyle = "#2FE0F2"
                    ctx.beginPath()
                    ctx.moveTo(cx + nx * L, cy + ny * L)
                    ctx.lineTo(cx + px * w, cy + py * w)
                    ctx.lineTo(cx - px * w, cy - py * w)
                    ctx.closePath(); ctx.fill()

                    // trục
                    ctx.fillStyle = "#F4FAFF"
                    ctx.beginPath(); ctx.arc(cx, cy, 5, 0, 2 * Math.PI); ctx.fill()
                    ctx.fillStyle = "#06131C"
                    ctx.beginPath(); ctx.arc(cx, cy, 2, 0, 2 * Math.PI); ctx.fill()
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: String(root.headingNorm).padStart(3, "0") + "°"
                color: Theme.cardValue
                font.family: Theme.fontFamily
                font.pixelSize: 28
                font.bold: true
                font.letterSpacing: 2
            }
        }

        // ── HÀNH TRÌNH & TỐC ĐỘ (3 thông số chuẩn từ VCU) ─────────────
        CardFrame {
            id: speedCard
            Layout.fillWidth: true
            Layout.preferredHeight: 196
            Layout.minimumHeight: 196

            CardHeader {
                id: speedHeader
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 10
                iconName: "gauge"
                title: qsTr("HÀNH TRÌNH")
                badge: Telemetry.tripStateText
                badgeColor: root.tripTone
            }

            Item {
                id: speedRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: speedHeader.bottom
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 4
                height: speedValue.implicitHeight

                Text {
                    id: speedValue
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: Theme.displaySpeed(Telemetry.speedKmh).toFixed(1)
                    color: Telemetry.speedKmh > 0.5 ? Theme.cyan : Theme.cardValue
                    font.family: Theme.fontFamily
                    font.pixelSize: 24
                    font.bold: true
                }

                Text {
                    id: speedUnitLbl
                    anchors.left: speedValue.right
                    anchors.leftMargin: 6
                    anchors.baseline: speedValue.baseline
                    text: Theme.speedUnit()
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.6
                }
            }

            Rectangle {
                id: speedBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: speedRow.bottom
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 4
                height: 6
                radius: 3
                color: Theme.alpha(Theme.cardLabel, 0.22)

                Rectangle {
                    height: parent.height
                    radius: 3
                    width: Math.max(0, Math.min(1, Theme.displaySpeed(Telemetry.speedKmh) / root.maxSpeed))
                           * parent.width
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#24C7D9" }
                        GradientStop { position: 1.0; color: "#34DFA0" }
                    }
                }
            }

            Grid {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                columns: 2
                columnSpacing: 6
                rowSpacing: 6

                InsetBox {
                    width: (parent.width - 6) / 2
                    height: 44
                    label: qsTr("ĐÃ ĐI")
                    value: root.formatDistanceM(Telemetry.tripDistanceM)
                    valueColor: Telemetry.tripDistanceM > 0 ? Theme.cyan : Theme.cardValue
                }

                InsetBox {
                    width: (parent.width - 6) / 2
                    height: 44
                    label: qsTr("CÁCH ĐIỂM ĐẦU")
                    value: Telemetry.tripDistFromStartValid
                           ? root.formatDistanceM(Telemetry.tripDistFromStartM)
                           : "—"
                    valueColor: Telemetry.tripDistFromStartValid ? Theme.cardValue : Theme.cardLabel
                }

                InsetBox {
                    width: (parent.width - 6) / 2
                    height: 44
                    label: qsTr("THỜI GIAN")
                    value: root.formatDurationS(Telemetry.tripDurationSec)
                }

                InsetBox {
                    width: (parent.width - 6) / 2
                    height: 44
                    label: qsTr("TẦM XA PIN")
                    value: Telemetry.remainingRangeKm.toFixed(0) + " km"
                    valueColor: root.rangeTone
                }
            }
        }

        // ── VỊ TRÍ GPS ─────────────────────────────────────────────────
        CardFrame {
            Layout.fillWidth: true
            Layout.preferredHeight: 122
            Layout.minimumHeight: 122

            CardHeader {
                id: gpsHeader
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                anchors.topMargin: 12
                iconName: "gps"
                title: qsTr("TỌA ĐỘ")
                badge: Telemetry.gpsConnected ? qsTr("GPS OK") : qsTr("MẤT GPS")
                badgeColor: Telemetry.gpsConnected ? Theme.green : Theme.warning
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: gpsHeader.bottom
                anchors.margins: 12
                anchors.topMargin: 8
                spacing: 6

                Rectangle {
                    width: parent.width
                    height: 32
                    radius: 7
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.18)

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("VĨ ĐỘ")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.0
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.abs(marineMap.effectiveBoatLat).toFixed(5)
                              + (marineMap.effectiveBoatLat >= 0 ? "° N" : "° S")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 32
                    radius: 7
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.18)

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("KINH ĐỘ")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.0
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.abs(marineMap.effectiveBoatLon).toFixed(5)
                              + (marineMap.effectiveBoatLon >= 0 ? "° E" : "° W")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                    }
                }
            }
        }
    }
}
