import QtQuick
import EBoatHMI

/*!
    Open arc gauge — track stroke mảnh, progress cyan; tâm vẽ = tâm canvas vuông.
*/
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100

    property real startAngleDeg: 135
    property real sweepDeg: 270
    property bool mirrored: false

    property real thickness: 14
    property color progressColor: Theme.accent
    property color trackColor: Theme.alpha(Theme.textSecondary, 0.22)
    property int tickCount: 0
    property int minorTicksPerMajor: 0
    /*! Dương = co vào trong, âm = đẩy ra ngoài (dùng chồng nhiều vòng). */
    property real radiusOffset: 0
    /*! Chấm đầu mũi progress — tắt với vòng phụ cho gọn. */
    property bool showEndpoint: true

    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / (to - from)))
    property real sweptRatio: ratio
    /*! Tắt khi cạnh WebEngine — tránh Canvas + Behavior tranh GPU */
    property bool animateValue: true

    Behavior on sweptRatio {
        enabled: root.animateValue
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    onSweptRatioChanged:    arc.requestPaint()
    onProgressColorChanged: arc.requestPaint()
    onTrackColorChanged:    arc.requestPaint()
    onTickCountChanged:     arc.requestPaint()
    onRadiusOffsetChanged:  arc.requestPaint()
    onShowEndpointChanged:  arc.requestPaint()
    onWidthChanged:         arc.requestPaint()
    onHeightChanged:        arc.requestPaint()

    Canvas {
        id: arc
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            // Tâm hình học của widget (widget phải vuông khi đặt trong thẻ)
            const cx = width / 2
            const cy = height / 2
            const edgePad = root.thickness / 2 + 8
            const radius = Math.min(width, height) / 2 - edgePad - root.radiusOffset
            if (radius <= 0)
                return

            const start = root.startAngleDeg * Math.PI / 180
            const sweep = root.sweepDeg * Math.PI / 180 * (root.mirrored ? -1 : 1)
            const halfT = root.thickness / 2
            const innerR = radius - halfT
            const steps = 144

            function angleAt(t) {
                return start + sweep * t
            }

            function point(r, a) {
                return { x: cx + r * Math.cos(a), y: cy + r * Math.sin(a) }
            }

            // Track mảnh — stroke only, butt (đối xứng hai đầu)
            ctx.strokeStyle = root.trackColor
            ctx.lineWidth   = root.thickness
            ctx.lineCap     = "butt"
            ctx.lineJoin    = "round"
            ctx.beginPath()
            for (let i = 0; i <= steps; ++i) {
                const p = point(radius, angleAt(i / steps))
                if (i === 0)
                    ctx.moveTo(p.x, p.y)
                else
                    ctx.lineTo(p.x, p.y)
            }
            ctx.stroke()

            if (root.tickCount > 1) {
                const majorInner = innerR - 7
                const minorInner = innerR - 4
                const majors = root.tickCount
                const minors = Math.max(0, root.minorTicksPerMajor)

                for (let i = 0; i < majors; ++i) {
                    const tMajor = i / (majors - 1)
                    const aM = angleAt(tMajor)
                    const p0 = point(innerR - 1, aM)
                    const p1 = point(majorInner, aM)
                    ctx.strokeStyle = Theme.alpha(Theme.textSecondary, 0.55)
                    ctx.lineWidth = 1.6
                    ctx.lineCap = "butt"
                    ctx.beginPath()
                    ctx.moveTo(p0.x, p0.y)
                    ctx.lineTo(p1.x, p1.y)
                    ctx.stroke()

                    if (minors > 0 && i < majors - 1) {
                        for (let m = 1; m <= minors; ++m) {
                            const t = tMajor + (1 / (majors - 1)) * (m / (minors + 1))
                            const a = angleAt(t)
                            const q0 = point(innerR - 1, a)
                            const q1 = point(minorInner, a)
                            ctx.strokeStyle = Theme.alpha(Theme.textSecondary, 0.28)
                            ctx.lineWidth = 1.1
                            ctx.beginPath()
                            ctx.moveTo(q0.x, q0.y)
                            ctx.lineTo(q1.x, q1.y)
                            ctx.stroke()
                        }
                    }
                }
            }

            const swept = root.sweptRatio
            if (swept <= 0.002)
                return

            const progSteps = Math.max(10, Math.round(steps * swept))
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = root.progressColor
            ctx.lineWidth = root.thickness
            ctx.beginPath()
            for (let i = 0; i <= progSteps; ++i) {
                const p = point(radius, angleAt(swept * (i / progSteps)))
                if (i === 0)
                    ctx.moveTo(p.x, p.y)
                else
                    ctx.lineTo(p.x, p.y)
            }
            ctx.stroke()

            if (root.showEndpoint) {
                const tip = point(radius, angleAt(swept))
                ctx.fillStyle = Theme.textPrimary
                ctx.beginPath()
                ctx.arc(tip.x, tip.y, root.thickness * 0.30, 0, 2 * Math.PI)
                ctx.fill()
            }
        }
    }
}
