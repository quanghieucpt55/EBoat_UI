pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI
import "SolarIcons.js" as SolarIcons

/*!
    Icon HMI — bộ vector SVG chuẩn Solar Icons (Bold Duotone), render qua Qt6::Svg 2×.
    Hỗ trợ đổi màu động theo trạng thái (xanh/cyan/cam/đỏ), cường độ sóng (0–4) và trạng thái active.
*/
Item {
    id: root

    property string name: ""
    property color  tint: Theme.textSecondary
    property real   strokeWidth: 1.75
    property int    signalLevel: -1
    property bool   active: false

    implicitWidth: 24
    implicitHeight: 24

    function hex2(v) {
        const n = Math.max(0, Math.min(255, Math.round(v * 255)))
        return (n < 16 ? "0" : "") + n.toString(16)
    }

    readonly property string tintRgbHex: "#" + hex2(tint.r) + hex2(tint.g) + hex2(tint.b)

    readonly property string svgSource: {
        if (!root.name || root.name.length === 0)
            return ""
        const svg = SolarIcons.buildSvg(root.name, root.tintRgbHex, root.signalLevel, root.active)
        if (!svg || svg.length === 0)
            return ""
        return "data:image/svg+xml;base64," + Qt.btoa(svg)
    }

    Image {
        id: img
        anchors.fill: parent
        source: root.svgSource
        sourceSize.width: Math.max(32, Math.round(width * 2))
        sourceSize.height: Math.max(32, Math.round(height * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        antialiasing: true
        asynchronous: false
        cache: true
        opacity: root.tint.a
    }
}
