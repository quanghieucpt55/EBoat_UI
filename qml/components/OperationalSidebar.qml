pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    OperationalSidebar — cột trái trang chủ.
    R/N/D cố định; thẻ tốc độ / pin / tầm xa–công suất nhận thêm chiều cao
    để đáy nhóm ~y 640 trên 1024×768 (không kéo méo vòng đồng hồ / thanh pin).
*/
Item {
    id: root

    /*! true trên trang YouTube: chỉ R/N/D, tốc độ, SOC — ẩn tầm xa/công suất. */
    property bool compactEssentialsOnly: false

    readonly property real maxSpeedKmh: 30
    readonly property real maxSpeed: Theme.displaySpeedMax(maxSpeedKmh)
    /*! Thang vòng RPM đỏ (đồng bộ gần giới hạn điều khiển / mô phỏng). */
    readonly property real maxRpm: 3000
    readonly property int gridPad: 12
    readonly property int gridGap: 11
    readonly property int cardRadius: 10
    readonly property color cardBorder: Theme.alpha(Theme.cyan, 0.38)
    readonly property color cardFill: Theme.cardFill
    readonly property color labelColor: Theme.cardLabel
    readonly property color valueColor: Theme.cardValue
    readonly property int labelPixelSize: 13
    readonly property int labelWeight: Font.DemiBold

    // R/N/D giữ nguyên; phần còn lại chia cho 3 bậc thẻ + đáy nhóm gần mép dưới
    readonly property int rndHeight: 54
    readonly property int stackGaps: (compactEssentialsOnly ? 2 : 4) * gridGap
    // Chừa khoảng dưới nhóm thẻ (~55–65 px tới nav) — đáy thẻ ~y 635–645
    readonly property int bottomReserve: 78
    readonly property int cardsBudget: Math.max(400, height - 2 * gridPad
                                                - rndHeight - stackGaps - bottomReserve)
    readonly property int gaugeSize: compactEssentialsOnly ? 168 : 226
    readonly property int speedCardHeight: compactEssentialsOnly ? 178 : 240
    readonly property int restCards: Math.max(200, cardsBudget - speedCardHeight)
    readonly property int imdCardHeight: compactEssentialsOnly ? 0 : 72
    readonly property int batteryCardHeight: compactEssentialsOnly
            ? 78
            : Math.max(100, Math.round((restCards - imdCardHeight) * 0.55))
    readonly property int metricCardHeight: Math.max(72, restCards - batteryCardHeight - imdCardHeight)
    readonly property int speedCenterOffset: compactEssentialsOnly ? 16 : 22
    readonly property int speedDigitSize: compactEssentialsOnly ? 44 : 56

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.sidebarTop }
            GradientStop { position: 0.55; color: Theme.sidebarMid }
            GradientStop { position: 1.0; color: Theme.sidebarBottom }
        }
    }

    Rectangle {
        width: 1
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        color: Theme.alpha(Theme.cyan, 0.30)
    }

    Column {
        id: stack
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.gridPad
        spacing: root.gridGap

        // ── R / N / D — cùng nền thẻ với các khối còn lại ─────────────────
        Rectangle {
            width: parent.width
            height: root.rndHeight
            z: 2
            radius: root.cardRadius
            color: root.cardFill
            border.width: 1
            border.color: root.cardBorder

            DriveSelector {
                id: driveSel
                anchors.centerIn: parent
                width: Math.min(parent.width - 8, 200)
                height: parent.height
                mode: Telemetry.gearMode
                confirmed: Telemetry.canConnected
                motorReady: Telemetry.motorEnabled
            }

        }

        // ── Tốc độ — thẻ 240 cố định; vòng 226 + offset 14 như khung ban đầu ─
        Rectangle {
            id: speedCard
            width: parent.width
            height: root.speedCardHeight
            radius: root.cardRadius
            color: root.cardFill
            border.width: 1
            border.color: root.cardBorder

            ArcGauge {
                id: speedArc
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                // Cung mở dưới + thẻ 240: dịch xuống để đệm trên/dưới cân như khung gốc
                anchors.verticalCenterOffset: root.speedCenterOffset
                width: root.gaugeSize
                height: root.gaugeSize
                from: 0
                to: root.maxSpeed
                value: Theme.displaySpeed(Telemetry.speedKmh)
                thickness: 10
                tickCount: 9
                minorTicksPerMajor: 1
                progressColor: Theme.cyan
                trackColor: Theme.alpha(Theme.cardLabel, 0.42)
                startAngleDeg: 140
                sweepDeg: 260
                animateValue: !root.compactEssentialsOnly
            }

            // Vòng RPM đỏ mảnh phía trong — chỉ hiện progress khi RPM > 0, không vẽ track mờ
            ArcGauge {
                id: rpmArc
                anchors.fill: speedArc
                z: speedArc.z + 1
                from: 0
                to: root.maxRpm
                value: Telemetry.motorRpm
                thickness: 2.5
                tickCount: 0
                radiusOffset: 16
                showEndpoint: false
                progressColor: Theme.red
                trackColor: "transparent"
                startAngleDeg: speedArc.startAngleDeg
                sweepDeg: speedArc.sweepDeg
                animateValue: !root.compactEssentialsOnly
            }

            Column {
                anchors.centerIn: speedArc
                spacing: 2
                z: rpmArc.z + 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(Theme.displaySpeed(Telemetry.speedKmh)).toString()
                    color: root.valueColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.speedDigitSize
                    font.bold: true
                    font.letterSpacing: -1
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Theme.speedUnit()
                    color: Theme.cyan
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.letterSpacing: 2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Telemetry.motorRpm.toFixed(0) + " RPM"
                    color: root.labelColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    opacity: Telemetry.gearMode === "N" ? 0.5 : 1.0
                }
            }
        }

        // ── Pin — thẻ cao hơn; thanh pin giữ cao 10 px ────────────────────
        Rectangle {
            id: batteryCard
            width: parent.width
            height: root.batteryCardHeight
            radius: root.cardRadius
            color: root.cardFill
            border.width: 1
            border.color: root.cardBorder

            // Ngưỡng SOC đã dùng trên AlarmPage / telemetry: <10 nguy hiểm, <20 cảnh báo
            readonly property real socDangerAt: 10
            readonly property real socWarnAt: 20
            readonly property color socLevelColor: {
                const soc = Telemetry.batterySoc
                if (soc < socDangerAt)
                    return "#FF525D"
                if (soc < socWarnAt)
                    return "#FFBE45"
                return Theme.green
            }
            readonly property bool socLow: Telemetry.batterySoc < socWarnAt

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.gridPad
                anchors.rightMargin: root.gridPad
                spacing: Math.max(10, Math.round((batteryCard.height - 28 - 10 - 20 - 24) / 2))

                Item {
                    width: parent.width
                    height: 28

                    Row {
                        spacing: 6
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        HmiIcon {
                            name: "battery"
                            tint: batteryCard.socLevelColor
                            active: true
                            width: 20
                            height: 20
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: qsTr("MỨC PIN")
                            color: root.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.labelPixelSize
                            font.weight: root.labelWeight
                            font.bold: false
                            font.letterSpacing: 1.0
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Telemetry.batterySoc.toFixed(0) + " %"
                        color: batteryCard.socLow ? batteryCard.socLevelColor : root.valueColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 26
                        font.bold: true
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 10
                    radius: 5
                    color: Theme.alpha(Theme.background, 0.85)

                    Rectangle {
                        height: parent.height
                        radius: 5
                        width: Math.max(10, parent.width
                                        * (Math.min(100, Math.max(0, Telemetry.batterySoc)) / 100.0))
                        color: batteryCard.socLevelColor

                        Behavior on width {
                            enabled: !root.compactEssentialsOnly
                            NumberAnimation {
                                duration: Theme.animNormal
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 20
                    visible: !root.compactEssentialsOnly

                    Row {
                        spacing: 6
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: 7
                            height: 7
                            radius: 4
                            // Vận hành bình thường: chấm xám xanh; cyan khi đang nạp; cảnh báo giữ logic SOC/alarm riêng
                            color: Telemetry.batteryCurrent < -0.5 ? Theme.cyan : root.labelColor
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: Telemetry.batteryCurrent < -0.5
                                  ? qsTr("ĐANG NẠP")
                                  : (Telemetry.batteryCurrent > 0.5
                                     ? qsTr("ĐANG XẢ")
                                     : qsTr("SẴN SÀNG"))
                            color: Telemetry.batteryCurrent < -0.5 ? Theme.cyan : root.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            font.bold: false
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.56)
                        horizontalAlignment: Text.AlignRight
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10
                        elide: Text.ElideRight
                        text: Telemetry.batteryVoltage.toFixed(1) + " V | "
                              + Math.abs(Telemetry.batteryCurrent).toFixed(1) + " A"
                        color: root.valueColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.bold: false
                        opacity: 0.92
                    }
                }
            }
        }

        // ── Tầm xa + Công suất ────────────────────────────────────────────
        Row {
            visible: !root.compactEssentialsOnly
            width: parent.width
            spacing: root.gridGap

            Rectangle {
                width: (parent.width - root.gridGap) / 2
                height: root.metricCardHeight
                radius: root.cardRadius
                color: root.cardFill
                border.width: 1
                border.color: root.cardBorder

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Row {
                        spacing: 5
                        width: parent.width

                        HmiIcon {
                            name: "range"
                            tint: Theme.cyan
                            active: true
                            width: 17
                            height: 17
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: qsTr("TẦM XA")
                            color: root.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.labelPixelSize
                            font.weight: root.labelWeight
                            font.bold: false
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        text: Telemetry.remainingRangeKm.toFixed(0) + " km"
                        color: root.valueColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                    }
                }
            }

            Rectangle {
                width: (parent.width - root.gridGap) / 2
                height: root.metricCardHeight
                radius: root.cardRadius
                color: root.cardFill
                border.width: 1
                border.color: root.cardBorder

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Row {
                        spacing: 5
                        width: parent.width

                        HmiIcon {
                            name: "bolt"
                            tint: Theme.cyan
                            active: true
                            width: 17
                            height: 17
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: qsTr("CÔNG SUẤT")
                            color: root.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.labelPixelSize
                            font.weight: root.labelWeight
                            font.bold: false
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        text: Telemetry.motorPowerKw.toFixed(1) + " kW"
                        color: Telemetry.motorPowerKw < 0 ? Theme.cyan : root.valueColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                    }
                }
            }
        }

        // ── Điện trở cách điện (dưới tầm xa / công suất) ─────────────────
        Rectangle {
            id: imdCard
            visible: !root.compactEssentialsOnly
            width: parent.width
            height: root.imdCardHeight
            radius: root.cardRadius
            color: root.cardFill
            border.width: 1
            border.color: Telemetry.imdFault ? Theme.alpha(Theme.red, 0.55) : root.cardBorder

            component PolarityChip: Rectangle {
                id: chip
                property string polarity: "+"
                property int kohm: 0
                property color accent: Theme.cyan

                height: 34
                radius: 8
                color: Theme.alpha(chip.accent, 0.10)
                border.width: 1
                border.color: Theme.alpha(chip.accent, 0.32)

                Row {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 6
                    anchors.rightMargin: 8
                    spacing: 7

                    Rectangle {
                        width: 22
                        height: 22
                        radius: 11
                        color: Theme.alpha(chip.accent, 0.18)
                        border.width: 1
                        border.color: Theme.alpha(chip.accent, 0.55)
                        anchors.verticalCenter: parent.verticalCenter

                        // Vẽ +/- bằng hình học để căn giữa tuyệt đối (tránh lệch metric font).
                        Item {
                            anchors.centerIn: parent
                            width: 10
                            height: 10

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10
                                height: 2
                                radius: 1
                                color: chip.accent
                            }

                            Rectangle {
                                visible: chip.polarity === "+"
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: 10
                                radius: 1
                                color: chip.accent
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(20, chip.width - 22 - 7 - 16)
                        horizontalAlignment: Text.AlignHCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10
                        elide: Text.ElideRight
                        text: chip.kohm >= 65535
                              ? "> 50 MΩ"
                              : (chip.kohm >= 1000
                                 ? ((chip.kohm / 1000.0).toFixed(1) + " MΩ")
                                 : (chip.kohm + " kΩ"))
                        color: root.valueColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.gridPad
                anchors.rightMargin: root.gridPad
                spacing: 6

                Row {
                    spacing: 6
                    width: parent.width

                    Text {
                        text: qsTr("ĐIỆN TRỞ CÁCH ĐIỆN")
                        color: root.labelColor
                        font.family: Theme.fontFamily
                        font.pixelSize: root.labelPixelSize
                        font.weight: root.labelWeight
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item { width: 1; height: 1 }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Telemetry.imdFault ? qsTr("LỖI") : qsTr("OK")
                        color: Telemetry.imdFault ? Theme.red : Theme.green
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    PolarityChip {
                        width: (parent.width - parent.spacing) / 2
                        polarity: "+"
                        kohm: Telemetry.imdPosRisoKohm
                        accent: Telemetry.imdFault ? Theme.red : Theme.cyan
                    }

                    PolarityChip {
                        width: (parent.width - parent.spacing) / 2
                        polarity: "−"
                        kohm: Telemetry.imdNegRisoKohm
                        accent: Telemetry.imdFault ? Theme.red : Theme.cyan
                    }
                }
            }
        }
    }
}
