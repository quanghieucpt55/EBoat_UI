import QtQuick
import EBoatHMI

/*!
    Left hand cluster: nothing but the speed arc and the largest number on
    screen. Revolutions and power used to sit underneath; they now live in the
    shared telemetry strip so this side of the page carries a single idea.
*/
Item {
    id: root

    property real speedKmh: 0
    property real maxSpeedKmh: 30
    property real maxSpeed: Theme.displaySpeedMax(maxSpeedKmh)

    property int ringSize: 240

    // Smoothed copy so the big readout counts instead of jumping.
    property real shownSpeed: Theme.displaySpeed(speedKmh)

    Behavior on shownSpeed {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    implicitHeight: ring.y + ring.height

    Text {
        anchors.horizontalCenter: ring.horizontalCenter
        y: 0
        text: qsTr("TỐC ĐỘ")
        color: Theme.textSecondary
        font.pixelSize: Theme.fontNano
        font.letterSpacing: 3
    }

    ArcGauge {
        id: ring
        width: root.ringSize
        height: root.ringSize
        x: (root.width - width) / 2
        y: 24
        value: root.shownSpeed
        to: root.maxSpeed
        thickness: 15
        tickCount: 7
        progressColor: Theme.accent
    }

    Column {
        anchors.centerIn: ring
        spacing: -10

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.shownSpeed.toFixed(1)
            color: Theme.textPrimary
            font.pixelSize: Math.round(root.ringSize * 0.36)
            font.bold: true
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Theme.speedUnitShort()
            color: Theme.textSecondary
            font.pixelSize: Theme.fontLabel
            font.letterSpacing: 3
        }
    }
}
