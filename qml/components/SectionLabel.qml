import QtQuick
import EBoatHMI

/*!
    Small section header — uppercase, spaced letters, textSecondary colour.
    Drop it directly above a group of related controls.

    Properties:
      text        — the label text (will be rendered ALL CAPS)
      labelColor  — optional colour override (default: Theme.textSecondary)
*/
Text {
    id: root

    property color labelColor: Theme.textSecondary

    color: labelColor
    font.pixelSize: Theme.fontNano
    font.letterSpacing: 1.6
    font.capitalization: Font.AllUppercase
}
