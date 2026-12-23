pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Technician menu, shown only while a session is open.

    Everything here manages the HMI process or the machine it runs on. There
    is deliberately no entry that touches contactor, motor, BMS or any
    interlock, and opening or leaving this menu changes no drive state.

    While the factory PIN is still in use every entry except the PIN change
    is refused, so a panel cannot be commissioned on the default code.
*/
Item {
    id: root

    property bool open: false

    /*! Short result line written by the coordinator after an action. */
    property string noticeText: ""
    property bool noticeIsWarning: false

    signal restartAppRequested()
    signal diagnosticRequested()
    signal switchToWindowedRequested()
    signal exitRequested()
    signal rebootRequested()
    signal shutdownRequested()
    signal changePinRequested()
    signal closeRequested()

    readonly property bool pinChangeForced: Maintenance.factoryPinInUse

    visible: open
    enabled: open

    component MenuRow: Item {
        id: row

        property string iconName: ""
        property string label: ""
        property string detail: ""
        property color tint: Theme.accent
        property bool rowEnabled: true

        signal activated()

        height: 60

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            radius: Theme.radius
            color: row.rowEnabled && press.pressed
                   ? Theme.alpha(row.tint, 0.14)
                   : "transparent"
        }

        HmiIcon {
            id: rowIcon
            name: row.iconName
            tint: row.rowEnabled ? row.tint : Theme.alpha(Theme.textSecondary, 0.4)
            width: 24
            height: 24
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            id: rowLabel
            anchors.left: rowIcon.right
            anchors.leftMargin: 14
            anchors.top: parent.top
            anchors.topMargin: 11
            text: row.label
            color: row.rowEnabled ? Theme.textPrimary
                                  : Theme.alpha(Theme.textSecondary, 0.5)
            font.pixelSize: Theme.fontLabel
            font.bold: true
            font.letterSpacing: 0.8
        }

        Text {
            anchors.left: rowLabel.left
            anchors.top: rowLabel.bottom
            anchors.topMargin: 2
            anchors.right: parent.right
            anchors.rightMargin: 34
            text: row.detail
            color: Theme.textSecondary
            font.pixelSize: Theme.fontNano
            elide: Text.ElideRight
        }

        HmiIcon {
            name: "chevronRight"
            tint: Theme.alpha(Theme.textSecondary, row.rowEnabled ? 0.7 : 0.25)
            width: 16
            height: 16
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
            height: 1
            color: Theme.alpha(Theme.textSecondary, 0.12)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
        }

        MouseArea {
            id: press
            anchors.fill: parent
            enabled: row.rowEnabled
            onClicked: {
                Maintenance.notifyActivity()
                row.activated()
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.9)

        MouseArea {
            anchors.fill: parent
            preventStealing: true
            onPressed: Maintenance.notifyActivity()
        }
    }

    Rectangle {
        id: panel
        width: 540
        height: body.height + 34
        anchors.centerIn: parent
        radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.alpha(Theme.accent, 0.35)

        Column {
            id: body
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 17
            width: parent.width - 34
            spacing: 0

            // ------------------------------------------------------- header
            Item {
                width: parent.width
                height: 30

                HmiIcon {
                    id: titleIcon
                    name: "wrench"
                    tint: Theme.accent
                    width: 22
                    height: 22
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    anchors.left: titleIcon.right
                    anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("MENU BẢO TRÌ")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontBody
                    font.bold: true
                    font.letterSpacing: 1.6
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("PHIÊN CÒN %1 GIÂY").arg(Maintenance.sessionSecondsRemaining)
                    color: Maintenance.sessionSecondsRemaining <= 30
                           ? Theme.warning : Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    font.letterSpacing: 1
                }
            }

            Item { width: 1; height: 8 }

            // Build and mode are stated here and nowhere on the operator
            // pages, so a technician always knows what is running.
            Row {
                spacing: 8

                Rectangle {
                    width: modeLabel.width + 16
                    height: 22
                    radius: 11
                    color: Theme.alpha(AppMode.kioskMode ? Theme.normal : Theme.warning, 0.16)

                    Text {
                        id: modeLabel
                        anchors.centerIn: parent
                        text: AppMode.modeName
                        color: AppMode.kioskMode ? Theme.normal : Theme.warning
                        font.pixelSize: Theme.fontNano
                        font.bold: true
                        font.letterSpacing: 1.2
                    }
                }

                Rectangle {
                    width: buildLabel.width + 16
                    height: 22
                    radius: 11
                    color: Theme.alpha(Theme.textSecondary, 0.12)

                    Text {
                        id: buildLabel
                        anchors.centerIn: parent
                        text: AppMode.buildName
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                        font.bold: true
                        font.letterSpacing: 1.2
                    }
                }
            }

            Item { width: 1; height: 12 }

            Rectangle {
                visible: root.pinChangeForced
                width: parent.width
                height: 44
                radius: Theme.radius
                color: Theme.alpha(Theme.warning, 0.14)

                Text {
                    anchors.fill: parent
                    anchors.margins: 10
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    text: qsTr("Panel đang dùng mã kỹ thuật mặc định. Hãy đổi mã trước khi sử dụng các chức năng khác.")
                    color: Theme.warning
                    font.pixelSize: Theme.fontNano
                }
            }

            Item {
                width: 1
                height: root.pinChangeForced ? 10 : 0
            }

            // -------------------------------------------------------- items
            MenuRow {
                width: parent.width
                iconName: "restart"
                label: qsTr("KHỞI ĐỘNG LẠI ỨNG DỤNG")
                detail: qsTr("Chạy lại EBoatHMI với đúng tham số hiện tại")
                rowEnabled: !root.pinChangeForced
                onActivated: root.restartAppRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "wrench"
                label: qsTr("TRANG CHẨN ĐOÁN")
                detail: qsTr("Xem log, trạng thái CAN/GPS/mạng, phiên bản hệ thống")
                rowEnabled: !root.pinChangeForced
                onActivated: root.diagnosticRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "windowed"
                label: qsTr("CHUYỂN VỀ CỬA SỔ")
                detail: qsTr("Thu nhỏ về cửa sổ, HMI vẫn chạy ngầm để dùng Windows")
                rowEnabled: !root.pinChangeForced
                visible: AppMode.kioskMode
                onActivated: root.switchToWindowedRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "exit"
                label: qsTr("THOÁT VỀ WINDOWS")
                detail: qsTr("Đóng ứng dụng, cần xác nhận hai lần")
                tint: Theme.warning
                rowEnabled: !root.pinChangeForced
                onActivated: root.exitRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "restart"
                label: qsTr("KHỞI ĐỘNG LẠI MÁY")
                detail: AppMode.systemPowerAllowed
                        ? qsTr("Xác nhận hai lần, máy sẽ khởi động lại ngay")
                        : qsTr("Chỉ mô phỏng, cần --kiosk và --allow-system-power")
                tint: Theme.danger
                rowEnabled: !root.pinChangeForced
                onActivated: root.rebootRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "power"
                label: qsTr("TẮT MÁY")
                detail: AppMode.systemPowerAllowed
                        ? qsTr("Xác nhận hai lần, máy sẽ tắt ngay")
                        : qsTr("Chỉ mô phỏng, cần --kiosk và --allow-system-power")
                tint: Theme.danger
                rowEnabled: !root.pinChangeForced
                onActivated: root.shutdownRequested()
            }

            MenuRow {
                width: parent.width
                iconName: "key"
                label: qsTr("ĐỔI MÃ KỸ THUẬT")
                detail: qsTr("Nhập mã hiện tại, sau đó mã mới hai lần")
                tint: root.pinChangeForced ? Theme.warning : Theme.accent
                onActivated: root.changePinRequested()
            }

            Item { width: 1; height: 12 }

            Text {
                visible: root.noticeText.length > 0
                width: parent.width
                text: root.noticeText
                color: root.noticeIsWarning ? Theme.warning : Theme.normal
                font.pixelSize: Theme.fontMicro
                wrapMode: Text.WordWrap
            }

            Item {
                width: 1
                height: root.noticeText.length > 0 ? 12 : 0
            }

            Item {
                width: parent.width
                height: 52

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius
                    color: Theme.alpha(Theme.textSecondary, closePress.pressed ? 0.22 : 0.08)
                    border.width: 1
                    border.color: Theme.alpha(Theme.textSecondary, 0.22)
                }

                Text {
                    anchors.centerIn: parent
                    text: qsTr("ĐÓNG MENU")
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontLabel
                    font.bold: true
                    font.letterSpacing: 1.4
                }

                MouseArea {
                    id: closePress
                    anchors.fill: parent
                    onClicked: root.closeRequested()
                }
            }
        }
    }
}
