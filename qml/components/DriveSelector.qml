pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Range selector in the style of an electric car cluster: three positions on
    a short gate, the engaged one lifting and brightening while the other two
    stay dim, and a marker that slides along the gate.

    The letters are placed by baseline rather than by centre, so the engaged
    position can grow without shifting off the baseline it shares with the
    temperature readouts on either side of it.
*/
Item {
    id: root

    property string mode: "N"
    // Screen line the letters sit on, measured from the top of this item.
    property real baselineY: height * 0.62

    readonly property var positions: ["R", "N", "D"]
    readonly property int slotWidth: 44
    readonly property int slotSpacing: 30
    readonly property real gateWidth: positions.length * slotWidth
                                      + (positions.length - 1) * slotSpacing
    readonly property int engagedIndex: Math.max(0, positions.indexOf(mode))

    implicitWidth: gateWidth + 24
    implicitHeight: 44

    function colorFor(position) {
        if (position === "D")
            return Theme.normal
        if (position === "R")
            return Theme.warning
        return Theme.accent
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.slotSpacing

        Repeater {
            model: root.positions

            Item {
                id: slot

                required property string modelData

                readonly property bool engaged: slot.modelData === root.mode
                readonly property color tone: root.colorFor(slot.modelData)

                width: root.slotWidth
                height: root.height

                Rectangle {
                    anchors.centerIn: letter
                    width: 46
                    height: 42
                    radius: 10
                    color: Theme.alpha(slot.tone, slot.engaged ? 0.15 : 0.0)

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }

                Text {
                    id: letter

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.baselineY - baselineOffset
                    text: slot.modelData
                    color: slot.engaged ? slot.tone : Theme.alpha(Theme.textSecondary, 0.55)
                    font.pixelSize: slot.engaged ? 32 : 22
                    font.bold: true

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Behavior on font.pixelSize {
                        NumberAnimation {
                            duration: Theme.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: rail
        height: 1
        width: root.gateWidth + 20
        x: (root.width - width) / 2
        y: root.baselineY + 11
        color: Theme.alpha(Theme.textSecondary, 0.35)
    }

    Rectangle {
        width: 26
        height: 3
        radius: 1.5
        color: root.colorFor(root.mode)
        y: rail.y - 1
        x: (root.width - root.gateWidth) / 2
           + root.engagedIndex * (root.slotWidth + root.slotSpacing)
           + (root.slotWidth - width) / 2

        Behavior on x {
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }
}
