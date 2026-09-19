pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Five drive and pack figures on one horizontal band below the vessel.

    Grouping comes from a single very faint plate and hairline separators, not
    from five cards or five progress bars. Every column uses the same value
    font size, so the five numbers share a baseline by construction rather than
    by hand placed offsets.
*/
Item {
    id: root

    property real rpm: 0
    property real powerKw: 0
    property real rangeKm: 0
    property real voltage: 0
    property real current: 0

    implicitHeight: 88

    readonly property int columnCount: 5
    readonly property real cellWidth: width / columnCount

    readonly property int labelY: 11
    readonly property int valueY: 29
    readonly property int valueSize: 29

    readonly property bool charging: current < 0

    component Cell: Item {
        id: cell

        property string label: ""
        property string value: ""
        property string unit: ""
        property string note: ""
        property color tone: Theme.accent

        height: root.height

        Text {
            y: root.labelY
            anchors.horizontalCenter: parent.horizontalCenter
            text: cell.label
            color: Theme.textSecondary
            font.pixelSize: Theme.fontNano
            font.letterSpacing: 1.4
        }

        Row {
            y: root.valueY
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Text {
                id: cellValue
                text: cell.value
                color: cell.tone
                font.pixelSize: root.valueSize
                font.bold: true

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            Text {
                text: cell.unit
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMicro
                anchors.baseline: cellValue.baseline
            }
        }

        Text {
            y: root.valueY + 40
            visible: cell.note.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: cell.note
            color: Theme.textSecondary
            font.pixelSize: 10
            font.letterSpacing: 1.8
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Theme.alpha(Theme.textSecondary, 0.045)
    }

    Repeater {
        model: root.columnCount - 1

        Rectangle {
            required property int index

            width: 1
            height: 52
            x: Math.round(root.cellWidth * (index + 1))
            y: 18
            color: Theme.alpha(Theme.textSecondary, 0.20)
        }
    }

    Cell {
        x: 0
        width: root.cellWidth
        label: qsTr("VÒNG TUA")
        value: root.rpm.toFixed(0)
        unit: "rpm"
        tone: Theme.accent
    }

    Cell {
        x: root.cellWidth
        width: root.cellWidth
        label: qsTr("CÔNG SUẤT")
        value: root.powerKw.toFixed(1)
        unit: "kW"
        tone: Theme.accent
    }

    Cell {
        x: root.cellWidth * 2
        width: root.cellWidth
        label: qsTr("TẦM HOẠT ĐỘNG")
        value: root.rangeKm.toFixed(1)
        unit: "km"
        // The only threshold the monitoring page defines for this figure.
        tone: root.rangeKm < 5 ? Theme.warning : Theme.normal
    }

    Cell {
        x: root.cellWidth * 3
        width: root.cellWidth
        label: qsTr("ĐIỆN ÁP PIN")
        value: root.voltage.toFixed(1)
        unit: "V"
        tone: Theme.normal
    }

    Cell {
        x: root.cellWidth * 4
        width: root.cellWidth
        label: qsTr("DÒNG PIN")
        value: Math.abs(root.current).toFixed(0)
        unit: "A"
        note: root.charging ? qsTr("NẠP") : qsTr("XẢ")
        tone: Theme.normal
    }
}
