import QtQuick
import EBoatHMI

/*!
    Bottom nav — phong cách kính hiện đại EV Cockpit (pill phát sáng + icon Duotone active).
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
        width: Math.min(parent.width - 8, content.width + 30)
        height: Math.min(parent.height - 10, content.height + 18)
        radius: 12
        border.width: root.selected ? 1 : 0
        border.color: Theme.alpha(Theme.cyan, 0.34)
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: root.selected
                       ? Theme.alpha(Theme.cyan, 0.22)
                       : (touch.pressed ? Theme.alpha(Theme.cyan, 0.09) : "transparent")
            }
            GradientStop {
                position: 1.0
                color: root.selected
                       ? Theme.alpha(Theme.cyan, 0.07)
                       : (touch.pressed ? Theme.alpha(Theme.cyan, 0.04) : "transparent")
            }
        }
    }

    Row {
        id: content
        spacing: 8
        anchors.centerIn: parent

        HmiIcon {
            name: root.iconName
            tint: root.selected ? Theme.cyan : Theme.navIdle
            active: root.selected
            width: 23
            height: 23
            strokeWidth: root.selected ? 1.85 : 1.65
            anchors.verticalCenter: parent.verticalCenter

            Behavior on tint {
                ColorAnimation { duration: Theme.animFast }
            }
        }

        Text {
            text: root.text
            color: root.selected ? "#E8FCFF" : Theme.navIdle
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: root.selected ? Font.DemiBold : Font.Medium
            font.bold: false
            font.letterSpacing: 0.4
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
        anchors.bottomMargin: 4
        width: root.selected ? Math.max(32, content.width * 0.72) : 0
        opacity: root.selected ? 0.95 : 0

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
