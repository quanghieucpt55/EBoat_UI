import QtQuick
import EBoatHMI

/*!
    Right-hand cluster for the Energy page.

    Mirrors EnergyCluster's language (label above arc, big number centred,
    secondary info below) but shows remaining range instead of SOC.

    Max-range reference (30 km) is used only as a visual scale for the arc.
    It is NOT a hard limit; when rangeKm > maxRange the arc simply stays full.
*/
Item {
    id: root

    property real rangeKm:  0
    property real voltage:  0
    property int  ringSize: 240

    readonly property real maxRange: 30.0   // visual reference only

    readonly property color rangeColor:
        rangeKm < 5  ? Theme.danger  :
        rangeKm < 10 ? Theme.warning :
                       Theme.accent

    property real shownRange: rangeKm
    Behavior on shownRange {
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    implicitHeight: voltLabel.y + voltLabel.height + 4

    // ── Label ──────────────────────────────────────────────────────────────
    Text {
        anchors.horizontalCenter: ring.horizontalCenter
        y: 0
        text: qsTr("TẦM HOẠT ĐỘNG")
        color: Theme.textSecondary
        font.pixelSize: Theme.fontNano
        font.letterSpacing: 3
    }

    // ── Arc ────────────────────────────────────────────────────────────────
    ArcGauge {
        id: ring
        width:  root.ringSize
        height: root.ringSize
        x: (root.width - width) / 2
        y: 24
        value:     Math.min(root.shownRange, root.maxRange)
        to:        root.maxRange
        thickness: 15
        tickCount: 6
        // Same start angle as SpeedCluster so both arcs feel paired
        startAngleDeg: 135
        progressColor: root.rangeColor

        Behavior on progressColor {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    // ── Central readout ────────────────────────────────────────────────────
    Column {
        anchors.centerIn: ring
        spacing: -6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.shownRange.toFixed(1)
            color: root.rangeColor
            font.pixelSize: Math.round(root.ringSize * 0.26)
            font.bold: true

            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("km")
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMicro
            font.letterSpacing: 3
        }
    }

    // ── Voltage as secondary info below the arc ────────────────────────────
    Column {
        id: voltLabel
        anchors.horizontalCenter: ring.horizontalCenter
        y: ring.y + ring.height + 12
        spacing: 2

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Text {
                id: voltValue
                text: root.voltage.toFixed(1)
                color: Theme.textPrimary
                font.pixelSize: 18
                font.bold: true
            }
            Text {
                text: qsTr("V")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMicro
                anchors.baseline: voltValue.baseline
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("ĐIỆN ÁP PIN")
            color: Theme.textSecondary
            font.pixelSize: Theme.fontNano
            font.letterSpacing: 1.8
        }
    }
}
