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
    property bool mpptOverlayOpen: false

    readonly property int pad: 10
    readonly property int stripHeight: 92
    readonly property int stripGap: 10
    readonly property int stripY: height - pad - stripHeight

    readonly property bool isCharging:    Telemetry.batteryCurrent < -0.5
    readonly property bool isDischarging: Telemetry.batteryCurrent >  0.5

    readonly property bool driveActive: Telemetry.motorPowerValid
                                        && Telemetry.motorPowerKw >= 0.1
                                        && !(Telemetry.regenSupported && Telemetry.regenActive)

    readonly property bool shoreActive: (Telemetry.shoreChargePowerValid && Telemetry.shoreChargePowerKw >= 0.03)
                                        || (Telemetry.chargePlugConnected && root.isCharging)

    readonly property bool solarActive: Telemetry.solarPowerValid
                                        && (Telemetry.mpptPowerW >= 20
                                            || (Telemetry.mpptStatusFlags & 0x03C0) !== 0)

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
        mpptOnline:      Telemetry.mpptLinkState === 1
        mpptFault:       Telemetry.mpptFaultCode === 2 || (Telemetry.mpptStatusFlags & 0x002F) !== 0
        mpptModeText:    Telemetry.mpptModeText
        mpptPvVoltage:   Telemetry.mpptPvVoltage
        mpptChargeCurrent: Telemetry.mpptChargeCurrent
        mpptPowerW:      Telemetry.mpptPowerW
        mpptTempC:       Telemetry.mpptModuleTempC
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
        batteryCapFullAh:   Telemetry.batteryCapFullAh
        batteryCapRemainAh: Telemetry.batteryCapRemainAh
        runtimeText:     Telemetry.energyRuntimeText
        imdPosKohm:      Telemetry.imdPosRisoKohm
        imdNegKohm:      Telemetry.imdNegRisoKohm
        imdFault:        Telemetry.imdFault

        onBatteryTapped: root.cellOverlayOpen = true
        onMpptTapped:    root.mpptOverlayOpen = true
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
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 8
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
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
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
                spacing: 10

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

                // Dải chi tiết kỹ thuật BMS: nhiệt độ 4 vùng cell T1–T4 + dung lượng Ah / SOH / Chu kỳ (Cyc)
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 8
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.22)

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        HmiIcon {
                            name: "thermometer"
                            tint: Theme.cyan
                            active: true
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Repeater {
                            model: Telemetry.cellZoneTemps

                            delegate: Row {
                                id: tzItem
                                required property int index
                                required property var modelData
                                readonly property int tempVal: Number(modelData)
                                readonly property bool valid: tempVal > -100 && tempVal < 200
                                spacing: 3
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    text: "T" + (tzItem.index + 1)
                                    color: Theme.cardLabel
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: tzItem.valid ? (tzItem.tempVal + "°") : "—"
                                    color: !tzItem.valid ? Theme.cardLabel
                                           : (tzItem.tempVal >= 55 ? Theme.danger
                                              : (tzItem.tempVal >= 45 ? Theme.warning : Theme.green))
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        Rectangle {
                            width: 1; height: 14; color: Theme.alpha(Theme.cardLabel, 0.28)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Row {
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "MOS"
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: Telemetry.mosTemperatureC.toFixed(0) + "°"
                                color: Telemetry.mosTemperatureC >= 70 ? Theme.danger
                                       : (Telemetry.mosTemperatureC >= 55 ? Theme.warning : Theme.cardValue)
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Row {
                            spacing: 4
                            visible: Telemetry.batteryCapFullAh >= 5.0
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: qsTr("DUNG LƯỢNG")
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: Telemetry.batteryCapRemainAh.toFixed(1) + "/" + Math.round(Telemetry.batteryCapFullAh) + " Ah"
                                color: Theme.cyan
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            spacing: 4
                            visible: Telemetry.batterySoh > 0
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "SOH"
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: Telemetry.batterySoh + "%"
                                color: Theme.green
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: qsTr("CHU KỲ")
                                color: Theme.cardLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: String(Telemetry.batteryCycleCount)
                                color: Theme.cardValue
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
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
                    height: Math.max(80, parent.height - 32 - 48 - 38 - 30)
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

    // ── Overlay chi tiết Sạc Năng lượng Mặt trời MPPT ───────────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.mpptOverlayOpen
        z: 21
        color: Theme.alpha("#040E16", 0.92)

        MouseArea {
            anchors.fill: parent
            onClicked: root.mpptOverlayOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 24, 680)
            height: Math.min(parent.height - 24, 420)
            radius: 10
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.5)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0F2637" }
                GradientStop { position: 1.0; color: "#0A1B28" }
            }

            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 2
                radius: 1
                color: Theme.alpha(Theme.green, 0.65)
            }

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Item {
                    width: parent.width
                    height: 32

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Text {
                            text: qsTr("Sạc Năng lượng Mặt trời (MPPT)")
                            color: Theme.cardValue
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 22
                            width: mpptBadgeTxt.implicitWidth + 16
                            radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property color bColor: (Telemetry.mpptFaultCode !== 0 || (Telemetry.mpptStatusFlags & 0x002F) !== 0)
                                                            ? Theme.danger
                                                            : (Telemetry.mpptLinkState !== 1 ? Theme.warning
                                                            : (root.solarActive ? Theme.green : Theme.cyan))
                            color: Theme.alpha(bColor, 0.18)
                            border.width: 1
                            border.color: Theme.alpha(bColor, 0.6)

                            Text {
                                id: mpptBadgeTxt
                                anchors.centerIn: parent
                                text: Telemetry.mpptModeText
                                color: parent.bColor
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        radius: 14
                        width: mpptCloseTxt.implicitWidth + 28
                        color: mpptCloseArea.pressed ? Theme.alpha(Theme.cyan, 0.30) : "#07141F"
                        border.width: 1
                        border.color: Theme.alpha(Theme.cyan, 0.65)

                        Text {
                            id: mpptCloseTxt
                            anchors.centerIn: parent
                            text: qsTr("Đóng ✕")
                            color: Theme.cyan
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: mpptCloseArea
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: root.mpptOverlayOpen = false
                        }
                    }
                }

                // Hàng 1: 4 chỉ số vận hành tức thời
                Row {
                    id: mpptTopRow
                    width: parent.width
                    spacing: 8
                    readonly property real boxW: (width - 3 * spacing) / 4

                    SummaryBox {
                        width: mpptTopRow.boxW
                        label: qsTr("ÁP TẤM PIN PV")
                        value: Telemetry.mpptLinkState === 1 ? (Telemetry.mpptPvVoltage.toFixed(1) + " V") : "—"
                        valueColor: Telemetry.mpptPvVoltage > 10 ? Theme.green : Theme.cardValue
                    }

                    SummaryBox {
                        width: mpptTopRow.boxW
                        label: qsTr("CÔNG SUẤT SẠC")
                        value: Telemetry.mpptLinkState === 1
                               ? (Telemetry.mpptPowerW >= 1000
                                  ? (Telemetry.solarPowerKw.toFixed(2) + " kW")
                                  : (Telemetry.mpptPowerW + " W"))
                               : "—"
                        valueColor: Telemetry.mpptPowerW >= 20 ? Theme.green : Theme.cyan
                    }

                    SummaryBox {
                        width: mpptTopRow.boxW
                        label: qsTr("ÁP · DÒNG SẠC")
                        value: Telemetry.mpptLinkState === 1
                               ? (Telemetry.mpptChargeVoltage.toFixed(1) + " V · " + Telemetry.mpptChargeCurrent.toFixed(1) + " A")
                               : "—"
                        valueColor: Theme.cardValue
                    }

                    SummaryBox {
                        width: mpptTopRow.boxW
                        label: qsTr("NHIỆT ĐỘ MPPT")
                        value: Telemetry.mpptLinkState === 1 ? (Telemetry.mpptModuleTempC + " °C") : "—"
                        valueColor: Telemetry.mpptModuleTempC >= 70 ? Theme.danger
                                  : Telemetry.mpptModuleTempC >= 55 ? Theme.warning : Theme.green
                    }
                }

                // Hàng 2: Lưới 2x3 thông số tích lũy & cấu hình bộ điều khiển MPPT
                Grid {
                    id: mpptCfgGrid
                    width: parent.width
                    columns: 3
                    spacing: 8
                    readonly property real boxW: (width - 2 * spacing) / 3

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("TỔNG SẢN LƯỢNG MPPT")
                        value: (Telemetry.mpptLinkState === 1 || Telemetry.mpptTotalEnergyWh > 0)
                               ? (Telemetry.mpptTotalEnergyWh >= 1000
                                  ? (Telemetry.mpptTotalEnergyKwh.toFixed(2) + " kWh")
                                  : (Telemetry.mpptTotalEnergyWh + " Wh"))
                               : "—"
                        valueColor: Theme.green
                    }

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("ÁP CỰC PIN ĐO TẠI MPPT")
                        value: Telemetry.mpptLinkState === 1 ? (Telemetry.mpptBatteryVoltage.toFixed(1) + " V") : "—"
                        valueColor: Theme.cyan
                    }

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("HỆ PIN CÀI ĐẶT")
                        value: Telemetry.mpptLinkState === 1 ? Telemetry.mpptBatteryTypeText : "—"
                        valueColor: Theme.cardValue
                    }

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("ÁP SẠC ĐẦY · THẢ NỔI")
                        value: Telemetry.mpptSetEqualizeV > 0
                               ? (Telemetry.mpptSetEqualizeV.toFixed(1) + " V / " + Telemetry.mpptSetFloatV.toFixed(1) + " V")
                               : "—"
                        valueColor: Theme.cardValue
                    }

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("DÒNG SẠC TỐI ĐA · CẮT XẢ")
                        value: Telemetry.mpptSetCurrentLimitA > 0
                               ? (Telemetry.mpptSetCurrentLimitA.toFixed(1) + " A · " + Telemetry.mpptSetDischargeV.toFixed(1) + " V")
                               : "—"
                        valueColor: Theme.cardValue
                    }

                    SummaryBox {
                        width: mpptCfgGrid.boxW
                        height: 62
                        label: qsTr("KẾT NỐI · NGÕ PHỤ TẢI")
                        value: Telemetry.mpptLinkState === 1
                               ? qsTr("Đã kết nối · Tải %1")
                                 .arg(Telemetry.mpptDcOutputOn ? qsTr("Bật") : qsTr("Tắt"))
                               : (Telemetry.mpptLinkState === 0 ? qsTr("Đang dò") : qsTr("Mất kết nối"))
                        valueColor: Telemetry.mpptLinkState === 1 ? Theme.cyan : Theme.warning
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 52
                    radius: 8
                    color: "#07141F"
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.22)

                    Text {
                        anchors.fill: parent
                        anchors.margins: 10
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.cardLabel
                        text: Telemetry.mpptLinkState === 1
                              ? (root.solarActive
                                 ? qsTr("● Bộ sạc MPPT đang nạp điện trực tiếp từ tấm pin mặt trời vào hệ thống pin.")
                                 : qsTr("● Bộ sạc MPPT hoạt động bình thường — đang ở chế độ chờ nắng (tự động sạc khi đủ ánh sáng)."))
                              : qsTr("⚠ Chưa nhận tín hiệu từ bộ sạc mặt trời — vui lòng kiểm tra nguồn cấp và dây kết nối bộ sạc MPPT.")
                    }
                }
            }
        }
    }
}
