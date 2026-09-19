pragma Singleton

import QtQuick

/*!
    Central palette, typography and motion tokens for the HMI. Tuned for a
    12.1" 1024 x 768 industrial touch panel used in daylight, with a digital
    cockpit look rather than an industrial SCADA look.

    v2 additions: backgroundPrimary/Secondary, surfaceRaised, borderSubtle,
    named colour aliases (cyan/green/amber/red), radiusSmall/radiusMed,
    fontLarge/fontMedium.
*/
QtObject {
    // ── Surfaces, from deepest to lightest ────────────────────────────────
    readonly property color background:         "#050B12"
    readonly property color backgroundPrimary:  "#06131F"
    readonly property color backgroundSecondary:"#091C2A"
    readonly property color surface:            "#091724"
    readonly property color surfaceRaised:      "#102A3C"
    readonly property color panel:              "#091724"
    readonly property color panelAlt:           "#0E2434"
    readonly property color border:             "#17303F"
    readonly property color borderSubtle:       "#173A4D"

    // ── Semantics ─────────────────────────────────────────────────────────
    readonly property color accent:   "#20D6E5"
    readonly property color normal:   "#3CE6A0"
    readonly property color warning:  "#FFB547"
    readonly property color danger:   "#FF5E68"

    // ── Named colour aliases (spec tokens) ────────────────────────────────
    readonly property color cyan:   "#24C7D9"
    readonly property color green:  "#34DFA0"
    readonly property color amber:  "#FFB547"
    readonly property color red:    "#FF5D6C"

    // ── Text ──────────────────────────────────────────────────────────────
    readonly property color textPrimary:   "#F1F7FA"
    readonly property color textSecondary: "#7892A5"

    // ── Typography ────────────────────────────────────────────────────────
    // Segoe UI is the Windows system sans-serif; fallback to system default.
    readonly property string fontFamily: "Segoe UI"

    readonly property int fontHero:    52   // was 96 — used for large SOC/KPI
    readonly property int fontDisplay: 34
    readonly property int fontLarge:   32   // new
    readonly property int fontTitle:   22
    readonly property int fontMedium:  22   // alias of fontTitle
    readonly property int fontBody:    18
    readonly property int fontLabel:   15
    readonly property int fontMicro:   13
    readonly property int fontNano:    11

    // ── Geometry ──────────────────────────────────────────────────────────
    readonly property int radius:         8
    readonly property int radiusSmall:    4   // new
    readonly property int radiusMed:      8   // alias of radius
    readonly property int spacing:        12
    readonly property int statusBarHeight: 54
    readonly property int navBarHeight:   64
    readonly property int navButtonHeight:56
    readonly property int bannerHeight:   36

    // ── Motion (stay inside 180-400 ms band) ──────────────────────────────
    readonly property int animFast:   180
    readonly property int animNormal: 260
    readonly property int animSlow:   400

    // Returns the semantic colour for a named level string.
    function levelColor(level) {
        if (level === "danger")  return danger
        if (level === "warning") return warning
        if (level === "normal")  return normal
        return accent
    }

    // Same hue at a different opacity, used for glows and tracks.
    function alpha(base, a) {
        return Qt.rgba(base.r, base.g, base.b, a)
    }
}
