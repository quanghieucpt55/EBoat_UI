import QtQuick
import EBoatHMI

/*!
    Centre visualization for the Energy page.

    Draws silhouettes of the three powertrain components (battery pack,
    inverter/controller, motor) connected by a flowing energy line.
    Canvas-only — no assets, no emoji, no external resources.

    Discharge: particles flow left→right (battery → controller → motor).
    Charging:  label "NGUỒN NGOÀI" appears left of battery; no particle on
               BĐK→ĐC connection (motor is idle during shore charge).
    Standby:   static line, no particles.
*/
Item {
    id: root

    property real powerKw:      0       // motorPowerKw — may be negative
    property bool isCharging:   false
    property bool isDischarging: false

    // ── Particle animation ─────────────────────────────────────────────────
    property real phase: 0.0

    Timer {
        interval: 30
        running:  root.isDischarging || root.isCharging
        repeat:   true
        onTriggered: {
            root.phase = (root.phase + 0.016) % 1.0
            diagram.requestPaint()
        }
        onRunningChanged: if (!running) diagram.requestPaint()
    }

    // Repaint when charge state changes
    onIsChargingChanged:    diagram.requestPaint()
    onIsDischargingChanged: diagram.requestPaint()
    onPowerKwChanged:       diagram.requestPaint()

    // ── Power readout — centred at top portion, linked to flow ─────────────
    Column {
        id: powerReadout
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("CÔNG SUẤT TỨC THỜI")
            color: Theme.textSecondary
            font.pixelSize: Theme.fontNano
            font.family: Theme.fontFamily
            font.letterSpacing: 1.4
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Text {
                id: powerNum
                text: root.powerKw.toFixed(1)
                color: root.isCharging    ? Theme.normal
                     : root.isDischarging ? Theme.accent
                     :                      Theme.textSecondary
                font.pixelSize: 40
                font.bold: true
                font.family: Theme.fontFamily

                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            Text {
                text: qsTr("kW")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMicro
                font.family: Theme.fontFamily
                anchors.baseline: powerNum.baseline
            }
        }
    }

    // ── Main Canvas ─────────────────────────────────────────────────────────
    Canvas {
        id: diagram
        anchors {
            left:   parent.left
            right:  parent.right
            top:    parent.top
            topMargin: 80
            bottom: parent.bottom
            bottomMargin: 12
        }
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            const W = width
            const H = height

            // ─── Subtle background plate behind the powertrain ───────────
            ctx.fillStyle = "rgba(12,28,44,0.55)"
            const plateR = 12
            const plateX = W * 0.04; const plateY = H * 0.18
            const plateW = W * 0.92; const plateH = H * 0.65
            ctx.beginPath()
            ctx.moveTo(plateX + plateR, plateY)
            ctx.lineTo(plateX + plateW - plateR, plateY)
            ctx.arcTo(plateX + plateW, plateY,         plateX + plateW, plateY + plateR,         plateR)
            ctx.lineTo(plateX + plateW, plateY + plateH - plateR)
            ctx.arcTo(plateX + plateW, plateY + plateH, plateX + plateW - plateR, plateY + plateH, plateR)
            ctx.lineTo(plateX + plateR, plateY + plateH)
            ctx.arcTo(plateX,           plateY + plateH, plateX,           plateY + plateH - plateR, plateR)
            ctx.lineTo(plateX, plateY + plateR)
            ctx.arcTo(plateX,           plateY,          plateX + plateR, plateY,                  plateR)
            ctx.closePath()
            ctx.fill()
            ctx.strokeStyle = "rgba(23,60,80,0.4)"; ctx.lineWidth = 1; ctx.stroke()

            // ─── Layout constants ───────────────────────────────────────
            // Three nodes horizontally centred, evenly spaced
            const nW    = 72    // node icon width
            const nH    = 72    // node icon height
            const gap   = Math.floor((W - 3 * nW) / 4)
            const n0cx  = gap + nW / 2           // battery centre x
            const n1cx  = 2 * gap + 1.5 * nW     // controller centre x
            const n2cx  = 3 * gap + 2.5 * nW     // motor centre x
            const ncy   = H * 0.52               // node centre y — slightly below mid
            const n0x   = n0cx - nW / 2
            const n1x   = n1cx - nW / 2
            const n2x   = n2cx - nW / 2
            const ny    = ncy - nH / 2

            // Segment endpoints (outer edges of adjacent nodes)
            const seg1x0 = n0cx + nW / 2
            const seg1x1 = n1cx - nW / 2
            const seg2x0 = n1cx + nW / 2
            const seg2x1 = n2cx - nW / 2

            const tintIdle   = Theme.borderSubtle
            const tintActive = root.isCharging ? Theme.normal : Theme.accent

            // ─── Helper: rounded rect ────────────────────────────────────
            function rrect(x, y, w, h, r) {
                ctx.beginPath()
                ctx.moveTo(x + r, y)
                ctx.lineTo(x + w - r, y)
                ctx.arcTo(x + w, y,       x + w, y + r,       r)
                ctx.lineTo(x + w, y + h - r)
                ctx.arcTo(x + w, y + h,   x + w - r, y + h,   r)
                ctx.lineTo(x + r, y + h)
                ctx.arcTo(x,     y + h,   x,     y + h - r,   r)
                ctx.lineTo(x,     y + r)
                ctx.arcTo(x,     y,       x + r, y,            r)
                ctx.closePath()
            }

            // ─── Flow lines (drawn before icons so icons appear on top) ──
            const lineActive = root.isDischarging || root.isCharging

            // Base track line
            ctx.lineWidth = 2.5
            ctx.lineCap = "round"
            ctx.strokeStyle = lineActive ? Theme.alpha(tintActive, 0.22) : "rgba(23,58,80,0.55)"
            ctx.beginPath(); ctx.moveTo(seg1x0, ncy); ctx.lineTo(seg1x1, ncy); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(seg2x0, ncy); ctx.lineTo(seg2x1, ncy); ctx.stroke()

            // Active line — brighter centre
            if (lineActive) {
                ctx.strokeStyle = Theme.alpha(tintActive, 0.60)
                ctx.lineWidth = 1.5
                ctx.beginPath(); ctx.moveTo(seg1x0, ncy); ctx.lineTo(seg1x1, ncy); ctx.stroke()
                if (root.isDischarging) {
                    ctx.beginPath(); ctx.moveTo(seg2x0, ncy); ctx.lineTo(seg2x1, ncy); ctx.stroke()
                }
            }

            // ─── Energy particles (3 only, softer) ──────────────────────
            if (lineActive) {
                const nP = 3   // fewer particles — less decorative clutter
                for (let i = 0; i < nP; i++) {
                    let ph = (root.phase + i / nP) % 1.0
                    if (root.isCharging) ph = 1.0 - ph

                    const fade = Math.sin(ph * Math.PI)

                    // Seg 1
                    const px1 = seg1x0 + ph * (seg1x1 - seg1x0)
                    ctx.fillStyle = tintActive
                    ctx.globalAlpha = 0.9 * fade
                    ctx.beginPath(); ctx.arc(px1, ncy, 3.5, 0, 2 * Math.PI); ctx.fill()
                    // Soft glow ring
                    ctx.globalAlpha = 0.25 * fade
                    ctx.beginPath(); ctx.arc(px1, ncy, 7, 0, 2 * Math.PI); ctx.fill()

                    // Seg 2 — only when discharging
                    if (root.isDischarging) {
                        const px2 = seg2x0 + ph * (seg2x1 - seg2x0)
                        ctx.globalAlpha = 0.9 * fade
                        ctx.beginPath(); ctx.arc(px2, ncy, 3.5, 0, 2 * Math.PI); ctx.fill()
                        ctx.globalAlpha = 0.25 * fade
                        ctx.beginPath(); ctx.arc(px2, ncy, 7, 0, 2 * Math.PI); ctx.fill()
                    }
                }
                ctx.globalAlpha = 1.0
            }

            // ─── Node: BATTERY PACK (PIN) ────────────────────────────────
            {
                const x = n0x; const y = ny
                const active = root.isDischarging || root.isCharging
                const alpha  = active ? 1.0 : 0.45

                // Body fill (dark, slightly lighter than background)
                ctx.fillStyle = active ? "rgba(10,35,55,0.85)" : "rgba(10,25,40,0.6)"
                ctx.globalAlpha = alpha
                rrect(x, y + 8, nW - 6, nH - 16, 5); ctx.fill()

                // Body stroke
                ctx.strokeStyle = active ? tintActive : tintIdle
                ctx.lineWidth = 2
                rrect(x, y + 8, nW - 6, nH - 16, 5); ctx.stroke()

                // Terminal nub (filled)
                const nubX = x + nW - 6
                const nubY = y + 8 + (nH - 16) / 2 - 7
                ctx.fillStyle = active ? tintActive : tintIdle
                ctx.globalAlpha = alpha * 0.7
                rrect(nubX, nubY, 5, 14, 2); ctx.fill()
                ctx.globalAlpha = alpha

                // Internal cell segments (3 lines) — thicker
                ctx.strokeStyle = active ? Theme.alpha(tintActive, 0.5) : "rgba(23,60,80,0.55)"
                ctx.lineWidth = 1.5
                for (let ci = 1; ci <= 3; ci++) {
                    const lx = x + ci * ((nW - 6) / 4)
                    ctx.beginPath()
                    ctx.moveTo(lx, y + 10); ctx.lineTo(lx, y + nH - 10); ctx.stroke()
                }
                ctx.globalAlpha = 1.0
            }

            // ─── Node: CONTROLLER / INVERTER (BỘ ĐK) ───────────────────
            {
                const x = n1x; const y = ny
                const active = root.isDischarging || root.isCharging
                const alpha  = active ? 1.0 : 0.45
                const mx = x + nW / 2; const my = y + nH / 2

                // Diamond fill
                ctx.fillStyle = active ? "rgba(10,35,55,0.85)" : "rgba(10,25,40,0.6)"
                ctx.globalAlpha = alpha
                ctx.beginPath()
                ctx.moveTo(mx, y); ctx.lineTo(x + nW, my); ctx.lineTo(mx, y + nH); ctx.lineTo(x, my)
                ctx.closePath(); ctx.fill()

                // Diamond stroke
                ctx.strokeStyle = active ? tintActive : tintIdle
                ctx.lineWidth = 2
                ctx.stroke()

                // Sine-wave symbol inside (power conversion)
                ctx.strokeStyle = active ? Theme.alpha(tintActive, 0.75) : Theme.alpha(tintIdle, 0.50)
                ctx.lineWidth = 1.8
                ctx.globalAlpha = alpha
                ctx.beginPath()
                ctx.moveTo(mx - 15, my)
                ctx.bezierCurveTo(mx - 10, my - 10, mx - 5, my - 10, mx, my)
                ctx.bezierCurveTo(mx + 5,  my + 10, mx + 10, my + 10, mx + 15, my)
                ctx.stroke()
                ctx.globalAlpha = 1.0
            }

            // ─── Node: MOTOR (ĐỘNG CƠ) ───────────────────────────────────
            {
                const x = n2x; const y = ny
                const active = root.isDischarging
                const alpha  = active ? 1.0 : 0.62   // 0.62 idle so motor stays visible when charging
                const mx = x + nW / 2; const my = y + nH / 2

                // Outer circle fill
                ctx.fillStyle = active ? "rgba(10,35,55,0.85)" : "rgba(10,25,40,0.6)"
                ctx.globalAlpha = alpha
                ctx.beginPath(); ctx.arc(mx, my, nW / 2, 0, 2 * Math.PI); ctx.fill()

                // Outer stroke
                ctx.strokeStyle = active ? tintActive : tintIdle
                ctx.lineWidth = 2
                ctx.beginPath(); ctx.arc(mx, my, nW / 2, 0, 2 * Math.PI); ctx.stroke()

                // Stator slots (4 lines)
                ctx.strokeStyle = active ? Theme.alpha(tintActive, 0.45) : "rgba(23,60,80,0.45)"
                ctx.lineWidth = 1.5
                for (let si = 0; si < 4; si++) {
                    const sa = si * Math.PI / 2
                    const r1 = nW / 2 - 2; const r2 = nW / 4 + 4
                    ctx.beginPath()
                    ctx.moveTo(mx + Math.cos(sa) * r1, my + Math.sin(sa) * r1)
                    ctx.lineTo(mx + Math.cos(sa) * r2, my + Math.sin(sa) * r2)
                    ctx.stroke()
                }

                // Rotor (solid filled circle)
                ctx.fillStyle = active ? Theme.alpha(tintActive, 0.30) : "rgba(12,28,44,0.8)"
                ctx.globalAlpha = active ? 1.0 : 0.45
                ctx.beginPath(); ctx.arc(mx, my, nW / 5, 0, 2 * Math.PI); ctx.fill()
                ctx.strokeStyle = active ? tintActive : tintIdle
                ctx.lineWidth = 1.5
                ctx.beginPath(); ctx.arc(mx, my, nW / 5, 0, 2 * Math.PI); ctx.stroke()

                ctx.globalAlpha = 1.0
            }

            // ─── Labels below icons ──────────────────────────────────────
            ctx.fillStyle = Theme.textSecondary
            ctx.font = "bold " + Theme.fontNano + "px sans-serif"
            ctx.textAlign = "center"
            ctx.globalAlpha = 0.85
            ctx.fillText("PIN",     n0cx, ny + nH + 18)
            ctx.fillText("BỘ ĐK",  n1cx, ny + nH + 18)
            ctx.fillText("ĐỘNG CƠ", n2cx, ny + nH + 18)
            ctx.globalAlpha = 1.0

            // ─── "NGUỒN NGOÀI" label when charging ───────────────────────
            // Placed ABOVE the battery icon, inside the plate, to avoid canvas-edge clipping.
            if (root.isCharging) {
                const labelY = ny - 16   // above battery top
                ctx.fillStyle = Theme.normal
                ctx.font = "bold " + Theme.fontNano + "px Segoe UI, sans-serif"
                ctx.textAlign = "center"
                ctx.globalAlpha = 0.90
                ctx.fillText("NGUỒN NGOÀI", n0cx, labelY)
                // Short vertical dashed arrow pointing down into battery
                ctx.strokeStyle = Theme.normal
                ctx.lineWidth = 1.5
                ctx.globalAlpha = 0.60
                ctx.setLineDash([3, 3])
                ctx.beginPath()
                ctx.moveTo(n0cx, labelY + 3)
                ctx.lineTo(n0cx, ny + 2)
                ctx.stroke()
                ctx.setLineDash([])
                // Arrowhead (pointing down)
                ctx.globalAlpha = 0.80
                ctx.beginPath()
                ctx.moveTo(n0cx, ny + 2)
                ctx.lineTo(n0cx - 5, ny - 5)
                ctx.moveTo(n0cx, ny + 2)
                ctx.lineTo(n0cx + 5, ny - 5)
                ctx.stroke()
                ctx.globalAlpha = 1.0
            }
        }
    }
}
