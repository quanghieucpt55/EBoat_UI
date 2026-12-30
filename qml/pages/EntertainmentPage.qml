pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtCore
import EBoatHMI

/*!
    Trang TIỆN ÍCH — Tích hợp 2 phân khu đồng bộ chuẩn CardFrame:
      1. CHUYỂN ĐỔI XANH & ĐO KIỂM TUYẾN (mặc định):
         Suất tiêu hao Wh/km, kWh hệ đẩy, kWh sạc mặt trời MPPT (2,56 kWp),
         quy đổi lít xăng & kg CO2 tiết kiệm, thống kê chuyến chạy thử tải VCU.
      2. THUYẾT MINH & ĐA PHƯƠNG TIỆN:
         Phát âm thanh thuyết minh du lịch lòng hồ Trị An / nhạc offline,
         Google Maps đồng bộ GPS tàu, YouTube/Web có khóa an toàn khi tàu đang chạy.
*/
Item {
    id: root

    signal returnHomeRequested()

    readonly property int pad: 10
    readonly property int gap: 8
    readonly property int stripHeight: 84

    /*! eco | hub | browser | music | favorites */
    property string viewMode: "eco"
    property bool browserEverOpened: false
    property string pendingNavigateUrl: ""
    property var favorites: []

    readonly property real avgTripSpeedKmh: {
        if (Telemetry.tripMovingSec < 5 || Telemetry.tripDistanceM < 10)
            return 0
        return (Telemetry.tripDistanceM / 1000.0) / (Telemetry.tripMovingSec / 3600.0)
    }

    readonly property string ecoRatingText: {
        if (!Telemetry.consumptionMeasured)
            return qsTr("Ước tính mặc định")
        const wh = Telemetry.consumptionWhPerKm
        if (wh <= 380)
            return qsTr("Mức tiết kiệm")
        if (wh <= 520)
            return qsTr("Mức tiêu chuẩn")
        return qsTr("Mức tải cao")
    }

    readonly property color ecoRatingColor: {
        if (!Telemetry.consumptionMeasured)
            return Theme.cyan
        const wh = Telemetry.consumptionWhPerKm
        if (wh <= 380)
            return Theme.green
        if (wh <= 520)
            return Theme.cyan
        return Theme.warning
    }

    Component {
        id: browserComponent
        EntertainmentBrowser { }
    }

    Settings {
        id: favSettings
        category: "Entertainment"
        property string favoritesJson: "[]"
    }

    Component.onCompleted: root.loadFavorites()

    onVisibleChanged: {
        if (visible) {
            if (viewMode === "hub" && AppMode.webEngineAvailable)
                warmEngine.restart()
            if (pendingNavigateUrl.length > 0)
                deliverNavigate.restart()
            if (browserLoader.item && viewMode === "browser")
                browserLoader.item.resumeBrowsing()
        } else {
            warmEngine.stop()
            if (browserLoader.item)
                browserLoader.item.pauseBrowsing()
        }
    }

    function formatDist(meters) {
        if (meters < 1000)
            return Math.round(meters) + " m"
        return (meters / 1000).toFixed(2) + " km"
    }

    function formatDur(totalSec) {
        const s = Math.max(0, Math.floor(totalSec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const sec = s % 60
        if (h > 0)
            return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
        return String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
    }

    function lastEndReasonText(code) {
        if (code === 1)
            return qsTr("Tắt khóa điện")
        if (code === 2)
            return qsTr("Khôi phục sau mất nguồn")
        return qsTr("Chưa có chuyến đóng")
    }

    function loadFavorites() {
        try {
            const parsed = JSON.parse(favSettings.favoritesJson || "[]")
            favorites = Array.isArray(parsed) ? parsed : []
        } catch (e) {
            favorites = []
        }
    }

    function saveFavorites() {
        favSettings.favoritesJson = JSON.stringify(favorites)
    }

    function addFavorite(title, url) {
        const u = (url || "").toString().trim()
        if (u.length === 0)
            return
        const next = favorites.slice()
        const idx = next.findIndex(function (f) { return f.url === u })
        const entry = { title: (title && title.length > 0) ? title : u, url: u }
        if (idx >= 0)
            next[idx] = entry
        else
            next.unshift(entry)
        while (next.length > 24)
            next.pop()
        favorites = next
        saveFavorites()
    }

    function removeFavorite(url) {
        favorites = favorites.filter(function (f) { return f.url !== url })
        saveFavorites()
    }

    function looksLikeUrl(text) {
        const t = text.trim()
        if (/^https?:\/\//i.test(t))
            return true
        if (/^[\w.-]+\.[a-z]{2,}([/:?#].*)?$/i.test(t))
            return true
        return false
    }

    function resolveInput(text) {
        const t = (text || "").trim()
        if (t.length === 0)
            return ""
        if (/^https?:\/\//i.test(t))
            return t
        if (looksLikeUrl(t))
            return "https://" + t
        return "https://www.google.com/search?q=" + encodeURIComponent(t)
    }

    function openBrowser(url) {
        const target = (url || "").toString().trim()
        if (target.length === 0)
            return
        viewMode = "browser"
        pendingNavigateUrl = target
        if (!AppMode.webEngineAvailable)
            return
        browserEverOpened = true
        if (!tryDeliverNavigate())
            deliverNavigate.restart()
    }

    function tryDeliverNavigate() {
        if (!browserLoader.item || pendingNavigateUrl.length === 0)
            return false
        const u = pendingNavigateUrl
        pendingNavigateUrl = ""
        browserLoader.item.navigateTo(u)
        return true
    }

    function mapsHomeUrl() {
        if (Telemetry.gpsConnected
                && (Math.abs(Telemetry.latitude) > 0.0001 || Math.abs(Telemetry.longitude) > 0.0001)) {
            return "https://www.google.com/maps?q="
                    + Telemetry.latitude.toFixed(6) + ","
                    + Telemetry.longitude.toFixed(6)
                    + "&z=16&hl=vi"
        }
        return "https://www.google.com/maps?hl=vi"
    }

    function handleShortcut(action) {
        if (action === "music")
            viewMode = "music"
        else if (action === "favorites")
            viewMode = "favorites"
        else if (action === "youtube")
            openBrowser("https://www.youtube.com/")
        else if (action === "maps")
            openBrowser(mapsHomeUrl())
    }

    function syncBoatGeoToBrowser() {
        if (!browserLoader.item)
            return
        browserLoader.item.boatLatitude = Telemetry.latitude
        browserLoader.item.boatLongitude = Telemetry.longitude
        browserLoader.item.boatGpsValid = Telemetry.gpsConnected
                && (Math.abs(Telemetry.latitude) > 0.0001 || Math.abs(Telemetry.longitude) > 0.0001)
        browserLoader.item.pushBoatGeo()
    }

    function submitSearch() {
        const typed = (searchField.text || "").trim()
        const url = typed.length === 0 ? "https://www.google.com/" : resolveInput(typed)
        if (url.length > 0)
            openBrowser(url)
    }

    function focusSearchField() {
        searchField.forceActiveFocus()
        Qt.inputMethod.show()
        AppMode.openVirtualKeyboard()
    }

    function goHub() {
        viewMode = "hub"
        if (browserLoader.item)
            browserLoader.item.pauseBrowsing()
        if (visible && AppMode.webEngineAvailable && !browserEverOpened)
            warmEngine.restart()
    }

    Connections {
        target: Telemetry
        function onLatitudeChanged() { root.syncBoatGeoToBrowser() }
        function onLongitudeChanged() { root.syncBoatGeoToBrowser() }
        function onGpsConnectedChanged() { root.syncBoatGeoToBrowser() }
    }

    Timer {
        id: deliverNavigate
        interval: 50
        repeat: true
        property int attempts: 0
        onTriggered: {
            attempts++
            if (root.tryDeliverNavigate() || attempts > 300)
                stop()
        }
        onRunningChanged: { if (running) attempts = 0 }
    }

    Timer {
        id: warmEngine
        interval: 500
        repeat: false
        onTriggered: {
            if (root.visible && AppMode.webEngineAvailable && root.viewMode === "hub")
                root.browserEverOpened = true
        }
    }

    readonly property bool browserWaiting: viewMode === "browser" && AppMode.webEngineAvailable
                                           && (pendingNavigateUrl.length > 0 || !browserLoader.item)

    // ── Reusable CardFrame components ─────────────────────────────────────
    component CardBox: Rectangle {
        id: cbox
        property color accentColor: Theme.cyan
        radius: 10
        border.width: 1
        border.color: Theme.alpha(accentColor, 0.36)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0F2637" }
            GradientStop { position: 1.0; color: "#0A1B28" }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 2
            radius: 1
            color: Theme.alpha(cbox.accentColor, 0.55)
        }
    }

    component KpiHeroTile: CardBox {
        id: ktile
        property string iconName: "bolt"
        property string titleText: ""
        property string bigValue: ""
        property string unitText: ""
        property string subNote: ""
        property color valueTone: Theme.cardValue

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Row {
                width: parent.width
                spacing: 6

                HmiIcon {
                    name: ktile.iconName
                    tint: ktile.accentColor
                    width: 15
                    height: 15
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    width: parent.width - 22
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    elide: Text.ElideRight
                    text: ktile.titleText
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.4
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                width: parent.width
                spacing: 4
                Text {
                    text: ktile.bigValue
                    color: ktile.valueTone
                    font.family: Theme.fontFamily
                    font.pixelSize: 21
                    font.bold: true
                }
                Text {
                    text: ktile.unitText
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    anchors.baseline: parent.children[0].baseline
                }
            }

            Text {
                width: parent.width
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 9
                elide: Text.ElideRight
                text: ktile.subNote
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }

    component StripCell: Item {
        id: scell
        property string iconName: ""
        property color iconTint: Theme.cyan
        property string labelText: ""
        property string valueText: ""
        property color valueColor: Theme.cardValue
        property string subText: ""
        signal activated()

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 7
            color: scTouch.pressed ? Theme.alpha(Theme.cyan, 0.12) : "transparent"
        }

        Row {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 8
            anchors.rightMargin: 6
            spacing: 7

            Rectangle {
                width: 24
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.alpha(scell.iconTint, 0.16)
                border.width: 1
                border.color: Theme.alpha(scell.iconTint, 0.50)

                HmiIcon {
                    anchors.centerIn: parent
                    name: scell.iconName
                    tint: scell.iconTint
                    width: 13
                    height: 13
                }
            }

            Column {
                width: Math.max(40, parent.width - 31)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    elide: Text.ElideRight
                    text: scell.labelText
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.4
                }

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 10
                    elide: Text.ElideRight
                    text: scell.valueText
                    color: scell.valueColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                }

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    elide: Text.ElideRight
                    text: scell.subText
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        MouseArea {
            id: scTouch
            anchors.fill: parent
            onClicked: scell.activated()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebarMid
    }

    // ═══════════ KHUNG CHÍNH CHO 2 CHẾ ĐỘ: CHUYỂN ĐỔI XANH & MEDIA ═══════════
    Item {
        id: mainShell
        anchors.fill: parent
        anchors.margins: root.pad
        visible: root.viewMode === "eco" || root.viewMode === "hub"
        enabled: visible
        z: 5

        // Thanh chuyển đổi 2 phân khu trên đỉnh
        CardBox {
            id: topSwitcher
            x: 0
            y: 0
            width: parent.width
            height: 46

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    height: 32
                    width: ecoTabRow.implicitWidth + 24
                    radius: 7
                    color: root.viewMode === "eco" ? Theme.alpha(Theme.green, 0.20) : "#07141F"
                    border.width: 1
                    border.color: root.viewMode === "eco" ? Theme.green : Theme.borderSubtle

                    Row {
                        id: ecoTabRow
                        anchors.centerIn: parent
                        spacing: 7
                        HmiIcon {
                            name: "solar"
                            tint: root.viewMode === "eco" ? Theme.green : Theme.cardLabel
                            width: 15
                            height: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: qsTr("CHUYỂN ĐỔI XANH & TUYẾN")
                            color: root.viewMode === "eco" ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.viewMode = "eco"
                    }
                }

                Rectangle {
                    height: 32
                    width: mediaTabRow.implicitWidth + 24
                    radius: 7
                    color: root.viewMode === "hub" ? Theme.alpha(Theme.cyan, 0.20) : "#07141F"
                    border.width: 1
                    border.color: root.viewMode === "hub" ? Theme.cyan : Theme.borderSubtle

                    Row {
                        id: mediaTabRow
                        anchors.centerIn: parent
                        spacing: 7
                        HmiIcon {
                            name: "music"
                            tint: root.viewMode === "hub" ? Theme.cyan : Theme.cardLabel
                            width: 15
                            height: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: qsTr("THUYẾT MINH & MEDIA")
                            color: root.viewMode === "hub" ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.viewMode = "hub"
                            if (AppMode.webEngineAvailable && !root.browserEverOpened)
                                warmEngine.restart()
                        }
                    }
                }
            }

            // Góc phải: Trạng thái tuyến & đặt lại phiên đo
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    visible: root.viewMode === "eco"
                    height: 28
                    width: rstTxt.implicitWidth + 20
                    radius: 14
                    color: Theme.alpha(Theme.cyan, 0.14)
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.45)

                    Text {
                        id: rstTxt
                        anchors.centerIn: parent
                        text: qsTr("Đặt lại phiên đo")
                        color: Theme.cyan
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: resetEcoDialog.request({
                            title: qsTr("Đặt lại bộ đếm phiên đo năng lượng"),
                            message: qsTr("Đưa bộ đếm kWh hệ đẩy, kWh mặt trời và quy đổi CO₂ về 0 để bắt đầu lượt đo kiểm mới?"),
                            confirmText: qsTr("ĐẶT LẠI"),
                            cancelText: qsTr("HỦY"),
                            destructive: false
                        })
                    }
                }
            }
        }

        // ═══════════ PHÂN KHU 1: CHUYỂN ĐỔI XANH & ĐO KIỂM TUYẾN ═══════════
        Item {
            id: ecoArea
            x: 0
            y: topSwitcher.height + root.gap
            width: parent.width
            height: parent.height - topSwitcher.height - root.stripHeight - 2 * root.gap
            visible: root.viewMode === "eco"

            readonly property int row1H: 96
            readonly property int row2H: Math.max(120, height - row1H - root.gap)
            readonly property real tileW: (width - 3 * root.gap) / 4

            // Hàng 1: 4 thẻ chỉ số Chuyển đổi Xanh theo Thuyết minh KH&CN
            Row {
                x: 0
                y: 0
                width: parent.width
                height: ecoArea.row1H
                spacing: root.gap

                KpiHeroTile {
                    width: ecoArea.tileW
                    height: parent.height
                    accentColor: root.ecoRatingColor
                    iconName: "gauge"
                    titleText: qsTr("SUẤT TIÊU HAO")
                    bigValue: Math.round(Telemetry.consumptionWhPerKm).toString()
                    unitText: "Wh/km"
                    valueTone: root.ecoRatingColor
                    subNote: root.ecoRatingText
                }

                KpiHeroTile {
                    width: ecoArea.tileW
                    height: parent.height
                    accentColor: Theme.cyan
                    iconName: "bolt"
                    titleText: qsTr("ĐIỆN HỆ ĐẨY")
                    bigValue: Telemetry.driveEnergyKwh.toFixed(2)
                    unitText: "kWh"
                    subNote: qsTr("Tức thời: %1 kW").arg(Telemetry.motorPowerKw.toFixed(1))
                }

                KpiHeroTile {
                    width: ecoArea.tileW
                    height: parent.height
                    accentColor: Theme.green
                    iconName: "solar"
                    titleText: qsTr("NẠP MẶT TRỜI")
                    bigValue: Telemetry.solarEnergyKwh.toFixed(2)
                    unitText: "kWh"
                    valueTone: Theme.green
                    subNote: Telemetry.mpptLinkState === 1
                             ? qsTr("%1 W · PV %2 V · %3°C")
                               .arg(Telemetry.mpptPowerW)
                               .arg(Telemetry.mpptPvVoltage.toFixed(1))
                               .arg(Telemetry.mpptModuleTempC)
                             : qsTr("Bù %1% · 2,56 kWp").arg(Telemetry.solarOffsetPercent.toFixed(0))
                }

                KpiHeroTile {
                    width: ecoArea.tileW
                    height: parent.height
                    accentColor: Theme.green
                    iconName: "check"
                    titleText: qsTr("GIẢM PHÁT THẢI")
                    bigValue: Telemetry.co2SavedKg.toFixed(2)
                    unitText: "kg CO₂"
                    valueTone: Theme.green
                    subNote: qsTr("Đỡ ~%1 L xăng").arg(Telemetry.fuelSavedLiters.toFixed(2))
                }
            }

            // Hàng 2: Đối chiếu Chuyến chạy thử tải (VCU FC04 200..227) & Tư vấn tốc độ tiết kiệm
            Row {
                x: 0
                y: ecoArea.row1H + root.gap
                width: parent.width
                height: ecoArea.row2H
                spacing: root.gap

                // Thẻ trái (58%): Thống kê chuyến hiện tại & chuyến trước từ VCU
                CardBox {
                    width: Math.round((parent.width - root.gap) * 0.58)
                    height: parent.height
                    accentColor: Theme.cyan

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 22

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("ĐO KIỂM HÀNH TRÌNH & THỬ TẢI (VCU GPS)")
                                color: Theme.cardValue
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 0.5
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                width: stLbl.implicitWidth + 14
                                radius: 10
                                color: Theme.alpha(Telemetry.tripState === 2 ? Theme.green : Theme.cyan, 0.18)
                                border.width: 1
                                border.color: Theme.alpha(Telemetry.tripState === 2 ? Theme.green : Theme.cyan, 0.5)

                                Text {
                                    id: stLbl
                                    anchors.centerIn: parent
                                    text: Telemetry.tripStateText
                                    color: Telemetry.tripState === 2 ? Theme.green : Theme.cyan
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        // Lưới 2x3 thông số chuyến hiện tại
                        Grid {
                            width: parent.width
                            columns: 3
                            spacing: 6
                            readonly property real cellW: (width - 2 * spacing) / 3

                            Repeater {
                                model: [
                                    { lbl: qsTr("MÃ CHUYẾN"),      val: Telemetry.tripId > 0 ? ("#" + Telemetry.tripId) : qsTr("Chờ chạy") },
                                    { lbl: qsTr("QUÃNG ĐƯỜNG"),    val: root.formatDist(Telemetry.tripDistanceM) },
                                    { lbl: qsTr("TG DI CHUYỂN"),   val: root.formatDur(Telemetry.tripMovingSec) + " / " + root.formatDur(Telemetry.tripDurationSec) },
                                    { lbl: qsTr("VẬN TỐC TB"),     val: root.avgTripSpeedKmh.toFixed(1) + " km/h" },
                                    { lbl: qsTr("SOG ĐÃ LỌC"),     val: Telemetry.tripSogFiltKmh >= 0 ? (Telemetry.tripSogFiltKmh.toFixed(1) + " km/h") : "0.0 km/h" },
                                    { lbl: qsTr("CÁCH ĐIỂM ĐẦU"),  val: Telemetry.tripDistFromStartValid ? root.formatDist(Telemetry.tripDistFromStartM) : "—" }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent.cellW
                                    height: 46
                                    radius: 7
                                    color: "#07141F"
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.cyan, 0.18)

                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        spacing: 2

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            fontSizeMode: Text.HorizontalFit
                                            minimumPixelSize: 8
                                            elide: Text.ElideRight
                                            text: modelData.lbl
                                            color: Theme.cardLabel
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            fontSizeMode: Text.HorizontalFit
                                            minimumPixelSize: 9
                                            elide: Text.ElideRight
                                            text: modelData.val
                                            color: Theme.cardValue
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }
                                }
                            }
                        }

                        // Tóm tắt chuyến hoàn thành gần nhất (lưu trên checkpoint/CSV thẻ nhớ VCU)
                        Rectangle {
                            width: parent.width
                            height: Math.max(36, parent.height - 22 - 98 - 20)
                            radius: 7
                            color: "#07141F"
                            border.width: 1
                            border.color: Theme.alpha(Theme.green, 0.24)

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                HmiIcon {
                                    name: "range"
                                    tint: Theme.green
                                    width: 18
                                    height: 18
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Column {
                                    width: parent.width - 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 9
                                        elide: Text.ElideRight
                                        text: Telemetry.lastTripId > 0
                                              ? qsTr("Chuyến trước #%1: %2 · %3")
                                                .arg(Telemetry.lastTripId)
                                                .arg(root.formatDist(Telemetry.lastTripDistanceM))
                                                .arg(root.formatDur(Telemetry.lastTripDurationSec))
                                              : qsTr("Chuyến trước: Chưa có dữ liệu đóng chuyến")
                                        color: Theme.cardValue
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    Text {
                                        width: parent.width
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 8
                                        elide: Text.ElideRight
                                        text: qsTr("%1 · Lưu TRIPS.CSV trên VCU")
                                              .arg(root.lastEndReasonText(Telemetry.lastTripEndReason))
                                        color: Theme.cardLabel
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }

                // Thẻ phải (42%): Chế độ chạy tiết kiệm theo tuyến du lịch lòng hồ Trị An
                CardBox {
                    width: (parent.width - root.gap) - Math.round((parent.width - root.gap) * 0.58)
                    height: parent.height
                    accentColor: Theme.green

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Text {
                            text: qsTr("CHẾ ĐỘ KHAI THÁC TIẾT KIỆM")
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            font.letterSpacing: 0.5
                        }

                        // Thanh dải vùng vận hành tối ưu
                        Rectangle {
                            width: parent.width
                            height: 52
                            radius: 7
                            color: "#07141F"
                            border.width: 1
                            border.color: Theme.alpha(root.ecoRatingColor, 0.35)

                            Column {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 5

                                Row {
                                    width: parent.width
                                    Text {
                                        width: parent.width * 0.58
                                        text: Telemetry.speedKmh < 1.0 ? qsTr("Đang neo / Chờ bến")
                                            : Telemetry.speedKmh <= 14.0 ? qsTr("Vùng du lịch tiết kiệm")
                                            : qsTr("Vùng hành trình tốc độ cao")
                                        color: root.ecoRatingColor
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width * 0.42
                                        horizontalAlignment: Text.AlignRight
                                        text: Telemetry.remainingRangeKm.toFixed(1) + " km khả dụng"
                                        color: Theme.cardValue
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 6
                                    radius: 3
                                    color: Theme.alpha(Theme.cardLabel, 0.20)

                                    Rectangle {
                                        width: Math.max(8, Math.min(parent.width, parent.width * (Telemetry.consumptionWhPerKm / 750.0)))
                                        height: parent.height
                                        radius: 3
                                        color: root.ecoRatingColor
                                    }
                                }
                            }
                        }

                        // So sánh kinh tế - môi trường theo Bảng 3 Thuyết minh
                        Column {
                            width: parent.width
                            spacing: 5

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: qsTr("• Vận tốc tối ưu tuyến hồ Trị An: 8 – 13 km/h giúp giảm ~30% Wh/km và tận dụng tối đa nguồn bù MPPT 2,56 kWp.")
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: qsTr("• So với máy xăng 15–20 HP (3,5 L/giờ): giảm ~70% chi phí vận hành, không tiếng ồn và không rò rỉ nhiên liệu xuống nguồn nước.")
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }

        // ═══════════ PHÂN KHU 2: THUYẾT MINH DU LỊCH & ĐA PHƯƠNG TIỆN ═══════
        Item {
            id: mediaArea
            x: 0
            y: topSwitcher.height + root.gap
            width: parent.width
            height: parent.height - topSwitcher.height - root.stripHeight - 2 * root.gap
            visible: root.viewMode === "hub"

            Column {
                anchors.fill: parent
                spacing: root.gap

                // Thanh tìm kiếm / nhập địa chỉ web
                CardBox {
                    width: parent.width
                    height: 50

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.focusSearchField()
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 10

                        HmiIcon {
                            name: "search"
                            tint: Theme.cyan
                            width: 20
                            height: 20
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        TextInput {
                            id: searchField
                            width: parent.width - 20 - 10 - kbBtn.width - 8 - goBtn.width - 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            clip: true
                            selectByMouse: true
                            inputMethodHints: Qt.ImhNoPredictiveText
                            onAccepted: root.submitSearch()
                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    Qt.inputMethod.show()
                                    AppMode.openVirtualKeyboard()
                                }
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: qsTr("Tra cứu thông tin hoặc nhập địa chỉ web…")
                                color: Theme.cardLabel
                                font: searchField.font
                                visible: searchField.text.length === 0
                            }
                        }

                        Rectangle {
                            id: kbBtn
                            width: 42
                            height: 34
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.alpha(Theme.cyan, 0.14)
                            border.width: 1
                            border.color: Theme.alpha(Theme.cyan, 0.45)

                            HmiIcon {
                                anchors.centerIn: parent
                                name: "keyboard"
                                tint: Theme.cyan
                                width: 18
                                height: 18
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.focusSearchField()
                            }
                        }

                        Rectangle {
                            id: goBtn
                            width: 68
                            height: 34
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.alpha(Theme.cyan, 0.18)
                            border.width: 1
                            border.color: Theme.cyan

                            Text {
                                anchors.centerIn: parent
                                text: qsTr("MỞ")
                                color: Theme.cyan
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.submitSearch()
                            }
                        }
                    }
                }

                // Lưới 2x2 tiện ích chuẩn CardFrame
                Grid {
                    id: utilGrid
                    width: parent.width
                    height: Math.max(120, parent.height - 50 - root.gap)
                    columns: 2
                    spacing: root.gap

                    readonly property real cellW: (width - spacing) / 2
                    readonly property real cellH: (height - spacing) / 2

                    Repeater {
                        model: [
                            {
                                title: qsTr("Thuyết minh & Nhạc Offline"),
                                subtitle: qsTr("Phát file thuyết minh tuyến lòng hồ Trị An & nhạc nền (không cần 4G)"),
                                icon: "music", action: "music", accent: Theme.green
                            },
                            {
                                title: qsTr("Bản đồ Google Maps"),
                                subtitle: qsTr("Tra cứu địa danh quanh tọa độ GPS thực của tàu"),
                                icon: "maps", action: "maps", accent: Theme.cyan
                            },
                            {
                                title: qsTr("YouTube"),
                                subtitle: qsTr("Xem video giới thiệu tuyến du lịch & giải trí cho hành khách"),
                                icon: "youtube", action: "youtube", accent: Theme.cyan
                            },
                            {
                                title: qsTr("Địa chỉ Đã lưu (%1)").arg(root.favorites.length),
                                subtitle: qsTr("Danh sách trang thông tin & cẩm nang du lịch yêu thích"),
                                icon: "star", action: "favorites", accent: Theme.amber
                            }
                        ]

                        delegate: CardBox {
                            id: uTile
                            required property var modelData

                            width: utilGrid.cellW
                            height: utilGrid.cellH
                            accentColor: modelData.accent

                            Row {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14

                                Rectangle {
                                    width: 48
                                    height: 48
                                    radius: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#07141F"
                                    border.width: 1
                                    border.color: Theme.alpha(uTile.modelData.accent, 0.45)

                                    EntertainmentIcon {
                                        anchors.centerIn: parent
                                        name: uTile.modelData.icon
                                        width: 26
                                        height: 26
                                    }
                                }

                                Column {
                                    width: parent.width - 62
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Text {
                                        width: parent.width
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 11
                                        elide: Text.ElideRight
                                        text: uTile.modelData.title
                                        color: Theme.cardValue
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        font.bold: true
                                    }

                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        text: uTile.modelData.subtitle
                                        color: Theme.cardLabel
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.handleShortcut(uTile.modelData.action)
                            }
                        }
                    }
                }
            }
        }

        // ═══════════ DẢI KPI ĐÁY TRANG (84px ĐỒNG BỘ TOÀN HMI) ═══════════
        CardBox {
            x: 0
            y: parent.height - root.stripHeight
            width: parent.width
            height: root.stripHeight

            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 0

                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 100
                    iconName: "gauge"
                    iconTint: root.ecoRatingColor
                    labelText: qsTr("TIÊU HAO")
                    valueText: Math.round(Telemetry.consumptionWhPerKm) + " Wh/km"
                    valueColor: root.ecoRatingColor
                    subText: root.ecoRatingText
                    onActivated: root.viewMode = "eco"
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 100
                    iconName: "solar"
                    iconTint: Theme.green
                    labelText: qsTr("MẶT TRỜI MPPT")
                    valueText: Telemetry.solarEnergyKwh.toFixed(2) + " kWh"
                    valueColor: Theme.green
                    subText: qsTr("Bù %1% điện đẩy").arg(Telemetry.solarOffsetPercent.toFixed(0))
                    onActivated: root.viewMode = "eco"
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 105
                    iconName: "music"
                    iconTint: Theme.cyan
                    labelText: qsTr("THUYẾT MINH")
                    valueText: qsTr("AUDIO OFFLINE")
                    valueColor: Theme.cardValue
                    subText: qsTr("Chạm mở âm thanh")
                    onActivated: root.viewMode = "music"
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 105
                    iconName: "wifi"
                    iconTint: Telemetry.panelNetworkConnected ? Theme.green : Theme.warning
                    labelText: qsTr("MẠNG MEDIA")
                    valueText: Telemetry.panelNetworkConnected
                               ? qsTr("ONLINE (%1/4)").arg(Telemetry.panelNetworkSignalLevel)
                               : qsTr("NGOẠI TUYẾN")
                    valueColor: Telemetry.panelNetworkConnected ? Theme.green : Theme.warning
                    subText: Telemetry.panelNetworkConnected ? qsTr("Sẵn sàng tra cứu") : qsTr("Dùng nhạc Offline")
                    onActivated: root.viewMode = "hub"
                }
            }
        }
    }

    // ── BROWSER (giữ nguyên quy tắc không dùng opacity < 1 cho QtWebEngine) ──
    Item {
        id: browserPanel
        anchors.fill: parent
        anchors.margins: root.pad
        visible: root.browserEverOpened && AppMode.webEngineAvailable
        enabled: root.viewMode === "browser"
        z: root.viewMode === "browser" ? 20 : -1

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: "#0C1E2C"
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.36)
            clip: true

            Loader {
                id: browserLoader
                anchors.fill: parent
                active: root.browserEverOpened && AppMode.webEngineAvailable
                asynchronous: false
                sourceComponent: browserComponent

                onLoaded: {
                    if (!item)
                        return
                    item.entertainmentHomeRequested.connect(root.goHub)
                    item.closeRequested.connect(root.goHub)
                    root.syncBoatGeoToBrowser()
                    if (root.viewMode === "browser") {
                        if (!root.tryDeliverNavigate())
                            deliverNavigate.restart()
                    } else {
                        item.warmEngine()
                    }
                }
            }

            // Màn chắn an toàn tự động nếu tàu bắt đầu di chuyển khi đang mở trình duyệt
            Rectangle {
                anchors.fill: parent
                visible: root.viewMode === "browser" && root.underwayVideoLocked
                color: "#081824"
                z: 35

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 60
                    spacing: 14

                    HmiIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "lock"
                        tint: Theme.warning
                        width: 40
                        height: 40
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Tạm khóa màn hình trình duyệt khi tàu đang chạy")
                        color: Theme.warning
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: qsTr("Để đảm bảo an toàn điều khiển phương tiện thủy, trình duyệt video tự động ẩn khi tàu di chuyển ở số D/R.")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 180
                        height: 40
                        radius: 8
                        color: Theme.alpha(Theme.cyan, 0.18)
                        border.width: 1
                        border.color: Theme.cyan

                        Text {
                            anchors.centerIn: parent
                            text: qsTr("VỀ TRANG TIỆN ÍCH")
                            color: Theme.cyan
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.viewMode = "eco"
                        }
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.backgroundPrimary
                visible: root.viewMode === "browser"
                         && root.browserWaiting
                         && !(browserLoader.item && browserLoader.item.loadFailed)
                z: 30

                Column {
                    anchors.centerIn: parent
                    spacing: 14

                    LoadingSpinner {
                        width: 46
                        height: 46
                        accent: Theme.cyan
                        running: true
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: !browserLoader.item ? qsTr("Đang khởi tạo trình duyệt…") : qsTr("Đang tải trang…")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    Rectangle {
                        width: 140
                        height: 38
                        radius: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.alpha(Theme.textSecondary, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.textSecondary, 0.4)

                        Text {
                            anchors.centerIn: parent
                            text: qsTr("HỦY")
                            color: Theme.cardLabel
                            font.bold: true
                            font.pixelSize: 12
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                deliverNavigate.stop()
                                root.pendingNavigateUrl = ""
                                root.goHub()
                            }
                        }
                    }
                }
            }
        }
    }

    // ── TRÌNH PHÁT THUYẾT MINH & NHẠC OFFLINE ──────────────────────────────
    Loader {
        anchors.fill: parent
        active: root.viewMode === "music"
        visible: active
        z: 10
        source: "EntertainmentMusic.qml"
        onLoaded: {
            if (item && item.backRequested)
                item.backRequested.connect(root.goHub)
        }
    }

    // ── ĐỊA CHỈ ĐÃ LƯU (YÊU THÍCH) CHUẨN CARDFRAME ────────────────────────
    CardBox {
        anchors.fill: parent
        anchors.margins: root.pad
        visible: root.viewMode === "favorites"
        enabled: visible
        accentColor: Theme.amber
        z: 10

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            Row {
                spacing: 12

                Rectangle {
                    width: 40
                    height: 36
                    radius: 8
                    color: Theme.alpha(Theme.cyan, 0.14)
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.45)

                    HmiIcon {
                        anchors.centerIn: parent
                        name: "arrowLeft"
                        tint: Theme.cyan
                        width: 18
                        height: 18
                    }

                    MouseArea { anchors.fill: parent; onClicked: root.goHub() }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: qsTr("ĐỊA CHỈ ĐÃ LƯU")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        text: qsTr("%1 trang thông tin đã lưu").arg(root.favorites.length)
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            ListView {
                id: favList
                width: parent.width
                height: Math.max(80, parent.height - 56)
                clip: true
                spacing: 8
                model: root.favorites

                delegate: Rectangle {
                    id: favRow
                    required property var modelData
                    width: favList.width
                    height: 58
                    radius: 8
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.amber, 0.32)

                    Column {
                        anchors.left: parent.left
                        anchors.right: delBtn.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 14
                        anchors.rightMargin: 8
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: favRow.modelData.title || favRow.modelData.url
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideMiddle
                            text: favRow.modelData.url
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.rightMargin: 48
                        onClicked: root.openBrowser(favRow.modelData.url)
                    }

                    Rectangle {
                        id: delBtn
                        width: 38
                        height: 34
                        radius: 7
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.alpha(Theme.danger, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.danger, 0.45)

                        HmiIcon {
                            anchors.centerIn: parent
                            name: "close"
                            tint: Theme.danger
                            width: 15
                            height: 15
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.removeFavorite(favRow.modelData.url)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: favList.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Chưa có địa chỉ lưu.\nMở trình duyệt web và nhấn biểu tượng ★ để lưu nhanh.")
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }
            }
        }
    }

    // Nút nổi lưu trang hiện tại khi đang mở Browser
    Rectangle {
        visible: root.viewMode === "browser" && AppMode.webEngineAvailable && !root.underwayVideoLocked
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
        width: 46
        height: 46
        radius: 23
        z: 40
        color: Theme.alpha(Theme.amber, 0.22)
        border.width: 1
        border.color: Theme.amber

        EntertainmentIcon {
            anchors.centerIn: parent
            name: "star"
            width: 22
            height: 22
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (browserLoader.item && browserLoader.item.currentUrl.toString().length > 0) {
                    const u = browserLoader.item.currentUrl.toString()
                    root.addFavorite(u, u)
                }
            }
        }
    }

    ConfirmActionDialog {
        id: resetEcoDialog
        anchors.fill: parent
        z: 50
        onAccepted: Telemetry.resetEcoCounters()
    }
}
