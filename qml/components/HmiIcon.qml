import QtQuick
import EBoatHMI

/*!
    Icon HMI — style filled/duotone (fill mềm + nét rõ), tông cyan cabin.
    Vẽ trên lưới 24×24, tint theo trạng thái (xanh/đỏ/cam).
*/
Item {
    id: root

    property string name: ""
    property color  tint: Theme.textSecondary
    property real   strokeWidth: 1.9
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

    function roundRectPath(ctx, x, y, w, h, r) {
        const rr = Math.min(r, w * 0.5, h * 0.5)
        ctx.beginPath()
        ctx.moveTo(x + rr, y)
        ctx.arcTo(x + w, y, x + w, y + h, rr)
        ctx.arcTo(x + w, y + h, x, y + h, rr)
        ctx.arcTo(x, y + h, x, y, rr)
        ctx.arcTo(x, y, x + w, y, rr)
        ctx.closePath()
    }

    /*! Fill mềm + stroke — glyph “đậm” kiểu cockpit. */
    function paintShape(ctx, softAlpha) {
        const a = softAlpha === undefined ? 0.28 : softAlpha
        ctx.globalAlpha = a
        ctx.fill()
        ctx.globalAlpha = 1.0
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
                root.path(ctx, [2.8, 13.2, 21.2, 13.2, 17.2, 20.0, 6.8, 20.0], true)
                root.paintShape(ctx, 0.30)
                root.path(ctx, [9.2, 13.2, 9.2, 7.8, 15.4, 7.8, 15.4, 13.2], true)
                root.paintShape(ctx, 0.18)
                root.line(ctx, 12.3, 7.8, 12.3, 4.2)
                root.disc(ctx, 12.3, 3.6, 1.1, true)
                break

            case "can":
                // Chip MCU — thân filled + chân
                root.roundRectPath(ctx, 6.2, 6.2, 11.6, 11.6, 2.0)
                root.paintShape(ctx, 0.32)
                for (let i = 0; i < 3; i++) {
                    const y = 8.8 + i * 3.2
                    root.line(ctx, 2.6, y, 6.2, y)
                    root.line(ctx, 17.8, y, 21.4, y)
                }
                root.disc(ctx, 12, 12, 2.0, true)
                break

            case "gps":
                // Pin định vị filled
                ctx.beginPath()
                ctx.moveTo(12, 21.2)
                ctx.bezierCurveTo(12, 21.2, 5.2, 14.2, 5.2, 10.0)
                ctx.arc(12, 10.0, 6.8, Math.PI, 0, false)
                ctx.bezierCurveTo(18.8, 14.2, 12, 21.2, 12, 21.2)
                ctx.closePath()
                root.paintShape(ctx, 0.30)
                root.disc(ctx, 12, 10.0, 2.6, false)
                root.disc(ctx, 12, 10.0, 1.3, true)
                break

            case "signal": {
                const sigBars = [
                    [3.2,  14.2, 3.2,  5.0 ],
                    [8.0,  11.0, 3.2,  8.2 ],
                    [12.8,  7.6, 3.2, 11.6 ],
                    [17.6,  4.0, 3.2, 15.2 ],
                ]
                const lvl = root.signalLevel
                for (let si = 0; si < sigBars.length; si++) {
                    const b = sigBars[si]
                    ctx.globalAlpha = (lvl < 0 || si < lvl) ? 1.0 : 0.18
                    root.roundRectPath(ctx, b[0], b[1], b[2], b[3], 1.1)
                    ctx.fill()
                }
                ctx.globalAlpha = 1.0
                break
            }

            case "wifi": {
                // signalLevel: -1 = full; 0 = mất; 1–4 = số đoạn sáng (chấm + 3 cung)
                const lvl = root.signalLevel < 0 ? 4 : root.signalLevel
                const segments = [
                    { kind: "dot" },
                    { kind: "arc", r: 4.2 },
                    { kind: "arc", r: 7.4 },
                    { kind: "arc", r: 10.6 },
                ]
                for (let wi = 0; wi < segments.length; wi++) {
                    const on = wi < lvl
                    ctx.globalAlpha = on ? 1.0 : 0.14
                    ctx.lineWidth = on ? 2.35 : 1.9
                    if (segments[wi].kind === "dot") {
                        root.disc(ctx, 12, 18.4, on ? 1.85 : 1.5, true)
                    } else {
                        ctx.beginPath()
                        ctx.arc(12, 18.4, segments[wi].r, Math.PI * 1.18, Math.PI * 1.82)
                        ctx.stroke()
                    }
                }
                ctx.globalAlpha = 1.0
                ctx.lineWidth = root.strokeWidth
                break
            }

            case "warning":
                root.path(ctx, [12, 2.6, 22.0, 20.4, 2.0, 20.4], true)
                root.paintShape(ctx, 0.34)
                ctx.lineWidth = 2.2
                root.line(ctx, 12, 9.0, 12, 14.4)
                root.disc(ctx, 12, 17.4, 1.35, true)
                break

            case "clock":
                root.disc(ctx, 12, 12, 9.0, false)
                ctx.globalAlpha = 0.16
                root.disc(ctx, 12, 12, 9.0, true)
                ctx.globalAlpha = 1.0
                ctx.lineWidth = 2.15
                root.line(ctx, 12, 12, 12, 6.4)
                root.line(ctx, 12, 12, 16.4, 13.8)
                root.disc(ctx, 12, 12, 1.5, true)
                break

            case "tacho":
                root.disc(ctx, 12, 12, 9.0, false)
                ctx.globalAlpha = 0.16
                root.disc(ctx, 12, 12, 9.0, true)
                ctx.globalAlpha = 1.0
                root.line(ctx, 12, 12, 17.2, 7.6)
                root.disc(ctx, 12, 12, 1.8, true)
                break

            case "gauge":
                ctx.beginPath()
                ctx.arc(12, 16.2, 8.8, Math.PI * 1.05, Math.PI * -0.05, false)
                ctx.stroke()
                ctx.globalAlpha = 0.20
                ctx.beginPath()
                ctx.arc(12, 16.2, 8.8, Math.PI * 1.05, Math.PI * -0.05, false)
                ctx.lineTo(12, 16.2)
                ctx.closePath()
                ctx.fill()
                ctx.globalAlpha = 1.0
                root.line(ctx, 12, 16.2, 6.8, 10.2)
                root.disc(ctx, 12, 16.2, 1.8, true)
                break

            case "bolt":
                root.path(ctx, [13.2, 2.2, 6.2, 13.2, 11.0, 13.2, 9.8, 21.8, 17.8, 9.8, 13.0, 9.8], true)
                root.paintShape(ctx, 0.55)
                break

            case "gear":
                // Shift stick filled
                root.roundRectPath(ctx, 10.2, 8.5, 3.6, 11.5, 1.4)
                root.paintShape(ctx, 0.40)
                root.disc(ctx, 12, 6.2, 3.2, false)
                ctx.globalAlpha = 0.35
                root.disc(ctx, 12, 6.2, 3.2, true)
                ctx.globalAlpha = 1.0
                root.disc(ctx, 12, 6.2, 1.3, true)
                root.roundRectPath(ctx, 6.0, 18.8, 12.0, 2.4, 1.0)
                ctx.fill()
                break

            case "compass":
                root.disc(ctx, 12, 12, 9.0, false)
                ctx.globalAlpha = 0.14
                root.disc(ctx, 12, 12, 9.0, true)
                ctx.globalAlpha = 1.0
                root.path(ctx, [12, 4.0, 15.8, 12.2, 8.2, 12.2], true)
                ctx.fill()
                ctx.globalAlpha = 0.35
                root.path(ctx, [12, 20.0, 15.8, 12.2, 8.2, 12.2], true)
                ctx.fill()
                ctx.globalAlpha = 1.0
                break

            case "thermometer":
                root.roundRectPath(ctx, 9.6, 3.2, 4.8, 12.5, 2.4)
                root.paintShape(ctx, 0.22)
                root.disc(ctx, 12, 17.6, 4.0, false)
                ctx.globalAlpha = 0.40
                root.disc(ctx, 12, 17.6, 4.0, true)
                ctx.globalAlpha = 1.0
                root.disc(ctx, 12, 17.6, 2.0, true)
                ctx.lineWidth = 2.4
                root.line(ctx, 12, 6.0, 12, 15.5)
                ctx.lineWidth = 1.4
                root.line(ctx, 15.8, 6.5, 18.0, 6.5)
                root.line(ctx, 15.8, 9.5, 18.0, 9.5)
                break

            case "motor":
                root.roundRectPath(ctx, 2.8, 6.5, 13.8, 11.0, 2.0)
                root.paintShape(ctx, 0.28)
                root.disc(ctx, 9.6, 12, 3.4, false)
                ctx.globalAlpha = 0.25
                root.disc(ctx, 9.6, 12, 3.4, true)
                ctx.globalAlpha = 1.0
                root.disc(ctx, 9.6, 12, 1.4, true)
                ctx.lineWidth = 2.4
                root.line(ctx, 16.6, 12, 21.2, 12)
                root.disc(ctx, 21.2, 12, 1.3, true)
                break

            case "chevronRight":
                ctx.lineWidth = 2.4
                root.path(ctx, [9.2, 5.2, 16.2, 12, 9.2, 18.8], false)
                ctx.stroke()
                break

            case "chip":
                root.roundRectPath(ctx, 4.0, 5.2, 16.0, 13.6, 2.2)
                root.paintShape(ctx, 0.28)
                ctx.lineWidth = 2.0
                root.path(ctx, [7.2, 15.2, 10.0, 8.8, 14.0, 15.0, 16.8, 8.6], false)
                ctx.stroke()
                break

            case "battery":
                root.roundRectPath(ctx, 2.0, 6.8, 16.8, 10.4, 2.4)
                root.paintShape(ctx, 0.22)
                root.roundRectPath(ctx, 19.0, 9.6, 2.8, 4.8, 1.1)
                ctx.fill()
                root.roundRectPath(ctx, 4.2, 9.0, 9.0, 6.0, 1.4)
                ctx.globalAlpha = 0.85
                ctx.fill()
                ctx.globalAlpha = 1.0
                break

            case "plug":
                root.roundRectPath(ctx, 3.5, 5.5, 8.5, 13.0, 1.8)
                root.paintShape(ctx, 0.28)
                root.line(ctx, 6.5, 5.5, 6.5, 3.0)
                root.line(ctx, 9.0, 5.5, 9.0, 3.0)
                ctx.lineWidth = 2.2
                root.line(ctx, 12.0, 10.5, 18.5, 10.5)
                root.line(ctx, 18.5, 10.5, 18.5, 16.0)
                root.disc(ctx, 18.5, 18.5, 2.6, false)
                ctx.globalAlpha = 0.30
                root.disc(ctx, 18.5, 18.5, 2.6, true)
                ctx.globalAlpha = 1.0
                break

            case "charger":
                root.roundRectPath(ctx, 3.2, 6.5, 17.6, 12.0, 2.2)
                root.paintShape(ctx, 0.26)
                ctx.lineWidth = 2.0
                root.path(ctx, [7.0, 11.5, 10.5, 11.5, 13.5, 15.5, 17.0, 15.5], false)
                ctx.stroke()
                root.line(ctx, 8.5, 4.0, 8.5, 6.5)
                root.line(ctx, 15.5, 4.0, 15.5, 6.5)
                break

            case "solar":
                root.roundRectPath(ctx, 2.8, 4.5, 18.4, 14.5, 1.8)
                root.paintShape(ctx, 0.22)
                root.line(ctx, 2.8, 11.8, 21.2, 11.8)
                root.line(ctx, 9.0, 4.5, 9.0, 19.0)
                root.line(ctx, 15.0, 4.5, 15.0, 19.0)
                root.line(ctx, 12, 19.0, 12, 21.5)
                break

            case "mppt":
                root.roundRectPath(ctx, 3.2, 5.0, 17.6, 13.5, 2.0)
                root.paintShape(ctx, 0.24)
                ctx.lineWidth = 2.0
                root.path(ctx, [6.5, 15.2, 9.5, 8.8, 12.5, 14.2, 15.5, 8.2, 18.0, 13.0], false)
                ctx.stroke()
                break

            case "current":
                ctx.lineWidth = 2.3
                root.line(ctx, 8, 4.2, 8, 16.2)
                root.path(ctx, [8, 20.6, 4.8, 15.6, 11.2, 15.6], true)
                ctx.fill()
                root.line(ctx, 16, 19.8, 16, 7.2)
                root.path(ctx, [16, 3.2, 12.8, 8.2, 19.2, 8.2], true)
                ctx.fill()
                break

            case "range":
                // Đường đứt + pin đích
                ctx.lineWidth = 2.0
                root.line(ctx, 4.5, 18.5, 6.2, 16.6)
                root.line(ctx, 7.6, 15.0, 9.3, 13.1)
                root.line(ctx, 10.6, 11.6, 12.0, 10.2)
                ctx.beginPath()
                ctx.moveTo(12, 18.8)
                ctx.bezierCurveTo(12, 18.8, 8.0, 14.0, 8.0, 11.6)
                ctx.arc(12, 11.6, 4.0, Math.PI, 0, false)
                ctx.bezierCurveTo(16.0, 14.0, 12, 18.8, 12, 18.8)
                ctx.closePath()
                root.paintShape(ctx, 0.35)
                root.disc(ctx, 12, 11.6, 1.35, true)
                break

            case "map":
                root.path(ctx, [3.0, 6.5, 9.0, 4.0, 15.0, 6.5, 21.0, 4.0,
                                21.0, 17.8, 15.0, 20.2, 9.0, 17.8, 3.0, 20.2], true)
                root.paintShape(ctx, 0.26)
                ctx.globalAlpha = 0.55
                ctx.lineWidth = 1.5
                root.line(ctx, 9.0, 4.4, 9.0, 17.6)
                root.line(ctx, 15.0, 6.8, 15.0, 19.8)
                ctx.globalAlpha = 1.0
                break

            case "backspace":
                root.path(ctx, [9.5, 4.8, 21.0, 4.8, 21.0, 19.2, 9.5, 19.2, 2.2, 12], true)
                root.paintShape(ctx, 0.22)
                ctx.lineWidth = 2.0
                root.line(ctx, 12.6, 9.0, 17.4, 14.8)
                root.line(ctx, 17.4, 9.0, 12.6, 14.8)
                break

            case "check":
                ctx.lineWidth = 2.7
                root.path(ctx, [4.2, 12.4, 9.6, 18.0, 19.8, 6.0], false)
                ctx.stroke()
                break

            case "power":
                ctx.lineWidth = 2.3
                ctx.beginPath()
                ctx.arc(12, 13.4, 7.6, -0.95, 4.1)
                ctx.stroke()
                root.line(ctx, 12, 3.0, 12, 11.4)
                break

            case "restart":
                ctx.lineWidth = 2.2
                ctx.beginPath()
                ctx.arc(12, 12.6, 7.5, -0.45, 4.55)
                ctx.stroke()
                root.path(ctx, [15.4, 6.4, 20.4, 3.4, 20.6, 9.8], true)
                ctx.fill()
                break

            case "exit":
                root.roundRectPath(ctx, 3.8, 4.2, 10.0, 15.6, 1.6)
                root.paintShape(ctx, 0.18)
                ctx.lineWidth = 2.2
                root.line(ctx, 10.2, 12, 19.0, 12)
                root.path(ctx, [21.4, 12, 17.0, 8.6, 17.0, 15.4], true)
                ctx.fill()
                break

            case "wrench":
                root.path(ctx, [8.0, 3.2, 12.4, 3.2, 14.6, 7.0, 12.4, 10.6,
                                8.0, 10.6, 5.8, 7.0], true)
                root.paintShape(ctx, 0.30)
                ctx.lineWidth = 3.4
                root.line(ctx, 11.5, 11.8, 17.6, 20.4)
                break

            case "key":
                root.disc(ctx, 7.6, 8.0, 4.0, false)
                ctx.globalAlpha = 0.28
                root.disc(ctx, 7.6, 8.0, 4.0, true)
                ctx.globalAlpha = 1.0
                ctx.lineWidth = 2.4
                root.line(ctx, 10.6, 11.0, 19.8, 20.2)
                root.line(ctx, 16.6, 17.2, 18.8, 15.0)
                root.line(ctx, 13.8, 14.4, 15.6, 12.6)
                break

            case "lock":
                root.roundRectPath(ctx, 5.2, 10.5, 13.6, 9.5, 2.0)
                root.paintShape(ctx, 0.30)
                ctx.beginPath()
                ctx.arc(12, 10.5, 4.4, Math.PI, 2 * Math.PI)
                ctx.stroke()
                root.disc(ctx, 12, 15.4, 1.6, true)
                break

            case "keyboard":
                root.roundRectPath(ctx, 2.2, 5.2, 19.6, 13.6, 2.6)
                root.paintShape(ctx, 0.22)
                const keys = [[5, 8], [8.5, 8], [12, 8], [15.5, 8],
                              [6, 11.5], [9.5, 11.5], [13, 11.5], [7, 15]]
                for (let ki = 0; ki < 7; ki++)
                    ctx.fillRect(keys[ki][0], keys[ki][1], 2.3, 2.3)
                ctx.fillRect(7, 15, 10, 1.9)
                break

            case "monitor":
                root.roundRectPath(ctx, 2.8, 3.8, 18.4, 12.8, 2.0)
                root.paintShape(ctx, 0.26)
                root.line(ctx, 2.8, 7.2, 21.2, 7.2)
                ctx.lineWidth = 2.2
                root.line(ctx, 12, 16.6, 12, 19.6)
                root.line(ctx, 7.5, 19.8, 16.5, 19.8)
                break

            case "windowed":
                root.roundRectPath(ctx, 2.2, 4.5, 19.6, 14.5, 2.0)
                root.paintShape(ctx, 0.14)
                root.roundRectPath(ctx, 6.8, 8.5, 10.4, 7.5, 1.4)
                root.paintShape(ctx, 0.28)
                root.line(ctx, 6.8, 11.0, 17.2, 11.0)
                break

            case "settings":
                ctx.lineWidth = 2.15
                root.line(ctx, 3.2, 6.5, 20.8, 6.5)
                root.line(ctx, 3.2, 12.0, 20.8, 12.0)
                root.line(ctx, 3.2, 17.5, 20.8, 17.5)
                root.disc(ctx, 8.0, 6.5, 3.0, true)
                root.disc(ctx, 16.0, 12.0, 3.0, true)
                root.disc(ctx, 10.5, 17.5, 3.0, true)
                break

            case "home":
                ctx.beginPath()
                ctx.moveTo(3.0, 11.0)
                ctx.lineTo(12, 3.0)
                ctx.lineTo(21.0, 11.0)
                ctx.lineTo(18.6, 11.0)
                ctx.lineTo(18.6, 20.6)
                ctx.lineTo(14.0, 20.6)
                ctx.lineTo(14.0, 14.4)
                ctx.lineTo(10.0, 14.4)
                ctx.lineTo(10.0, 20.6)
                ctx.lineTo(5.4, 20.6)
                ctx.lineTo(5.4, 11.0)
                ctx.closePath()
                root.paintShape(ctx, 0.32)
                break

            case "youtube":
            case "play":
                root.roundRectPath(ctx, 2.2, 4.8, 19.6, 14.4, 4.0)
                root.paintShape(ctx, 0.22)
                root.path(ctx, [9.6, 8.2, 9.6, 15.8, 16.2, 12], true)
                ctx.fill()
                break

            case "refresh":
                ctx.lineWidth = 2.2
                ctx.beginPath()
                ctx.arc(12, 12.2, 7.0, 0.55, Math.PI * 1.72, false)
                ctx.stroke()
                root.path(ctx, [15.4, 4.4, 20.4, 5.2, 17.8, 9.8], true)
                ctx.fill()
                break

            case "arrowLeft":
                ctx.lineWidth = 2.5
                root.path(ctx, [14.4, 5.4, 7.4, 12, 14.4, 18.6], false)
                ctx.stroke()
                break

            case "arrowRight":
                ctx.lineWidth = 2.5
                root.path(ctx, [9.6, 5.4, 16.6, 12, 9.6, 18.6], false)
                ctx.stroke()
                break

            case "close":
                ctx.lineWidth = 2.4
                root.line(ctx, 6.2, 6.2, 17.8, 17.8)
                root.line(ctx, 17.8, 6.2, 6.2, 17.8)
                break

            case "entertainment":
                ctx.lineWidth = 2.5
                ctx.beginPath()
                ctx.arc(12, 11.0, 7.4, Math.PI * 1.05, Math.PI * -0.05, false)
                ctx.stroke()
                root.roundRectPath(ctx, 3.4, 10.4, 4.6, 8.0, 2.0)
                ctx.fill()
                root.roundRectPath(ctx, 16.0, 10.4, 4.6, 8.0, 2.0)
                ctx.fill()
                break

            case "search":
                ctx.lineWidth = 2.15
                root.disc(ctx, 10.4, 10.4, 5.8, false)
                ctx.globalAlpha = 0.16
                root.disc(ctx, 10.4, 10.4, 5.8, true)
                ctx.globalAlpha = 1.0
                ctx.lineWidth = 2.4
                root.line(ctx, 14.6, 14.6, 20.2, 20.2)
                break

            case "google":
                ctx.lineWidth = 2.2
                ctx.beginPath()
                ctx.arc(12, 12, 7.2, -0.25, Math.PI * 1.42, false)
                ctx.stroke()
                root.line(ctx, 12, 12, 19.2, 12)
                root.line(ctx, 19.2, 12, 19.2, 8.2)
                break

            case "music":
                ctx.lineWidth = 2.15
                root.line(ctx, 9.0, 5.5, 9.0, 16.5)
                root.line(ctx, 9.0, 5.5, 18.2, 3.8)
                root.line(ctx, 18.2, 3.8, 18.2, 14.2)
                ctx.beginPath()
                ctx.ellipse(6.6, 16.8, 5.2, 3.6, 0, 0, Math.PI * 2)
                ctx.fill()
                ctx.beginPath()
                ctx.ellipse(15.8, 14.4, 5.2, 3.6, 0, 0, Math.PI * 2)
                ctx.fill()
                break

            case "star":
                root.path(ctx, [
                    12, 2.8, 14.4, 9.0, 21.0, 9.4, 15.8, 13.6,
                    17.6, 20.2, 12, 16.6, 6.4, 20.2, 8.2, 13.6,
                    3.0, 9.4, 9.6, 9.0
                ], true)
                root.paintShape(ctx, 0.55)
                break

            case "pause":
                root.roundRectPath(ctx, 6.4, 5.0, 4.0, 14.0, 1.2)
                ctx.fill()
                root.roundRectPath(ctx, 13.6, 5.0, 4.0, 14.0, 1.2)
                ctx.fill()
                break

            case "locate":
                root.disc(ctx, 12, 12, 6.2, false)
                ctx.globalAlpha = 0.20
                root.disc(ctx, 12, 12, 6.2, true)
                ctx.globalAlpha = 1.0
                root.disc(ctx, 12, 12, 2.3, true)
                ctx.lineWidth = 2.1
                root.line(ctx, 12, 2.4, 12, 5.8)
                root.line(ctx, 12, 18.2, 12, 21.6)
                root.line(ctx, 2.4, 12, 5.8, 12)
                root.line(ctx, 18.2, 12, 21.6, 12)
                break

            case "download":
                ctx.lineWidth = 2.3
                root.line(ctx, 12, 3.4, 12, 14.4)
                root.path(ctx, [7.6, 10.4, 12, 15.0, 16.4, 10.4], false)
                ctx.stroke()
                root.roundRectPath(ctx, 4.0, 17.2, 16.0, 3.6, 1.4)
                root.paintShape(ctx, 0.30)
                break

            case "layers":
                root.path(ctx, [12, 3.4, 21.2, 8.2, 12, 13.0, 2.8, 8.2], true)
                root.paintShape(ctx, 0.30)
                ctx.globalAlpha = 0.8
                root.path(ctx, [2.8, 12.0, 12, 16.8, 21.2, 12.0], false)
                ctx.stroke()
                root.path(ctx, [2.8, 15.6, 12, 20.4, 21.2, 15.6], false)
                ctx.stroke()
                ctx.globalAlpha = 1.0
                break

            default:
                break
            }
        }
    }
}
