pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Five-column telemetry band for the Energy page.

    Visual language is identical to TelemetryStrip on the Dashboard:
    same faint plate, hairline separators, shared value baseline, same
    label/value/unit hierarchy — just different data columns.
*/
Item {
    id: root

    property real voltage:        0   // batteryVoltage V
    property real current:        0   // batteryCurrent A
    property real powerKw:        0   // motorPowerKw kW
    property real motorTemp:      0   // motorTemperatureC °C
    property real controllerTemp: 0   // controllerTemperatureC °C

    implicitHeight: 88

    readonly property int columnCount: 5
    readonly property real cellWidth: width / columnCount

    readonly property int labelY:    11
    readonly property int valueY:    29
    readonly property int valueSize: 29

    function tempTone(v, warnAt, dangerAt) {
        if (v >= dangerAt)  return Theme.danger
        if (v >= warnAt)    return Theme.warning
        return Theme.textPrimary
    }

    // ── Shared cell component ──────────────────────────────────────────────
    component Cell: Item {
        id: cell
        property string label: ""
        property string value: ""
        property string unit: ""
        property string note: ""
        property color  tone: Theme.accent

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

    // ── Faint background plate ─────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Theme.alpha(Theme.textSecondary, 0.045)
    }

    // ── Column separators ──────────────────────────────────────────────────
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

    // ── Column 0: ĐIỆN ÁP ─────────────────────────────────────────────────
    Cell {
        x:     0
        width: root.cellWidth
        label: qsTr("ĐIỆN ÁP")
        value: root.voltage.toFixed(1)
        unit:  "V"
        tone:  Theme.normal
    }

    // ── Column 1: DÒNG PIN ────────────────────────────────────────────────
    // Convention: current < -0.5 → charging (green); current > 0.5 → discharge (cyan)
    Cell {
        x:     root.cellWidth
        width: root.cellWidth
        label: root.current < -0.5 ? qsTr("DÒNG NẠP")
             : root.current >  0.5 ? qsTr("DÒNG XẢ")
             :                       qsTr("DÒNG PIN")
        value: Math.abs(root.current).toFixed(1)
        unit:  "A"
        tone:  root.current < -0.5 ? Theme.normal
             : root.current >  0.5 ? Theme.accent
             :                       Theme.textPrimary
    }

    // ── Column 2: CÔNG SUẤT ───────────────────────────────────────────────
    Cell {
        x:     root.cellWidth * 2
        width: root.cellWidth
        label: qsTr("CÔNG SUẤT")
        value: root.powerKw.toFixed(1)
        unit:  "kW"
        tone:  Theme.accent
    }

    // ── Column 3: NHIỆT ĐỘ ĐC ────────────────────────────────────────────
    Cell {
        x:     root.cellWidth * 3
        width: root.cellWidth
        label: qsTr("NHIỆT ĐỘ ĐC")
        value: root.motorTemp.toFixed(1)
        unit:  "\u00B0C"
        tone:  root.tempTone(root.motorTemp, 70, 80)
    }

    // ── Column 4: NHIỆT ĐỘ BĐK ───────────────────────────────────────────
    Cell {
        x:     root.cellWidth * 4
        width: root.cellWidth
        label: qsTr("NHIỆT ĐỘ BĐK")
        value: root.controllerTemp.toFixed(1)
        unit:  "\u00B0C"
        tone:  root.tempTone(root.controllerTemp, 65, 75)
    }
}
