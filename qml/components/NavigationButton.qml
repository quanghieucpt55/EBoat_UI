import QtQuick
import EBoatHMI

/*!
    Bottom nav — chữ 14–15 / icon 20–22; chiều cao thanh & độ rộng 6 mục giữ nguyên.
*/
Item {
    id: root

    property string text: ""
    property string iconName: ""
    property bool selected: false
    signal clicked()

    implicitHeight: Theme.navButtonHeight

    Rectangle {
        id: plate
        anchors.centerIn: parent
        width: Math.min(parent.width - 8, content.width + 28)
        height: Math.min(parent.height - 8, content.height + 16)
        radius: 8
        color: root.selected
               ? Theme.alpha(Theme.cyan, 0.14)
               : (touch.pressed ? Theme.alpha(Theme.cyan, 0.07) : "transparent")

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    Row {
        id: content
        spacing: 7
        anchors.centerIn: parent

        HmiIcon {
            name: root.iconName
            tint: root.selected ? Theme.cyan : Theme.navIdle
            width: 24
            height: 24
            strokeWidth: 2.1
            anchors.verticalCenter: parent.verticalCenter

            Behavior on tint {
                ColorAnimation { duration: Theme.animFast }
            }
        }

        Text {
            text: root.text
            color: root.selected ? Theme.cyan : Theme.navIdle
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.Medium
            font.bold: false
            font.letterSpacing: 0.3
            anchors.verticalCenter: parent.verticalCenter

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }
    }

    Rectangle {
        height: 3
        radius: 1.5
        color: Theme.cyan
        anchors.horizontalCenter: content.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        width: root.selected ? Math.max(28, content.width) : 0
        opacity: root.selected ? 1 : 0

        Behavior on width {
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    MouseArea {
        id: touch
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
