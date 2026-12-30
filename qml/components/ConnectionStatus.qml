import QtQuick
import EBoatHMI

/*!
    Compact link indicator for the slim status bar.
    – level "normal"  → green, no cross
    – level "warning" → orange, no cross   (alarm / degraded)
    – level "danger"  → red  + diagonal cross on icon (connection lost)
*/
Row {
    id: root

    property string iconName:   ""
    property string valueText:  ""
    // "normal" | "warning" | "danger"
    property string level:      "normal"
    // For signal-strength icons: 0–4 bars lit. -1 = all lit (default)
    property int    signalLevel: -1

    readonly property color tone:   Theme.levelColor(level)
    readonly property bool  isLost: level === "danger"

    spacing: 6

    // ── Icon with optional cross overlay ─────────────────────────────────
    Item {
        width:  21
        height: 21
        anchors.verticalCenter: parent.verticalCenter

        HmiIcon {
            id: iconItem
            name:        root.iconName
            tint:        root.tone
            active:      !root.isLost
            strokeWidth: 1.65
            signalLevel: root.signalLevel
            anchors.fill: parent

            Behavior on tint {
                ColorAnimation { duration: Theme.animFast }
            }
        }

        // Diagonal red cross — only visible when the link is lost
        Canvas {
            id: crossCanvas
            anchors.fill: parent
            visible: root.isLost
            opacity: root.isLost ? 1.0 : 0.0

            // Repaint whenever the danger colour or visibility changes
            property color lineColor: root.tone
            onLineColorChanged: requestPaint()
            onVisibleChanged:   if (visible) requestPaint()

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.strokeStyle = lineColor.toString()
                ctx.lineWidth   = 1.8
                ctx.lineCap     = "round"
                // Top-right → bottom-left  ( \ rotated, like a "no" slash )
                ctx.beginPath()
                ctx.moveTo(width - 2, 2)
                ctx.lineTo(2, height - 2)
                ctx.stroke()
            }
        }
    }

    // ── Label ─────────────────────────────────────────────────────────────
    Text {
        text:              root.valueText
        color:             root.tone
        font.pixelSize:    Theme.fontMicro
        font.bold:         true
        font.letterSpacing: 0.6
        anchors.verticalCenter: parent.verticalCenter

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }
}
