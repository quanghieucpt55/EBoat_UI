import QtQuick
import EBoatHMI

/*!
    Bottom bar entry. Unselected entries carry no frame at all; the selected
    one gets a soft glow plate and a bright underline. The touch target stays
    at the full button size regardless of the lighter visuals.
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
        anchors.fill: parent
        radius: 10
        color: Theme.alpha(Theme.accent, root.selected ? 0.12 : (touch.pressed ? 0.07 : 0.0))

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    Row {
        id: content
        spacing: 9
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -3

        HmiIcon {
            name: root.iconName
            tint: root.selected ? Theme.accent : Theme.textSecondary
            width: 21
            height: 21
            anchors.verticalCenter: parent.verticalCenter

            Behavior on tint {
                ColorAnimation { duration: Theme.animFast }
            }
        }

        Text {
            text: root.text
            color: root.selected ? Theme.accent : Theme.textSecondary
            font.pixelSize: Theme.fontMicro
            font.bold: root.selected
            font.letterSpacing: 1.1
            anchors.verticalCenter: parent.verticalCenter

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }
    }

    Rectangle {
        height: 3
        radius: 1.5
        color: Theme.accent
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 7
        width: root.selected ? content.width : 0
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
