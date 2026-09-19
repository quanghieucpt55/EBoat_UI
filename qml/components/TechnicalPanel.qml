import QtQuick
import EBoatHMI

/*!
    Muted surface panel used for data-dense secondary information areas.
    Uses surface colour + borderSubtle border + radiusMed corners.

    No drop shadow — depth comes from the colour delta vs page background.

    Properties:
      title          — optional section header (SectionLabel above content)
      contentPadding — uniform padding around the content area (default 12)

    Default property:
      content → children placed inside the inner content Item
*/
Rectangle {
    id: root

    property string title:          ""
    property int    contentPadding: 12
    default property alias content: contentArea.data

    color:        Theme.surface
    radius:       Theme.radiusMed
    border.width: 1
    border.color: Theme.borderSubtle

    SectionLabel {
        id: titleLabel
        visible:            root.title.length > 0
        text:               root.title
        anchors.left:       parent.left
        anchors.top:        parent.top
        anchors.leftMargin: root.contentPadding
        anchors.topMargin:  root.contentPadding
    }

    Item {
        id: contentArea
        anchors {
            left:   parent.left
            right:  parent.right
            bottom: parent.bottom
            top:    root.title.length > 0 ? titleLabel.bottom : parent.top
            leftMargin:   root.contentPadding
            rightMargin:  root.contentPadding
            bottomMargin: root.contentPadding
            topMargin:    root.title.length > 0 ? 6 : root.contentPadding
        }
    }
}
