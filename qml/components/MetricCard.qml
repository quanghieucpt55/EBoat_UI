import QtQuick
import EBoatHMI

/*!
    One numeric reading with a caption, a unit and an optional bar that shows
    the value relative to its expected range.
*/
Panel {
    id: root

    property string caption: ""
    property string value: "--"
    property string unit: ""
    property color valueColor: Theme.textPrimary
    // Set to a value in [0, 1] to show the bar; negative hides it.
    property real fraction: -1
    property color barColor: Theme.accent
    property string iconName: ""
    property color iconTint: Theme.accent

    HmiIcon {
        id: cardIcon
        name: root.iconName
        tint: root.iconTint
        width: 20
        height: 20
        opacity: 0.9
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: -2
    }

    Text {
        id: captionText
        text: root.caption
        color: Theme.textSecondary
        font.pixelSize: Theme.fontMicro
        font.letterSpacing: 1.1
        elide: Text.ElideRight
        anchors.left: parent.left
        anchors.right: cardIcon.left
        anchors.rightMargin: 6
        anchors.top: parent.top
    }

    Row {
        spacing: 6
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: captionText.bottom
        anchors.topMargin: 2

        Text {
            text: root.value
            color: root.valueColor
            font.pixelSize: Theme.fontDisplay
            font.bold: true
        }

        Text {
            text: root.unit
            color: Theme.textSecondary
            font.pixelSize: Theme.fontLabel
            elide: Text.ElideRight
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
        }
    }

    Rectangle {
        visible: root.fraction >= 0
        height: 6
        radius: 3
        color: Theme.panelAlt
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        Rectangle {
            height: parent.height
            radius: parent.radius
            width: Math.max(4, parent.width * Math.min(1, Math.max(0, root.fraction)))
            color: root.barColor
        }
    }
}
