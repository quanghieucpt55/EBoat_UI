import QtQuick
import EBoatHMI

/*!
    8 × 8 px status indicator dot.

    Properties:
      level    — "ok" | "warn" | "err" | "off"
      animated — when true AND level === "err" the dot pulses
*/
Item {
    id: root

    property string level:    "ok"
    property bool   animated: false

    width:  8
    height: 8

    readonly property color dotColor: {
        switch (root.level) {
        case "ok":   return Theme.green
        case "warn": return Theme.amber
        case "err":  return Theme.red
        default:     return Theme.textSecondary
        }
    }

    Rectangle {
        id: dot
        anchors.fill: parent
        radius: width / 2
        color:  root.dotColor

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    SequentialAnimation {
        running: root.animated && root.level === "err"
        loops:   Animation.Infinite

        NumberAnimation {
            target:   dot
            property: "opacity"
            to:       0.15
            duration: 520
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target:   dot
            property: "opacity"
            to:       1.0
            duration: 520
            easing.type: Easing.InOutSine
        }
    }
}
