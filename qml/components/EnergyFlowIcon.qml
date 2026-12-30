pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Biểu tượng thiết bị năng lượng 3D Isometric nền trong suốt
    (đồng bộ phong cách du thuyền điện hiện đại: trắng ngọc, nhôm phay, xanh biển & LED cyan).
    Tên hỗ trợ: shore, charger, pv, mppt, controller, motor.
*/
Item {
    id: root
    property string name: ""
    property color tint: Theme.textSecondary
    property real fillAlpha: 0.14
    property bool active: false

    implicitWidth: 68
    implicitHeight: 68

    readonly property string iconSource: {
        switch (root.name) {
        case "shore":      return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/shore.png"
        case "charger":    return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/charger.png"
        case "pv":         return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/pv.png"
        case "mppt":       return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/mppt.png"
        case "controller": return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/controller.png"
        case "motor":      return "qrc:/qt/qml/EBoatHMI/assets/icons/energy3d/motor.png"
        default:           return ""
        }
    }

    // Đĩa bóng đổ nhẹ phía dưới tạo cảm giác thiết bị 3D nổi tự nhiên trên mặt kính tối
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        width: parent.width * 0.72
        height: Math.max(8, parent.height * 0.18)
        radius: height / 2
        color: root.active ? Theme.alpha(root.tint, 0.22) : Qt.rgba(0.01, 0.04, 0.07, 0.45)

        Behavior on color {
            ColorAnimation { duration: Theme.animNormal }
        }
    }

    Image {
        id: art
        anchors.fill: parent
        source: root.iconSource
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: false
        opacity: root.active ? 1.0 : 0.78

        Behavior on opacity {
            NumberAnimation { duration: Theme.animNormal }
        }
    }
}
