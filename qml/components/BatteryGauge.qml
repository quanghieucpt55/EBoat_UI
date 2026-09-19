import QtQuick
import EBoatHMI

/*!
    Circular state-of-charge indicator drawn with Canvas so that no image
    resources are required.
*/
Item {
    id: root

    property real soc: 0
    property bool charging: false
    property int thickness: 16

    readonly property color socColor: soc < 20 ? Theme.danger
                                               : (soc < 40 ? Theme.warning : Theme.normal)

    implicitWidth: 180
    implicitHeight: 180

    onSocChanged: ring.requestPaint()
    onSocColorChanged: ring.requestPaint()

    Canvas {
        id: ring
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            const cx = width / 2
            const cy = height / 2
            const r = Math.min(width, height) / 2 - root.thickness / 2 - 2
            const start = -Math.PI / 2

            ctx.lineWidth = root.thickness
            ctx.lineCap = "butt"

            ctx.beginPath()
            ctx.strokeStyle = Theme.panelAlt
            ctx.arc(cx, cy, r, 0, 2 * Math.PI)
            ctx.stroke()

            const sweep = 2 * Math.PI * Math.min(1, Math.max(0, root.soc / 100))
            if (sweep > 0) {
                ctx.beginPath()
                ctx.strokeStyle = root.socColor
                ctx.arc(cx, cy, r, start, start + sweep)
                ctx.stroke()
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.soc.toFixed(0) + "%"
            color: root.socColor
            font.pixelSize: Math.round(root.height * 0.30)
            font.bold: true
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.charging ? qsTr("ĐANG NẠP") : qsTr("SOC")
            color: root.charging ? Theme.accent : Theme.textSecondary
            font.pixelSize: Theme.fontLabel
            font.letterSpacing: 1.4
        }
    }
}
