pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Operating page laid out as a digital cockpit rather than a card grid.

    Four horizontal bands, top to bottom: the compass chip, the vessel flanked
    by the speed and energy arcs, one telemetry strip carrying the five drive
    and pack figures, and a closing row with the two temperatures on the
    outside and the range selector in the middle.

    Attention order: vessel, speed, state of charge, telemetry strip, range
    selector, temperatures.
*/
Item {
    id: root

    signal openMapRequested()

    readonly property int edge: 16
    readonly property int sideWidth: 272

    // The hero stage reaches into the gap between the two arcs. That space is
    // free now that the readouts which used to sit under them have moved into
    // the strip, and it buys the vessel about 30 px of width.
    readonly property int stageX: edge + sideWidth
    readonly property int stageWidth: width - 2 * stageX
    readonly property int rightX: width - edge - sideWidth

    // Laid out from the bottom up so the gap to the navigation bar is fixed.
    readonly property int bottomRowHeight: 44
    readonly property int bottomRowY: height - 18 - bottomRowHeight
    readonly property int stripHeight: 88
    readonly property int stripY: bottomRowY - 14 - stripHeight
    readonly property int stageY: 44
    readonly property int stageHeight: stripY - 12 - stageY

    readonly property int ringSize: 240
    // Both arcs centred on the hull, so they read as a pair of wings around
    // the vessel instead of floating above it.
    readonly property int clusterY: Math.round(stageY + stageHeight / 2 - ringSize / 2 - 24)

    readonly property real maxSpeed: 30
    // Shared baseline for the temperatures and the range selector letters.
    readonly property int bottomBaseline: 30

    function tempTone(value, warnAt, dangerAt) {
        if (value >= dangerAt)
            return Theme.danger
        if (value >= warnAt)
            return Theme.warning
        return Theme.textSecondary
    }

    // Secondary readout: stays in the muted text colour until the value
    // approaches its limit, so it never competes with the arcs or the strip.
    component TempReadout: Item {
        id: readout

        property string label: ""
        property string iconName: ""
        property real value: 0
        property real warnAt: 70
        property real dangerAt: 80
        // Mirrored instances read value, label, icon from the right edge in.
        property bool mirrored: false

        readonly property color tone: root.tempTone(readout.value, readout.warnAt, readout.dangerAt)

        height: root.bottomRowHeight

        Row {
            spacing: 8
            layoutDirection: readout.mirrored ? Qt.RightToLeft : Qt.LeftToRight
            x: readout.mirrored ? readout.width - width : 0
            // Places the value text so its baseline lands on the row baseline.
            y: root.bottomBaseline - tempValue.baselineOffset

            HmiIcon {
                name: readout.iconName
                tint: readout.tone
                width: 17
                height: 17
                anchors.verticalCenter: tempValue.verticalCenter

                Behavior on tint {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            Text {
                text: readout.label
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.letterSpacing: 1.2
                anchors.baseline: tempValue.baseline
            }

            Text {
                id: tempValue
                text: readout.value.toFixed(1) + "\u00B0C"
                color: readout.tone
                font.pixelSize: 18
                font.bold: true

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }
        }
    }

    // Depth comes from a single soft vertical gradient instead of panel
    // borders.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.sidebarTop }
            GradientStop { position: 0.55; color: Theme.sidebarMid }
            GradientStop { position: 1.0; color: Theme.sidebarBottom }
        }
    }

    // ------------------------------------------------------- centre stage
    BoatHero {
        x: root.stageX
        y: root.stageY
        width: root.stageWidth
        height: root.stageHeight
        speedRatio: Telemetry.speedKmh / root.maxSpeed
        tint: Theme.accent
    }

    // Position summary. Full coordinates belong on the map page, here only
    // the heading and a way to get there. Heading is reported by the compass
    // because the vessel render has a fixed perspective and is never rotated.
    Rectangle {
        id: positionChip
        height: 32
        radius: 16
        anchors.horizontalCenter: parent.horizontalCenter
        y: 6
        width: positionRow.width + 28
        color: Theme.alpha(Theme.textSecondary, mapTouch.pressed ? 0.20 : 0.10)

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        Row {
            id: positionRow
            anchors.centerIn: parent
            spacing: 9

            // Turns red on a lost fix, so a stale heading is obvious without
            // having to read the status bar.
            HmiIcon {
                name: "compass"
                tint: Telemetry.gpsConnected ? Theme.accent : Theme.danger
                width: 19
                height: 19
                anchors.verticalCenter: parent.verticalCenter

                Behavior on tint {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            Text {
                text: Telemetry.headingDeg.toFixed(0) + "\u00B0 "
                      + ["B", "ĐB", "Đ", "ĐN", "N", "TN", "T", "TB"][Math.round(Telemetry.headingDeg / 45) % 8]
                color: Theme.textPrimary
                font.pixelSize: Theme.fontMicro
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                width: 1
                height: 16
                color: Theme.alpha(Theme.textSecondary, 0.4)
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: qsTr("BẢN ĐỒ")
                color: Theme.accent
                font.pixelSize: Theme.fontNano
                font.letterSpacing: 1.4
                anchors.verticalCenter: parent.verticalCenter
            }

            HmiIcon {
                name: "chevronRight"
                tint: Theme.accent
                width: 13
                height: 13
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: mapTouch
            anchors.fill: parent
            anchors.margins: -12
            onClicked: root.openMapRequested()
        }
    }

    // ----------------------------------------------------------- the arcs
    SpeedCluster {
        x: root.edge
        y: root.clusterY
        width: root.sideWidth
        height: root.ringSize + 24
        ringSize: root.ringSize
        speedKmh: Telemetry.speedKmh
        maxSpeedKmh: root.maxSpeed
    }

    EnergyCluster {
        x: root.rightX
        y: root.clusterY
        width: root.sideWidth
        height: root.ringSize + 72
        ringSize: root.ringSize
        soc: Telemetry.batterySoc
        current: Telemetry.batteryCurrent
    }

    // ------------------------------------------------------ telemetry strip
    TelemetryStrip {
        x: root.edge
        y: root.stripY
        width: root.width - 2 * root.edge
        height: root.stripHeight
        rpm: Telemetry.motorRpm
        powerKw: Telemetry.motorPowerKw
        rangeKm: Telemetry.remainingRangeKm
        voltage: Telemetry.batteryVoltage
        current: Telemetry.batteryCurrent
    }

    // ---------------------------------------------------------- bottom row
    TempReadout {
        x: root.edge
        y: root.bottomRowY
        width: root.sideWidth + 40
        label: qsTr("NHIỆT ĐỘ ĐỘNG CƠ")
        iconName: "thermometer"
        value: Telemetry.motorTemperatureC
        warnAt: 70
        dangerAt: 80
    }

    DriveSelector {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.bottomRowY
        width: 260
        height: root.bottomRowHeight
        baselineY: root.bottomBaseline
        mode: Telemetry.gearMode
    }

    TempReadout {
        x: root.width - root.edge - width
        y: root.bottomRowY
        width: root.sideWidth + 40
        mirrored: true
        label: qsTr("NHIỆT ĐỘ BỘ ĐIỀU KHIỂN")
        iconName: "chip"
        value: Telemetry.controllerTemperatureC
        warnAt: 65
        dangerAt: 75
    }
}
