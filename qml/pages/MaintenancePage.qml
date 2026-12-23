pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import EBoatHMI

/*!
    In-application diagnostics for a technician, shown instead of the
    operator view while maintenance mode is on.

    Read only: it reports link state, build information and recent log lines.
    It launches nothing outside the application and changes no drive state.
*/
Item {
    id: root

    signal menuRequested()
    signal returnRequested()
    signal activity()

    readonly property int gap: Theme.spacing
    property var logLines: []

    function refreshLog() {
        // Newest first, so the interesting end needs no scrolling.
        root.logLines = Maintenance.recentLog().reverse()
    }

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshLog()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.background
    }

    component InfoRow: Item {
        id: infoRow

        property string label: ""
        property string value: ""
        property color valueColor: Theme.textPrimary

        height: 34

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: infoRow.label
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMicro
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 150
            horizontalAlignment: Text.AlignRight
            text: infoRow.value
            color: infoRow.valueColor
            font.pixelSize: Theme.fontMicro
            font.bold: true
            elide: Text.ElideMiddle
        }

        Rectangle {
            height: 1
            color: Theme.alpha(Theme.textSecondary, 0.10)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
        }
    }

    component HeaderButton: Item {
        id: headerButton

        property string label: ""
        property string iconName: ""
        property color tint: Theme.accent

        signal activated()

        width: 196
        height: 44

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: Theme.alpha(headerButton.tint, press.pressed ? 0.3 : 0.14)
            border.width: 1
            border.color: Theme.alpha(headerButton.tint, 0.45)
        }

        Row {
            anchors.centerIn: parent
            spacing: 8

            HmiIcon {
                name: headerButton.iconName
                tint: headerButton.tint
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: headerButton.label
                color: headerButton.tint
                font.pixelSize: Theme.fontMicro
                font.bold: true
                font.letterSpacing: 1.1
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: press
            anchors.fill: parent
            onClicked: headerButton.activated()
        }
    }

    // ---------------------------------------------------------------- header
    HmiIcon {
        id: titleIcon
        name: "wrench"
        tint: Theme.warning
        width: 26
        height: 26
        x: root.gap
        anchors.verticalCenter: pageTitle.verticalCenter
    }

    Text {
        id: pageTitle
        x: root.gap + 36
        y: root.gap + 4
        text: qsTr("BẢO TRÌ HỆ THỐNG")
        color: Theme.textPrimary
        font.pixelSize: Theme.fontTitle
        font.bold: true
        font.letterSpacing: 1.2
    }

    Rectangle {
        id: modeBadge
        anchors.left: pageTitle.right
        anchors.leftMargin: 14
        anchors.verticalCenter: pageTitle.verticalCenter
        width: modeText.width + 18
        height: 24
        radius: 12
        color: Theme.alpha(AppMode.kioskMode ? Theme.normal : Theme.warning, 0.16)

        Text {
            id: modeText
            anchors.centerIn: parent
            text: AppMode.modeName
            color: AppMode.kioskMode ? Theme.normal : Theme.warning
            font.pixelSize: Theme.fontNano
            font.bold: true
            font.letterSpacing: 1.2
        }
    }

    Row {
        id: headerActions
        spacing: 10
        anchors.right: parent.right
        anchors.rightMargin: root.gap
        anchors.verticalCenter: pageTitle.verticalCenter

        HeaderButton {
            iconName: "wrench"
            label: qsTr("MENU BẢO TRÌ")
            tint: Theme.accent
            onActivated: root.menuRequested()
        }

        HeaderButton {
            iconName: "gauge"
            label: qsTr("QUAY LẠI VẬN HÀNH")
            tint: Theme.normal
            onActivated: root.returnRequested()
        }
    }

    // ----------------------------------------------------------- status card
    Panel {
        id: statusPanel
        x: root.gap
        y: headerActions.y + headerActions.height + root.gap
        width: Math.round((root.width - 3 * root.gap) * 0.46)
        height: root.height - y - root.gap
        title: qsTr("TRẠNG THÁI HỆ THỐNG")

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 0

            InfoRow {
                width: parent.width
                label: qsTr("Liên kết CAN")
                value: Telemetry.canConnected ? qsTr("Đang kết nối") : qsTr("Mất kết nối")
                valueColor: Telemetry.canConnected ? Theme.normal : Theme.danger
            }

            InfoRow {
                width: parent.width
                label: qsTr("Định vị GPS")
                value: Telemetry.gpsConnected ? qsTr("Đang kết nối") : qsTr("Mất kết nối")
                valueColor: Telemetry.gpsConnected ? Theme.normal : Theme.danger
            }

            InfoRow {
                width: parent.width
                label: qsTr("Mạng trung tâm")
                value: Telemetry.boardNetworkConnected
                       ? (qsTr("Kết nối") + " · " + Telemetry.boardNetworkSignalLevel + "/4")
                       : qsTr("Mất kết nối")
                valueColor: Telemetry.boardNetworkConnected ? Theme.normal : Theme.warning
            }

            InfoRow {
                width: parent.width
                label: qsTr("Mạng màn hình (MH)")
                value: Telemetry.panelNetworkConnected ? qsTr("Đang kết nối") : qsTr("Mất kết nối")
                valueColor: Telemetry.panelNetworkConnected ? Theme.normal : Theme.danger
            }

            InfoRow {
                width: parent.width
                label: qsTr("Cảnh báo đang hoạt động")
                value: String(Telemetry.alarmCount)
                valueColor: Telemetry.alarmCount === 0 ? Theme.normal : Theme.danger
            }

            InfoRow {
                width: parent.width
                label: qsTr("Nguồn dữ liệu")
                value: Telemetry.simulated ? qsTr("Mô phỏng nội bộ") : qsTr("Phần cứng")
                valueColor: Telemetry.simulated ? Theme.warning : Theme.normal
            }

            Item { width: 1; height: 10 }

            InfoRow {
                width: parent.width
                label: qsTr("Ứng dụng")
                value: Qt.application.name + " " + Qt.application.version
            }

            InfoRow {
                width: parent.width
                label: qsTr("Qt / nền tảng")
                value: Qt.platform.os
            }

            InfoRow {
                width: parent.width
                label: qsTr("Bản build")
                value: AppMode.buildName
            }

            InfoRow {
                width: parent.width
                label: qsTr("Tham số khởi chạy")
                value: AppMode.commandLine
            }

            InfoRow {
                width: parent.width
                label: qsTr("Cửa sổ")
                value: Window.window
                       ? Window.window.width + " x " + Window.window.height
                       : "-"
            }

            InfoRow {
                width: parent.width
                label: qsTr("Lệnh nguồn hệ thống")
                value: AppMode.systemPowerAllowed ? qsTr("Được phép") : qsTr("Bị vô hiệu")
                valueColor: AppMode.systemPowerAllowed ? Theme.danger : Theme.normal
            }

            InfoRow {
                width: parent.width
                label: qsTr("Phiên kỹ thuật")
                value: Maintenance.authenticated
                       ? qsTr("Còn %1 giây").arg(Maintenance.sessionSecondsRemaining)
                       : qsTr("Đã đóng")
                valueColor: Maintenance.authenticated ? Theme.accent : Theme.textSecondary
            }
        }
    }

    // -------------------------------------------------------------- log card
    Panel {
        id: logPanel
        x: statusPanel.x + statusPanel.width + root.gap
        y: statusPanel.y
        width: root.width - x - root.gap
        height: statusPanel.height
        title: qsTr("LOG GẦN NHẤT")
        trailingText: qsTr("%1 dòng").arg(root.logLines.length)

        ListView {
            anchors.fill: parent
            clip: true
            model: root.logLines
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds

            delegate: Text {
                required property string modelData

                width: ListView.view.width
                text: modelData
                color: modelData.indexOf(" WARN ") >= 0 || modelData.indexOf(" ERROR ") >= 0
                       ? Theme.warning
                       : Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.family: "Consolas"
                wrapMode: Text.Wrap
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        text: qsTr("Menu bảo trì chỉ quản lý HMI. Contactor, động cơ, BMS và các mạch an toàn do bộ điều khiển trung tâm xử lý.")
        color: Theme.alpha(Theme.textSecondary, 0.55)
        font.pixelSize: Theme.fontNano
    }

    // Any touch counts as technician activity. Declining the press lets it
    // reach the control underneath.
    MouseArea {
        anchors.fill: parent
        propagateComposedEvents: true
        onPressed: (mouse) => {
            root.activity()
            mouse.accepted = false
        }
    }
}
