pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Spinner tải trang — track tĩnh + cung quay bằng rotation.
    Không dùng BusyIndicator / spinner CSS của web (hay bị nét đôi trên WebEngine).
*/
Item {
    id: root

    property color accent: Theme.cyan
    property color track: Theme.alpha(Theme.textSecondary, 0.22)
    property real lineWidth: 3.2
    property bool running: true

    implicitWidth: 44
    implicitHeight: 44

    Rectangle {
        anchors.fill: parent
        radius: width * 0.5
        color: "transparent"
        border.width: root.lineWidth
        border.color: root.track
    }

    Canvas {
        id: arc
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Cooperative

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const cx = width * 0.5
            const cy = height * 0.5
            const r = Math.min(cx, cy) - root.lineWidth * 0.5 - 0.5
            ctx.strokeStyle = root.accent
            ctx.lineWidth = root.lineWidth
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.arc(cx, cy, r, -Math.PI * 0.5, Math.PI * 0.85, false)
            ctx.stroke()
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: 850
            loops: Animation.Infinite
            running: root.running && root.visible && root.width > 0
        }
    }

    onAccentChanged: arc.requestPaint()
    onLineWidthChanged: arc.requestPaint()
}
