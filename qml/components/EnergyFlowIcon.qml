pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Hình thiết bị năng lượng — cùng một phong cách vector cho mọi thiết bị:
    lưới 64×64, nét ~2 px sau khi co giãn, thân tô nhạt cùng màu nét.
    Tên: shore, charger, pv, mppt, controller, motor.
*/
Item {
    id: root
    property string name: ""
    property color tint: Theme.textSecondary
    property real fillAlpha: 0.14

    implicitWidth: 64
    implicitHeight: 64

    onNameChanged: canvas.requestPaint()
    onTintChanged: canvas.requestPaint()
    onFillAlphaChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate

        function rr(ctx, x, y, w, h, r) {
            ctx.beginPath()
            ctx.moveTo(x + r, y)
            ctx.arcTo(x + w, y, x + w, y + h, r)
            ctx.arcTo(x + w, y + h, x, y + h, r)
            ctx.arcTo(x, y + h, x, y, r)
            ctx.arcTo(x, y, x + w, y, r)
            ctx.closePath()
        }

        function body(ctx) {
            ctx.globalAlpha = root.fillAlpha
            ctx.fill()
            ctx.globalAlpha = 1.0
            ctx.stroke()
        }

        function seg(ctx, pts) {
            ctx.beginPath()
            ctx.moveTo(pts[0], pts[1])
            for (let i = 2; i < pts.length; i += 2)
                ctx.lineTo(pts[i], pts[i + 1])
            ctx.stroke()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const s = Math.min(width, height) / 64
            ctx.translate((width - 64 * s) / 2, (height - 64 * s) / 2)
            ctx.scale(s, s)
            ctx.strokeStyle = root.tint
            ctx.fillStyle = root.tint
            ctx.lineWidth = 2.0 / s
            ctx.lineJoin = "round"
            ctx.lineCap = "round"
            const thin = 1.5 / s

            switch (root.name) {
            case "shore": {
                // Trụ sạc bờ: thân, màn hình, ký hiệu tia điện, dây và đầu cắm
                rr(ctx, 14, 6, 26, 50, 5)
                body(ctx)
                rr(ctx, 19, 12, 16, 11, 2)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(28.5, 28); ctx.lineTo(23.5, 37); ctx.lineTo(28, 37)
                ctx.lineTo(25.5, 45); ctx.lineTo(31, 35); ctx.lineTo(26.5, 35)
                ctx.closePath()
                ctx.fill()
                seg(ctx, [10, 58, 44, 58])
                ctx.beginPath()
                ctx.moveTo(40, 30)
                ctx.bezierCurveTo(52, 30, 54, 38, 54, 46)
                ctx.stroke()
                rr(ctx, 50, 46, 8, 9, 2)
                body(ctx)
                break
            }
            case "charger": {
                // Bộ sạc AC→DC: hộp, sóng sin vào, hai vạch DC ra
                rr(ctx, 6, 14, 52, 36, 6)
                body(ctx)
                ctx.lineWidth = thin
                ctx.beginPath()
                ctx.moveTo(12, 32)
                ctx.bezierCurveTo(15, 24, 18, 24, 20, 32)
                ctx.bezierCurveTo(22, 40, 25, 40, 28, 32)
                ctx.stroke()
                seg(ctx, [31, 32, 35, 32])
                seg(ctx, [33, 29, 35, 32, 33, 35])
                seg(ctx, [39, 28, 52, 28])
                ctx.setLineDash([2.5, 2.5])
                seg(ctx, [39, 36, 52, 36])
                ctx.setLineDash([])
                ctx.lineWidth = 2.0 / s
                seg(ctx, [14, 50, 14, 54])
                seg(ctx, [50, 50, 50, 54])
                break
            }
            case "pv": {
                // Tấm PV nghiêng có lưới cell + chân đế
                const tl = [12, 12], tr = [52, 12], br = [58, 42], bl = [6, 42]
                ctx.beginPath()
                ctx.moveTo(tl[0], tl[1]); ctx.lineTo(tr[0], tr[1])
                ctx.lineTo(br[0], br[1]); ctx.lineTo(bl[0], bl[1])
                ctx.closePath()
                body(ctx)
                ctx.lineWidth = thin
                for (let i = 1; i < 4; i++) {
                    const t = i / 4
                    seg(ctx, [tl[0] + (tr[0] - tl[0]) * t, tl[1],
                              bl[0] + (br[0] - bl[0]) * t, bl[1]])
                }
                for (let j = 1; j < 3; j++) {
                    const t = j / 3
                    const yl = tl[1] + (bl[1] - tl[1]) * t
                    const xl = tl[0] + (bl[0] - tl[0]) * t
                    const xr = tr[0] + (br[0] - tr[0]) * t
                    seg(ctx, [xl, yl, xr, yl])
                }
                ctx.lineWidth = 2.0 / s
                seg(ctx, [32, 42, 32, 54])
                seg(ctx, [22, 56, 42, 56])
                break
            }
            case "mppt": {
                // Bộ MPPT: hộp, đường cong công suất có điểm cực đại
                rr(ctx, 8, 12, 48, 38, 6)
                body(ctx)
                ctx.lineWidth = thin
                ctx.beginPath()
                ctx.moveTo(15, 42)
                ctx.quadraticCurveTo(30, 14, 37, 22)
                ctx.quadraticCurveTo(43, 30, 49, 42)
                ctx.stroke()
                seg(ctx, [15, 44, 49, 44])
                ctx.beginPath()
                ctx.arc(34.5, 21, 2.6, 0, Math.PI * 2)
                ctx.fill()
                ctx.lineWidth = 2.0 / s
                seg(ctx, [20, 50, 20, 55])
                seg(ctx, [44, 50, 44, 55])
                break
            }
            case "controller": {
                // Bộ điều khiển: hộp có cánh tản nhiệt, xung PWM, ba cực ra
                rr(ctx, 8, 16, 48, 34, 6)
                body(ctx)
                for (let k = 0; k < 5; k++)
                    seg(ctx, [16 + k * 8, 8, 16 + k * 8, 16])
                ctx.lineWidth = thin
                seg(ctx, [15, 40, 15, 28, 22, 28, 22, 40, 29, 40, 29, 28,
                          36, 28, 36, 40, 43, 40, 43, 28, 49, 28])
                ctx.lineWidth = 2.0 / s
                for (let m = 0; m < 3; m++) {
                    ctx.beginPath()
                    ctx.arc(22 + m * 10, 55, 2.4, 0, Math.PI * 2)
                    ctx.stroke()
                }
                break
            }
            case "motor": {
                // Động cơ: thân trụ có gân, nắp, trục ra và chân đế
                rr(ctx, 6, 16, 38, 32, 7)
                body(ctx)
                ctx.lineWidth = thin
                for (let r = 0; r < 4; r++)
                    seg(ctx, [14 + r * 7, 20, 14 + r * 7, 44])
                ctx.lineWidth = 2.0 / s
                rr(ctx, 44, 21, 7, 22, 2.5)
                body(ctx)
                rr(ctx, 51, 29, 9, 6, 1.5)
                body(ctx)
                seg(ctx, [12, 48, 9, 55])
                seg(ctx, [38, 48, 41, 55])
                seg(ctx, [5, 56, 45, 56])
                break
            }
            }
        }
    }
}
