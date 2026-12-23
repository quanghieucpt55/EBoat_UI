pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import EBoatHMI

/*!
    HomePage — sân khấu thuyền ngữ cảnh (chờ / chạy / sạc) +
    thanh Cockpit 4 ô tương tác: HÀNH TRÌNH | ĐỊNH VỊ | NHIỆT ĐỘ | TRẠNG THÁI.
*/
Item {
    id: root

    signal openMapRequested()
    signal openEnergyRequested()
    signal openYouTubeRequested()
    signal openAlarmsRequested()

    readonly property real maxSpeed: 30
    readonly property int pad: 10
    readonly property int stripHeight: 84
    readonly property int stripGap: 8

    readonly property bool isCharging: Telemetry.batteryCurrent < -0.5
    readonly property bool hasAlarms: Telemetry.alarmCount > 0
    readonly property bool linkFault: !Telemetry.canConnected
                                      || !Telemetry.gpsConnected
                                      || !Telemetry.displayConnected
                                      || Telemetry.boardNetworkSignalLevel === 0
                                      || !Telemetry.panelNetworkConnected
    readonly property bool guideActive: !root.hasAlarms && Telemetry.canConnected
                                        && Telemetry.operatorGuideTitle.length > 0
    readonly property bool systemOk: !root.hasAlarms && !root.linkFault && !root.guideActive

    readonly property int headingNorm: ((Math.round(Telemetry.headingDeg) % 360) + 360) % 360
    readonly property string headingCardinal: [
        qsTr("BẮC"), qsTr("Đ.BẮC"), qsTr("ĐÔNG"), qsTr("Đ.NAM"),
        qsTr("NAM"), qsTr("T.NAM"), qsTr("TÂY"), qsTr("T.BẮC")
    ][Math.round(headingNorm / 45) % 8]

    // Góc phương vị (0..360°) từ vị trí tàu hiện tại quay về điểm xuất phát chuyến đi
    readonly property real bearingToStartDeg: {
        if (!Telemetry.tripHasStartPoint || !Telemetry.gpsConnected)
            return -1
        const lat1 = Telemetry.latitude * Math.PI / 180
        const lat2 = Telemetry.tripStartLat * Math.PI / 180
        const dLon = (Telemetry.tripStartLon - Telemetry.longitude) * Math.PI / 180
        const y = Math.sin(dLon) * Math.cos(lat2)
        const x = Math.cos(lat1) * Math.sin(lat2) - Math.sin(lat1) * Math.cos(lat2) * Math.cos(dLon)
        return ((Math.atan2(y, x) * 180 / Math.PI) + 360) % 360
    }

    readonly property string systemStatusText: {
        if (!Telemetry.canConnected)
            return qsTr("MẤT CAN BĐK")
        if (root.hasAlarms && Telemetry.activeAlarms.length > 0) {
            let s = Telemetry.activeAlarms[0]
            const colon = s.indexOf(":")
            if (colon > 0 && colon + 1 < s.length)
                s = s.substring(colon + 1).trim()
            return s
        }
        if (root.guideActive)
            return Telemetry.operatorGuideTitle
        if (!Telemetry.displayConnected)
            return qsTr("MẤT LIÊN KẾT MH")
        if (!Telemetry.gpsConnected)
            return qsTr("MẤT TÍN HIỆU GPS")
        if (Telemetry.boardNetworkSignalLevel === 0)
            return qsTr("MẤT MẠNG TT")
        if (!Telemetry.panelNetworkConnected)
            return qsTr("MẤT MẠNG MH")
        return qsTr("BÌNH THƯỜNG")
    }

    readonly property color systemTone: root.guideActive
                                        ? (Telemetry.operatorGuideTone === "warning" ? Theme.warning : Theme.cyan)
                                        : root.systemOk ? Theme.green
                                        : (root.hasAlarms || !Telemetry.canConnected
                                           ? Theme.danger : Theme.warning)

    function tempTone(value, warnAt, dangerAt) {
        if (value >= dangerAt)
            return Theme.danger
        if (value >= warnAt)
            return Theme.warning
        return Theme.cardValue
    }

    function formatDistanceM(meters) {
        if (meters < 1000)
            return Math.round(meters) + " m"
        return (meters / 1000).toFixed(2) + " km"
    }

    function formatDurationS(totalSec) {
        const s = Math.max(0, Math.floor(totalSec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const sec = s % 60
        if (h > 0)
            return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
        return String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0")
    }

    // Một ô thông số 3 dòng (nhãn · giá trị chính · dòng phụ) có phản hồi chạm
    component StripCell: Item {
        id: cell

        property string iconName: ""
        property color iconTint: Theme.cyan
        property string labelText: ""
        property string valueText: ""
        property color valueColor: Theme.cardValue
        property string subText: ""
        property color subColor: Theme.cardLabel
        property bool showBadge: false
        property color badgeTone: Theme.green

        signal activated()

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 7
            color: cellArea.pressed ? Theme.alpha(Theme.cyan, 0.12) : "transparent"
        }

        Row {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            Item {
                width: 28
                height: 28
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    visible: cell.showBadge
                    color: Theme.alpha(cell.badgeTone, 0.18)
                    border.width: 1
                    border.color: Theme.alpha(cell.badgeTone, 0.55)
                }

                HmiIcon {
                    anchors.centerIn: parent
                    name: cell.iconName
                    tint: cell.showBadge ? cell.badgeTone : cell.iconTint
                    width: cell.showBadge ? 15 : 20
                    height: width
                }
            }

            Column {
                width: Math.max(40, parent.width - 28 - 10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    elide: Text.ElideRight
                    text: cell.labelText
                    color: Theme.cardLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.5
                }

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 10
                    elide: Text.ElideRight
                    text: cell.valueText
                    color: cell.valueColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                }

                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    elide: Text.ElideRight
                    visible: cell.subText.length > 0
                    text: cell.subText
                    color: cell.subColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        MouseArea {
            id: cellArea
            anchors.fill: parent
            onClicked: cell.activated()
        }
    }

    component StripDivider: Item {
        Layout.preferredWidth: 1
        Layout.fillHeight: true

        Rectangle {
            width: 1
            height: 48
            anchors.centerIn: parent
            color: Theme.alpha(Theme.textSecondary, 0.24)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebarMid
    }

    Item {
        id: stageFrame
        anchors.fill: parent
        anchors.margins: root.pad

        // Sân khấu Cano 3D WebGL xoay 360° & Camera tự đổi góc theo ngữ cảnh
        BoatStage3D {
            id: boatStage3d
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: statusStrip.top
            anchors.bottomMargin: root.stripGap
            stageActive: root.visible
            speedKmh: Telemetry.speedKmh
            motorRpm: Telemetry.motorRpm
            gearMode: Telemetry.gearMode
            motorEnabled: Telemetry.motorEnabled
            isCharging: root.isCharging
            chargePlugConnected: Telemetry.chargePlugConnected
            batterySoc: Telemetry.batterySoc
            batteryPowerKw: Telemetry.batteryPowerKw
            runtimeText: Telemetry.energyRuntimeText
            headingDeg: Telemetry.headingDeg
            contactorOn: Telemetry.contactorOn
            hasStartPoint: Telemetry.tripHasStartPoint
            bearingToStartDeg: root.bearingToStartDeg
            onOpenMapRequested: root.openMapRequested()
            onOpenEnergyRequested: root.openEnergyRequested()
        }

        // Thanh Cockpit 4 ô đồng bộ phong cách CardFrame với Bản đồ & Năng lượng
        Rectangle {
            id: statusStrip
            height: root.stripHeight
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            radius: 10
            border.width: 1
            border.color: Theme.alpha(Theme.cyan, 0.38)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0F2637" }
                GradientStop { position: 1.0; color: "#0A1B28" }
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

            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 0

                // Ô 1: HÀNH TRÌNH (dữ liệu chuẩn từ VCU)
                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 100
                    iconName: "map"
                    iconTint: Telemetry.tripState === 2 ? Theme.green : Theme.cyan
                    labelText: qsTr("HÀNH TRÌNH")
                    valueText: root.formatDistanceM(Telemetry.tripDistanceM)
                    valueColor: Telemetry.tripDistanceM > 0 ? Theme.cyan : Theme.cardValue
                    subText: root.formatDurationS(Telemetry.tripDurationSec)
                             + " · " + Telemetry.tripStateText
                    onActivated: root.openMapRequested()
                }

                StripDivider { }

                // Ô 2: LA BÀN & KHOẢNG CÁCH ĐIỂM ĐẦU
                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 100
                    iconName: "gps"
                    iconTint: Telemetry.gpsConnected ? Theme.green : Theme.danger
                    labelText: qsTr("ĐỊNH VỊ · GỐC")
                    valueText: Telemetry.gpsConnected
                               ? (String(root.headingNorm).padStart(3, "0") + "° " + root.headingCardinal)
                               : qsTr("MẤT GPS")
                    valueColor: Telemetry.gpsConnected ? Theme.cardValue : Theme.danger
                    subText: Telemetry.tripDistFromStartValid
                             ? qsTr("Cách gốc %1").arg(root.formatDistanceM(Telemetry.tripDistFromStartM))
                             : (Telemetry.gpsConnected ? qsTr("GPS đã khóa") : qsTr("Chờ tín hiệu"))
                    subColor: Telemetry.tripDistFromStartValid ? Theme.cyan : Theme.cardLabel
                    onActivated: root.openMapRequested()
                }

                StripDivider { }

                // Ô 3: NHIỆT ĐỘ HỆ THỐNG (ngưỡng thật của VCU; báo rõ khi mất CAN BĐK)
                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 105
                    iconName: "thermometer"
                    iconTint: Telemetry.canConnected ? Theme.cyan : Theme.warning
                    labelText: qsTr("NHIỆT ĐỘ")
                    valueText: Telemetry.canConnected
                               ? qsTr("ĐC %1° · BĐK %2°")
                                 .arg(Math.round(Telemetry.motorTemperatureC))
                                 .arg(Math.round(Telemetry.controllerTemperatureC))
                               : qsTr("ĐC — · BĐK —")
                    valueColor: {
                        if (!Telemetry.canConnected)
                            return Theme.warning
                        const m = root.tempTone(Telemetry.motorTemperatureC,
                                                Telemetry.driverAlmMotorTempC, Telemetry.motorTempHighC)
                        const c = root.tempTone(Telemetry.controllerTemperatureC,
                                                Telemetry.driverAlmTempHighC, Telemetry.driverTempHighC)
                        const b = root.tempTone(Telemetry.cellTemperatureC, 45, 55)
                        if (m === Theme.danger || c === Theme.danger || b === Theme.danger)
                            return Theme.danger
                        if (m === Theme.warning || c === Theme.warning || b === Theme.warning)
                            return Theme.warning
                        return Theme.cardValue
                    }
                    subText: Telemetry.canConnected
                             ? qsTr("Pin %1°C · MOS %2°C")
                               .arg(Math.round(Telemetry.cellTemperatureC))
                               .arg(Math.round(Telemetry.mosTemperatureC))
                             : qsTr("Dữ liệu ĐC hết hạn")
                    onActivated: root.openEnergyRequested()
                }

                StripDivider { }

                // Ô 4: TRẠNG THÁI VẬN HÀNH
                StripCell {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 105
                    iconName: root.systemOk ? "check" : "warning"
                    showBadge: true
                    badgeTone: root.systemTone
                    labelText: qsTr("TRẠNG THÁI")
                    valueText: root.systemStatusText
                    valueColor: root.systemTone
                    subText: Telemetry.alarmCount > 0
                             ? qsTr("%1 cảnh báo đang bật").arg(Telemetry.alarmCount)
                             : (Telemetry.contactorOn ? qsTr("Contactor đóng") : qsTr("Contactor ngắt"))
                    onActivated: root.openAlarmsRequested()
                }
            }
        }
    }
}
