import QtQuick
import EBoatHMI

/*!
    Trang Cảnh Báo — bố cục hai cột:
      Trái ~68%: danh sách cảnh báo đang hoạt động + summary strip
      Phải ~32%: System Health panel (sức khỏe hệ thống theo nhóm)

    Binding: activeAlarms (QStringList), alarmCount.
    Mức độ alarm phân loại từ nội dung chuỗi (heuristic đơn giản).
*/
Item {
    id: root

    readonly property int gap:     8
    readonly property int leftW:   Math.round(width * 0.67)
    readonly property int rightW:  width - leftW - gap

    // ── Alarm severity classifier ─────────────────────────────────────────
    function alarmLevel(text) {
        const t = text.toLowerCase()
        if (t.includes("mất") || t.includes("nguy") || t.includes("critical") || t.includes("lỗi"))
            return "err"
        return "warn"
    }

    function levelColor(lv) {
        return lv === "err" ? Theme.red : Theme.amber
    }

    function levelLabel(lv) {
        return lv === "err" ? qsTr("NGUY HIỂM") : qsTr("CẢNH BÁO")
    }

    // Count criticals
    function countCritical() {
        let n = 0
        for (let i = 0; i < Telemetry.activeAlarms.length; i++)
            if (alarmLevel(Telemetry.activeAlarms[i]) === "err") n++
        return n
    }

    // ══════════════════════════════════════════ TRÁI — ALARM LIST ══════════

    Item {
        id: leftPanel
        x:      0
        y:      0
        width:  root.leftW
        height: root.height

        // ── Summary strip ────────────────────────────────────────────────
        Rectangle {
            id: summaryStrip
            x:      0
            y:      0
            width:  parent.width
            height: 46
            color:  Theme.surfaceRaised
            radius: Theme.radiusSmall

            Row {
                anchors.left:           parent.left
                anchors.leftMargin:     14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 18

                // Total count
                Row {
                    spacing: 8

                    Text {
                        text:           Telemetry.alarmCount
                        color:          Telemetry.alarmCount > 0 ? Theme.red : Theme.green
                        font.pixelSize: Theme.fontTitle
                        font.bold:      true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text:           Telemetry.alarmCount === 1
                                        ? qsTr("cảnh báo") : qsTr("cảnh báo")
                        color:          Theme.textSecondary
                        font.pixelSize: Theme.fontNano
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Critical badge
                Rectangle {
                    visible: root.countCritical() > 0
                    height: 20
                    width:  critLabel.implicitWidth + 16
                    radius: 10
                    color:  Theme.alpha(Theme.red, 0.18)
                    border.width: 1
                    border.color: Theme.alpha(Theme.red, 0.50)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: critLabel
                        anchors.centerIn: parent
                        text:            root.countCritical() + " " + qsTr("NGUY HIỂM")
                        color:           Theme.red
                        font.pixelSize:  Theme.fontNano
                        font.letterSpacing: 0.8
                    }
                }

                // Warning badge
                Rectangle {
                    visible: (Telemetry.alarmCount - root.countCritical()) > 0
                    height: 20
                    width:  warnLabel.implicitWidth + 16
                    radius: 10
                    color:  Theme.alpha(Theme.amber, 0.15)
                    border.width: 1
                    border.color: Theme.alpha(Theme.amber, 0.50)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: warnLabel
                        anchors.centerIn: parent
                        text:            (Telemetry.alarmCount - root.countCritical()) + " " + qsTr("CẢNH BÁO")
                        color:           Theme.amber
                        font.pixelSize:  Theme.fontNano
                        font.letterSpacing: 0.8
                    }
                }
            }
        }

        // ── Empty state ──────────────────────────────────────────────────
        Item {
            id: emptyState
            visible: Telemetry.alarmCount === 0
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    summaryStrip.bottom
            anchors.bottom: parent.bottom

            Column {
                anchors.centerIn: parent
                spacing: 10

                HmiIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name:   "check"
                    tint:   Theme.green
                    width:  28
                    height: 28
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text:           qsTr("Hệ thống hoạt động bình thường")
                    color:          Theme.green
                    font.pixelSize: Theme.fontBody
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text:           qsTr("Không có cảnh báo đang hoạt động")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontMicro
                }
            }
        }

        // ── Alarm list ───────────────────────────────────────────────────
        Item {
            visible:        Telemetry.alarmCount > 0
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    summaryStrip.bottom
            anchors.topMargin: 6
            anchors.bottom: parent.bottom
            clip: true

            Column {
                anchors.left:  parent.left
                anchors.right: parent.right
                anchors.top:   parent.top
                spacing: 0

                Repeater {
                    model: Telemetry.activeAlarms

                    delegate: Item {
                        id: alarmItem
                        required property string modelData
                        required property int    index

                        width:  leftPanel.width
                        height: 54

                        readonly property string lv:    root.alarmLevel(alarmItem.modelData)
                        readonly property color  clr:   root.levelColor(lv)

                        // Left severity bar (3px)
                        Rectangle {
                            x:      0
                            y:      4
                            width:  3
                            height: parent.height - 8
                            radius: 2
                            color:  alarmItem.clr
                        }

                        // Icon
                        HmiIcon {
                            id: alarmIcon
                            name:   "warning"
                            tint:   alarmItem.clr
                            width:  16
                            height: 16
                            anchors.left:           parent.left
                            anchors.leftMargin:     14
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        // Alarm text
                        Text {
                            anchors.left:           alarmIcon.right
                            anchors.leftMargin:     10
                            anchors.right:          levelBadge.left
                            anchors.rightMargin:    10
                            anchors.verticalCenter: parent.verticalCenter
                            text:           alarmItem.modelData
                            color:          Theme.textPrimary
                            font.pixelSize: Theme.fontLabel
                            elide:          Text.ElideRight
                        }

                        // Level badge
                        Rectangle {
                            id: levelBadge
                            anchors.right:          parent.right
                            anchors.rightMargin:    12
                            anchors.verticalCenter: parent.verticalCenter
                            height: 18
                            width:  badgeText.implicitWidth + 14
                            radius: 9
                            color:  Theme.alpha(alarmItem.clr, 0.15)
                            border.width: 1
                            border.color: Theme.alpha(alarmItem.clr, 0.50)

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text:            root.levelLabel(alarmItem.lv)
                                color:           alarmItem.clr
                                font.pixelSize:  Theme.fontNano
                                font.letterSpacing: 0.6
                            }
                        }

                        // Bottom divider
                        ThinDivider {
                            anchors.left:        parent.left
                            anchors.leftMargin:  8
                            anchors.right:       parent.right
                            anchors.bottom:      parent.bottom
                        }
                    }
                }
            }
        }
    }

    // ══════════════════════════════════════════ PHẢI — SYSTEM HEALTH ══════

    TechnicalPanel {
        id: healthPanel
        x:      root.leftW + root.gap
        y:      0
        width:  root.rightW
        height: root.height
        title:  qsTr("TÌNH TRẠNG HỆ THỐNG")
        contentPadding: 12

        Column {
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.top:   parent.top
            spacing: 0

            // ── NGUỒN & PIN ──────────────────────────────────────────────

            SectionLabel { text: qsTr("NGUỒN & PIN"); width: parent.width }

            Item { width: parent.width; height: 6 }

            // SOC row
            Row {
                width: parent.width
                StatusDot {
                    level: Telemetry.batterySoc < 10 ? "err"
                         : Telemetry.batterySoc < 20 ? "warn"
                         :                             "ok"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           "SOC"
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.batterySoc.toFixed(1) + " %"
                    color:          Theme.textPrimary
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            Row {
                width: parent.width
                StatusDot { level: "ok"; anchors.verticalCenter: parent.verticalCenter }
                Item { width: 8; height: 1 }
                Text {
                    text:           qsTr("Điện áp")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.batteryVoltage.toFixed(1) + " V"
                    color:          Theme.textPrimary
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            Row {
                width: parent.width
                StatusDot { level: "ok"; anchors.verticalCenter: parent.verticalCenter }
                Item { width: 8; height: 1 }
                Text {
                    text:           qsTr("Dòng điện")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.batteryCurrent.toFixed(1) + " A"
                    color:          Theme.textPrimary
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 10 }
            ThinDivider { width: parent.width }
            Item { width: parent.width; height: 10 }

            // ── TRUYỀN ĐỘNG ──────────────────────────────────────────────

            SectionLabel { text: qsTr("TRUYỀN ĐỘNG"); width: parent.width }

            Item { width: parent.width; height: 6 }

            Row {
                width: parent.width
                StatusDot {
                    level: Telemetry.motorTemperatureC > 80 ? "err"
                         : Telemetry.motorTemperatureC > 70 ? "warn"
                         :                                    "ok"
                    animated: Telemetry.motorTemperatureC > 80
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           qsTr("Nhiệt độ ĐC")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.motorTemperatureC.toFixed(1) + " °C"
                    color:          Telemetry.motorTemperatureC > 80 ? Theme.red
                                  : Telemetry.motorTemperatureC > 70 ? Theme.amber
                                  :                                    Theme.textPrimary
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            Row {
                width: parent.width
                StatusDot {
                    level: Telemetry.controllerTemperatureC > 75 ? "warn" : "ok"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           qsTr("Nhiệt độ BĐK")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.controllerTemperatureC.toFixed(1) + " °C"
                    color:          Telemetry.controllerTemperatureC > 75 ? Theme.amber : Theme.textPrimary
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 10 }
            ThinDivider { width: parent.width }
            Item { width: parent.width; height: 10 }

            // ── TRUYỀN THÔNG ─────────────────────────────────────────────

            SectionLabel { text: qsTr("TRUYỀN THÔNG"); width: parent.width }

            Item { width: parent.width; height: 6 }

            // CAN
            Row {
                width: parent.width
                spacing: 0
                StatusDot {
                    level:    Telemetry.canConnected ? "ok" : "err"
                    animated: !Telemetry.canConnected
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           "CAN"
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.canConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    color:          Telemetry.canConnected ? Theme.green : Theme.red
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            // 4G
            Row {
                width: parent.width
                spacing: 0
                StatusDot {
                    level:    Telemetry.networkSignalLevel === 0 ? "err"
                            : Telemetry.networkSignalLevel === 1 ? "warn"
                            :                                      "ok"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           "4G"
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.networkSignalLevel + "/4"
                    color:          Telemetry.networkConnected ? Theme.green : Theme.amber
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            // GPS
            Row {
                width: parent.width
                spacing: 0
                StatusDot {
                    level:    Telemetry.gpsConnected ? "ok" : "err"
                    animated: !Telemetry.gpsConnected
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           "GPS"
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.gpsConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    color:          Telemetry.gpsConnected ? Theme.green : Theme.red
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: parent.width; height: 5 }

            // MH (displayConnected)
            Row {
                width: parent.width
                spacing: 0
                StatusDot {
                    level:    Telemetry.displayConnected ? "ok" : "err"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item { width: 8; height: 1 }
                Text {
                    text:           qsTr("Màn hình")
                    color:          Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    width:          parent.width - 90
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           Telemetry.displayConnected ? qsTr("Kết nối") : qsTr("Mất kết nối")
                    color:          Telemetry.displayConnected ? Theme.green : Theme.red
                    font.pixelSize: Theme.fontNano
                    font.bold:      true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
