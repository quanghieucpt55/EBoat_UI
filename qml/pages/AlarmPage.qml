pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import EBoatHMI

/*!
    Trang CẢNH BÁO — Trung tâm Chẩn đoán, Sức khỏe Hệ thống & Nhật ký Sự cố.
    Đồng bộ chuẩn CardFrame với Trang chủ / Bản đồ / Năng lượng và bám sát
    Chỉ tiêu nghiệm thu b, c (Thuyết minh nhiệm vụ Đổi mới công nghệ):
      - Phân loại mức độ, nguồn thiết bị và gợi ý điểm kiểm tra tại xưởng
      - Tra cứu Nhật ký sự cố & sự kiện vận hành ngay tại bàn lái
      - Phân biệt rõ Dữ liệu Hiện thời (LIVE) vs Dữ liệu Hết hạn (STALE)
*/
Item {
    id: root

    readonly property int pad: 10
    readonly property int gap: 8
    readonly property int stripHeight: 84
    readonly property int mainH: Math.max(200, height - 2 * pad - stripHeight - gap)
    readonly property int leftW: Math.round((width - 2 * pad - gap) * 0.60)
    readonly property int rightW: (width - 2 * pad - gap) - leftW

    // 0 = Cảnh báo đang kích hoạt, 1 = Nhật ký sự cố & sự kiện
    property int activeTab: 0
    // Bộ lọc nhật ký: 0 = Tất cả, 1 = Sự cố, 2 = Vận hành
    property int logFilter: 0

    readonly property bool isDataLive: Telemetry.boardOnline && Telemetry.dataFresh

    readonly property int criticalCount: {
        let n = 0
        const list = Telemetry.activeAlarms
        for (let i = 0; i < list.length; ++i) {
            if (alarmLevel(list[i]) === "err")
                ++n
        }
        return n
    }

    readonly property var filteredHistory: {
        const all = Telemetry.historyEntries
        if (root.logFilter === 0)
            return all
        const want = root.logFilter === 1 ? "alarm" : "event"
        const out = []
        for (let i = 0; i < all.length; ++i) {
            if (all[i].kind === want)
                out.push(all[i])
        }
        return out
    }

    function alarmLevel(text) {
        const t = (text || "").toLowerCase()
        if (t.includes("đã đầy"))
            return "err"
        if (t.includes("thẻ nhớ") || t.includes("microsd"))
            return "warn"
        if (t.includes("mất") || t.includes("nguy") || t.includes("nghiêm trọng")
                || t.includes("lỗi") || t.includes("ngắn mạch") || t.includes("quá dòng"))
            return "err"
        return "warn"
    }

    function levelColor(lv) {
        return lv === "err" ? Theme.danger : Theme.warning
    }

    function levelLabel(lv) {
        return lv === "err" ? qsTr("NGUY HIỂM") : qsTr("CẢNH BÁO")
    }

    function alarmSource(text) {
        const t = (text || "").toLowerCase()
        if (t.includes("trung tâm"))
            return qsTr("MẠCH VCU")
        if (t.includes("bms") || t.includes("cell") || t.includes("mos") || t.includes("pack") || t.includes("soc"))
            return qsTr("BMS PIN")
        if (t.includes("imd") || t.includes("cách điện"))
            return qsTr("CÁCH ĐIỆN IMD")
        if (t.includes("solar") || t.includes("mppt"))
            return qsTr("SẠC MPPT")
        if (t.includes("thẻ nhớ") || t.includes("microsd"))
            return qsTr("THẺ NHỚ SD")
        if (t.includes("gps"))
            return qsTr("ĐỊNH VỊ GPS")
        if (t.includes("bộ điều khiển") || t.includes("động cơ") || t.includes("can") || t.includes("ga"))
            return qsTr("BIẾN TẦN ĐC")
        return qsTr("HỆ THỐNG")
    }

    function alarmHint(text) {
        const t = (text || "").toLowerCase()
        if (t.includes("trung tâm"))
            return qsTr("Kiểm tra dây màn hình tại chân A1/B1 trên header và nguồn 12V cấp mạch VCU")
        if ((t.includes("can") && t.includes("bms")) || (t.includes("bms") && t.includes("truyền thông")))
            return qsTr("Kiểm tra dây BMS tại chân H1/L1 trên header, đầu nối BMS và nguồn nuôi BMS")
        if (t.includes("mppt") || t.includes("solar") || t.includes("mặt trời"))
            return qsTr("Kiểm tra dây kết nối bộ sạc MPPT, nguồn cấp bộ sạc và điện áp tấm pin mặt trời")
        if (t.includes("bms") || t.includes("cell") || t.includes("mos") || t.includes("pack"))
            return qsTr("Mở trang Năng lượng xem áp cell (ΔV), nhiệt MOS và kiểm tra dây BMS (H1/L1)")
        if (t.includes("imd") || t.includes("cách điện"))
            return qsTr("Ngắt khóa Nấc 2, kiểm tra rò điện trở cách điện cáp HV+/HV− với vỏ/mát")
        if (t.includes("bộ đệm đồng bộ 4g"))
            return qsTr("Kiểm tra SIM, gói cước hoặc ăng-ten 4G trên VCU để đồng bộ dữ liệu tồn đọng về máy chủ (file CSV trên thẻ SD vẫn đang ghi)")
        if (t.includes("thẻ nhớ") || t.includes("microsd"))
            return qsTr("Kiểm tra khe cắm thẻ MicroSD trên mạch VCU, cắm chặt lại thẻ (định dạng FAT32)")
        if (t.includes("gps"))
            return qsTr("Kiểm tra ăng-ten GPS đặt thoáng mũi/nóc tàu và giắc nối ăng-ten trên VCU")
        if (t.includes("can") || (t.includes("bộ điều khiển") && t.includes("truyền thông")))
            return qsTr("Kiểm tra dây Driver tại chân H2/L2 trên header, giắc biến tần và nguồn KSI")
        if (t.includes("nhiệt độ"))
            return qsTr("Giảm tải tay ga, kiểm tra thông gió hầm máy và cảm biến nhiệt ĐC / Driver")
        if (t.includes("điện áp thấp"))
            return qsTr("Kiểm tra khóa Nấc 2 (contactor chính), mức SOC pin hoặc ngưỡng thấp áp")
        if (t.includes("tay ga") || t.includes("chân ga") || t.includes("cần số"))
            return qsTr("Đưa cần số về N và kéo tay ga về vị trí 0 để mở khóa liên động an toàn")
        return qsTr("Đối chiếu thời điểm phát sinh trong Nhật ký sự cố để khoanh vùng nhánh dây")
    }

    function sdStatusShort() {
        if (!Telemetry.boardOnline)
            return qsTr("Chờ VCU")
        if (Telemetry.sdCardStatus === 1)
            return qsTr("SD ghi OK")
        if (Telemetry.sdCardStatus === 2)
            return qsTr("Lỗi thẻ SD")
        return qsTr("Chưa gắn SD")
    }

    // ── Khung thẻ chuẩn CardFrame đồng bộ toàn HMI ────────────────────────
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

    component HealthRow: Item {
        id: hrow
        property string label: ""
        property string value: ""
        property string statusLevel: "ok" // ok | warn | err
        width: parent ? parent.width : 200
        height: 26

        readonly property color dotColor: statusLevel === "err" ? Theme.danger
                                        : statusLevel === "warn" ? Theme.warning
                                        : Theme.green

        Rectangle {
            width: 7
            height: 7
            radius: 3.5
            color: hrow.dotColor
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 13
            anchors.right: valTxt.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: hrow.label
            color: Theme.cardLabel
            font.family: Theme.fontFamily
            font.pixelSize: 12
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 9
            elide: Text.ElideRight
        }

        Text {
            id: valTxt
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.48)
            horizontalAlignment: Text.AlignRight
            text: hrow.value
            color: hrow.statusLevel === "ok" ? Theme.cardValue : hrow.dotColor
            font.family: Theme.fontFamily
            font.pixelSize: 12
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 9
            font.bold: true
            elide: Text.ElideRight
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
        property color subColor: Theme.cardLabel
        signal activated()

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 7
            color: scArea.pressed ? Theme.alpha(Theme.cyan, 0.12) : "transparent"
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
                    color: scell.subColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        MouseArea {
            id: scArea
            anchors.fill: parent
            onClicked: scell.activated()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebarMid
    }

    // ═══════════════════════ CỘT TRÁI: CẢNH BÁO & NHẬT KÝ SỰ CỐ ═══════════
    CardBox {
        id: leftCard
        x: root.pad
        y: root.pad
        width: root.leftW
        height: root.mainH
        accentColor: Telemetry.alarmCount > 0 && root.activeTab === 0
                     ? (root.criticalCount > 0 ? Theme.danger : Theme.warning)
                     : Theme.cyan

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Thanh chuyển 2 Tab: ĐANG KÍCH HOẠT | NHẬT KÝ SỰ CỐ & SỰ KIỆN
            Row {
                id: tabHeader
                width: parent.width
                height: 36
                spacing: 8

                Rectangle {
                    width: (parent.width - 8) * 0.48
                    height: 36
                    radius: 8
                    color: root.activeTab === 0
                           ? Theme.alpha(Telemetry.alarmCount > 0 ? Theme.warning : Theme.cyan, 0.20)
                           : "#07141F"
                    border.width: 1
                    border.color: root.activeTab === 0
                                  ? (Telemetry.alarmCount > 0 ? Theme.warning : Theme.cyan)
                                  : Theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 7

                        HmiIcon {
                            name: Telemetry.alarmCount > 0 ? "warning" : "check"
                            tint: Telemetry.alarmCount > 0 ? Theme.warning : Theme.green
                            width: 15
                            height: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: qsTr("ĐANG BẬT (%1)").arg(Telemetry.alarmCount)
                            color: root.activeTab === 0 ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.activeTab = 0
                    }
                }

                Rectangle {
                    width: (parent.width - 8) * 0.52
                    height: 36
                    radius: 8
                    color: root.activeTab === 1 ? Theme.alpha(Theme.cyan, 0.20) : "#07141F"
                    border.width: 1
                    border.color: root.activeTab === 1 ? Theme.cyan : Theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 7

                        HmiIcon {
                            name: "clock"
                            tint: root.activeTab === 1 ? Theme.cyan : Theme.cardLabel
                            width: 15
                            height: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: qsTr("NHẬT KÝ SỰ CỐ (%1)").arg(Telemetry.historyCount)
                            color: root.activeTab === 1 ? Theme.cardValue : Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.activeTab = 1
                    }
                }
            }

            // ── NỘI DUNG TAB 0: CẢNH BÁO ĐANG BẬT ─────────────────────────
            Item {
                width: parent.width
                height: parent.height - tabHeader.height - 10
                visible: root.activeTab === 0

                // Trạng thái bình thường (0 cảnh báo)
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    spacing: 12
                    visible: Telemetry.alarmCount === 0

                    Rectangle {
                        width: 56
                        height: 56
                        radius: 28
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.alpha(Theme.green, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.green, 0.55)

                        HmiIcon {
                            anchors.centerIn: parent
                            name: "check"
                            tint: Theme.green
                            width: 26
                            height: 26
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Hệ thống hoạt động an toàn")
                        color: Theme.green
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: qsTr("Không có cảnh báo đang kích hoạt từ BMS pin, biến tần động cơ, giám sát cách điện IMD và các nhánh truyền thông.")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 34
                        width: viewLogTxt.implicitWidth + 28
                        radius: 17
                        color: Theme.alpha(Theme.cyan, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.cyan, 0.50)

                        Text {
                            id: viewLogTxt
                            anchors.centerIn: parent
                            text: qsTr("Tra cứu nhật ký sự kiện & lịch sử sự cố (%1) →").arg(Telemetry.historyCount)
                            color: Theme.cyan
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.activeTab = 1
                        }
                    }
                }

                // Danh sách cảnh báo chi tiết kèm nguồn thiết bị & gợi ý kiểm tra tại xưởng
                ListView {
                    id: alarmListView
                    anchors.fill: parent
                    clip: true
                    spacing: 8
                    visible: Telemetry.alarmCount > 0
                    model: Telemetry.activeAlarms

                    delegate: Rectangle {
                        id: almCard
                        required property string modelData
                        required property int index

                        readonly property string lv: root.alarmLevel(modelData)
                        readonly property color tone: root.levelColor(lv)

                        width: alarmListView.width
                        height: 88
                        radius: 8
                        color: "#07141F"
                        border.width: 1
                        border.color: Theme.alpha(tone, 0.45)

                        Rectangle {
                            x: 0
                            y: 6
                            width: 4
                            height: parent.height - 12
                            radius: 2
                            color: almCard.tone
                        }

                        Column {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            anchors.topMargin: 8
                            anchors.bottomMargin: 6
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 8

                                Rectangle {
                                    height: 18
                                    width: srcTxt.implicitWidth + 12
                                    radius: 4
                                    color: Theme.alpha(Theme.cyan, 0.16)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.cyan, 0.40)

                                    Text {
                                        id: srcTxt
                                        anchors.centerIn: parent
                                        text: root.alarmSource(almCard.modelData)
                                        color: Theme.cyan
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    width: Math.max(60, parent.width - srcTxt.width - lvPill.width - 32)
                                    text: almCard.modelData
                                    color: Theme.cardValue
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 10
                                    font.bold: true
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    id: lvPill
                                    height: 18
                                    width: lvTxt.implicitWidth + 14
                                    radius: 9
                                    color: Theme.alpha(almCard.tone, 0.18)
                                    border.width: 1
                                    border.color: Theme.alpha(almCard.tone, 0.55)

                                    Text {
                                        id: lvTxt
                                        anchors.centerIn: parent
                                        text: root.levelLabel(almCard.lv)
                                        color: almCard.tone
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                text: qsTr("Kiểm tra: ") + root.alarmHint(almCard.modelData)
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            // ── NỘI DUNG TAB 1: NHẬT KÝ SỰ CỐ & SỰ KIỆN VẬN HÀNH ──────────
            Item {
                width: parent.width
                height: parent.height - tabHeader.height - 10
                visible: root.activeTab === 1

                Column {
                    anchors.fill: parent
                    spacing: 8

                    // Bộ lọc Tất cả / Sự cố / Vận hành + nút Xóa
                    Item {
                        width: parent.width
                        height: 30

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: 0, label: qsTr("Tất cả") },
                                    { id: 1, label: qsTr("Sự cố") },
                                    { id: 2, label: qsTr("Lệnh vận hành") }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: root.logFilter === modelData.id
                                    height: 28
                                    width: fTxt.implicitWidth + 20
                                    radius: 14
                                    color: sel ? Theme.alpha(Theme.cyan, 0.22) : "#07141F"
                                    border.width: 1
                                    border.color: sel ? Theme.cyan : Theme.borderSubtle

                                    Text {
                                        id: fTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: sel ? Theme.cyan : Theme.cardLabel
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: sel
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.logFilter = modelData.id
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Telemetry.historyCount > 0
                            height: 28
                            width: clrTxt.implicitWidth + 20
                            radius: 14
                            color: Theme.alpha(Theme.warning, 0.14)
                            border.width: 1
                            border.color: Theme.alpha(Theme.warning, 0.45)

                            Text {
                                id: clrTxt
                                anchors.centerIn: parent
                                text: qsTr("Xóa nhật ký")
                                color: Theme.warning
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: clearLogConfirm.request({
                                    title: qsTr("Xóa nhật ký tại màn hình"),
                                    message: qsTr("Xóa toàn bộ bản ghi sự kiện & cảnh báo đang lưu trên bàn lái?\n(Dữ liệu CSV trên thẻ nhớ VCU vẫn giữ nguyên)."),
                                    confirmText: qsTr("XÓA"),
                                    cancelText: qsTr("HỦY"),
                                    destructive: true
                                })
                            }
                        }
                    }

                    ListView {
                        id: histList
                        width: parent.width
                        height: Math.max(60, parent.height - 38)
                        clip: true
                        spacing: 6
                        model: root.filteredHistory

                        delegate: Rectangle {
                            id: hRow
                            required property var modelData
                            readonly property bool isAlm: modelData.kind === "alarm"
                            readonly property color accent: isAlm ? Theme.warning : Theme.cyan

                            width: histList.width
                            height: 46
                            radius: 7
                            color: "#07141F"
                            border.width: 1
                            border.color: Theme.alpha(accent, 0.26)

                            Rectangle {
                                x: 0
                                y: 5
                                width: 3
                                height: parent.height - 10
                                radius: 1.5
                                color: hRow.accent
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 8

                                Rectangle {
                                    height: 18
                                    width: 58
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.alpha(hRow.accent, 0.16)

                                    Text {
                                        anchors.centerIn: parent
                                        text: hRow.isAlm ? qsTr("SỰ CỐ") : qsTr("SỰ KIỆN")
                                        color: hRow.accent
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }

                                Text {
                                    width: Math.max(60, parent.width - 58 - timeLbl.implicitWidth - 24)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: hRow.modelData.text
                                    color: Theme.cardValue
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 9
                                    font.bold: hRow.isAlm
                                    elide: Text.ElideRight
                                }

                                Text {
                                    id: timeLbl
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: hRow.modelData.when
                                    color: Theme.cardLabel
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredHistory.length === 0
                            text: qsTr("Chưa có bản ghi nhật ký phù hợp bộ lọc")
                            color: Theme.cardLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                    }
                }
            }
        }
    }

    // ═══════════════ CỘT PHẢI: SỨC KHỎE & ĐỘ TIN CẬY DỮ LIỆU ════════════════
    CardBox {
        id: rightCard
        x: root.pad + root.leftW + root.gap
        y: root.pad
        width: root.rightW
        height: root.mainH
        accentColor: root.isDataLive ? Theme.cyan : Theme.warning

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 5

            // Tiêu đề + Badge HIỆN THỜI (LIVE) / HẾT HẠN (STALE) theo Chỉ tiêu c)
            Item {
                width: parent.width
                height: 26

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("CỤM THIẾT BỊ")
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
                    width: freshTxt.implicitWidth + 14
                    radius: 10
                    color: Theme.alpha(root.isDataLive ? Theme.green : Theme.warning, 0.18)
                    border.width: 1
                    border.color: Theme.alpha(root.isDataLive ? Theme.green : Theme.warning, 0.55)

                    Text {
                        id: freshTxt
                        anchors.centerIn: parent
                        text: root.isDataLive ? qsTr("HIỆN THỜI") : qsTr("HẾT HẠN")
                        color: root.isDataLive ? Theme.green : Theme.warning
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.6
                    }
                }
            }

            // Nhóm 1: NGUỒN & PIN BMS
            Text {
                text: qsTr("NGUỒN PIN & CÁCH ĐIỆN")
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
            }

            HealthRow {
                label: qsTr("SOC · Điện áp pin")
                value: Math.round(Telemetry.batterySoc) + "% · " + Telemetry.batteryVoltage.toFixed(1) + " V"
                statusLevel: !Telemetry.boardOnline ? "warn"
                           : (Telemetry.batteryVoltage > 5 && Telemetry.batteryVoltage <= Telemetry.driverUnderVoltV) ? "err"
                           : (Telemetry.batterySoc < 15 && Telemetry.batteryVoltage > 5) ? "warn" : "ok"
            }

            HealthRow {
                label: qsTr("Nhiệt Pin · MOS")
                value: Math.round(Telemetry.cellTemperatureC) + "°C · " + Math.round(Telemetry.mosTemperatureC) + "°C"
                statusLevel: (Telemetry.cellTemperatureC >= 55 || Telemetry.mosTemperatureC >= 75) ? "err"
                           : (Telemetry.cellTemperatureC >= 45 || Telemetry.mosTemperatureC >= 65) ? "warn" : "ok"
            }

            HealthRow {
                label: qsTr("Độ lệch cell (ΔV)")
                value: Telemetry.cellCount > 0 ? (Telemetry.cellDeltaMv + " mV (" + Telemetry.cellCount + "S)") : qsTr("Chờ BMS")
                statusLevel: Telemetry.cellCount <= 0 ? "warn"
                           : Telemetry.cellDeltaMv > 80 ? "err"
                           : Telemetry.cellDeltaMv > 35 ? "warn" : "ok"
            }

            HealthRow {
                label: qsTr("Cách điện IMD (+/−)")
                value: Telemetry.imdFault ? qsTr("LỖI RÒ ĐIỆN")
                                          : ((Telemetry.imdPosRisoKohm >= 65535 ? "> 50 MΩ" : (Telemetry.imdPosRisoKohm + " kΩ"))
                                             + " / "
                                             + (Telemetry.imdNegRisoKohm >= 65535 ? "> 50 MΩ" : (Telemetry.imdNegRisoKohm + " kΩ")))
                statusLevel: Telemetry.imdFault ? "err" : "ok"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.textSecondary, 0.18) }

            // Nhóm 2: HỆ ĐẨY & LIÊN ĐỘNG (so sánh đúng ngưỡng cài dưới VCU)
            Text {
                text: qsTr("HỆ ĐẨY & BẢO VỆ VCU")
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
            }

            HealthRow {
                label: qsTr("Nhiệt ĐC (ngưỡng %1°)").arg(Telemetry.motorTempHighC)
                value: Telemetry.motorTemperatureC.toFixed(0) + " °C"
                statusLevel: Telemetry.motorTemperatureC >= Telemetry.motorTempHighC ? "err"
                           : Telemetry.motorTemperatureC >= Telemetry.driverAlmMotorTempC ? "warn" : "ok"
            }

            HealthRow {
                label: qsTr("Nhiệt BĐK (ngưỡng %1°)").arg(Telemetry.driverTempHighC)
                value: Telemetry.controllerTemperatureC.toFixed(0) + " °C"
                statusLevel: Telemetry.controllerTemperatureC >= Telemetry.driverTempHighC ? "err"
                           : Telemetry.controllerTemperatureC >= Telemetry.driverAlmTempHighC ? "warn" : "ok"
            }

            HealthRow {
                label: qsTr("Khóa điện · Contactor")
                value: qsTr("Nấc %1 · %2").arg(Telemetry.ignitionLevel)
                                          .arg(Telemetry.contactorOn ? qsTr("Đóng") : qsTr("Ngắt"))
                statusLevel: Telemetry.ignitionLevel === 2 && Telemetry.contactorOn ? "ok" : "warn"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.textSecondary, 0.18) }

            // Nhóm 3: TRUYỀN THÔNG ĐA GIAO THỨC
            Text {
                text: qsTr("NHÁNH TRUYỀN THÔNG")
                color: Theme.cyan
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
            }

            HealthRow {
                label: qsTr("Driver (H2/L2) · BMS (H1/L1)")
                value: (Telemetry.canConnected ? "OK" : "LỖI") + " · " + (Telemetry.bmsCanConnected ? "OK" : "CHỜ")
                statusLevel: !Telemetry.canConnected ? "err" : (!Telemetry.bmsCanConnected ? "warn" : "ok")
            }

            HealthRow {
                label: qsTr("Màn hình (A1/B1) · Sạc MPPT")
                value: (Telemetry.displayConnected ? "OK" : "MẤT") + " · "
                       + (Telemetry.mpptLinkState === 1
                          ? (Telemetry.mpptPowerW >= 20 ? (Telemetry.mpptPowerW + "W") : "OK")
                          : (Telemetry.mpptLinkState === 0 ? qsTr("CHỜ") : qsTr("LỖI")))
                statusLevel: !Telemetry.displayConnected || Telemetry.mpptFaultCode === 2 ? "err"
                           : (!Telemetry.mpptConnected ? "warn" : "ok")
            }

            HealthRow {
                label: qsTr("Định vị GPS · Sóng 4G")
                value: (Telemetry.gpsConnected ? "Fix" : "Chờ") + " · " + Telemetry.boardNetworkSignalLevel + "/4"
                statusLevel: (!Telemetry.gpsConnected || Telemetry.boardNetworkSignalLevel === 0) ? "warn" : "ok"
            }
        }
    }

    // ═══════════════ DẢI KPI ĐÁY TRANG (84px ĐỒNG BỘ TOÀN HMI) ══════════════
    CardBox {
        id: bottomStrip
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
                iconName: Telemetry.alarmCount === 0 ? "check" : "warning"
                iconTint: Telemetry.alarmCount === 0 ? Theme.green
                        : (root.criticalCount > 0 ? Theme.danger : Theme.warning)
                labelText: qsTr("CẢNH BÁO")
                valueText: Telemetry.alarmCount === 0
                           ? qsTr("0 · AN TOÀN")
                           : qsTr("%1 đang bật").arg(Telemetry.alarmCount)
                valueColor: Telemetry.alarmCount === 0 ? Theme.green
                          : (root.criticalCount > 0 ? Theme.danger : Theme.warning)
                subText: root.criticalCount > 0
                         ? qsTr("%1 nguy hiểm").arg(root.criticalCount)
                         : qsTr("Trong giới hạn")
                onActivated: root.activeTab = 0
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 100
                iconName: "can"
                iconTint: root.isDataLive ? Theme.green : Theme.warning
                labelText: qsTr("DỮ LIỆU VCU")
                valueText: root.isDataLive ? qsTr("HIỆN THỜI") : qsTr("HẾT HẠN")
                valueColor: root.isDataLive ? Theme.green : Theme.warning
                subText: Telemetry.boardOnline ? qsTr("Chu kỳ ~300 ms") : qsTr("Mất kết nối VCU")
                onActivated: root.activeTab = 0
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 105
                iconName: "lock"
                iconTint: Telemetry.motorEnabled ? Theme.green : Theme.cyan
                labelText: qsTr("LIÊN ĐỘNG")
                valueText: Telemetry.motorEnabled ? qsTr("MỞ KHÓA ĐC") : qsTr("KHÓA AN TOÀN")
                valueColor: Telemetry.motorEnabled ? Theme.green : Theme.cyan
                subText: qsTr("Nấc %1 · %2")
                         .arg(Telemetry.ignitionLevel)
                         .arg(Telemetry.contactorOn ? qsTr("Đóng nguồn") : qsTr("Ngắt nguồn"))
                onActivated: root.activeTab = 0
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: Theme.alpha(Theme.textSecondary, 0.24) }

            StripCell {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 105
                iconName: "clock"
                iconTint: Telemetry.sdQueueFull ? Theme.danger
                        : (Telemetry.sdQueueHighWater ? Theme.warning : Theme.cyan)
                labelText: qsTr("NHẬT KÝ & SD")
                valueText: qsTr("%1 bản ghi").arg(Telemetry.historyCount)
                valueColor: Theme.cardValue
                subText: root.sdStatusShort()
                         + ((Telemetry.sdOfflineQueueCount > 0 || Telemetry.d3TelPending > 0)
                            ? qsTr(" · %1 SK/%2 gói bù")
                              .arg(Telemetry.sdOfflineQueueCount)
                              .arg(Telemetry.d3TelPending)
                            : "")
                subColor: Telemetry.sdQueueFull ? Theme.danger
                        : (Telemetry.sdQueueHighWater ? Theme.warning : Theme.cardLabel)
                onActivated: root.activeTab = 1
            }
        }
    }

    ConfirmActionDialog {
        id: clearLogConfirm
        anchors.fill: parent
        z: 40
        onAccepted: Telemetry.clearHistory()
    }
}
