pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Icon SVG vector cho trang Giải trí.
    sourceSize 2× để sắc nét trên 1024×768 / HiDPI.
*/
Item {
    id: root

    property string name: ""
    /*! Dự phòng khi SVG chưa sẵn — không dùng cho YouTube/Google. */
    property color tint: Theme.cyan

    implicitWidth: 28
    implicitHeight: 28

    Image {
        id: img
        anchors.centerIn: parent
        width: root.width
        height: root.height
        source: root.name.length > 0
                ? ("qrc:/qt/qml/EBoatHMI/assets/icons/" + root.name + ".svg")
                : ""
        sourceSize.width: Math.round(width * 2)
        sourceSize.height: Math.round(height * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        antialiasing: true
        asynchronous: false
        mipmap: false
        cache: true
    }
}
