pragma Singleton

import QtQuick

/*!
    Central palette, typography and motion tokens for the HMI.

    Một giao diện tối cabin cố định.
    useKnots = true → hiển thị tốc độ theo hải lý (1 kn = 1.852 km/h)
*/
QtObject {
    id: theme

    property bool useKnots: false

    readonly property real knotsPerKmh: 1.0 / 1.852

    // ── Surfaces ──────────────────────────────────────────────────────────
    readonly property color background: "#06131C"
    readonly property color backgroundPrimary: "#071822"
    readonly property color backgroundSecondary: "#091C2A"
    readonly property color surface: "#0A1A28"
    readonly property color surfaceRaised: "#102A3C"
    readonly property color panel: "#0A1A28"
    readonly property color panelAlt: "#0E2434"
    readonly property color border: "#17303F"
    readonly property color borderSubtle: "#173A4D"

    readonly property color sidebarTop: "#081C28"
    readonly property color sidebarMid: "#071822"
    readonly property color sidebarBottom: "#06131C"
    readonly property color cardFill: "#0C1E2C"
    readonly property color cardLabel: "#9CB2C2"
    readonly property color cardValue: "#F4FAFF"

    readonly property color stageTop: "#081C28"
    readonly property color stageMid: "#071822"
    readonly property color stageBottom: "#06131C"

    readonly property color gearIdleFill: "#07141E"
    readonly property color gearIdleText: "#8399AA"
    readonly property color gearActiveFill: "#163D59"
    readonly property color gearActiveText: "#F4FAFF"
    readonly property color gearUnderline: "#55AFFF"

    // ── Semantics ─────────────────────────────────────────────────────────
    readonly property color accent: "#20D6E5"
    readonly property color normal: "#3CE6A0"
    readonly property color warning: "#FFB547"
    readonly property color danger: "#FF5E68"

    readonly property color cyan: "#24C7D9"
    readonly property color green: "#34DFA0"
    readonly property color amber: "#FFB547"
    readonly property color red: "#FF5D6C"

    // ── Text ──────────────────────────────────────────────────────────────
    readonly property color textPrimary: "#F1F7FA"
    readonly property color textSecondary: "#7892A5"
    readonly property color textMuted: "#9CB2C2"
    readonly property color navIdle: "#9CB2C2"

    // ── Typography ────────────────────────────────────────────────────────
    readonly property string fontFamily: "Segoe UI"

    readonly property int fontHero: 52
    readonly property int fontDisplay: 34
    readonly property int fontLarge: 32
    readonly property int fontTitle: 22
    readonly property int fontMedium: 22
    readonly property int fontBody: 18
    readonly property int fontLabel: 15
    readonly property int fontMicro: 13
    readonly property int fontNano: 11

    // ── Geometry ──────────────────────────────────────────────────────────
    readonly property int radius: 8
    readonly property int radiusSmall: 4
    readonly property int radiusMed: 8
    readonly property int spacing: 12
    readonly property int statusBarHeight: 54
    readonly property int navBarHeight: 68
    readonly property int navButtonHeight: 58
    readonly property int bannerHeight: 34

    // ── Motion ────────────────────────────────────────────────────────────
    readonly property int animFast: 180
    readonly property int animNormal: 260
    readonly property int animSlow: 400

    function levelColor(level) {
        if (level === "danger")
            return danger
        if (level === "warning")
            return warning
        if (level === "normal")
            return normal
        return accent
    }

    function alpha(base, a) {
        return Qt.rgba(base.r, base.g, base.b, a)
    }

    /*! km/h → giá trị hiển thị theo đơn vị đang chọn. */
    function displaySpeed(kmh) {
        const v = Number(kmh)
        if (!isFinite(v))
            return 0
        return useKnots ? v * knotsPerKmh : v
    }

    /*! Ngưỡng/max tốc độ theo đơn vị hiển thị (mốc vật lý vẫn là km/h). */
    function displaySpeedMax(maxKmh) {
        return displaySpeed(maxKmh)
    }

    function speedUnit() {
        return useKnots ? qsTr("KN") : qsTr("KM/H")
    }

    function speedUnitShort() {
        return useKnots ? "kn" : "km/h"
    }
}
