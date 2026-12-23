pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import EBoatHMI

/*!
    Giao diện Fallback khi Qt WebEngine chưa được cài đặt hoặc bị tắt bằng CMake option.
    Hướng dẫn chi tiết cách cài đặt cho kỹ sư/người vận hành.
*/
Item {
    id: root

    signal returnHomeRequested()

    Rectangle {
        anchors.fill: parent
        color: Theme.background

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#091724" }
            GradientStop { position: 1.0; color: "#050B12" }
        }
    }

    Rectangle {
        width: Math.min(parent.width - 40, 560)
        height: 380
        anchors.centerIn: parent
        color: Theme.surface
        radius: Theme.radiusMed
        border.width: 1
        border.color: Theme.borderSubtle

        Column {
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 16

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                HmiIcon {
                    name: "youtube"
                    tint: Theme.warning
                    width: 36
                    height: 36
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: qsTr("YOUTUBE / GIẢI TRÍ")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.borderSubtle
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Module Qt WebEngine chưa được kích hoạt hoặc chưa được cài đặt trên hệ thống này.")
                color: Theme.warning
                font.pixelSize: Theme.fontBody
                font.bold: true
            }

            Rectangle {
                width: parent.width
                height: 150
                radius: Theme.radiusSmall
                color: Theme.surfaceRaised
                border.width: 1
                border.color: Theme.borderSubtle

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    Text {
                        text: qsTr("Hướng dẫn bổ sung Qt WebEngine:")
                        color: Theme.cyan
                        font.pixelSize: Theme.fontLabel
                        font.bold: true
                    }

                    Text {
                        text: qsTr("1. Chạy Qt Maintenance Tool tại C:\\Qt\\MaintenanceTool.exe")
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                    }

                    Text {
                        text: qsTr("2. Chọn phiên bản Qt 6.11.2 -> Chọn gói \"Qt WebEngine\"")
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                    }

                    Text {
                        text: qsTr("3. Biên dịch lại dự án với tùy chọn: -DEBOATHMI_ENABLE_WEBENGINE=ON")
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                    }

                    Text {
                        text: qsTr("4. Khởi động lại ứng dụng EBoatHMI.")
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                    }
                }
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("QUAY LẠI TRANG CHỦ")
                onClicked: root.returnHomeRequested()

                background: Rectangle {
                    implicitWidth: 200
                    implicitHeight: 40
                    radius: Theme.radiusSmall
                    color: parent.pressed ? Theme.panelAlt : Theme.surfaceRaised
                    border.width: 1
                    border.color: Theme.cyan
                }

                contentItem: Text {
                    text: parent.text
                    color: Theme.cyan
                    font.pixelSize: Theme.fontLabel
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
