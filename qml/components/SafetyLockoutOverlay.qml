pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import EBoatHMI

/*!
    Lớp phủ an toàn khi phương tiện đang vận hành (Automotive Video Lockout).
    Tự động kích hoạt khi tốc độ > 0 hoặc số không ở N.
    Ngăn mọi tương tác chạm/tìm kiếm/chuyển video khi đang di chuyển.
*/
Item {
    id: root

    // Điều kiện khóa video — tách thành property riêng biệt để dễ thay đổi cấu hình
    property bool locked: Telemetry.speedKmh > 0.5 || Telemetry.gearMode !== "N"

    signal switchToNavRequested()

    visible: locked
    anchors.fill: parent
    z: 20

    // Chặn toàn bộ thao tác chạm/click xuống web view phía dưới
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onClicked: {}
    }

    // Nền tối mờ hiệu ứng frosted glass
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.90)

        // Gradient tạo chiều sâu
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha("#050B12", 0.94) }
            GradientStop { position: 1.0; color: Theme.alpha("#091724", 0.92) }
        }
    }

    // Card thông báo trung tâm
    Rectangle {
        id: card
        width: Math.min(parent.width - 48, 480)
        height: 270
        anchors.centerIn: parent
        color: Theme.surfaceRaised
        radius: Theme.radiusMed
        border.width: 1
        border.color: Theme.alpha(Theme.warning, 0.45)

        Column {
            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 14

            // Icon cảnh báo + tiêu đề
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10

                HmiIcon {
                    name: "lock"
                    tint: Theme.warning
                    width: 28
                    height: 28
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: qsTr("KHÓA AN TOÀN VẬN HÀNH")
                    color: Theme.warning
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    font.letterSpacing: 1.2
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Thông báo bắt buộc theo yêu cầu kỹ thuật
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("Nội dung video chỉ khả dụng khi phương tiện dừng")
                color: Theme.textPrimary
                font.pixelSize: Theme.fontBody
                font.bold: true
                lineHeight: 1.3
            }

            // Chi tiết trạng thái cano
            Rectangle {
                width: parent.width
                height: 48
                radius: Theme.radiusSmall
                color: Theme.alpha(Theme.surface, 0.70)
                border.width: 1
                border.color: Theme.borderSubtle

                Row {
                    anchors.centerIn: parent
                    spacing: 24

                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: qsTr("Tốc độ:")
                            color: Theme.textSecondary
                            font.pixelSize: Theme.fontLabel
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: Theme.displaySpeed(Telemetry.speedKmh).toFixed(1) + " " + Theme.speedUnitShort()
                            color: Telemetry.speedKmh > 0.5 ? Theme.warning : Theme.green
                            font.pixelSize: Theme.fontLabel
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 20
                        color: Theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: qsTr("Cần số:")
                            color: Theme.textSecondary
                            font.pixelSize: Theme.fontLabel
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: Telemetry.gearMode === "N" ? qsTr("N (Mo)") : (Telemetry.gearMode === "D" ? qsTr("D (Tiến)") : qsTr("R (Lùi)"))
                            color: Telemetry.gearMode === "N" ? Theme.green : Theme.warning
                            font.pixelSize: Theme.fontLabel
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("Vui lòng trả cần số về vị trí N và dừng hẳn tàu để tiếp tục tương tác.")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
            }
        }
    }
}
