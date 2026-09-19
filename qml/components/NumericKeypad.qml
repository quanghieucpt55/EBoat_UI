pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Touch keypad for PIN entry. Every key is at least 56 px on both axes so
    it stays reliable with a gloved finger on the panel.
*/
Item {
    id: root

    property bool acceptEnabled: false

    signal digitPressed(string digit)
    signal backspacePressed()
    signal accepted()

    readonly property int keyWidth: 78
    readonly property int keyHeight: 58
    readonly property int gap: 8

    implicitWidth: 3 * keyWidth + 2 * gap
    implicitHeight: 4 * keyHeight + 3 * gap

    component Key: Item {
        id: key

        property string label: ""
        property string iconName: ""
        property color tint: Theme.textPrimary
        property bool keyEnabled: true

        signal activated()

        width: root.keyWidth
        height: root.keyHeight

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: key.keyEnabled
                   ? Theme.alpha(Theme.textSecondary, press.pressed ? 0.26 : 0.10)
                   : Theme.alpha(Theme.textSecondary, 0.04)
            border.width: 1
            border.color: key.keyEnabled ? Theme.alpha(Theme.textSecondary, 0.22)
                                         : "transparent"

            Behavior on color {
                ColorAnimation { duration: 90 }
            }
        }

        Text {
            visible: key.label.length > 0
            anchors.centerIn: parent
            text: key.label
            color: key.keyEnabled ? key.tint : Theme.alpha(Theme.textSecondary, 0.4)
            font.pixelSize: Theme.fontTitle
            font.bold: true
        }

        HmiIcon {
            visible: key.iconName.length > 0
            anchors.centerIn: parent
            name: key.iconName
            tint: key.keyEnabled ? key.tint : Theme.alpha(Theme.textSecondary, 0.4)
            width: 24
            height: 24
        }

        MouseArea {
            id: press
            anchors.fill: parent
            enabled: key.keyEnabled
            onClicked: key.activated()
        }
    }

    Grid {
        anchors.fill: parent
        columns: 3
        rowSpacing: root.gap
        columnSpacing: root.gap

        Repeater {
            model: ["1", "2", "3", "4", "5", "6", "7", "8", "9"]

            Key {
                required property string modelData
                label: modelData
                onActivated: root.digitPressed(modelData)
            }
        }

        Key {
            iconName: "backspace"
            tint: Theme.textSecondary
            onActivated: root.backspacePressed()
        }

        Key {
            label: "0"
            onActivated: root.digitPressed("0")
        }

        Key {
            iconName: "check"
            tint: Theme.normal
            keyEnabled: root.acceptEnabled
            onActivated: root.accepted()
        }
    }
}
