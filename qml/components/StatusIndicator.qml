import QtQuick
import EBoatHMI

/*!
    Compact link/alarm indicator for the top status bar: a coloured dot, the
    name of the subsystem and its current state.
*/
Row {
    id: root

    property string label: ""
    property string valueText: ""
    property string iconName: ""
    // "normal" | "warning" | "danger"
    property string level: "normal"

    spacing: 7

    HmiIcon {
        name: root.iconName
        tint: Theme.levelColor(root.level)
        width: 22
        height: 22
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.textSecondary
        font.pixelSize: Theme.fontLabel
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.valueText
        color: Theme.levelColor(root.level)
        font.pixelSize: Theme.fontLabel
        font.bold: true
    }
}
