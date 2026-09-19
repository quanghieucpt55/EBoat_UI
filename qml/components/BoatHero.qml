pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Centre stage of the operating page.

    The artwork is a fixed three quarter aerial render: bow towards the upper
    right, stern towards the lower left. Two consequences drive everything
    below.

    First, the image is never rotated. Turning a fixed perspective render by
    the heading would spin the whole scene including its lighting and shadows,
    which reads as broken rather than as a turn. Heading is reported by the
    compass chip on the page instead.

    Second, the water layers cannot be the symmetric horizontal ellipses a top
    down view would allow. The glow, the rings and the foam trail are all
    built in a frame rotated onto the hull axis, so they sit under the hull and
    run astern in the same perspective as the render.
*/
Item {
    id: root

    property real speedRatio: 0
    property color tint: Theme.accent

    // Measured from the render, as fractions of the drawn image. The hull axis
    // is the line from the transom to the bow tip at the waterline.
    readonly property real sternU: 0.15
    readonly property real sternV: 0.80
    readonly property real bowU: 0.95
    readonly property real bowV: 0.44

    // Falls back to the 4:3 of the shipped artwork until the image reports its
    // own geometry, so the layout never jumps on startup.
    readonly property real artAspect: art.implicitWidth > 0 && art.implicitHeight > 0
                                      ? art.implicitWidth / art.implicitHeight
                                      : 4 / 3

    // Largest size that fits the stage while keeping the aspect ratio. The
    // height allowance is generous enough that the width always binds, so the
    // vessel keeps one size whether or not the alarm strip is pushing the
    // stage shorter.
    readonly property real artWidth: Math.min(width - 6, height * 0.90 * artAspect)
    readonly property real artHeight: artWidth / artAspect
    readonly property real artX: (width - artWidth) / 2
    // Centred rather than pinned to the top: the render carries symmetric
    // transparent margins, so centring the box also centres the hull and the
    // stage no longer has all of its slack piled up underneath the vessel.
    readonly property real artY: Math.round((height - artHeight) / 2)

    readonly property real hullAxisRad: Math.atan2((bowV - sternV) * artHeight,
                                                  (bowU - sternU) * artWidth)

    // Foam runs the opposite way along the same screen axis.
    readonly property real asternDeg: hullAxisRad * 180 / Math.PI + 180

    readonly property real glowMajor: artWidth * 0.40
    readonly property real glowMinor: artWidth * 0.095

    // Soft cyan pool under the hull plus two faint surface rings. Drawn once
    // per resize: nothing here follows the telemetry, so the canvas never
    // repaints while the boat is running.
    Canvas {
        id: stage
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            if (root.glowMajor <= 1)
                return

            ctx.save()
            ctx.translate(root.artX + root.artWidth * 0.50,
                          root.artY + root.artHeight * 0.74)
            ctx.rotate(root.hullAxisRad)

            // Stacked translucent ellipses instead of a radial gradient: the
            // falloff stays smooth and it cannot be clipped into a hard edge
            // by the canvas bounds.
            const steps = 9
            ctx.fillStyle = Theme.alpha(root.tint, 0.024)
            for (let i = steps; i >= 1; --i) {
                const f = i / steps
                const rw = root.glowMajor * f
                const rh = root.glowMinor * f
                ctx.beginPath()
                ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                ctx.fill()
            }

            ctx.restore()
        }
    }

    // Animated water-surface rings: two static definition rings plus three
    // expanding rings that create a continuous ripple / wake effect.
    // Kept in a separate Canvas so the static glow above is never repainted.
    Canvas {
        id: waveStage
        anchors.fill: parent
        antialiasing: true

        // wavePhase drives 3 staggered expanding rings (0 → 1, looping).
        property real wavePhase: 0
        onWavePhaseChanged: requestPaint()

        NumberAnimation on wavePhase {
            from: 0; to: 1
            duration: 2600
            loops: Animation.Infinite
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            if (root.glowMajor <= 1)
                return

            ctx.save()
            ctx.translate(root.artX + root.artWidth * 0.50,
                          root.artY + root.artHeight * 0.74)
            ctx.rotate(root.hullAxisRad)

            // ── Two definition rings (static visual anchor) ──────────────
            ctx.lineWidth = 1.4
            const def = [
                { scale: 1.00, alpha: 0.15 },
                { scale: 1.18, alpha: 0.07 }
            ]
            for (let d = 0; d < def.length; ++d) {
                const rw = root.glowMajor * def[d].scale
                const rh = root.glowMinor * def[d].scale
                ctx.strokeStyle = Theme.alpha(root.tint, def[d].alpha)
                ctx.beginPath()
                ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                ctx.stroke()
            }

            // ── Three staggered expanding rings (ripple / wave) ───────────
            const waveCount = 3
            for (let w = 0; w < waveCount; ++w) {
                const p = (waveStage.wavePhase + w / waveCount) % 1.0
                const scale = 1.18 + p * 0.90
                const alpha = (1.0 - p) * 0.13
                if (alpha < 0.005) continue
                const rw = root.glowMajor * scale
                const rh = root.glowMinor * scale
                ctx.lineWidth = 1.1
                ctx.strokeStyle = Theme.alpha(root.tint, alpha)
                ctx.beginPath()
                ctx.ellipse(-rw, -rh, rw * 2, rh * 2)
                ctx.stroke()
            }

            ctx.restore()
        }
    }

    Image {
        id: art
        x: root.artX
        y: root.artY
        width: root.artWidth
        height: root.artHeight
        // Resolves against this file's own resource path, so it follows the
        // module URI: qrc:/qt/qml/EBoatHMI/qml/components/ -> assets/boat/.
        source: "../../assets/boat/boat_hero.png"
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true

        onStatusChanged: {
            if (status === Image.Error)
                console.warn("BoatHero: không tải được", source)
        }
    }
}
