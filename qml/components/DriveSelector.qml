pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    R/N/D — cần số kiểu cockpit: chữ nổi, nền pill khi chọn,
    đường baseline + gạch underline xanh dương.
    Khi mất CAN (confirmed=false) không tô số nào.
*/
Item {
    id: root

    property string mode: "N"
    /*! false = trạng thái không xác định (không tô R/N/D). */
    property bool confirmed: true
    /*! false = động cơ đang khóa/chưa sẵn sàng: số đang gài tô màu cảnh báo thay vì màu bình thường. */
    property bool motorReady: true

    // Giữ API cũ để không phá chỗ gọi (sidebar / dashboard)
    property bool segmented: false
    property real baselineY: height * 0.72
    property int frameRadius: 10
    property color frameBorder: Theme.alpha(Theme.cyan, 0.38)
    property color cellIdle: Theme.gearIdleFill

    readonly property color idleText: Theme.gearIdleText
    readonly property color activeText: Theme.gearActiveText
    readonly property color activeFill: root.motorReady ? Theme.gearActiveFill
                                                          : Theme.alpha(Theme.warning, 0.24)
    readonly property color activeUnderline: root.motorReady ? Theme.gearUnderline : Theme.warning

    readonly property var positions: ["R", "N", "D"]
    readonly property int engagedIndex: {
        if (!confirmed)
            return -1
        return Math.max(-1, positions.indexOf(mode))
    }

    property int slotSpacing: 28
    property int slotWidth: 48

    implicitWidth: positions.length * slotWidth
                   + (positions.length - 1) * slotSpacing
    implicitHeight: 52

    Row {
        id: gate
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -4
        spacing: root.slotSpacing

        Repeater {
            model: root.positions

            Item {
                id: slot
                required property int index
                required property string modelData

                readonly property bool engaged: root.engagedIndex === slot.index

                width: root.slotWidth
                height: 44

                Rectangle {
                    anchors.centerIn: letter
                    width: 44
                    height: 38
                    radius: 11
                    color: slot.engaged ? root.activeFill : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }

                Text {
                    id: letter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: slot.modelData
                    color: slot.engaged
                           ? root.activeText
                           : (root.confirmed ? root.idleText : Theme.alpha(root.idleText, 0.55))
                    font.family: Theme.fontFamily
                    font.pixelSize: slot.engaged ? 30 : 24
                    font.bold: true
                    font.letterSpacing: 0.5

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                    Behavior on font.pixelSize {
                        NumberAnimation { duration: Theme.animFast }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (typeof Telemetry.setGearMode === "function")
                            Telemetry.setGearMode(slot.modelData)
                    }
                }
            }
        }
    }

    Rectangle {
        id: rail
        height: 1
        width: gate.width + 10
        x: (root.width - width) / 2
        y: gate.y + gate.height - 1
        color: Theme.alpha(root.idleText, 0.45)
        radius: 0.5
    }

    Rectangle {
        id: marker
        visible: root.engagedIndex >= 0
        width: 30
        height: 3
        radius: 1.5
        color: root.activeUnderline
        y: rail.y - 1
        x: gate.x
           + root.engagedIndex * (root.slotWidth + root.slotSpacing)
           + (root.slotWidth - width) / 2

        Behavior on x {
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }
    }
}
