import QtQuick
import EBoatHMI

/*!
    Vector icon set drawn with Canvas. Every glyph is designed on a 24 x 24
    grid and scaled to the item size, so no image resource is needed and the
    look is identical on every machine (no emoji, no font dependency).
*/
Item {
    id: root

    property string name: ""
    property color  tint: Theme.textSecondary
    property real   strokeWidth: 2
    // For "signal" icon only: 0–4 filled bars. -1 = all filled (default)
    property int    signalLevel: -1

    implicitWidth: 24
    implicitHeight: 24

    onNameChanged:        canvas.requestPaint()
    onTintChanged:        canvas.requestPaint()
    onStrokeWidthChanged: canvas.requestPaint()
    onSignalLevelChanged: canvas.requestPaint()

    function path(ctx, points, close) {
        ctx.beginPath()
        ctx.moveTo(points[0], points[1])
        for (let i = 2; i < points.length; i += 2)
            ctx.lineTo(points[i], points[i + 1])
        if (close)
            ctx.closePath()
    }

    function line(ctx, x1, y1, x2, y2) {
        ctx.beginPath()
        ctx.moveTo(x1, y1)
        ctx.lineTo(x2, y2)
        ctx.stroke()
    }

    function disc(ctx, cx, cy, r, filled) {
        ctx.beginPath()
        ctx.arc(cx, cy, r, 0, 2 * Math.PI)
        if (filled)
            ctx.fill()
        else
            ctx.stroke()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.scale(width / 24, height / 24)
            ctx.strokeStyle = root.tint
            ctx.fillStyle = root.tint
            ctx.lineWidth = root.strokeWidth
            ctx.lineJoin = "round"
            ctx.lineCap = "round"

            switch (root.name) {
            case "boat":
                root.path(ctx, [3.5, 13.5, 20.5, 13.5, 16.5, 19.5, 7.5, 19.5], true)
                ctx.stroke()
                root.path(ctx, [9.5, 13.5, 9.5, 8.5, 15, 8.5, 15, 13.5], false)
                ctx.stroke()
                root.line(ctx, 12, 8.5, 12, 4.5)
                break

            case "can":
                ctx.strokeRect(6.5, 6.5, 11, 11)
                root.line(ctx, 3, 9.5, 6.5, 9.5)
                root.line(ctx, 3, 12, 6.5, 12)
                root.line(ctx, 3, 14.5, 6.5, 14.5)
                root.line(ctx, 17.5, 9.5, 21, 9.5)
                root.line(ctx, 17.5, 12, 21, 12)
                root.line(ctx, 17.5, 14.5, 21, 14.5)
                break

            case "gps":
                root.disc(ctx, 12, 9.5, 5, false)
                root.path(ctx, [7.7, 13, 12, 20.5, 16.3, 13], false)
                ctx.stroke()
                root.disc(ctx, 12, 9.5, 1.8, true)
                break

            case "signal": {
                // 4 ascending bars (bars shifted up so centroid ≈ grid centre).
                // signalLevel -1 = all bright; 0 = all dim; 1–4 = fill that many.
                const sigBars = [
                    [3,  14.5, 2.8,  4   ],   // bar 1 — shortest
                    [8,  11.3, 2.8,  7.2 ],   // bar 2
                    [13,  8.1, 2.8, 10.4 ],   // bar 3
                    [18,  4.5, 2.8, 14   ],   // bar 4 — tallest
                ]
                const lvl = root.signalLevel
                for (let si = 0; si < sigBars.length; si++) {
                    const b = sigBars[si]
                    // Filled if level is "all" (-1) or bar index < level
                    ctx.globalAlpha = (lvl < 0 || si < lvl) ? 1.0 : 0.22
                    ctx.fillRect(b[0], b[1], b[2], b[3])
                }
                ctx.globalAlpha = 1.0
                break
            }

            case "warning":
                root.path(ctx, [12, 3.5, 21.5, 20, 2.5, 20], true)
                ctx.stroke()
                root.line(ctx, 12, 9.5, 12, 14.5)
                root.disc(ctx, 12, 17.4, 1.1, true)
                break

            case "clock":
                root.disc(ctx, 12, 12, 8.8, false)
                root.line(ctx, 12, 12, 12, 6.8)
                root.line(ctx, 12, 12, 16, 13.5)
                break

            case "tacho":
                root.disc(ctx, 12, 12, 8.8, false)
                root.line(ctx, 12, 12, 17, 8)
                root.disc(ctx, 12, 12, 1.6, true)
                break

            case "gauge":
                ctx.beginPath()
                ctx.arc(12, 16, 8.5, Math.PI, 2 * Math.PI)
                ctx.stroke()
                root.line(ctx, 12, 16, 7, 10.5)
                root.disc(ctx, 12, 16, 1.6, true)
                break

            case "bolt":
                root.path(ctx, [13, 2.5, 6.5, 13.5, 11, 13.5, 10, 21.5, 17.5, 10, 13, 10], true)
                ctx.fill()
                break

            case "gear":
                root.line(ctx, 12, 19, 12, 9)
                root.disc(ctx, 12, 6.4, 2.6, false)
                root.line(ctx, 7, 19.6, 17, 19.6)
                break

            case "compass":
                root.disc(ctx, 12, 12, 8.8, false)
                root.path(ctx, [12, 4.4, 15.6, 12.2, 8.4, 12.2], true)
                ctx.fill()
                root.path(ctx, [12, 19.6, 15.6, 12.2, 8.4, 12.2], true)
                ctx.stroke()
                break

            case "thermometer":
                ctx.lineWidth = 3.4
                root.line(ctx, 12, 4.5, 12, 14.5)
                ctx.lineWidth = root.strokeWidth
                root.disc(ctx, 12, 17.2, 3.4, true)
                ctx.lineWidth = 1.4
                root.line(ctx, 15.5, 7, 17.5, 7)
                root.line(ctx, 15.5, 10, 17.5, 10)
                break

            // Traction motor: housing with a rotor and an output shaft.
            case "motor":
                ctx.strokeRect(3, 7, 13.5, 10)
                root.disc(ctx, 9.75, 12, 3, false)
                root.line(ctx, 16.5, 12, 21, 12)
                break

            case "chevronRight":
                root.path(ctx, [9.5, 5.5, 16, 12, 9.5, 18.5], false)
                ctx.stroke()
                break

            // Motor controller / inverter: enclosure with a switching waveform.
            case "chip":
                ctx.strokeRect(4, 5.5, 16, 13)
                root.path(ctx, [7.5, 15, 10, 9, 14, 15, 16.5, 9], false)
                ctx.stroke()
                break

            case "battery":
                ctx.strokeRect(2.5, 7.5, 17, 9)
                ctx.fillRect(20, 10.3, 2.2, 3.4)
                ctx.fillRect(5, 10, 7.5, 4)
                break

            case "current":
                root.line(ctx, 8, 4.5, 8, 16.5)
                root.path(ctx, [8, 20.5, 5.2, 16, 10.8, 16], true)
                ctx.fill()
                root.line(ctx, 16, 19.5, 16, 7.5)
                root.path(ctx, [16, 3.5, 13.2, 8, 18.8, 8], true)
                ctx.fill()
                break

            case "range":
                root.line(ctx, 5, 21, 9.5, 4)
                root.line(ctx, 19, 21, 14.5, 4)
                root.line(ctx, 12, 19.5, 12, 16.5)
                root.line(ctx, 12, 13.5, 12, 10.5)
                root.line(ctx, 12, 7.5, 12, 5)
                break

            case "map":
                root.path(ctx, [3, 6.5, 9, 4.2, 15, 6.5, 21, 4.2,
                                21, 17.5, 15, 19.8, 9, 17.5, 3, 19.8], true)
                ctx.stroke()
                root.line(ctx, 9, 4.2, 9, 17.5)
                root.line(ctx, 15, 6.5, 15, 19.8)
                break

            // ------------------------------------------- maintenance glyphs
            case "backspace":
                root.path(ctx, [9.5, 5, 21, 5, 21, 19, 9.5, 19, 2.5, 12], true)
                ctx.stroke()
                ctx.lineWidth = 1.8
                root.line(ctx, 12.8, 9.2, 17.6, 14.8)
                root.line(ctx, 17.6, 9.2, 12.8, 14.8)
                break

            case "check":
                ctx.lineWidth = 2.6
                root.path(ctx, [4.5, 12.6, 9.6, 17.8, 19.5, 6.4], false)
                ctx.stroke()
                break

            case "power":
                ctx.beginPath()
                ctx.arc(12, 13.2, 7.4, -0.96, 4.1)
                ctx.stroke()
                root.line(ctx, 12, 3.2, 12, 11.2)
                break

            case "restart":
                ctx.beginPath()
                ctx.arc(12, 12.6, 7.4, -0.5, 4.5)
                ctx.stroke()
                root.path(ctx, [15.2, 6.6, 20.2, 3.6, 20.4, 9.8], true)
                ctx.fill()
                break

            case "exit":
                root.path(ctx, [13, 4.5, 4.5, 4.5, 4.5, 19.5, 13, 19.5], false)
                ctx.stroke()
                root.line(ctx, 10.5, 12, 18.4, 12)
                root.path(ctx, [21.5, 12, 17.4, 8.8, 17.4, 15.2], true)
                ctx.fill()
                break

            case "wrench":
                root.path(ctx, [8.3, 3.4, 12.3, 3.4, 14.3, 6.9, 12.3, 10.4,
                                8.3, 10.4, 6.3, 6.9], true)
                ctx.stroke()
                ctx.lineWidth = 3.2
                root.line(ctx, 11.4, 11.6, 17.4, 20.2)
                break

            case "key":
                root.disc(ctx, 7.6, 8.2, 3.7, false)
                root.line(ctx, 10.3, 10.9, 19.6, 20.2)
                root.line(ctx, 16.5, 17.1, 18.7, 14.9)
                root.line(ctx, 13.7, 14.3, 15.5, 12.5)
                break

            case "lock":
                ctx.strokeRect(5.5, 10.8, 13, 9.2)
                ctx.beginPath()
                ctx.arc(12, 10.8, 4.2, Math.PI, 2 * Math.PI)
                ctx.stroke()
                root.disc(ctx, 12, 15.4, 1.5, true)
                break

            // HMI display / monitor panel.
            case "monitor":
                ctx.strokeRect(3, 4.5, 18, 12.5)    // screen frame
                root.line(ctx, 3, 7.5, 21, 7.5)     // title-bar separator
                root.line(ctx, 12, 17, 12, 20)       // stand
                root.line(ctx, 8, 20, 16, 20)        // base
                break

            // "Exit fullscreen / switch to windowed" — outer screen frame with
            // a smaller inner window, suggesting shrink-to-window.
            case "windowed":
                ctx.lineWidth = 1.8
                ctx.strokeRect(2.5, 5, 19, 14)      // full-screen frame
                ctx.lineWidth = 1.4
                ctx.strokeRect(7, 9, 10, 7)          // inner windowed box
                root.line(ctx, 7, 11.5, 17, 11.5)   // title bar line
                break

            // Sliders read much better than a cog at 20 px.
            case "settings":
                root.line(ctx, 3.5, 6.5, 20.5, 6.5)
                root.line(ctx, 3.5, 12, 20.5, 12)
                root.line(ctx, 3.5, 17.5, 20.5, 17.5)
                root.disc(ctx, 8, 6.5, 2.6, true)
                root.disc(ctx, 15.5, 12, 2.6, true)
                root.disc(ctx, 10.5, 17.5, 2.6, true)
                break

            default:
                break
            }
        }
    }
}
