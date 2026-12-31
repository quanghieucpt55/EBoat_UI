pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtCore
import EBoatHMI

/*!
    Trang CÀI ĐẶT — Cấu hình Kỹ thuật, Đa giao thức 4G/SD, Ngưỡng bảo vệ & Hồ sơ Bàn giao.
    Đồng bộ 100% chuẩn CardFrame + dải KPI 84px đáy trang với toàn bộ HMI và bám sát
    Chỉ tiêu nghiệm thu a, b, e & Hạng mục 1, 5, 8 của Thuyết minh Đổi mới công nghệ.
*/
Item {
    id: root

    readonly property int pad: 10
    readonly property int gap: 8
    readonly property int stripHeight: 84
    readonly property int mainH: Math.max(200, height - 2 * pad - stripHeight - gap)
    readonly property int leftW: Math.round((width - 2 * pad - gap) * 0.255)
    readonly property int rightW: (width - 2 * pad - gap) - leftW

    // 0 = Giao diện & Âm báo, 1 = Truyền thông & 4G, 2 = Ngưỡng bảo vệ, 3 = Hồ sơ hệ thống
    property int currentCategory: 1
    property string editingThresholdKey: ""
    property string editingThresholdLabel: ""
    property string editBuffer: ""

    Settings {
        id: localPrefs
        category: "operatorPrefs"
        property bool audibleAlarm: true
    }

    readonly property var categories: [
        { id: 0, name: qsTr("Giao diện & Còi"), sub: qsTr("Đơn vị, độ sáng"),      icon: "monitor" },
        { id: 1, name: qsTr("Truyền thông 4G"), sub: qsTr("CAN, RS485, GPS, SD"), icon: "can"     },
        { id: 2, name: qsTr("Ngưỡng bảo vệ"),   sub: qsTr("Ghi EEPROM VCU"),      icon: "wrench"  },
        { id: 3, name: qsTr("Hồ sơ Hệ thống"),  sub: qsTr("Cấu hình bàn giao"),   icon: "boat"    }
    ]

    function openThresholdEditor(key, label, currentValue) {
        editingThresholdKey = key
        editingThresholdLabel = label
        editBuffer = String(currentValue)
    }

    function commitThresholdEdit() {
        const value = parseInt(editBuffer, 10)
        if (!isNaN(value))
            Telemetry.setDriverThreshold(editingThresholdKey, value)
        editingThresholdKey = ""
        editingThresholdLabel = ""
        editBuffer = ""
    }

    function sdSummaryText() {
        if (!Telemetry.boardOnline)
            return qsTr("Chờ kết nối VCU")
        if (Telemetry.sdCardStatus === 1) {
            if (Telemetry.sdOfflineQueueCount > 0 || Telemetry.d3TelPending > 0)
                return qsTr("Chờ gửi %1 sự kiện · %2 điểm").arg(Telemetry.sdOfflineQueueCount).arg(Telemetry.d3TelPending)
            return qsTr("Thẻ tốt · %1 dòng dữ liệu").arg(Telemetry.sdCsvCount)
        }
        if (Telemetry.sdCardStatus === 2)
            return qsTr("Lỗi thẻ MicroSD")
        return qsTr("Chưa gắn thẻ SD")
    }

    function sdSyncDetailLine1() {
        if (!Telemetry.boardOnline)
            return qsTr("Chờ kết nối RS485 với mạch trung tâm VCU...")
        const dropSuffix = (Telemetry.d3BootId > 0 || Telemetry.d3DropCycles > 0)
                         ? qsTr(" · Mất 4G: %1 lần").arg(Telemetry.d3DropCycles)
                         : ""
        if (Telemetry.sdCardStatus === 1)
            return qsTr("Thẻ SD tốt · Lưu %1 dòng dữ liệu, %2 sự kiện%3")
                   .arg(Telemetry.sdCsvCount)
                   .arg(Telemetry.d3CsvEvtCount)
                   .arg(dropSuffix)
        if (Telemetry.sdCardStatus === 2)
            return qsTr("Lỗi thẻ nhớ MicroSD — kiểm tra khe thẻ trên mạch VCU")
        return qsTr("Chưa gắn thẻ nhớ MicroSD trên mạch VCU")
    }

    function sdSyncDetailLine2() {
        if (!Telemetry.boardOnline)
            return ""
        if (Telemetry.d3BootId > 0 || Telemetry.d3EvtAcked > 0 || Telemetry.d3TelAcked > 0
                || Telemetry.sdOfflineQueueCount > 0 || Telemetry.d3TelPending > 0 || Telemetry.d3DropCycles > 0) {
            const syncedStr = Telemetry.d3TelAcked > 0
                            ? qsTr("%1 sự kiện, %2 điểm").arg(Telemetry.d3EvtAcked).arg(Telemetry.d3TelAcked)
                            : qsTr("%1 sự kiện").arg(Telemetry.d3EvtAcked)
            return qsTr("Chờ gửi 4G: %1 sự kiện, %2 điểm · Đã đồng bộ: %3")
                   .arg(Telemetry.sdOfflineQueueCount)
                   .arg(Telemetry.d3TelPending)
                   .arg(syncedStr)
        }
        return qsTr("Tự động lưu đệm bền vững vào thẻ nhớ khi đi vào vùng mất sóng 4G")
    }

    // ── Khung thẻ chuẩn CardFrame ──────────────────────────────────────────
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

    component ProtocolCard: Rectangle {
        id: pcard
        property string iconName: "can"
        property string busTitle: ""
        property string busDetail: ""
        property string busSubDetail: ""
        property string statusText: ""
        property string level: "ok" // ok | warn | err

        readonly property color tone: level === "err" ? Theme.danger
                                    : level === "warn" ? Theme.warning : Theme.green

        width: parent ? parent.width : 300
        height: busSubDetail.length > 0 ? 66 : 52
        radius: 8
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(tone, 0.32)

        Row {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Rectangle {
                width: 32
                height: 32
                radius: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.alpha(pcard.tone, 0.14)
                border.width: 1
                border.color: Theme.alpha(pcard.tone, 0.45)

                HmiIcon {
                    anchors.centerIn: parent
                    name: pcard.iconName
                    tint: pcard.tone
                    width: 16
                    height: 16
                }
            }

            Column {
                width: Math.max(80, parent.width - 32 - statusPill.width - 22)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 10
                    elide: Text.ElideRight
                    text: pcard.busTitle
                    color: Theme.cardValue
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    elide: Text.ElideRight
                    text: pcard.busDetail
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    visible: pcard.busSubDetail.length > 0
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    elide: Text.ElideRight
                    text: pcard.busSubDetail
                    color: Theme.alpha(Theme.cyan, 0.85)
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            Rectangle {
                id: statusPill
                height: 22
                width: stTxt.implicitWidth + 16
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.alpha(pcard.tone, 0.16)
                border.width: 1
                border.color: Theme.alpha(pcard.tone, 0.55)

                Text {
                    id: stTxt
                    anchors.centerIn: parent
                    text: pcard.statusText
                    color: pcard.tone
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }
    }

    // Thẻ ngưỡng bảo vệ kép (Cảnh báo sớm + Lỗi ngắt) kèm giá trị đo thực tế
    component DualThresholdCard: Rectangle {
        id: dtCard
        property string titleText: ""
        property string liveText: ""
        property string unitText: ""
        property int warnValue: 0
        property int faultValue: 0
        property string warnKey: ""
        property string faultKey: ""

        radius: 8
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.24)

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 7

            Row {
                width: parent.width

                Text {
                    width: parent.width * 0.58
                    elide: Text.ElideRight
                    text: dtCard.titleText
                    color: Theme.cardValue
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    width: parent.width * 0.42
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: qsTr("Đo: %1").arg(dtCard.liveText)
                    color: Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            Row {
                width: parent.width
                spacing: 8
                readonly property real btnW: (width - spacing) / 2

                // Ô Cảnh báo sớm
                Rectangle {
                    width: parent.btnW
                    height: 44
                    radius: 7
                    color: Theme.alpha(Theme.warning, 0.12)
                    border.width: 1
                    border.color: Theme.alpha(Theme.warning, 0.50)

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("CẢNH BÁO")
                            color: Theme.warning
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dtCard.warnValue + " " + dtCard.unitText
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.openThresholdEditor(
                                       dtCard.warnKey,
                                       dtCard.titleText + " — " + qsTr("Mức cảnh báo (%1)").arg(dtCard.unitText),
                                       dtCard.warnValue)
                    }
                }

                // Ô Lỗi ngắt bảo vệ
                Rectangle {
                    width: parent.btnW
                    height: 44
                    radius: 7
                    color: Theme.alpha(Theme.danger, 0.12)
                    border.width: 1
                    border.color: Theme.alpha(Theme.danger, 0.50)

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("LỖI NGẮT")
                            color: Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dtCard.faultValue + " " + dtCard.unitText
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.openThresholdEditor(
                                       dtCard.faultKey,
                                       dtCard.titleText + " — " + qsTr("Mức lỗi bảo vệ (%1)").arg(dtCard.unitText),
                                       dtCard.faultValue)
                    }
                }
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

    // ═══════════════════════ CỘT TRÁI: DANH MỤC CÀI ĐẶT ════════════════════
    CardBox {
        id: navCard
        x: root.pad
        y: root.pad
        width: root.leftW
        height: root.mainH

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Text {
                text: qsTr("DANH MỤC HỆ THỐNG")
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
            }

            Repeater {
                model: root.categories

                delegate: Rectangle {
                    id: catBtn
                    required property var modelData
                    readonly property bool sel: root.currentCategory === modelData.id

                    width: parent.width
                    height: 62
                    radius: 8
                    color: sel ? Theme.alpha(Theme.cyan, 0.16) : "#07141F"
                    border.width: 1
                    border.color: sel ? Theme.cyan : Theme.borderSubtle

                    Rectangle {
                        visible: catBtn.sel
                        x: 0
                        y: 8
                        width: 3
                        height: parent.height - 16
                        radius: 1.5
                        color: Theme.cyan
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 10

                        HmiIcon {
                            name: catBtn.modelData.icon
                            tint: catBtn.sel ? Theme.cyan : Theme.cardLabel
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
                                minimumPixelSize: 10
                                elide: Text.ElideRight
                                text: catBtn.modelData.name
                                color: catBtn.sel ? Theme.cardValue : Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Text {
                                width: parent.width
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 8
                                elide: Text.ElideRight
                                text: catBtn.modelData.sub
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.currentCategory = catBtn.modelData.id
                    }
                }
            }
        }

        Text {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("ETOUR · Di Sản Trị An · v1.2")
            color: Theme.alpha(Theme.cardLabel, 0.55)
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }
    }

    // ═══════════════════════ CỘT PHẢI: NỘI DUNG CHI TIẾT ═══════════════════
    CardBox {
        id: detailCard
        x: root.pad + root.leftW + root.gap
        y: root.pad
        width: root.rightW
        height: root.mainH

        // ── MỤC 0: GIAO DIỆN & ÂM BÁO ──────────────────────────────────────
        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12
            visible: root.currentCategory === 0

            Text {
                text: qsTr("ĐƠN VỊ HIỂN THỊ TỐC ĐỘ")
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.7
            }

            Row {
                width: parent.width
                spacing: 8
                readonly property real cardW: (width - spacing) / 2

                Rectangle {
                    width: parent.cardW
                    height: 58
                    radius: 8
                    color: !Theme.useKnots ? Theme.alpha(Theme.cyan, 0.18) : "#07141F"
                    border.width: 1
                    border.color: !Theme.useKnots ? Theme.cyan : Theme.borderSubtle

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("KM/H (Kilômét / giờ)")
                            color: !Theme.useKnots ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Chuẩn phương tiện thủy nội địa (Wh/km)")
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea { anchors.fill: parent; onClicked: Theme.useKnots = false }
                }

                Rectangle {
                    width: parent.cardW
                    height: 58
                    radius: 8
                    color: Theme.useKnots ? Theme.alpha(Theme.cyan, 0.18) : "#07141F"
                    border.width: 1
                    border.color: Theme.useKnots ? Theme.cyan : Theme.borderSubtle

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("KNOTS (Hải lý / giờ)")
                            color: Theme.useKnots ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("1 kn = 1,852 km/h (Chuẩn hàng hải)")
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea { anchors.fill: parent; onClicked: Theme.useKnots = true }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.textSecondary, 0.18) }

            // Độ sáng màn hình + 3 mức chọn nhanh ngoài trời lòng hồ
            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("ĐỘ SÁNG MÀN HÌNH BÀN LÁI")
                    color: Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.7
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: [
                            { lvl: 40, txt: qsTr("40% Đêm") },
                            { lvl: 75, txt: qsTr("75% Râm") },
                            { lvl: 100, txt: qsTr("100% Nắng hồ") }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: Math.abs(DisplayBrightness.level - modelData.lvl) <= 3
                            height: 24
                            width: pTxt.implicitWidth + 16
                            radius: 12
                            color: active ? Theme.alpha(Theme.cyan, 0.22) : "#07141F"
                            border.width: 1
                            border.color: active ? Theme.cyan : Theme.borderSubtle

                            Text {
                                id: pTxt
                                anchors.centerIn: parent
                                text: modelData.txt
                                color: active ? Theme.cyan : Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: DisplayBrightness.level = modelData.lvl
                            }
                        }
                    }
                }
            }

            // Thanh trượt độ sáng
            Item {
                id: brightBox
                width: parent.width
                height: 44

                readonly property int minL: DisplayBrightness.minimum
                readonly property int maxL: DisplayBrightness.maximum
                readonly property real ratio: (DisplayBrightness.level - minL) / Math.max(1, maxL - minL)

                function setFromX(x) {
                    const t = Math.max(0, Math.min(1, x / bTrack.width))
                    DisplayBrightness.level = Math.round(minL + t * (maxL - minL))
                }

                Row {
                    anchors.fill: parent
                    spacing: 10

                    Rectangle {
                        width: 40; height: 40; radius: 8
                        color: "#07141F"; border.width: 1; border.color: Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "−"; color: Theme.cardValue; font.pixelSize: 22; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: DisplayBrightness.nudge(-5) }
                    }

                    Item {
                        id: bTrack
                        width: Math.max(100, brightBox.width - 40 * 2 - 54 - 30)
                        height: 40

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: 10; radius: 5
                            color: "#07141F"; border.width: 1; border.color: Theme.borderSubtle
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(10, bTrack.width * brightBox.ratio)
                            height: 10; radius: 5; color: Theme.cyan
                        }

                        Rectangle {
                            width: 24; height: 24; radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(bTrack.width - width, (bTrack.width - width) * brightBox.ratio))
                            color: Theme.cardValue; border.width: 2; border.color: Theme.cyan
                        }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: function(mouse) { brightBox.setFromX(mouse.x) }
                            onPositionChanged: function(mouse) { if (pressed) brightBox.setFromX(mouse.x) }
                        }
                    }

                    Rectangle {
                        width: 40; height: 40; radius: 8
                        color: "#07141F"; border.width: 1; border.color: Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "+"; color: Theme.cardValue; font.pixelSize: 20; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: DisplayBrightness.nudge(5) }
                    }

                    Text {
                        width: 54; height: 40
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        text: DisplayBrightness.level + "%"
                        color: Theme.cyan
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.textSecondary, 0.18) }

            // Bật / tắt âm báo cảnh báo
            Rectangle {
                width: parent.width
                height: 56
                radius: 8
                color: "#07141F"
                border.width: 1
                border.color: Theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14

                    Column {
                        width: parent.width - 70
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: qsTr("Âm báo còi cảnh báo an toàn")
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Text {
                            text: qsTr("Phát tín hiệu âm thanh khi có lỗi BMS pin, biến tần, quá nhiệt hoặc rò IMD")
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        width: 58; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: localPrefs.audibleAlarm ? Theme.alpha(Theme.green, 0.25) : Theme.panelAlt
                        border.width: 1
                        border.color: localPrefs.audibleAlarm ? Theme.green : Theme.borderSubtle

                        Rectangle {
                            width: 22; height: 22; radius: 11; y: 4
                            x: localPrefs.audibleAlarm ? parent.width - width - 4 : 4
                            color: localPrefs.audibleAlarm ? Theme.green : Theme.cardLabel
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: localPrefs.audibleAlarm = !localPrefs.audibleAlarm
                        }
                    }
                }
            }
        }

        // ── MỤC 1: TRUYỀN THÔNG ĐA GIAO THỨC & ĐỒNG BỘ 4G/SD ───────────────
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 7
            visible: root.currentCategory === 1

            Item {
                width: parent.width
                height: 22

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("GIÁM SÁT ĐA GIAO THỨC VCU & ĐỒNG BỘ LƯU ĐỆM 4G")
                    color: Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Telemetry.boardOnline && Telemetry.dataFresh
                          ? qsTr("● DỮ LIỆU TRỰC TIẾP")
                          : qsTr("● MẤT CẬP NHẬT")
                    color: Telemetry.boardOnline && Telemetry.dataFresh ? Theme.green : Theme.warning
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            ProtocolCard {
                iconName: "motor"
                busTitle: qsTr("Driver động cơ · Header H2 / L2")
                busDetail: qsTr("SDJ-15KW · Cổng H2/L2 (khung 0x180/0x280 & liên động ga)")
                statusText: !Telemetry.boardOnline ? qsTr("CHỜ VCU")
                          : Telemetry.canConnected ? qsTr("HOẠT ĐỘNG") : qsTr("MẤT H2/L2")
                level: !Telemetry.boardOnline ? "warn" : (Telemetry.canConnected ? "ok" : "err")
            }

            ProtocolCard {
                iconName: "battery"
                busTitle: qsTr("Quản lý pin BMS · Header H1 / L1")
                busDetail: Telemetry.cellCount > 0
                           ? qsTr("Cổng H1/L1 · %1 cell · Lệch áp %2 mV").arg(Telemetry.cellCount).arg(Telemetry.cellDeltaMv)
                           : qsTr("Cổng H1/L1 · Đang chờ dữ liệu pin (SOC, cell, MOS)")
                statusText: !Telemetry.boardOnline ? qsTr("CHỜ VCU")
                          : Telemetry.bmsCanConnected ? qsTr("HOẠT ĐỘNG") : qsTr("CHỜ BMS")
                level: !Telemetry.boardOnline ? "warn" : (Telemetry.bmsCanConnected ? "ok" : "warn")
            }

            ProtocolCard {
                iconName: "solar"
                busTitle: qsTr("Màn hình (A1/B1) · Sạc MPPT (A2/B2)")
                busDetail: Telemetry.mpptLinkState === 1
                           ? qsTr("A1/B1 tốt · A2/B2: %1 · Áp PV %2V · %3W · %4°C")
                             .arg(Telemetry.mpptModeText)
                             .arg(Telemetry.mpptPvVoltage.toFixed(1))
                             .arg(Telemetry.mpptPowerW)
                             .arg(Telemetry.mpptModuleTempC)
                           : (Telemetry.dataSourceText + qsTr(" · Chờ bộ sạc MPPT (Header A2/B2)"))
                statusText: !Telemetry.displayConnected ? qsTr("MẤT A1/B1")
                          : (Telemetry.mpptConnected ? qsTr("HOẠT ĐỘNG")
                          : (Telemetry.mpptLinkState === 0 ? qsTr("ĐANG DÒ") : qsTr("MẤT A2/B2")))
                level: !Telemetry.displayConnected ? "err"
                     : (Telemetry.mpptFaultCode === 2 ? "err"
                     : (Telemetry.mpptConnected ? "ok" : "warn"))
            }

            ProtocolCard {
                iconName: "gps"
                busTitle: qsTr("Định vị GPS & Lọc trôi VCU")
                busDetail: Telemetry.gpsConnected
                           ? qsTr("%1°N, %2°E · %3")
                             .arg(Telemetry.latitude.toFixed(5))
                             .arg(Telemetry.longitude.toFixed(5))
                             .arg(Telemetry.tripStateText)
                           : qsTr("Chưa khóa vệ tinh — tự đóng băng chống trôi")
                statusText: Telemetry.gpsConnected ? qsTr("ĐÃ ĐỊNH VỊ") : qsTr("CHỜ GPS")
                level: Telemetry.gpsConnected ? "ok" : "warn"
            }

            ProtocolCard {
                iconName: "signal"
                busTitle: qsTr("GPRS/4G & Hộp đen Thẻ nhớ MicroSD")
                busDetail: root.sdSyncDetailLine1()
                busSubDetail: root.sdSyncDetailLine2()
                statusText: Telemetry.sdQueueFull ? qsTr("ĐỆM ĐẦY")
                          : (Telemetry.mqttConnected ? qsTr("4G TRỰC TUYẾN")
                          : (Telemetry.boardNetworkSignalLevel > 0
                             ? qsTr("SÓNG %1/4").arg(Telemetry.boardNetworkSignalLevel)
                             : qsTr("LƯU ĐỆM SD")))
                level: Telemetry.sdQueueFull ? "err"
                     : (Telemetry.sdQueueHighWater ? "warn"
                     : (Telemetry.mqttConnected || Telemetry.boardNetworkSignalLevel >= 2 ? "ok" : "warn"))
            }
        }

        // ── MỤC 2: NGƯỠNG BẢO VỆ HỆ ĐẨY (LƯỚI 2x2 KHÔNG TRÀN KHUNG) ───────
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            visible: root.currentCategory === 2

            Item {
                width: parent.width
                height: 22

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("HIỆU CHỈNH NGƯỠNG BẢO VỆ HỆ ĐẨY (GHI EEPROM VCU)")
                    color: Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Trạng thái: ") + Telemetry.driverThrStatusText
                    color: Telemetry.driverThrStatus === 3 ? Theme.green
                         : (Telemetry.driverThrStatus >= 1 ? Theme.warning : Theme.cardLabel)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            Grid {
                id: thrGrid
                width: parent.width
                columns: 2
                spacing: 8
                readonly property real cellW: (width - spacing) / 2

                DualThresholdCard {
                    width: thrGrid.cellW
                    height: 92
                    titleText: qsTr("Nhiệt độ Động cơ")
                    liveText: Math.round(Telemetry.motorTemperatureC) + " °C"
                    unitText: "°C"
                    warnValue: Telemetry.driverAlmMotorTempC
                    faultValue: Telemetry.motorTempHighC
                    warnKey: "driverAlmMotorTempC"
                    faultKey: "motorTempHighC"
                }

                DualThresholdCard {
                    width: thrGrid.cellW
                    height: 92
                    titleText: qsTr("Nhiệt độ Biến tần BĐK")
                    liveText: Math.round(Telemetry.controllerTemperatureC) + " °C"
                    unitText: "°C"
                    warnValue: Telemetry.driverAlmTempHighC
                    faultValue: Telemetry.driverTempHighC
                    warnKey: "driverAlmTempHighC"
                    faultKey: "driverTempHighC"
                }

                DualThresholdCard {
                    width: thrGrid.cellW
                    height: 92
                    titleText: qsTr("Bảo vệ Điện áp Thấp")
                    liveText: Telemetry.driverVoltage.toFixed(1) + " V"
                    unitText: "V"
                    warnValue: Telemetry.driverAlmUnderVoltV
                    faultValue: Telemetry.driverUnderVoltV
                    warnKey: "driverAlmUnderVoltV"
                    faultKey: "driverUnderVoltV"
                }

                DualThresholdCard {
                    width: thrGrid.cellW
                    height: 92
                    titleText: qsTr("Bảo vệ Điện áp Cao")
                    liveText: Telemetry.driverVoltage.toFixed(1) + " V"
                    unitText: "V"
                    warnValue: Telemetry.driverAlmOverVoltV
                    faultValue: Telemetry.driverOverVoltV
                    warnKey: "driverAlmOverVoltV"
                    faultKey: "driverOverVoltV"
                }
            }

            Rectangle {
                width: parent.width
                height: 44
                radius: 8
                color: Theme.alpha(Theme.cyan, 0.20)
                border.width: 1
                border.color: Theme.cyan

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    HmiIcon { name: "check"; tint: Theme.cyan; width: 17; height: 17 }
                    Text {
                        text: qsTr("LƯU BỘ NGƯỠNG BẢO VỆ XUỐNG EEPROM VCU")
                        color: Theme.cyan
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: saveConfirm.request({
                        title: qsTr("Lưu ngưỡng bảo vệ xuống VCU"),
                        message: qsTr("Ghi bộ tham số Cảnh báo & Lỗi ngắt xuống mạch điều khiển trung tâm VCU và lưu vào EEPROM?\n\nHãy kiểm tra kỹ quan hệ ngưỡng trước khi xác nhận."),
                        confirmText: qsTr("GHI EEPROM"),
                        cancelText: qsTr("HỦY"),
                        destructive: false
                    })
                }
            }
        }

        // ── MỤC 3: HỒ SƠ HỆ THỐNG & ĐỊNH DANH BÀN GIAO ────────────────────
        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            visible: root.currentCategory === 3

            Text {
                text: qsTr("HỒ SƠ ĐỊNH DANH PHƯƠNG TIỆN MẪU & CẤU HÌNH NGHIỆM THU")
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.6
            }

            Repeater {
                model: [
                    { k: qsTr("Đơn vị chủ trì"),      v: qsTr("CTCP Di Sản Trị An (Đồng Nai)") },
                    { k: qsTr("Phương tiện mẫu"),     v: qsTr("Cano điện ETOUR — Lòng hồ Trị An") },
                    { k: qsTr("Hệ thống Pin"),        v: qsTr("PKGFD72200V1 · 72V – 200Ah (14,4 kWh)") },
                    { k: qsTr("Động cơ & Biến tần"),  v: qsTr("YS210H 11 kW (trục thẳng) · SDJ-15KW") },
                    { k: qsTr("Sạc năng lượng xanh"), v: qsTr("4 × 640 Wp (2,56 kWp) + MPPT RS485") },
                    { k: qsTr("Mạch trung tâm VCU"),  v: qsTr("STM32F407 · CAN1/2, RS485, GPS, 4G, SD") },
                    { k: qsTr("Bàn lái số HMI"),      v: qsTr("EBoatHMI v1.2 · ") + Telemetry.dataSourceText }
                ]

                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 36
                    radius: 6
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.16)

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10

                        Text {
                            width: parent.width * 0.31
                            anchors.verticalCenter: parent.verticalCenter
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 9
                            elide: Text.ElideRight
                            text: modelData.k
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            width: parent.width * 0.69
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 9
                            elide: Text.ElideRight
                            text: modelData.v
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }
                }
            }
        }
    }

    // ═══════════════ DẢI KPI ĐÁY TRANG (84px ĐỒNG BỘ TOÀN HMI) ══════════════
    CardBox {
        x: root.pad
        y: root.height - root.pad - root.stripHeight
        width: root.width - 2 * root.pad
        height: root.stripHeight

        RowLayout {
            anchors.fill: parent
            anchors.margins: 2
            spacing: 0

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 100
                iconName: "monitor"
                iconTint: Theme.cyan
                labelText: qsTr("HIỂN THỊ & CÒI BÁO")
                valueText: Theme.speedUnit() + " · " + DisplayBrightness.level + "%"
                subText: localPrefs.audibleAlarm ? qsTr("Còi cảnh báo: Bật") : qsTr("Còi cảnh báo: Tắt")
                onActivated: root.currentCategory = 0
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 100
                iconName: "can"
                iconTint: Telemetry.boardOnline && Telemetry.canConnected ? Theme.green : Theme.warning
                labelText: qsTr("MẠNG CAN/RS485")
                valueText: Telemetry.boardOnline
                           ? (Telemetry.canConnected ? qsTr("KẾT NỐI OK") : qsTr("LỖI CAN"))
                           : qsTr("CHỜ VCU")
                valueColor: Telemetry.boardOnline && Telemetry.canConnected ? Theme.green : Theme.warning
                subText: Telemetry.dataFresh ? qsTr("Dữ liệu hiện thời") : qsTr("Dữ liệu hết hạn")
                onActivated: root.currentCategory = 1
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 105
                iconName: "signal"
                iconTint: Telemetry.boardNetworkSignalLevel > 0 ? Theme.green : Theme.cyan
                labelText: qsTr("4G & LƯU ĐỆM SD")
                valueText: qsTr("Sóng %1/4").arg(Telemetry.boardNetworkSignalLevel)
                valueColor: Telemetry.boardNetworkSignalLevel > 0 ? Theme.green : Theme.cardValue
                subText: root.sdSummaryText()
                onActivated: root.currentCategory = 1
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 105
                iconName: "wrench"
                iconTint: Theme.cyan
                labelText: qsTr("NGƯỠNG BẢO VỆ VCU")
                valueText: qsTr("ĐC %1° · BĐK %2°").arg(Telemetry.motorTempHighC).arg(Telemetry.driverTempHighC)
                subText: qsTr("Áp: %1 – %2 V").arg(Telemetry.driverUnderVoltV).arg(Telemetry.driverOverVoltV)
                onActivated: root.currentCategory = 2
            }
        }
    }

    ConfirmActionDialog {
        id: saveConfirm
        anchors.fill: parent
        z: 40
        onAccepted: Telemetry.saveDriverThresholds()
    }

    // Bàn phím số nhập ngưỡng bảo vệ
    Rectangle {
        anchors.fill: parent
        visible: root.editingThresholdKey.length > 0
        z: 35
        color: Theme.alpha("#040E16", 0.90)

        MouseArea { anchors.fill: parent }

        CardBox {
            anchors.centerIn: parent
            width: 330
            height: 430
            accentColor: Theme.cyan

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 18
                spacing: 12

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 290
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.editingThresholdLabel
                    color: Theme.cardValue
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 260
                    height: 48
                    radius: 8
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.cyan

                    Text {
                        anchors.centerIn: parent
                        text: root.editBuffer.length ? root.editBuffer : "0"
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 28
                        font.bold: true
                    }
                }

                NumericKeypad {
                    anchors.horizontalCenter: parent.horizontalCenter
                    acceptEnabled: root.editBuffer.length > 0
                    onDigitPressed: function(digit) {
                        if (root.editBuffer.length < 3)
                            root.editBuffer += digit
                    }
                    onBackspacePressed: {
                        if (root.editBuffer.length > 0)
                            root.editBuffer = root.editBuffer.slice(0, -1)
                    }
                    onAccepted: root.commitThresholdEdit()
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Hủy chỉnh sửa")
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -10
                        onClicked: {
                            root.editingThresholdKey = ""
                            root.editBuffer = ""
                        }
                    }
                }
            }
        }
    }
}
