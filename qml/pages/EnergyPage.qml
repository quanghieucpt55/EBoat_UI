pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Trang Năng Lượng — sơ đồ dòng năng lượng + dải KPI + popup chi tiết cell.
    Chạm vào pin (hoặc nút "Xem cell") để mở bảng điện áp từng cell.
*/
Item {
    id: root

    property bool cellOverlayOpen: false

    readonly property int pad: 10
    readonly property int stripHeight: 84
    readonly property int stripGap: 8
    readonly property int stripY: height - pad - stripHeight

    readonly property bool isCharging:    Telemetry.batteryCurrent < -0.5
    readonly property bool isDischarging: Telemetry.batteryCurrent >  0.5

    readonly property bool driveActive: Telemetry.motorPowerValid
                                        && Telemetry.motorPowerKw >= 0.1
                                        && !(Telemetry.regenSupported && Telemetry.regenActive)

    readonly property bool shoreActive: Telemetry.shoreChargePowerValid
                                        && Telemetry.shoreChargePowerKw > 0.1

    readonly property bool solarActive: Telemetry.solarPowerValid
                                        && Telemetry.solarPowerKw > 0.1

    readonly property bool regenActive: Telemetry.regenSupported && Telemetry.regenActive

    readonly property bool unknownCharge: isCharging
                                          && Telemetry.batteryChargeSource === "unknown"

    readonly property string flowStatusNote: {
        const kw = Math.abs(Telemetry.batteryPowerKw).toFixed(1)
        if (unknownCharge)
            return qsTr("Đang nạp · Chưa xác định nguồn")
        if (regenActive)
            return qsTr("Động cơ đang tái sinh năng lượng về pin")
        if (driveActive && solarActive)
            return qsTr("Động cơ đang vận hành · Năng lượng mặt trời đang nạp")
        if (driveActive && shoreActive)
            return qsTr("Động cơ đang vận hành · Sạc ngoài đang nạp")
        if (driveActive)
            return qsTr("Động cơ đang vận hành · %1 kW").arg(Telemetry.motorPowerKw.toFixed(1))
        if (shoreActive)
            return qsTr("Sạc ngoài đang nạp pin")
        if (solarActive)
            return qsTr("Năng lượng mặt trời đang nạp pin")
        if (isCharging)
            return qsTr("Đang nạp pin · %1 kW").arg(kw)
        if (Telemetry.chargePlugConnected)
            return qsTr("Đã cắm nguồn sạc ngoài · Chờ dòng nạp")
        if (isDischarging)
            return qsTr("Pin đang cấp tải · %1 kW").arg(kw)
        if (Telemetry.contactorOn)
            return qsTr("Contactor chính đã đóng · Hệ thống sẵn sàng")
        return qsTr("Chế độ chờ · Contactor chính đang ngắt")
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebarMid
    }

    PowertrainVisual {
        x:      root.pad
        y:      root.pad
        width:  root.width - 2 * root.pad
        height: root.stripY - root.pad - root.stripGap

        driveActive: root.unknownCharge ? false : root.driveActive
        shoreActive: root.unknownCharge ? false : root.shoreActive
        solarActive: root.unknownCharge ? false : root.solarActive
        regenActive: root.unknownCharge ? false : root.regenActive

        batteryCharging: root.isCharging
        unknownCharge:   root.unknownCharge
        chargeSource:    Telemetry.batteryChargeSource
        statusNote:      root.flowStatusNote

        motorPowerKw:    Telemetry.motorPowerKw
        motorPowerValid: Telemetry.motorPowerValid
        shorePowerKw:    Telemetry.shoreChargePowerKw
        shorePowerValid: Telemetry.shoreChargePowerValid
        solarPowerKw:    Telemetry.solarPowerKw
        solarPowerValid: Telemetry.solarPowerValid
        batteryPowerKw:  Telemetry.batteryPowerKw
        batterySoc:      Telemetry.batterySoc

        chargePlugConnected: Telemetry.chargePlugConnected
        contactorOn:     Telemetry.contactorOn
        driverVoltage:   Telemetry.driverVoltage
        driverCurrent:   Telemetry.driverCurrent
        motorRpm:        Telemetry.motorRpm
        mosChargeOn:     Telemetry.mosChargeOn
        mosDischargeOn:  Telemetry.mosDischargeOn
        mosBalanceOn:    Telemetry.mosBalanceOn
        cellCount:       Telemetry.cellCount
        cellDeltaMv:     Telemetry.cellDeltaMv
        runtimeText:     Telemetry.energyRuntimeText
        imdPosKohm:      Telemetry.imdPosRisoKohm
        imdNegKohm:      Telemetry.imdNegRisoKohm
        imdFault:        Telemetry.imdFault

        onBatteryTapped: root.cellOverlayOpen = true
    }

    EnergyStrip {
        x:              root.pad
        y:              root.stripY
        width:          root.width - 2 * root.pad
        height:         root.stripHeight
        voltage:        Telemetry.batteryVoltage
        current:        Telemetry.batteryCurrent
        batteryPowerKw: Telemetry.batteryPowerKw
        motorTemp:      Telemetry.motorTemperatureC
        controllerTemp: Telemetry.controllerTemperatureC
        isCharging:     root.isCharging
        isDischarging:  root.isDischarging
        showStatusNotes: false
        driverVoltage:  Telemetry.driverVoltage
        contactorOn:    Telemetry.contactorOn
        cellTemp:       Telemetry.cellTemperatureC
        mosTemp:        Telemetry.mosTemperatureC
        motorWarnC:     Telemetry.driverAlmMotorTempC
        motorHighC:     Telemetry.motorTempHighC
        ctrlWarnC:      Telemetry.driverAlmTempHighC
        ctrlHighC:      Telemetry.driverTempHighC
    }

    component SummaryBox: Rectangle {
        id: sbox
        property string label: ""
        property string value: ""
        property color valueColor: Theme.cardValue

        height: 48
        radius: 7
        color: "#07141F"
        border.width: 1
        border.color: Theme.alpha(Theme.cyan, 0.18)

        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            spacing: 3

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: sbox.label
                color: Theme.cardLabel
                font.family: Theme.fontFamily
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.6
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: sbox.value
                color: sbox.valueColor
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
            }
        }
    }

    // ── Overlay chi tiết pin & điện áp từng cell ──────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.cellOverlayOpen
        z: 20
        color: Theme.alpha("#040E16", 0.92)

        MouseArea {
            anchors.fill: parent
            onClicked: root.cellOverlayOpen = false
        }

        Rectangle {
            id: popup
            anchors.centerIn: parent
            width: Math.min(parent.width - 24, 700)
            height: Math.min(parent.height - 20, 540)
            radius: 10
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.5)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0F2637" }
                GradientStop { position: 1.0; color: "#0A1B28" }
            }

            MouseArea { anchors.fill: parent } // chặn click đóng khi chạm panel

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

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Item {
                    width: parent.width
                    height: 32

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Chi tiết pin & điện áp từng cell")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        radius: 14
                        width: closeTxt.implicitWidth + 28
                        color: closeArea.pressed ? Theme.alpha(Theme.cyan, 0.30) : "#07141F"
                        border.width: 1
                        border.color: Theme.alpha(Theme.cyan, 0.65)

                        Text {
                            id: closeTxt
                            anchors.centerIn: parent
                            text: qsTr("Đóng ✕")
                            color: Theme.cyan
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: root.cellOverlayOpen = false
                        }
                    }
                }

                Row {
                    id: summaryRow
                    width: parent.width
                    spacing: 8

                    readonly property real boxW: (width - 3 * spacing) / 4

                    SummaryBox {
                        width: summaryRow.boxW
                        label: qsTr("CELL CAO NHẤT")
                        value: Telemetry.cellCount > 0
                               ? ("#" + Telemetry.cellMaxIndex + " · " + (Telemetry.cellMaxMv / 1000).toFixed(3) + " V")
                               : "—"
                        valueColor: Theme.amber
                    }

                    SummaryBox {
                        width: summaryRow.boxW
                        label: qsTr("CELL THẤP NHẤT")
                        value: Telemetry.cellCount > 0
                               ? ("#" + Telemetry.cellMinIndex + " · " + (Telemetry.cellMinMv / 1000).toFixed(3) + " V")
                               : "—"
                        valueColor: Theme.cyan
                    }

                    SummaryBox {
                        width: summaryRow.boxW
                        label: qsTr("ĐỘ LỆCH (ΔV)")
                        value: Telemetry.cellCount > 0 ? (Telemetry.cellDeltaMv + " mV") : "—"
                        valueColor: Telemetry.cellCount <= 0 ? Theme.cardLabel
                                  : Telemetry.cellDeltaMv < 30 ? Theme.green
                                  : Telemetry.cellDeltaMv <= 80 ? Theme.warning
                                  : Theme.danger
                    }

                    SummaryBox {
                        width: summaryRow.boxW
                        label: qsTr("NHIỆT ĐỘ / MOS")
                        value: Telemetry.cellTemperatureC.toFixed(0) + "°C · MOS "
                               + (Telemetry.mosChargeOn ? "N+" : "N-") + "/"
                               + (Telemetry.mosDischargeOn ? "X+" : "X-")
                    }
                }

                Text {
                    width: parent.width
                    visible: Telemetry.cellCount <= 0
                    text: qsTr("Chưa có dữ liệu cell — chờ kết nối mạch trung tâm.")
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    wrapMode: Text.WordWrap
                }

                Flickable {
                    width: parent.width
                    height: Math.max(80, parent.height - 32 - 48 - 24)
                    contentHeight: cellGrid.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    visible: Telemetry.cellCount > 0

                    Grid {
                        id: cellGrid
                        width: parent.width
                        columns: 5
                        spacing: 8

                        Repeater {
                            model: Telemetry.cellVoltagesMv

                            delegate: Rectangle {
                                id: cellBox

                                required property int index
                                required property var modelData

                                readonly property real mv: Number(modelData)
                                readonly property bool isMax: index + 1 === Telemetry.cellMaxIndex
                                readonly property bool isMin: index + 1 === Telemetry.cellMinIndex
                                readonly property real lo: Telemetry.cellMaxMv > 3700 ? 3000 : 2800
                                readonly property real hi: Telemetry.cellMaxMv > 3700 ? 4200 : 3650
                                readonly property real ratio: Math.max(0, Math.min(1, (mv - lo) / (hi - lo)))
                                readonly property color barColor: isMax ? Theme.amber
                                                                : isMin ? Theme.cyan
                                                                : Theme.green

                                width: (cellGrid.width - 4 * cellGrid.spacing) / 5
                                height: 56
                                radius: 8
                                color: "#07141F"
                                border.width: 1
                                border.color: mv <= 0 ? Theme.borderSubtle
                                            : isMax ? Theme.alpha(Theme.amber, 0.7)
                                            : isMin ? Theme.alpha(Theme.cyan, 0.7)
                                            : Theme.alpha(Theme.cyan, 0.18)

                                Text {
                                    x: 8
                                    y: 6
                                    text: "C" + (cellBox.index + 1)
                                    color: Theme.cardLabel
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    y: 7
                                    visible: cellBox.mv > 0 && (cellBox.isMax || cellBox.isMin)
                                    text: cellBox.isMax ? "MAX" : "MIN"
                                    color: cellBox.barColor
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 20
                                    text: cellBox.mv > 0 ? (cellBox.mv / 1000).toFixed(3) + " V" : "—"
                                    color: Theme.cardValue
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                }

                                Rectangle {
                                    x: 8
                                    y: parent.height - 10
                                    width: parent.width - 16
                                    height: 4
                                    radius: 2
                                    color: Theme.alpha(Theme.cardLabel, 0.22)

                                    Rectangle {
                                        width: parent.width * cellBox.ratio
                                        height: parent.height
                                        radius: 2
                                        color: cellBox.barColor
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
