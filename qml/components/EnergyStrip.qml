pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Dải KPI trang Năng lượng — 6 cột, mỗi cột: nhãn · giá trị · dòng phụ.
    CÔNG SUẤT PIN = V×I từ BMS (nạp/xả tổng tại pin).
*/
Item {
    id: root

    property real voltage:        0
    property real current:        0
    property real batteryPowerKw: 0
    property real motorTemp:      0
    property real controllerTemp: 0
    property bool isCharging:     false
    property bool isDischarging:  false
    property bool showStatusNotes: true

    property real driverVoltage:  0
    property bool contactorOn:    false
    property real cellTemp:       0
    property real mosTemp:        0

    // Ngưỡng nhiệt lấy từ cấu hình thật của VCU
    property real motorWarnC: 110
    property real motorHighC: 120
    property real ctrlWarnC:  75
    property real ctrlHighC:  80

    implicitHeight: 84

    readonly property int columnCount: 6
    readonly property real cellWidth: width / columnCount

    function tempTone(v, warnAt, dangerAt) {
        if (v >= dangerAt)  return Theme.danger
        if (v >= warnAt)    return Theme.warning
        return Theme.cardValue
    }

    component Cell: Item {
        id: cell
        property string label: ""
        property string value: ""
        property string unit: ""
        property string subNote: ""
        property color  tone: Theme.cardValue
        property color  subTone: Theme.cardLabel

        height: root.height

        Text {
            y: 11
            width: parent.width - 8
            x: 4
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
            elide: Text.ElideRight
            text: cell.label
            color: Theme.cardLabel
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 0.6
            font.family: Theme.fontFamily
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            spacing: 4

            Text {
                id: cellValue
                text: cell.value
                color: cell.tone
                font.pixelSize: 22
                font.bold: true
                font.family: Theme.fontFamily

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            Text {
                text: cell.unit
                color: Theme.cardLabel
                font.pixelSize: 12
                font.family: Theme.fontFamily
                anchors.baseline: cellValue.baseline
            }
        }

        Text {
            y: 60
            x: 4
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
            elide: Text.ElideRight
            visible: cell.subNote.length > 0
            text: cell.subNote
            color: cell.subTone
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 0.4
            font.family: Theme.fontFamily
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.38)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0F2637" }
            GradientStop { position: 1.0; color: "#0A1B28" }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        height: 2
        radius: 1
        color: Theme.alpha(Theme.cyan, 0.55)
    }

    Repeater {
        model: root.columnCount - 1

        Rectangle {
            required property int index
            width: 1
            height: 50
            x: Math.round(root.cellWidth * (index + 1))
            y: 18
            color: Theme.alpha(Theme.textSecondary, 0.22)
        }
    }

    Cell {
        x: 0
        width: root.cellWidth
        label: qsTr("ĐIỆN ÁP PIN")
        value: root.voltage.toFixed(1)
        unit: "V"
        tone: Theme.green
        subNote: root.contactorOn ? qsTr("BĐK %1 V").arg(root.driverVoltage.toFixed(1))
                                  : qsTr("Contactor ngắt")
        subTone: root.contactorOn ? Theme.cardLabel : Theme.warning
    }

    Cell {
        x: root.cellWidth
        width: root.cellWidth
        label: qsTr("DÒNG PIN")
        value: Math.abs(root.current).toFixed(1)
        unit: "A"
        tone: root.isCharging ? Theme.green
            : root.isDischarging ? Theme.cyan
            : Theme.cardValue
        subNote: root.isCharging ? qsTr("ĐANG NẠP")
               : root.isDischarging ? qsTr("ĐANG XẢ")
               : qsTr("SẴN SÀNG")
        subTone: root.isCharging ? Theme.green
               : root.isDischarging ? Theme.cyan
               : Theme.cardLabel
    }

    Cell {
        x: root.cellWidth * 2
        width: root.cellWidth
        label: qsTr("CÔNG SUẤT PIN")
        value: Math.abs(root.batteryPowerKw).toFixed(1)
        unit: "kW"
        tone: root.isCharging ? Theme.green
            : root.isDischarging ? Theme.cyan
            : Theme.cardValue
        subNote: root.isCharging ? qsTr("Nạp vào pin")
               : root.isDischarging ? qsTr("Cấp ra tải")
               : qsTr("Chế độ chờ")
    }

    Cell {
        x: root.cellWidth * 3
        width: root.cellWidth
        label: qsTr("NHIỆT ĐỘ PIN")
        value: root.cellTemp.toFixed(1)
        unit: "\u00B0C"
        tone: root.tempTone(root.cellTemp, 45, 55)
        subNote: qsTr("MOS %1 \u00B0C").arg(root.mosTemp.toFixed(0))
    }

    Cell {
        x: root.cellWidth * 4
        width: root.cellWidth
        label: qsTr("NHIỆT ĐỘ ĐC")
        value: root.motorTemp.toFixed(1)
        unit: "\u00B0C"
        tone: root.tempTone(root.motorTemp, root.motorWarnC, root.motorHighC)
        subNote: qsTr("Ngưỡng %1\u00B0C").arg(Math.round(root.motorHighC))
    }

    Cell {
        x: root.cellWidth * 5
        width: root.cellWidth
        label: qsTr("NHIỆT ĐỘ BĐK")
        value: root.controllerTemp.toFixed(1)
        unit: "\u00B0C"
        tone: root.tempTone(root.controllerTemp, root.ctrlWarnC, root.ctrlHighC)
        subNote: qsTr("Ngưỡng %1\u00B0C").arg(Math.round(root.ctrlHighC))
    }
}
