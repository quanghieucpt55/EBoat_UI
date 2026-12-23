pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import EBoatHMI

/*!
    Bản đồ hàng hải thật (slippy map, Web Mercator) cho thuyền điện.
    - Ô bản đồ lấy qua image://maptile, lưu đệm RAM + ổ cứng → dùng được offline.
    - Lớp nền lưới hải đồ luôn có sẵn bên dưới, mất mạng/chưa có ô vẫn không bị trắng.
    - Kéo để di chuyển, chạm đúp / lăn chuột để phóng to, nút TÂM TÀU để bám lại tàu.
*/
Item {
    id: root
    clip: true

    property real boatLatitude: 0
    property real boatLongitude: 0
    property real headingDeg: 0
    property real speedKmh: 0
    property bool gpsConnected: false
    property bool networkConnected: true
    property bool simulated: false
    property int tripId: 0
    property bool tripActive: false
    property bool hasStartPoint: false
    property real startLat: 0
    property real startLon: 0

    // Vị trí tàu hiệu dụng — chưa có GPS thì dùng vị trí cuối cùng đã lưu.
    readonly property bool hasFix: Math.abs(boatLatitude) > 0.0001 || Math.abs(boatLongitude) > 0.0001
    readonly property real effectiveBoatLat: hasFix ? boatLatitude : mapSettings.lastLat
    readonly property real effectiveBoatLon: hasFix ? boatLongitude : mapSettings.lastLon

    readonly property string mapStyle: mapSettings.mapStyle
    readonly property int zoomLevel: mapSettings.zoomLevel
    readonly property int minZoom: 5
    readonly property int maxZoom: 18

    property bool followBoat: true
    property real centerLat: 10.776890
    property real centerLon: 106.700980

    property var trackPoints: []
    property int trackedTripId: 0

    // Tự tải trước bản đồ quanh tàu (chạy ngầm khi có mạng)
    property real lastPrefetchLat: -999
    property real lastPrefetchLon: -999
    property string lastPrefetchStyle: ""

    // ── Phép chiếu Web Mercator ─────────────────────────────────────────
    readonly property int tileSize: 256
    readonly property int tileCount: Math.pow(2, zoomLevel)

    function worldSize(z) { return 256 * Math.pow(2, z) }
    function lonToPx(lon, z) { return (lon + 180) / 360 * worldSize(z) }
    function latToPy(lat, z) {
        const clamped = Math.max(-85.0511, Math.min(85.0511, lat))
        const s = Math.sin(clamped * Math.PI / 180)
        return (0.5 - Math.log((1 + s) / (1 - s)) / (4 * Math.PI)) * worldSize(z)
    }
    function pxToLon(px, z) { return px / worldSize(z) * 360 - 180 }
    function pyToLat(py, z) {
        const n = Math.PI - 2 * Math.PI * py / worldSize(z)
        return 180 / Math.PI * Math.atan(0.5 * (Math.exp(n) - Math.exp(-n)))
    }

    readonly property real originX: Math.round(lonToPx(centerLon, zoomLevel) - width / 2)
    readonly property real originY: Math.round(latToPy(centerLat, zoomLevel) - height / 2)
    readonly property int startTileX: Math.floor(originX / tileSize)
    readonly property int startTileY: Math.floor(originY / tileSize)
    readonly property int tileCols: Math.ceil(width / tileSize) + 1
    readonly property int tileRows: Math.ceil(height / tileSize) + 1

    readonly property real boatX: lonToPx(effectiveBoatLon, zoomLevel) - originX
    readonly property real boatY: latToPy(effectiveBoatLat, zoomLevel) - originY

    readonly property real metersPerPixel: 156543.03392 * Math.cos(centerLat * Math.PI / 180)
                                           / Math.pow(2, zoomLevel)

    // Thước tỉ lệ
    readonly property var scaleSteps: [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000, 100000]
    readonly property real scaleMeters: {
        for (let i = 0; i < scaleSteps.length; ++i) {
            if (scaleSteps[i] / metersPerPixel >= 60)
                return scaleSteps[i]
        }
        return scaleSteps[scaleSteps.length - 1]
    }
    readonly property real scalePx: scaleMeters / metersPerPixel
    readonly property string scaleText: scaleMeters >= 1000
                                        ? (scaleMeters / 1000) + " km"
                                        : scaleMeters + " m"

    readonly property var styleOptions: [
        { key: "dark",      label: qsTr("HẢI ĐỒ") },
        { key: "street",    label: qsTr("ĐƯỜNG") },
        { key: "satellite", label: qsTr("VỆ TINH") }
    ]

    function snapToBoat() {
        centerLat = effectiveBoatLat
        centerLon = effectiveBoatLon
    }

    function zoomBy(delta) {
        const next = Math.max(minZoom, Math.min(maxZoom, zoomLevel + delta))
        if (next !== zoomLevel)
            mapSettings.zoomLevel = next
    }

    function panBy(dx, dy) {
        const z = zoomLevel
        const cx = lonToPx(centerLon, z) + dx
        const cy = Math.max(0, Math.min(worldSize(z), latToPy(centerLat, z) + dy))
        let lon = pxToLon(cx, z)
        if (lon > 180) lon -= 360
        if (lon < -180) lon += 360
        centerLon = lon
        centerLat = pyToLat(cy, z)
    }

    function haversineM(lat1, lon1, lat2, lon2) {
        const R = 6371000
        const p1 = lat1 * Math.PI / 180
        const p2 = lat2 * Math.PI / 180
        const dp = p2 - p1
        const dl = (lon2 - lon1) * Math.PI / 180
        const a = Math.sin(dp / 2) * Math.sin(dp / 2)
                + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2)
        return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
    }

    function scheduleAutoPrefetch() {
        if (networkConnected && !autoPrefetchTimer.running)
            autoPrefetchTimer.restart()
    }

    function checkAutoPrefetch() {
        if (lastPrefetchLat < -90
                || haversineM(lastPrefetchLat, lastPrefetchLon, effectiveBoatLat, effectiveBoatLon) > 900)
            scheduleAutoPrefetch()
    }

    onEffectiveBoatLatChanged: {
        if (followBoat) centerLat = effectiveBoatLat
        checkAutoPrefetch()
    }
    onEffectiveBoatLonChanged: if (followBoat) centerLon = effectiveBoatLon
    onFollowBoatChanged: if (followBoat) snapToBoat()
    onNetworkConnectedChanged: {
        if (networkConnected) {
            MapCache.refreshTiles()
            scheduleAutoPrefetch()
        }
    }
    onMapStyleChanged: scheduleAutoPrefetch()
    onTripIdChanged: {
        if (tripId !== trackedTripId) {
            trackedTripId = tripId
            trackPoints = []
            if (hasStartPoint)
                trackPoints = [{ lat: startLat, lon: startLon, brk: true }]
            overlay.requestPaint()
        }
    }
    onHasStartPointChanged: overlay.requestPaint()
    Component.onCompleted: {
        snapToBoat()
        scheduleAutoPrefetch()
    }

    // Tải trước bản đồ khu vực quanh tàu ở nền (có giới hạn dung lượng trong bộ nhớ đệm)
    Timer {
        id: autoPrefetchTimer
        interval: 3500
        repeat: false
        onTriggered: {
            if (!root.networkConnected || MapCache.prefetching)
                return
            const movedFar = root.lastPrefetchLat < -90
                             || root.haversineM(root.lastPrefetchLat, root.lastPrefetchLon,
                                                root.effectiveBoatLat, root.effectiveBoatLon) > 900
            if (!movedFar && root.lastPrefetchStyle === root.mapStyle)
                return
            root.lastPrefetchLat = root.effectiveBoatLat
            root.lastPrefetchLon = root.effectiveBoatLon
            root.lastPrefetchStyle = root.mapStyle
            MapCache.prefetchArea(root.effectiveBoatLat, root.effectiveBoatLon,
                                  root.zoomLevel, root.mapStyle)
        }
    }

    Settings {
        id: mapSettings
        category: "Map"
        property string mapStyle: "dark"
        property int zoomLevel: 16
        property real lastLat: 10.776890
        property real lastLon: 106.700980
    }

    // Lưu vị trí cuối cùng mỗi 30 giây (không ghi liên tục vào registry).
    Timer {
        interval: 30000
        repeat: true
        running: root.gpsConnected && root.hasFix
        onTriggered: {
            mapSettings.lastLat = root.boatLatitude
            mapSettings.lastLon = root.boatLongitude
        }
    }

    // Chỉ vẽ vết hành trình trực quan khi VCU xác nhận đang trong chuyến (KHÔNG tự cộng quãng đường ở YPC).
    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.hasFix || !(root.gpsConnected || root.simulated))
                return
            if (!root.tripActive && !root.simulated)
                return
            const lat = root.boatLatitude
            const lon = root.boatLongitude
            const pts = root.trackPoints
            const last = pts.length > 0 ? pts[pts.length - 1] : null
            if (!last) {
                pts.push({ lat: lat, lon: lon, brk: true })
            } else {
                const d = root.haversineM(last.lat, last.lon, lat, lon)
                if (d < 2.0)
                    return
                if (d > 500) {
                    pts.push({ lat: lat, lon: lon, brk: true })
                } else {
                    pts.push({ lat: lat, lon: lon, brk: false })
                }
            }
            if (pts.length > 600)
                pts.shift()
            root.trackPoints = pts
            overlay.requestPaint()
        }
    }

    // ── Lớp nền: biển + lưới hải đồ (luôn có, kể cả khi chưa có ô bản đồ) ─────
    Canvas {
        id: gridCanvas
        anchors.fill: parent

        property real ox: root.originX
        property real oy: root.originY
        property real mpp: root.metersPerPixel
        onOxChanged: requestPaint()
        onOyChanged: requestPaint()
        onMppChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = "#071822"
            ctx.fillRect(0, 0, width, height)

            const minor = 50 / mpp
            const major = 250 / mpp
            if (minor >= 8) {
                ctx.strokeStyle = "#0F2A3E"
                ctx.lineWidth = 1
                for (let kx = Math.floor(ox / minor); kx * minor - ox < width; ++kx) {
                    const x = Math.round(kx * minor - ox) + 0.5
                    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
                }
                for (let ky = Math.floor(oy / minor); ky * minor - oy < height; ++ky) {
                    const y = Math.round(ky * minor - oy) + 0.5
                    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
                }
            }
            if (major >= 8) {
                ctx.strokeStyle = "#16384F"
                ctx.lineWidth = 1
                for (let jx = Math.floor(ox / major); jx * major - ox < width; ++jx) {
                    const x2 = Math.round(jx * major - ox) + 0.5
                    ctx.beginPath(); ctx.moveTo(x2, 0); ctx.lineTo(x2, height); ctx.stroke()
                }
                for (let jy = Math.floor(oy / major); jy * major - oy < height; ++jy) {
                    const y2 = Math.round(jy * major - oy) + 0.5
                    ctx.beginPath(); ctx.moveTo(0, y2); ctx.lineTo(width, y2); ctx.stroke()
                }
            }
        }
    }

    // ── Lớp ô bản đồ: ô gắn theo vị trí (modulo) để chỉ ô rời mép mới phải tải lại ──
    Repeater {
        model: root.tileCols * root.tileRows

        Item {
            id: tile

            required property int index

            readonly property int col: index % root.tileCols
            readonly property int row: Math.floor(index / root.tileCols)
            readonly property int tx: root.startTileX
                                      + (((col - root.startTileX) % root.tileCols) + root.tileCols) % root.tileCols
            readonly property int ty: root.startTileY
                                      + (((row - root.startTileY) % root.tileRows) + root.tileRows) % root.tileRows
            readonly property bool valid: ty >= 0 && ty < root.tileCount
            readonly property int wrappedTx: ((tx % root.tileCount) + root.tileCount) % root.tileCount

            x: tx * root.tileSize - root.originX
            y: ty * root.tileSize - root.originY
            width: root.tileSize
            height: root.tileSize

            Image {
                anchors.fill: parent
                cache: false
                asynchronous: true
                smooth: true
                opacity: root.mapStyle === "street" ? 0.92 : 1.0
                source: tile.valid
                        ? ("image://maptile/" + root.mapStyle + "/" + root.zoomLevel + "/"
                           + tile.wrappedTx + "/" + tile.ty + "?r=" + MapCache.retryToken)
                        : ""
            }

            Image {
                anchors.fill: parent
                visible: root.mapStyle === "satellite"
                cache: false
                asynchronous: true
                smooth: true
                source: (tile.valid && root.mapStyle === "satellite")
                        ? ("image://maptile/labels/" + root.zoomLevel + "/"
                           + tile.wrappedTx + "/" + tile.ty + "?r=" + MapCache.retryToken)
                        : ""
            }
        }
    }

    // ── Lớp chiến thuật: vết đi, vòng khoảng cách, mũi tàu, tàu ─────────────────
    Canvas {
        id: overlay
        anchors.fill: parent
        antialiasing: true

        property real ox: root.originX
        property real oy: root.originY
        property real heading: root.headingDeg
        property real bx: root.boatX
        property real by: root.boatY
        property real pulse: 0
        onOxChanged: requestPaint()
        onOyChanged: requestPaint()
        onHeadingChanged: requestPaint()
        onBxChanged: requestPaint()
        onByChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const z = root.zoomLevel
            const mpp = root.metersPerPixel
            const pts = root.trackPoints

            // Vết hành trình
            if (pts.length > 1) {
                const strokeTrack = function (lineWidth, style) {
                    ctx.strokeStyle = style
                    ctx.lineWidth = lineWidth
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.beginPath()
                    let open = false
                    for (let i = 0; i < pts.length; ++i) {
                        const px = root.lonToPx(pts[i].lon, z) - ox
                        const py = root.latToPy(pts[i].lat, z) - oy
                        if (!open || pts[i].brk) {
                            ctx.moveTo(px, py)
                            open = true
                        } else {
                            ctx.lineTo(px, py)
                        }
                    }
                    ctx.stroke()
                }
                strokeTrack(7, "rgba(26,115,232,0.26)")
                strokeTrack(3, "#29B6F6")
            }

            // Đánh dấu điểm xuất phát của chuyến (từ VCU)
            if (root.hasStartPoint) {
                const sx = root.lonToPx(root.startLon, z) - ox
                const sy = root.latToPy(root.startLat, z) - oy
                if (sx > -20 && sx < width + 20 && sy > -20 && sy < height + 20) {
                    ctx.fillStyle = "rgba(52,223,160,0.28)"
                    ctx.beginPath(); ctx.arc(sx, sy, 11, 0, 2 * Math.PI); ctx.fill()
                    ctx.fillStyle = "#FFFFFF"
                    ctx.beginPath(); ctx.arc(sx, sy, 6, 0, 2 * Math.PI); ctx.fill()
                    ctx.fillStyle = "#00E676"
                    ctx.beginPath(); ctx.arc(sx, sy, 4, 0, 2 * Math.PI); ctx.fill()
                }
            }

            const onScreen = bx > 12 && bx < width - 12 && by > 12 && by < height - 12
            if (!onScreen) {
                // Mũi tên chỉ về phía tàu khi đã kéo bản đồ đi chỗ khác
                const cx = width / 2
                const cy = height / 2
                const dx = bx - cx
                const dy = by - cy
                const len = Math.max(1, Math.sqrt(dx * dx + dy * dy))
                const t = Math.min((width / 2 - 34) / Math.max(1, Math.abs(dx)),
                                   (height / 2 - 34) / Math.max(1, Math.abs(dy)))
                const px = cx + dx * t
                const py = cy + dy * t
                const ang = Math.atan2(dy, dx)
                ctx.fillStyle = "rgba(6,19,28,0.88)"
                ctx.strokeStyle = "#29B6F6"
                ctx.lineWidth = 2
                ctx.beginPath(); ctx.arc(px, py, 15, 0, 2 * Math.PI); ctx.fill(); ctx.stroke()
                ctx.fillStyle = "#29B6F6"
                ctx.beginPath()
                ctx.moveTo(px + Math.cos(ang) * 8, py + Math.sin(ang) * 8)
                ctx.lineTo(px + Math.cos(ang + 2.5) * 7, py + Math.sin(ang + 2.5) * 7)
                ctx.lineTo(px + Math.cos(ang - 2.5) * 7, py + Math.sin(ang - 2.5) * 7)
                ctx.closePath(); ctx.fill()
                return
            }

            // Vòng nhấp nháy khi chưa có GPS
            if (!root.gpsConnected && !root.simulated) {
                ctx.strokeStyle = "rgba(255,181,71," + (0.65 * (1 - overlay.pulse)) + ")"
                ctx.lineWidth = 2
                ctx.beginPath()
                ctx.arc(bx, by, 16 + 22 * overlay.pulse, 0, 2 * Math.PI)
                ctx.stroke()
            }

            // Vòng sai số định vị (mềm)
            ctx.fillStyle = "rgba(33,150,243,0.13)"
            ctx.strokeStyle = "rgba(66,165,245,0.30)"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.arc(bx, by, 22, 0, 2 * Math.PI)
            ctx.fill()
            ctx.stroke()

            // Chùm hướng mũi tàu (giống Google Maps)
            ctx.save()
            ctx.translate(bx, by)
            ctx.rotate(overlay.heading * Math.PI / 180)
            const coneRadius = 40
            const halfSpread = 28 * Math.PI / 180
            const coneGrad = ctx.createRadialGradient(0, 0, 6, 0, 0, coneRadius)
            coneGrad.addColorStop(0.0, "rgba(26,140,255,0.55)")
            coneGrad.addColorStop(0.55, "rgba(41,182,246,0.22)")
            coneGrad.addColorStop(1.0, "rgba(41,182,246,0.0)")
            ctx.fillStyle = coneGrad
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.arc(0, 0, coneRadius, -Math.PI / 2 - halfSpread, -Math.PI / 2 + halfSpread)
            ctx.closePath()
            ctx.fill()
            ctx.restore()

            // Bóng đổ dưới chấm định vị
            const shGrad = ctx.createRadialGradient(bx, by + 1.5, 5, bx, by + 1.5, 13.5)
            shGrad.addColorStop(0.0, "rgba(0,0,0,0.45)")
            shGrad.addColorStop(1.0, "rgba(0,0,0,0.0)")
            ctx.fillStyle = shGrad
            ctx.beginPath()
            ctx.arc(bx, by + 1.5, 13.5, 0, 2 * Math.PI)
            ctx.fill()

            // Viền trắng + lõi xanh
            ctx.fillStyle = "#FFFFFF"
            ctx.beginPath()
            ctx.arc(bx, by, 9.5, 0, 2 * Math.PI)
            ctx.fill()

            const dotGrad = ctx.createRadialGradient(bx - 2, by - 2, 1, bx, by, 7)
            dotGrad.addColorStop(0.0, "#4FC3F7")
            dotGrad.addColorStop(0.45, "#1E88E5")
            dotGrad.addColorStop(1.0, "#1565C0")
            ctx.fillStyle = dotGrad
            ctx.beginPath()
            ctx.arc(bx, by, 6.8, 0, 2 * Math.PI)
            ctx.fill()
        }
    }
    Timer {
        interval: 90
        repeat: true
        running: !root.gpsConnected && !root.simulated
        onTriggered: {
            overlay.pulse = (overlay.pulse + 0.06) % 1
            overlay.requestPaint()
        }
    }

    // ── Kéo / chạm đúp / lăn chuột ────────────────────────────────────────────
    MouseArea {
        id: panArea
        anchors.fill: parent

        property real lastX: 0
        property real lastY: 0
        property real pressX: 0
        property real pressY: 0
        property bool moved: false

        onPressed: function (mouse) {
            lastX = mouse.x
            lastY = mouse.y
            pressX = mouse.x
            pressY = mouse.y
            moved = false
        }
        onPositionChanged: function (mouse) {
            if (!moved && Math.hypot(mouse.x - pressX, mouse.y - pressY) > 6) {
                moved = true
                root.followBoat = false
            }
            if (moved)
                root.panBy(lastX - mouse.x, lastY - mouse.y)
            lastX = mouse.x
            lastY = mouse.y
        }
        onDoubleClicked: root.zoomBy(1)
        onWheel: function (wheel) {
            root.zoomBy(wheel.angleDelta.y > 0 ? 1 : -1)
        }
    }

    // ═══════════════════════════ HUD điều khiển ═══════════════════════════════
    component HudButton: Rectangle {
        id: hb
        property string iconName: ""
        property string label: ""
        property color tone: Theme.cyan
        property bool highlighted: false
        signal clicked()

        width: 44
        height: 44
        radius: 12
        color: hbArea.pressed ? Theme.alpha(hb.tone, 0.35) : Qt.rgba(0.024, 0.075, 0.11, 0.88)
        border.width: 1
        border.color: Theme.alpha(hb.tone, hb.highlighted ? 0.95 : 0.5)

        HmiIcon {
            visible: hb.iconName.length > 0
            anchors.centerIn: parent
            name: hb.iconName
            tint: hb.tone
            width: 22
            height: 22
        }

        readonly property bool isPlus: hb.label === "+"
        readonly property bool isMinus: hb.label === "−" || hb.label === "-"

        // Vẽ +/− bằng hình học để căn giữa tuyệt đối (tránh lệch metric font)
        Rectangle {
            visible: hb.isPlus || hb.isMinus
            anchors.centerIn: parent
            width: 16
            height: 2.5
            radius: 1.25
            color: hb.tone
        }

        Rectangle {
            visible: hb.isPlus
            anchors.centerIn: parent
            width: 2.5
            height: 16
            radius: 1.25
            color: hb.tone
        }

        Text {
            visible: hb.label.length > 0 && !hb.isPlus && !hb.isMinus
            anchors.centerIn: parent
            text: hb.label
            color: hb.tone
            font.family: Theme.fontFamily
            font.pixelSize: 22
            font.bold: true
        }

        MouseArea {
            id: hbArea
            anchors.fill: parent
            onClicked: hb.clicked()
        }
    }

    // Trạng thái GPS (trên-trái)
    Rectangle {
        id: gpsPill
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 10
        height: 30
        radius: 15
        width: gpsRow.width + 22
        color: Qt.rgba(0.024, 0.075, 0.11, 0.86)
        border.width: 1
        border.color: Theme.alpha(root.gpsConnected ? Theme.green : Theme.warning, 0.6)

        Row {
            id: gpsRow
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 9
                height: 9
                radius: 5
                anchors.verticalCenter: parent.verticalCenter
                color: root.gpsConnected ? Theme.green : Theme.warning
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.gpsConnected ? qsTr("GPS ĐÃ KHÓA") : qsTr("CHỜ TÍN HIỆU GPS")
                color: root.gpsConnected ? Theme.green : Theme.warning
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 0.8
            }
        }
    }

    // Chọn lớp bản đồ (trên-phải)
    Rectangle {
        id: styleSwitch
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        height: 30
        radius: 15
        width: styleRow.width + 6
        color: Qt.rgba(0.024, 0.075, 0.11, 0.88)
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.5)

        Row {
            id: styleRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: root.styleOptions

                Rectangle {
                    id: opt

                    required property var modelData

                    readonly property bool active: root.mapStyle === opt.modelData.key

                    height: 24
                    radius: 12
                    width: optText.implicitWidth + 20
                    color: opt.active ? Theme.alpha(Theme.cyan, 0.30) : "transparent"
                    border.width: opt.active ? 1 : 0
                    border.color: Theme.alpha(Theme.cyan, 0.85)

                    Text {
                        id: optText
                        anchors.centerIn: parent
                        text: opt.modelData.label
                        color: opt.active ? Theme.textPrimary : Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 0.6
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: mapSettings.mapStyle = opt.modelData.key
                    }
                }
            }
        }
    }

    // Nút phóng to / thu nhỏ / tâm tàu (dưới-phải)
    Column {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10
        spacing: 8

        HudButton {
            iconName: "locate"
            tone: root.followBoat ? Theme.cyan : Theme.warning
            highlighted: !root.followBoat
            onClicked: {
                root.followBoat = true
                root.snapToBoat()
            }
        }

        HudButton {
            label: "+"
            enabled: root.zoomLevel < root.maxZoom
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.zoomBy(1)
        }

        HudButton {
            label: "−"
            enabled: root.zoomLevel > root.minZoom
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.zoomBy(-1)
        }
    }

    // Thước tỉ lệ + mức zoom (dưới-trái)
    Rectangle {
        id: scalePill
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 10
        height: 30
        radius: 15
        width: scaleRow.width + 24
        color: Qt.rgba(0.024, 0.075, 0.11, 0.86)
        border.width: 1
        border.color: Theme.alpha(Theme.textSecondary, 0.4)

        Row {
            id: scaleRow
            anchors.centerIn: parent
            spacing: 8

            Item {
                width: root.scalePx
                height: 10
                anchors.verticalCenter: parent.verticalCenter

                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Theme.textPrimary }
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: 8; color: Theme.textPrimary }
                Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: 8; color: Theme.textPrimary }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.scaleText
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Z" + root.zoomLevel
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                visible: root.simulated
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("MÔ PHỎNG")
                color: Theme.amber
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
            }
        }
    }

    // Thông báo khi chưa có mạng và chưa có ô nào lưu sẵn
    Rectangle {
        visible: !root.networkConnected && MapCache.cachedTiles === 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        height: 28
        radius: 14
        width: offlineNotice.implicitWidth + 28
        color: Qt.rgba(0.2, 0.12, 0.02, 0.9)
        border.width: 1
        border.color: Theme.alpha(Theme.warning, 0.7)

        Text {
            id: offlineNotice
            anchors.centerIn: parent
            text: qsTr("Chưa có bản đồ offline — kết nối Wi‑Fi để tải bản đồ")
            color: Theme.warning
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
        }
    }
}
