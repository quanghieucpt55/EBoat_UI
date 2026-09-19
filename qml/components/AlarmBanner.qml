import QtQuick
import EBoatHMI

/*!
    Informational alarm strip. It only reports conditions; interlock, emergency
    stop and drive protection are handled by the central controller, not by
    this panel.

    Styled as a slim glow bar rather than a bordered box, so it reads as an
    overlay on the cockpit instead of another SCADA frame.

    The root is a plain Item and the fill is a flat translucent colour on a
    child. Combining "gradient" with "radius" on a rectangle that collapses to
    zero height trips an assertion in the scene graph rectangle node
    (qsgbasicinternalrectanglenode.cpp: index == vertexCount), which is exactly
    what happens the moment this strip appears.
*/
Item {
    id: root

    property var alarms: []

    readonly property bool active: alarms.length > 0

    // Phát ra khi người dùng chạm vào banner → điều hướng sang trang Cảnh Báo
    signal tapped()

    height: active ? Theme.bannerHeight : 0
    visible: active

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.38, 0.04, 0.05, 0.90)   // burgundy dark
        clip: true

        // Accent left bar — thin, 2 px
        Rectangle {
            width: 2
            color: Theme.danger
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
        }
    }

    HmiIcon {
        id: bannerIcon
        name: "warning"
        tint: Theme.danger
        width: 16
        height: 16
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: tag
        text: qsTr("CẢNH BÁO")
        color: Theme.danger
        font.pixelSize: Theme.fontNano
        font.bold: true
        font.letterSpacing: 1.4
        font.family: Theme.fontFamily
        anchors.left: bannerIcon.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        text: root.alarms.join("   \u2022   ")
        color: Theme.textPrimary
        font.pixelSize: Theme.fontMicro
        font.family: Theme.fontFamily
        elide: Text.ElideRight
        anchors.left: tag.right
        anchors.leftMargin: 12
        anchors.right: counter.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: counter
        text: root.alarms.length + " " + qsTr("cảnh báo")
        color: Theme.alpha(Theme.textPrimary, 0.55)
        font.pixelSize: Theme.fontNano
        font.family: Theme.fontFamily
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
    }

    // Vùng chạm toàn banner — nhấn vào → phát signal tapped()
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.tapped()

        // Hiệu ứng nhấn nhẹ để người dùng biết banner có thể bấm
        Rectangle {
            anchors.fill: parent
            color: "white"
            opacity: parent.pressed ? 0.07 : 0
            radius: Theme.radius
        }
    }
}
