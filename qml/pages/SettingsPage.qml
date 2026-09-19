import QtQuick
import QtQuick.Controls
import EBoatHMI

/*!
    Trang Cài Đặt — bố cục hai cột:
      Trái 30%: danh sách category (highlight vạch cyan khi chọn)
      Phải 70%: content panel theo category đang chọn

    Các toggle là local UI state — không persist, không gửi tới thiết bị.
*/
Item {
    id: root

    property int  currentCategory: 3   // 0=Hiển thị 1=Âm thanh 2=Mô phỏng 3=Hệ thống
    property bool nightMode:    false
    property bool audibleAlarm: true
    property bool demoData:     true
    property bool useKnots:     false

    readonly property int gap:    10
    readonly property int leftW:  Math.round(width * 0.29)
    readonly property int rightW: width - leftW - gap

    readonly property var categories: [
        { id: 0, name: qsTr("Hiển thị"),  icon: "monitor"  },
        { id: 1, name: qsTr("Âm thanh"),  icon: "warning"  },
        { id: 2, name: qsTr("Mô phỏng"),  icon: "gauge"    },
        { id: 3, name: qsTr("Hệ thống"),  icon: "settings" }
    ]

    // Version string shown at bottom of sidebar
    readonly property string versionText: AppMode.kioskMode ? "v1.0.0" : "v1.0.0-dev"

    // ══════════════════════════════════════════════ CATEGORY SIDEBAR ══════

    Rectangle {
        id: sidebar
        x:      0
        y:      0
        width:  root.leftW
        height: root.height
        color:  Theme.surface
        radius: Theme.radiusMed
        border.width: 1
        border.color: Theme.borderSubtle

        Column {
            anchors.top:    parent.top
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.topMargin: 10
            spacing: 1

            Repeater {
                model: root.categories

                delegate: Item {
                    id: catItem
                    required property var  modelData
                    required property int  index

                    width:  sidebar.width
                    height: 48

                    readonly property bool isSelected: root.currentCategory === catItem.modelData.id

                    // Hover/press background
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 3
                        color:   catItem.isSelected
                                 ? Theme.alpha(Theme.cyan, 0.10)
                                 : pressArea.containsMouse ? Theme.alpha(Theme.textSecondary, 0.06) : "transparent"
                        radius: 4

                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    // Cyan left indicator bar
                    Rectangle {
                        x:      0
                        y:      8
                        width:  3
                        height: parent.height - 16
                        radius: 2
                        color:  Theme.cyan
                        opacity: catItem.isSelected ? 1.0 : 0.0

                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                    }

                    // Icon
                    HmiIcon {
                        id: catIcon
                        name:   catItem.modelData.icon
                        tint:   catItem.isSelected ? Theme.cyan : Theme.textSecondary
                        width:  14
                        height: 14
                        anchors.left:           parent.left
                        anchors.leftMargin:     18
                        anchors.verticalCenter: parent.verticalCenter

                        Behavior on tint { ColorAnimation { duration: Theme.animFast } }
                    }

                    // Label
                    Text {
                        anchors.left:           catIcon.right
                        anchors.leftMargin:     8
                        anchors.verticalCenter: parent.verticalCenter
                        text:           catItem.modelData.name
                        color:          catItem.isSelected ? Theme.textPrimary : Theme.textSecondary
                        font.pixelSize: Theme.fontLabel
                        font.bold:      catItem.isSelected

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }

                    MouseArea {
                        id: pressArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked:    root.currentCategory = catItem.modelData.id
                    }
                }
            }
        }

        // Version footer at bottom of sidebar
        Text {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.versionText
            color: Theme.alpha(Theme.textSecondary, 0.45)
            font.pixelSize: Theme.fontNano
            font.family: Theme.fontFamily
        }
    }

    // ══════════════════════════════════════════════ CONTENT PANEL ══════════

    TechnicalPanel {
        id: contentPanel
        x:      root.leftW + root.gap
        y:      0
        width:  root.rightW
        height: root.height
        contentPadding: 20

        // ── HIỂN THỊ (category 0) ─────────────────────────────────────────
        Item {
            id: displayContent
            visible: root.currentCategory === 0
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.top:   parent.top

            Column {
                anchors.left:  parent.left
                anchors.right: parent.right
                spacing: 0

                SectionLabel { text: qsTr("GIAO DIỆN"); width: parent.width; bottomPadding: 10 }

                SettingsToggleRow {
                    width: parent.width
                    label:   qsTr("Chế độ ban đêm")
                    checked: root.nightMode
                    onToggled: root.nightMode = !root.nightMode
                }

                SettingsToggleRow {
                    width: parent.width
                    label:   qsTr("Đơn vị hải lý (knots)")
                    checked: root.useKnots
                    onToggled: root.useKnots = !root.useKnots
                }

                Item { width: parent.width; height: 12 }
                ThinDivider { width: parent.width }
                Item { width: parent.width; height: 12 }

                SectionLabel { text: qsTr("ĐỘ SÁNG"); width: parent.width; bottomPadding: 10 }

                Text {
                    width: parent.width
                    text:           qsTr("Điều chỉnh độ sáng chưa được hỗ trợ trên nền tảng này.")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontMicro
                    wrapMode:       Text.WordWrap
                }
            }
        }

        // ── ÂM THANH (category 1) ─────────────────────────────────────────
        Item {
            id: audioContent
            visible: root.currentCategory === 1
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.top:   parent.top

            Column {
                anchors.left:  parent.left
                anchors.right: parent.right
                spacing: 0

                SectionLabel { text: qsTr("THÔNG BÁO"); width: parent.width; bottomPadding: 10 }

                SettingsToggleRow {
                    width: parent.width
                    label:   qsTr("Âm báo cảnh báo")
                    checked: root.audibleAlarm
                    onToggled: root.audibleAlarm = !root.audibleAlarm
                }

                Item { width: parent.width; height: 12 }

                Text {
                    width: parent.width
                    text:  qsTr("Loa và buzzer chưa được kết nối phần cứng trong phiên bản MVP này.")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontMicro
                    wrapMode:       Text.WordWrap
                }
            }
        }

        // ── MÔ PHỎNG (category 2) ────────────────────────────────────────
        Item {
            id: simContent
            visible: root.currentCategory === 2
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.top:   parent.top

            Column {
                anchors.left:  parent.left
                anchors.right: parent.right
                spacing: 0

                SectionLabel { text: qsTr("DỮ LIỆU"); width: parent.width; bottomPadding: 10 }

                SettingsInfoRow {
                    width: parent.width
                    label: qsTr("Nguồn dữ liệu")
                    value: Telemetry.simulated ? qsTr("Mô phỏng nội bộ") : qsTr("Phần cứng thực")
                }

                SettingsToggleRow {
                    width: parent.width
                    label:   qsTr("Dữ liệu demo (hiển thị)")
                    checked: root.demoData
                    onToggled: root.demoData = !root.demoData
                }

                Item { width: parent.width; height: 12 }
                ThinDivider { width: parent.width }
                Item { width: parent.width; height: 12 }

                Text {
                    width: parent.width
                    text:  qsTr("Chu kỳ cập nhật telemetry: 500 ms. Thay thế nguồn dữ liệu bằng cách triển khai lại TelemetryModel::advance().")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontMicro
                    wrapMode:       Text.WordWrap
                    lineHeight:     1.35
                }
            }
        }

        // ── HỆ THỐNG (category 3) ────────────────────────────────────────
        Item {
            id: systemContent
            visible: root.currentCategory === 3
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.top:   parent.top

            Column {
                anchors.left:  parent.left
                anchors.right: parent.right
                spacing: 0

                SectionLabel { text: qsTr("THÔNG TIN ỨNG DỤNG"); width: parent.width; bottomPadding: 10 }

                SettingsInfoRow { width: parent.width; label: qsTr("Tên ứng dụng"); value: "EBoatHMI / Cano Điện" }
                SettingsInfoRow { width: parent.width; label: qsTr("Phiên bản"); value: "1.0.0-dev" }
                SettingsInfoRow { width: parent.width; label: qsTr("Qt"); value: "6.11.2" }
                SettingsInfoRow {
                    width: parent.width
                    label: qsTr("Chế độ khởi động")
                    value: AppMode.kioskMode ? qsTr("Kiosk") : qsTr("Phát triển")
                }

                Item { width: parent.width; height: 12 }
                ThinDivider { width: parent.width }
                Item { width: parent.width; height: 12 }

                SectionLabel { text: qsTr("KẾT NỐI THỜI GIAN THỰC"); width: parent.width; bottomPadding: 10 }

                SettingsInfoRow {
                    width: parent.width
                    label: "CAN"
                    value: Telemetry.canConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    valueColor: Telemetry.canConnected ? Theme.green : Theme.red
                }

                SettingsInfoRow {
                    width: parent.width
                    label: "GPS"
                    value: Telemetry.gpsConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    valueColor: Telemetry.gpsConnected ? Theme.green : Theme.red
                }

                SettingsInfoRow {
                    width: parent.width
                    label: "4G"
                    value: Telemetry.networkSignalLevel + "/4"
                    valueColor: Telemetry.networkSignalLevel > 1 ? Theme.green
                              : Telemetry.networkSignalLevel > 0 ? Theme.amber
                              :                                    Theme.red
                }

                SettingsInfoRow {
                    width: parent.width
                    label: qsTr("Màn hình")
                    value: Telemetry.displayConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    valueColor: Telemetry.displayConnected ? Theme.green : Theme.red
                }

                Item { width: parent.width; height: 12 }
                ThinDivider { width: parent.width }
                Item { width: parent.width; height: 12 }

                Text {
                    width: parent.width
                    text:  qsTr("Màn hình YPC không phải bộ điều khiển an toàn. Interlock, dừng khẩn cấp và bảo vệ động lực do bộ điều khiển trung tâm xử lý.")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontMicro
                    wrapMode:       Text.WordWrap
                    lineHeight:     1.35
                }
            }
        }
    }

    // ── Reusable inline components ────────────────────────────────────────

    component SettingsInfoRow: Item {
        id: infoRow

        property string label:      ""
        property string value:      ""
        property color  valueColor: Theme.textPrimary

        height: 44

        Text {
            anchors.left:           parent.left
            anchors.verticalCenter: parent.verticalCenter
            text:           infoRow.label
            color:          Theme.textSecondary
            font.pixelSize: Theme.fontLabel
        }

        Text {
            anchors.right:          parent.right
            anchors.verticalCenter: parent.verticalCenter
            text:           infoRow.value
            color:          infoRow.valueColor
            font.pixelSize: Theme.fontLabel
            font.bold:      true
        }

        ThinDivider {
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.bottom: parent.bottom
        }
    }

    component SettingsToggleRow: Item {
        id: toggleRow

        property string label:   ""
        property bool   checked: false
        signal toggled()

        height: 52

        Text {
            anchors.left:           parent.left
            anchors.verticalCenter: parent.verticalCenter
            text:           toggleRow.label
            color:          Theme.textPrimary
            font.pixelSize: Theme.fontLabel
        }

        // Compact toggle track
        Rectangle {
            id: track
            width:  60
            height: 30
            radius: 15
            anchors.right:          parent.right
            anchors.verticalCenter: parent.verticalCenter
            color: toggleRow.checked ? Theme.alpha(Theme.cyan, 0.25) : Theme.panelAlt
            border.width: 1
            border.color: toggleRow.checked ? Theme.cyan : Theme.border

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Rectangle {
                id: thumb
                width:  22
                height: 22
                radius: 11
                y:      4
                x:      toggleRow.checked ? track.width - width - 4 : 4
                color:  toggleRow.checked ? Theme.cyan : Theme.textSecondary

                Behavior on x     { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation  { duration: Theme.animFast } }
            }

            MouseArea {
                anchors.fill: parent
                onClicked:    toggleRow.toggled()
            }
        }

        ThinDivider {
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.bottom: parent.bottom
        }
    }
}
