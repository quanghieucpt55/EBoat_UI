pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Trang Năng Lượng — bố cục ba vùng giống tinh thần màn hình VẬN HÀNH.

    Từ trái sang phải:
      - EnergyCluster (đồng hồ SOC arc, dùng chung với Dashboard)
      - PowertrainVisual (trực quan hoá hệ truyền động: PIN → BĐK → ĐC)
      - RangeCluster (đồng hồ tầm hoạt động)

    Phía dưới:
      - EnergyStrip (dải 5 KPI: điện áp, dòng, công suất, nhiệt ĐC, nhiệt BĐK)

    Layout constants intentionally match DashboardPage so both pages share
    the same spatial rhythm.

    Data bindings preserved:
      batterySoc, batteryVoltage, batteryCurrent, motorPowerKw,
      remainingRangeKm, motorTemperatureC, controllerTemperatureC.
*/
Item {
    id: root

    // ── Layout constants — same rhythm as DashboardPage ───────────────────
    readonly property int edge:        16
    readonly property int sideWidth:   272

    readonly property int stripHeight: 88
    readonly property int stripGap:    14     // gap between strip and bottom nav

    // y-position of bottom strip (strip sits just above the bottom nav gap)
    readonly property int stripY: height - stripHeight - stripGap

    // Hero stage
    readonly property int heroY: 12
    readonly property int heroH: stripY - 8 - heroY

    // Ring (arc gauge) size — same as Dashboard
    readonly property int ringSize: 240

    // Cluster bottom (status pill bottom) should sit ~28 px above the strip.
    // EnergyCluster total height: label(≈15) + gap(24) + ring(240) + gap(16) + pill(32) = 327
    // clusterY + 327 = stripY - 28  →  clusterY = stripY - 355
    readonly property int clusterY: stripY - 355

    // Horizontal extents of the centre stage
    readonly property int stageX:     edge + sideWidth
    readonly property int stageWidth: width - 2 * stageX

    // ── Charge/discharge state — must match EnergyCluster convention: ─────
    //    charging   = current < -0.5  (negative → energy flowing into battery)
    //    discharging = current >  0.5  (positive → energy flowing out)
    readonly property bool isCharging:    Telemetry.batteryCurrent < -0.5
    readonly property bool isDischarging: Telemetry.batteryCurrent >  0.5

    // ── Background gradient — identical to DashboardPage ─────────────────
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0;  color: "#091724" }
            GradientStop { position: 0.55; color: "#060E17" }
            GradientStop { position: 1.0;  color: "#050B12" }
        }
    }

    // ── LEFT: SOC arc cluster ─────────────────────────────────────────────
    // Reused 100% from Dashboard — same component, same style.
    EnergyCluster {
        x:        root.edge
        y:        root.clusterY
        width:    root.sideWidth
        height:   root.ringSize + 72
        ringSize: root.ringSize
        soc:      Telemetry.batterySoc
        current:  Telemetry.batteryCurrent
    }

    // ── CENTRE: Powertrain visualization ──────────────────────────────────
    PowertrainVisual {
        x:            root.stageX
        y:            root.heroY
        width:        root.stageWidth
        height:       root.heroH
        powerKw:      Telemetry.motorPowerKw
        isCharging:   root.isCharging
        isDischarging: root.isDischarging
    }

    // ── RIGHT: Range arc cluster ──────────────────────────────────────────
    RangeCluster {
        x:        root.width - root.edge - root.sideWidth
        y:        root.clusterY
        width:    root.sideWidth
        height:   root.ringSize + 72
        ringSize: root.ringSize
        rangeKm:  Telemetry.remainingRangeKm
        voltage:  Telemetry.batteryVoltage
    }

    // ── BOTTOM: Energy telemetry strip ────────────────────────────────────
    EnergyStrip {
        x:              root.edge
        y:              root.stripY
        width:          root.width - 2 * root.edge
        height:         root.stripHeight
        voltage:        Telemetry.batteryVoltage
        current:        Telemetry.batteryCurrent
        powerKw:        Telemetry.motorPowerKw
        motorTemp:      Telemetry.motorTemperatureC
        controllerTemp: Telemetry.controllerTemperatureC
    }
}
