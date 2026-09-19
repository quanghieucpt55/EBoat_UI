import QtQuick
import EBoatHMI

/*!
    Compact numeric readout — no card background, no border.

    Layout:
      label  (fontNano, textSecondary, ALL CAPS)
      value  unit  — share the same bottom baseline

    Properties:
      label     — caption string
      value     — value string (e.g. "84.0")
      unit      — unit string  (e.g. "%" or "km/h")
      accent    — colour for the value text (default: textPrimary)
      valueSize — font pixel size for the value (default: 28)
*/
Item {
    id: root

    property string label:     ""
    property string value:     "--"
    property string unit:      ""
    property color  accent:    Theme.textPrimary
    property int    valueSize: 28

    implicitWidth:  valueRow.implicitWidth
    implicitHeight: labelText.implicitHeight + 3 + valueRow.implicitHeight

    Text {
        id: labelText
        text:                root.label
        color:               Theme.textSecondary
        font.pixelSize:      Theme.fontNano
        font.letterSpacing:  1.3
        font.capitalization: Font.AllUppercase
        anchors.left: parent.left
        anchors.top:  parent.top
    }

    Row {
        id: valueRow
        anchors.left: parent.left
        anchors.top:  labelText.bottom
        anchors.topMargin: 3
        spacing: 4

        Text {
            id:             valueText
            text:           root.value
            color:          root.accent
            font.pixelSize: root.valueSize
            font.bold:      true
        }

        Text {
            text:           root.unit
            color:          Theme.textSecondary
            font.pixelSize: Theme.fontNano
            // Align unit baseline to value baseline
            anchors.bottom:       valueText.bottom
            anchors.bottomMargin: 5
        }
    }
}
