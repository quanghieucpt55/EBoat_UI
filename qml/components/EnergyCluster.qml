import QtQuick
import EBoatHMI

/*!
    Right hand cluster: state of charge on the arc plus the pack state pill.

    Range, voltage and current used to hang underneath; they moved into the
    shared telemetry strip. The state pill stays here because charging or
    discharging is what gives the percentage its meaning.
*/
Item {
    id: root

    property real soc: 0
    property real current: 0

    property int ringSize: 240

    readonly property bool charging: current < -0.5
    readonly property bool discharging: current > 0.5

    readonly property color socColor: soc < 10 ? Theme.danger
                                              : (soc < 20 ? Theme.warning : Theme.normal)

    readonly property string stateText: charging ? qsTr("ĐANG NẠP")
                                                 : (discharging ? qsTr("ĐANG XẢ") : qsTr("SẴN SÀNG"))

    readonly property color stateColor: charging ? Theme.normal
                                                 : (discharging ? Theme.accent : Theme.textSecondary)

    property real shownSoc: soc

    Behavior on shownSoc {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    implicitHeight: statePill.y + statePill.height

    Text {
        anchors.horizontalCenter: ring.horizontalCenter
        y: 0
        text: qsTr("NĂNG LƯỢNG")
        color: Theme.textSecondary
        font.pixelSize: Theme.fontNano
        font.letterSpacing: 3
    }

    ArcGauge {
        id: ring
        width: root.ringSize
        height: root.ringSize
        x: (root.width - width) / 2
        y: 24
        value: root.shownSoc
        to: 100
        thickness: 15
        tickCount: 6
        // Mirrors the speed arc so the two clusters read as a pair of wings.
        startAngleDeg: 45
        mirrored: true
        progressColor: root.socColor
    }

    Column {
        anchors.centerIn: ring
        spacing: -8

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.shownSoc.toFixed(0) + "%"
            color: root.socColor
            font.pixelSize: Math.round(root.ringSize * 0.32)
            font.bold: true
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("PIN")
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMicro
            font.letterSpacing: 3
        }
    }

    // While charging a soft highlight drifts towards the battery icon on the
    // left; it only animates in that state.
    Rectangle {
        id: statePill
        height: 32
        radius: 16
        anchors.horizontalCenter: parent.horizontalCenter
        y: ring.y + ring.height + 16
        width: stateRow.width + 32
        color: Theme.alpha(root.stateColor, 0.14)
        clip: true

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Canvas-based highlight so the clip path follows the exact capsule
        // shape (radius = height/2) rather than the item's bounding rectangle.
        // A plain Rectangle child with clip:true is clipped to a rectangle,
        // not the rounded pill — Canvas ctx.clip() fixes that.
        Canvas {
            id: chargeSheenCanvas
            anchors.fill: parent
            visible: root.charging

            // sheenX drives the animation; requestPaint is the bridge.
            property real sheenX: 0
            onSheenXChanged: requestPaint()

            NumberAnimation on sheenX {
                running: root.charging
                from: statePill.width + 50
                to: -50
                duration: 1400
                loops: Animation.Infinite
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)

                // Capsule clip: four arcs join smoothly at the midpoints of
                // each straight edge (there are none — it is fully round).
                const r = height / 2
                ctx.save()
                ctx.beginPath()
                ctx.arc(r,         r,          r,  Math.PI,       -Math.PI / 2)
                ctx.arc(width - r, r,          r, -Math.PI / 2,    0)
                ctx.arc(width - r, height - r, r,  0,              Math.PI / 2)
                ctx.arc(r,         height - r, r,  Math.PI / 2,    Math.PI)
                ctx.closePath()
                ctx.clip()

                // Soft highlight that slides from right to left.
                const sheenW = 52
                const g = ctx.createLinearGradient(sheenX, 0, sheenX + sheenW, 0)
                g.addColorStop(0.0, Qt.rgba(0, 0, 0, 0))
                g.addColorStop(0.5, Theme.alpha(Theme.normal, 0.55))
                g.addColorStop(1.0, Qt.rgba(0, 0, 0, 0))
                ctx.fillStyle = g
                ctx.fillRect(0, 0, width, height)
                ctx.restore()
            }
        }

        Row {
            id: stateRow
            anchors.centerIn: parent
            spacing: 8

            HmiIcon {
                name: root.charging ? "bolt" : (root.discharging ? "current" : "battery")
                tint: root.stateColor
                width: 17
                height: 17
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.stateText
                color: root.stateColor
                font.pixelSize: Theme.fontMicro
                font.bold: true
                font.letterSpacing: 1.6
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
