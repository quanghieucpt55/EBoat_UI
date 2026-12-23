import QtQuick
import EBoatHMI

/*!
    Dải cảnh báo gọn, nổi bật. Không đụng interlock — chỉ hiển thị.
    Khi active, contentStack trong Main.qml neo dưới banner nên thuyền
    được thu lại (HomePage.compactScale) thay vì bị cắt.
*/
Item {
    id: root

    property var alarms: []
    readonly property bool active: alarms.length > 0
    signal tapped()

    height: active ? 34 : 0
    visible: active
    opacity: active ? 1 : 0

    // Không animate chiều cao — tránh resize WebEngine/layout liên tục

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: Qt.rgba(0.42, 0.05, 0.07, 0.94)
        border.width: 1
        border.color: Theme.alpha(Theme.danger, 0.55)
        clip: true

        Rectangle {
            width: 3
            radius: 1.5
            color: Theme.danger
            anchors.left: parent.left
            anchors.leftMargin: 1
            anchors.top: parent.top
            anchors.topMargin: 4
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
        }
    }

    HmiIcon {
        id: bannerIcon
        name: "warning"
        tint: Theme.danger
        width: 15
        height: 15
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: tag
        text: qsTr("CẢNH BÁO")
        color: Theme.danger
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 1.2
        font.family: Theme.fontFamily
        anchors.left: bannerIcon.right
        anchors.leftMargin: 7
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        text: root.alarms.join("   \u2022   ")
        color: Theme.textPrimary
        font.pixelSize: 13
        font.family: Theme.fontFamily
        font.bold: true
        elide: Text.ElideRight
        anchors.left: tag.right
        anchors.leftMargin: 10
        anchors.right: counter.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: counter
        text: root.alarms.length + " " + qsTr("cảnh báo")
        color: Theme.alpha(Theme.textPrimary, 0.65)
        font.pixelSize: 11
        font.family: Theme.fontFamily
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.tapped()

        Rectangle {
            anchors.fill: parent
            color: "white"
            opacity: parent.pressed ? 0.06 : 0
            radius: 8
        }
    }
}
