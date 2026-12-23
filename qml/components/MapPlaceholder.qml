import QtQuick
import EBoatHMI

/*!
    Simulated chart view. No online map, no WebEngine and no map service is
    used: a Canvas draws a scrolling grid, the recorded track and the vessel
    symbol so that the final layout can already be validated.
*/
Item {
    id: root

    property real latitude: 0
    property real longitude: 0
    property real headingDeg: 0
    property real metersPerPixel: 1.6
    property bool compact: false
    // Set false to hide the built-in overlays when the host page provides its own.
    property bool showCoordOverlay:   true
    property bool showNorthIndicator: true

    // Track samples in metres relative to the first recorded fix.
    property var trackPoints: []
    property real originLat: 0
    property real originLon: 0
    property bool originSet: false

    function formatCoordinate(value, positive, negative) {
        const hemisphere = value >= 0 ? positive : negative
        const abs = Math.abs(value)
        const deg = Math.floor(abs)
        const minutes = (abs - deg) * 60
        return hemisphere + " " + deg + "\u00B0 " + minutes.toFixed(3) + "'"
    }

    function sample() {
        if (latitude === 0 && longitude === 0)
            return

        if (!originSet) {
            originLat = latitude
            originLon = longitude
            originSet = true
        }

        const north = (latitude - originLat) * 111320
        const east = (longitude - originLon) * 111320 * Math.cos(originLat * Math.PI / 180)
        const points = trackPoints
        const last = points.length > 0 ? points[points.length - 1] : null

        if (last && Math.abs(last.e - east) < 0.8 && Math.abs(last.n - north) < 0.8) {
            chart.requestPaint()
            return
        }

        points.push({ e: east, n: north })
        if (points.length > 300)
            points.shift()
        trackPoints = points
        chart.requestPaint()
    }

    // Kept running while hidden so that the track is already populated when
    // the operator switches to the map page.
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    onHeadingDegChanged: chart.requestPaint()

    Canvas {
        id: chart
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            ctx.fillStyle = "#071822"
            ctx.fillRect(0, 0, width, height)

            const cx = width / 2
            const cy = height / 2
            const mpp = root.metersPerPixel
            const points = root.trackPoints
            const last = points.length > 0 ? points[points.length - 1] : { e: 0, n: 0 }

            // ── Two-level grid: 250 m major + 50 m minor ──────────────────
            const minorCell  = 50  / mpp   // minor: every 50 m
            const majorCell  = 250 / mpp   // major: every 250 m
            const offX = ((-last.e / mpp) % minorCell + minorCell) % minorCell
            const offY = (( last.n / mpp) % minorCell + minorCell) % minorCell

            // Minor grid
            ctx.strokeStyle = "#0F2A3E"
            ctx.lineWidth = 1
            for (let x = offX % minorCell; x < width; x += minorCell) {
                ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
            }
            for (let y = offY % minorCell; y < height; y += minorCell) {
                ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
            }

            // Major grid (every 5th minor line)
            ctx.strokeStyle = "#153348"
            ctx.lineWidth = 1
            const offXM = ((-last.e / mpp) % majorCell + majorCell) % majorCell
            const offYM = (( last.n / mpp) % majorCell + majorCell) % majorCell
            for (let x = offXM % majorCell; x < width; x += majorCell) {
                ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
            }
            for (let y = offYM % majorCell; y < height; y += majorCell) {
                ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
            }

            // ── Recorded track ────────────────────────────────────────────
            if (points.length > 1) {
                // Shadow/halo below main track
                ctx.strokeStyle = Theme.alpha(Theme.accent, 0.20)
                ctx.lineWidth = 5
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.beginPath()
                for (let i = 0; i < points.length; ++i) {
                    const px = cx + (points[i].e - last.e) / mpp
                    const py = cy - (points[i].n - last.n) / mpp
                    i === 0 ? ctx.moveTo(px, py) : ctx.lineTo(px, py)
                }
                ctx.stroke()

                // Main track line
                ctx.strokeStyle = Theme.accent
                ctx.lineWidth = 2
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.beginPath()
                for (let i = 0; i < points.length; ++i) {
                    const px = cx + (points[i].e - last.e) / mpp
                    const py = cy - (points[i].n - last.n) / mpp
                    i === 0 ? ctx.moveTo(px, py) : ctx.lineTo(px, py)
                }
                ctx.stroke()
            }

            // ── Vessel symbol: detailed top-down speedboat silhouette ─────
            const s = root.compact ? 1.10 : 1.65    // scale factor
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(root.headingDeg * Math.PI / 180)

            // ─ Course projection line (from bow ahead) ──────────────────
            ctx.strokeStyle = "rgba(52,223,160,0.45)"
            ctx.lineWidth = 1.5
            ctx.setLineDash([5, 5])
            ctx.beginPath()
            ctx.moveTo(0, -26*s); ctx.lineTo(0, -58*s)
            ctx.stroke(); ctx.setLineDash([])

            // ─ Hull outer shape ──────────────────────────────────────────
            // Pointed bow, max beam ~40% back, taper to squared stern
            ctx.fillStyle = "rgba(36,199,217,0.82)"   // hull: slightly cyan tint like nav lights
            ctx.beginPath()
            ctx.moveTo(0, -26*s)                                         // bow tip
            ctx.bezierCurveTo(  9*s, -14*s,  13*s,  -3*s,  12*s,  8*s) // stbd fwd
            ctx.bezierCurveTo( 11*s,  14*s,   8*s,  19*s,   5*s, 21*s) // stbd aft
            ctx.bezierCurveTo(  2*s,  23*s,  -2*s,  23*s,  -5*s, 21*s) // stern transom
            ctx.bezierCurveTo( -8*s,  19*s, -11*s,  14*s, -12*s,  8*s) // port aft
            ctx.bezierCurveTo(-13*s,  -3*s,  -9*s, -14*s,   0, -26*s)  // port fwd
            ctx.closePath()
            ctx.fill()

            // Hull outline
            ctx.strokeStyle = "rgba(255,255,255,0.55)"
            ctx.lineWidth = 1.2
            ctx.stroke()

            // ─ Deck interior (slightly darker fill inside hull) ──────────
            ctx.fillStyle = "rgba(8,28,44,0.55)"
            ctx.beginPath()
            ctx.moveTo(0, -22*s)
            ctx.bezierCurveTo(  7*s, -12*s,  10*s, -2*s,   9*s,  8*s)
            ctx.bezierCurveTo(  7*s,  14*s,   4*s, 18*s,   0, 19*s)
            ctx.bezierCurveTo( -4*s,  18*s,  -7*s, 14*s,  -9*s,  8*s)
            ctx.bezierCurveTo(-10*s,  -2*s,  -7*s, -12*s,   0, -22*s)
            ctx.closePath()
            ctx.fill()

            // ─ Spray chine (thin accent line along the hull) ─────────────
            ctx.strokeStyle = "rgba(255,255,255,0.22)"
            ctx.lineWidth = 0.8
            ctx.beginPath()
            ctx.moveTo(0, -24*s)
            ctx.bezierCurveTo( 10*s, -10*s,  12*s, 4*s,  8*s, 16*s)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(0, -24*s)
            ctx.bezierCurveTo(-10*s, -10*s, -12*s, 4*s, -8*s, 16*s)
            ctx.stroke()

            // ─ Windscreen (V / angled line at helm) ──────────────────────
            ctx.strokeStyle = "rgba(200,240,255,0.65)"
            ctx.lineWidth = 1.5
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(-7*s, -7*s)
            ctx.lineTo(    0, -11*s)
            ctx.lineTo( 7*s, -7*s)
            ctx.stroke()

            // ─ Helm console (small filled oval) ─────────────────────────
            ctx.fillStyle = "rgba(52,199,217,0.45)"
            ctx.beginPath()
            ctx.arc(0, -5*s, 3.5*s, 0, 2*Math.PI)
            ctx.fill()

            // ─ Passenger area (rear deck oval) ──────────────────────────
            ctx.fillStyle = "rgba(52,199,217,0.18)"
            ctx.beginPath()
            ctx.arc(0, 8*s, 5*s, 0, 2*Math.PI)
            ctx.fill()

            // ─ Outboard engine at stern ──────────────────────────────────
            ctx.fillStyle = "rgba(120,160,180,0.65)"
            ctx.beginPath()
            ctx.rect(-4*s, 19*s, 8*s, 4.5*s)
            ctx.fill()
            ctx.strokeStyle = "rgba(255,255,255,0.30)"
            ctx.lineWidth = 0.8
            ctx.stroke()

            // ─ Navigation lights (port = red, starboard = green) ─────────
            // Port (left when facing forward)
            ctx.fillStyle = "#FF5555"
            ctx.beginPath(); ctx.arc(-12*s, 0, 2.8*s, 0, 2*Math.PI); ctx.fill()
            // Starboard (right)
            ctx.fillStyle = "#44EE88"
            ctx.beginPath(); ctx.arc(12*s, 0, 2.8*s, 0, 2*Math.PI); ctx.fill()
            // Masthead / bow light (white, forward)
            ctx.fillStyle = "rgba(255,255,255,0.80)"
            ctx.beginPath(); ctx.arc(0, -23*s, 2.2*s, 0, 2*Math.PI); ctx.fill()

            ctx.restore()

            // ── Scale bar: 50 m ───────────────────────────────────────────
            ctx.strokeStyle = Theme.alpha(Theme.textSecondary, 0.65)
            ctx.lineWidth = 1.5
            const barY = height - 18
            const barX = 14
            ctx.beginPath()
            ctx.moveTo(barX, barY)
            ctx.lineTo(barX + minorCell, barY)
            ctx.moveTo(barX, barY - 4); ctx.lineTo(barX, barY + 4)
            ctx.moveTo(barX + minorCell, barY - 4); ctx.lineTo(barX + minorCell, barY + 4)
            ctx.stroke()
        }
    }

    // North reference.
    Rectangle {
        visible: root.showNorthIndicator
        width: 34
        height: 34
        radius: 17
        color: Theme.panel
        border.color: Theme.border
        border.width: 1
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10

        Text {
            anchors.centerIn: parent
            text: "N"
            color: Theme.accent
            font.pixelSize: Theme.fontLabel
            font.bold: true
        }
    }

    Text {
        visible: root.showCoordOverlay
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 10
        lineHeight: 1.25
        color: Theme.textPrimary
        font.pixelSize: Theme.fontMicro
        text: root.formatCoordinate(root.latitude, "N", "S") + "\n"
              + root.formatCoordinate(root.longitude, "E", "W") + "\n"
              + qsTr("Hướng") + " " + root.headingDeg.toFixed(0) + "\u00B0"
    }

    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14 + 50 / root.metersPerPixel + 8
        anchors.bottomMargin: 8
        text: "50 m"
        color: Theme.textSecondary
        font.pixelSize: Theme.fontMicro
    }
}
