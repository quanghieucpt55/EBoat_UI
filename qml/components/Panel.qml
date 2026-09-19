import QtQuick
import EBoatHMI

/*!
    Framed surface with an optional caption, used as the base of every card.
*/
Rectangle {
    id: root

    property string title: ""
    property string trailingText: ""
    property color trailingColor: Theme.textSecondary
    default property alias content: contentArea.data

    readonly property int contentMargin: 10
    readonly property int headerHeight: title.length > 0 ? 30 : 0

    color: Theme.panel
    radius: Theme.radius
    border.color: Theme.border
    border.width: 1

    Text {
        id: header
        visible: root.title.length > 0
        text: root.title
        color: Theme.textSecondary
        font.pixelSize: Theme.fontLabel
        font.letterSpacing: 1.2
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.topMargin: 8
    }

    Text {
        visible: root.trailingText.length > 0
        text: root.trailingText
        color: root.trailingColor
        font.pixelSize: Theme.fontLabel
        font.bold: true
        anchors.right: parent.right
        anchors.verticalCenter: header.verticalCenter
        anchors.rightMargin: 14
    }

    Item {
        id: contentArea
        anchors.fill: parent
        anchors.margins: root.contentMargin
        anchors.topMargin: root.contentMargin + root.headerHeight
    }
}
