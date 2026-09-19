import QtQuick
import EBoatHMI

/*!
    Open arc gauge shared by the speed and energy clusters.

    The glow is faked with a wider, low opacity copy of the progress stroke so
    that no blur or ShaderEffect is needed. Angles follow the Canvas
    convention: 0 points right, positive values turn clockwise.
*/
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100

    property real startAngleDeg: 135
    property real sweepDeg: 270
    // Sweeps counter clockwise, used to mirror the right hand cluster.
    property bool mirrored: false

    property real thickness: 14
    property color progressColor: Theme.accent
    property color trackColor: Theme.alpha(Theme.textSecondary, 0.18)
    property int tickCount: 0

    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / (to - from)))

    // Animated stand-in for ratio, so the needle glides instead of stepping
    // every time the telemetry tick lands.
    property real sweptRatio: ratio

    Behavior on sweptRatio {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    onSweptRatioChanged: arc.requestPaint()
    onProgressColorChanged: arc.requestPaint()

    Canvas {
        id: arc
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            const cx = width / 2
            const cy = height / 2
            const radius = Math.min(width, height) / 2 - root.thickness / 2 - 3
            if (radius <= 0)
                return

            const start = root.startAngleDeg * Math.PI / 180
            const sweep = root.sweepDeg * Math.PI / 180 * (root.mirrored ? -1 : 1)

            // ── Track — drawn as a filled annular sector (donut segment) ──
            // Using fill instead of stroke eliminates all lineCap artefacts:
            // no rounded bumps (round) and no flat diagonal cuts (butt).
            // The shape is just the geometric ring between outerR and innerR.
            const outerR = radius + root.thickness / 2
            const innerR = radius - root.thickness / 2
            const endAngle = start + sweep

            ctx.fillStyle = root.trackColor
            ctx.beginPath()
            // Outer edge: forward
            ctx.arc(cx, cy, outerR, start, endAngle, root.mirrored)
            // Inner edge: reverse (closes the donut)
            ctx.arc(cx, cy, innerR, endAngle, start, !root.mirrored)
            ctx.closePath()
            ctx.fill()

            // ── Tick marks ─────────────────────────────────────────────────
            if (root.tickCount > 1) {
                ctx.strokeStyle = Theme.alpha(Theme.textSecondary, 0.28)
                ctx.lineWidth   = 1.5
                ctx.lineCap     = "butt"
                const tickInner = innerR - 4
                for (let i = 0; i < root.tickCount; ++i) {
                    const a = start + sweep * (i / (root.tickCount - 1))
                    ctx.beginPath()
                    ctx.moveTo(cx + innerR * Math.cos(a),        cy + innerR * Math.sin(a))
                    ctx.lineTo(cx + tickInner * Math.cos(a),     cy + tickInner * Math.sin(a))
                    ctx.stroke()
                }
            }

            const swept = root.sweptRatio
            if (swept <= 0.002)
                return

            const end = start + sweep * swept

            // ── Glow halo — wider stroke, low opacity ─────────────────────
            ctx.lineCap     = "round"
            ctx.strokeStyle = root.progressColor
            ctx.globalAlpha = 0.16
            ctx.lineWidth   = root.thickness + 12
            ctx.beginPath()
            ctx.arc(cx, cy, radius, start, end, root.mirrored)
            ctx.stroke()

            // ── Progress arc — solid, rounded end cap ─────────────────────
            ctx.globalAlpha = 1.0
            ctx.lineWidth   = root.thickness
            ctx.beginPath()
            ctx.arc(cx, cy, radius, start, end, root.mirrored)
            ctx.stroke()

            // ── Bright dot at the sweep head ──────────────────────────────
            ctx.fillStyle = Theme.textPrimary
            ctx.beginPath()
            ctx.arc(cx + radius * Math.cos(end), cy + radius * Math.sin(end),
                    root.thickness * 0.30, 0, 2 * Math.PI)
            ctx.fill()
        }
    }
}
