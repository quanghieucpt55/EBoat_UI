import QtQuick
import EBoatHMI

/*!
    1 px horizontal rule in borderSubtle colour.

    Properties:
      dividerOpacity — overall opacity (default 0.5)
*/
Rectangle {
    id: root

    property real dividerOpacity: 0.5

    height:  1
    color:   Theme.borderSubtle
    opacity: dividerOpacity
}
