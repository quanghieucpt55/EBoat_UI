import QtQuick
import EBoatHMI

/*!
    Bản đồ hành trình — bố cục hai cột: canvas bản đồ (74 %) + bảng điều hướng (26 %).

    Dữ liệu thực tế: latitude, longitude, headingDeg, speedKmh, gpsConnected
    đều lấy trực tiếp từ Telemetry singleton.
*/
Item {
    id: root

    readonly property int gap:        8
    readonly property int rightW:     Math.round(width * 0.26)
    readonly property int mapW:       width - rightW - gap

    // ══════════════════════════════════════════════════════ MAP CANVAS ════

    Rectangle {
        id: mapArea
        x:      0
        y:      0
        width:  root.mapW
        height: root.height
        color:  "#081B2A"
        radius: Theme.radiusSmall
        border.width: 1
        border.color: Theme.borderSubtle
        clip: true

        // Core simulated chart — keeps its own track + vessel drawing.
        MapPlaceholder {
            anchors.fill:    parent
            latitude:        Telemetry.latitude
            longitude:       Telemetry.longitude
            headingDeg:      Telemetry.headingDeg
            metersPerPixel:  1.2
            showCoordOverlay:   false
            showNorthIndicator: false
        }

        // ── GPS status badge — top-left ───────────────────────────────────
        Row {
            anchors.left:    parent.left
            anchors.top:     parent.top
            anchors.margins: 10
            spacing: 5

            StatusDot {
                level:    Telemetry.gpsConnected ? "ok" : "err"
                animated: !Telemetry.gpsConnected
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text:            Telemetry.gpsConnected ? qsTr("GPS") : qsTr("MẤT GPS")
                color:           Telemetry.gpsConnected ? Theme.green : Theme.red
                font.pixelSize:  Theme.fontNano
                font.bold:       true
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // ── North indicator — top-right ───────────────────────────────────
        Rectangle {
            width:  30
            height: 30
            radius: 15
            color:  Theme.alpha(Theme.surface, 0.80)
            border.color: Theme.borderSubtle
            border.width: 1
            anchors.right:   parent.right
            anchors.top:     parent.top
            anchors.margins: 10

            Text {
                anchors.centerIn: parent
                text:            "N"
                color:           Theme.cyan
                font.pixelSize:  Theme.fontLabel
                font.bold:       true
            }
        }

        // ── Coordinate mini-overlay — bottom-left ─────────────────────────
        Rectangle {
            anchors.left:   parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 10
            width:  coordText.implicitWidth + 16
            height: coordText.implicitHeight + 10
            radius: Theme.radiusSmall
            color:  Theme.alpha(Theme.surface, 0.75)

            Text {
                id: coordText
                anchors.centerIn: parent
                color:           Theme.textSecondary
                font.pixelSize:  Theme.fontNano
                lineHeight:      1.35
                text: Telemetry.latitude.toFixed(5) + "° N\n"
                    + Telemetry.longitude.toFixed(5) + "° E"
            }
        }

        // ── Simulation indicator — bottom-right ───────────────────────────
        Rectangle {
            visible: Telemetry.simulated
            anchors.right:  parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 10
            width:  simText.implicitWidth + 14
            height: 20
            radius: 4
            color:  Theme.alpha(Theme.amber, 0.12)
            border.width: 1
            border.color: Theme.alpha(Theme.amber, 0.35)

            Text {
                id: simText
                anchors.centerIn: parent
                text:            qsTr("DỮ LIỆU MÔ PHỎNG")
                color:           Theme.amber
                font.pixelSize:  9
                font.letterSpacing: 1.0
            }
        }
    }

    // ══════════════════════════════════════════════════ NAV DATA PANEL ════

    // ══════════════════════════════════════════════════ NAV DATA PANEL ════
    // Full-height right column — no TechnicalPanel wrapper, custom layout.

    Item {
        id: navPanel
        x:      root.mapW + root.gap
        y:      0
        width:  root.rightW
        height: root.height

        // Subtle panel background
        Rectangle {
            anchors.fill: parent
            color:   Theme.surface
            radius:  Theme.radiusSmall
            border.width: 1
            border.color: Theme.borderSubtle
        }

        // ── Section: HƯỚNG ĐI ─────────────────────────────────────────────
        Item {
            id: headingSection
            anchors.top:   parent.top
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.topMargin: 16
            height: compassSize + headingRow.height + cardinalText.height + 26

            readonly property int compassSize: 118

            // Label
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                text:  qsTr("HƯỚNG ĐI")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.family:    Theme.fontFamily
                font.letterSpacing: 2.0
            }

            // Compass rose — large, centred
            Canvas {
                id: compassCanvas
                width:  headingSection.compassSize
                height: headingSection.compassSize
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 18
                antialiasing: true

                property real heading: Telemetry.headingDeg
                onHeadingChanged:    requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const cx = width  / 2
                    const cy = height / 2
                    const ro = width  / 2 - 2    // outer radius
                    const ri = ro - 14           // inner radius (ring width = 14)

                    // ── Background disc ───────────────────────────────────
                    ctx.fillStyle = "rgba(6,19,31,0.85)"
                    ctx.beginPath(); ctx.arc(cx, cy, ro, 0, 2*Math.PI); ctx.fill()

                    // ── Outer ring ────────────────────────────────────────
                    ctx.strokeStyle = "rgba(23,60,80,0.90)"
                    ctx.lineWidth = 1.5
                    ctx.beginPath(); ctx.arc(cx, cy, ro, 0, 2*Math.PI); ctx.stroke()

                    // ── Inner ring (the "bezel") ──────────────────────────
                    ctx.strokeStyle = "rgba(23,60,80,0.50)"
                    ctx.lineWidth = 1
                    ctx.beginPath(); ctx.arc(cx, cy, ri, 0, 2*Math.PI); ctx.stroke()

                    // ── Degree ticks (every 10°, with 30° major) ──────────
                    for (let i = 0; i < 36; i++) {
                        const ang   = (i * 10 - 90) * Math.PI / 180
                        const major = (i % 3 === 0)
                        const len   = major ? 10 : 5
                        const rOuter = ro - 2
                        ctx.strokeStyle = major ? "rgba(120,146,165,0.55)" : "rgba(23,60,80,0.70)"
                        ctx.lineWidth   = major ? 1.5 : 1
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(ang) * rOuter,
                                   cy + Math.sin(ang) * rOuter)
                        ctx.lineTo(cx + Math.cos(ang) * (rOuter - len),
                                   cy + Math.sin(ang) * (rOuter - len))
                        ctx.stroke()
                    }

                    // ── Cardinal labels (N / E / S / W) ───────────────────
                    const cardLabels = [
                        { a: -90, t: "N", c: "#FF5D6C" },
                        { a:   0, t: "E", c: "rgba(120,146,165,0.70)" },
                        { a:  90, t: "S", c: "rgba(120,146,165,0.70)" },
                        { a: 180, t: "W", c: "rgba(120,146,165,0.70)" }
                    ]
                    ctx.textAlign    = "center"
                    ctx.textBaseline = "middle"
                    cardLabels.forEach(function(cl) {
                        const ang = cl.a * Math.PI / 180
                        const lr  = ri - 7
                        ctx.fillStyle  = cl.c
                        ctx.font = (cl.t === "N" ? "bold " : "") + "9px Segoe UI"
                        ctx.fillText(cl.t,
                            cx + Math.cos(ang) * lr,
                            cy + Math.sin(ang) * lr)
                    })

                    // ── North half-needle (red, fixed at top) ─────────────
                    const nAng = -Math.PI / 2
                    ctx.strokeStyle = "rgba(255,93,108,0.80)"
                    ctx.lineWidth = 2.5
                    ctx.lineCap  = "round"
                    ctx.beginPath()
                    ctx.moveTo(cx, cy)
                    ctx.lineTo(cx + Math.cos(nAng) * (ri - 18), cy + Math.sin(nAng) * (ri - 18))
                    ctx.stroke()
                    // South half (grey)
                    ctx.strokeStyle = "rgba(120,146,165,0.40)"
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    ctx.moveTo(cx, cy)
                    ctx.lineTo(cx + Math.cos(nAng + Math.PI) * (ri - 18),
                               cy + Math.sin(nAng + Math.PI) * (ri - 18))
                    ctx.stroke()

                    // ── Heading needle (cyan, rotates) ────────────────────
                    const hAng = (compassCanvas.heading - 90) * Math.PI / 180
                    const nLen = ri - 14

                    // Needle body
                    ctx.strokeStyle = Theme.cyan
                    ctx.lineWidth = 2.5
                    ctx.lineCap  = "round"
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(hAng + Math.PI) * 6,
                               cy + Math.sin(hAng + Math.PI) * 6)
                    ctx.lineTo(cx + Math.cos(hAng) * nLen,
                               cy + Math.sin(hAng) * nLen)
                    ctx.stroke()
                    // Needle head arrowhead
                    const aAng1 = hAng + 2.5
                    const aAng2 = hAng - 2.5
                    ctx.fillStyle = Theme.cyan
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(hAng) * nLen, cy + Math.sin(hAng) * nLen)
                    ctx.lineTo(cx + Math.cos(aAng1) * (nLen - 10), cy + Math.sin(aAng1) * (nLen - 10))
                    ctx.lineTo(cx + Math.cos(aAng2) * (nLen - 10), cy + Math.sin(aAng2) * (nLen - 10))
                    ctx.closePath(); ctx.fill()

                    // ── Centre pivot ──────────────────────────────────────
                    ctx.fillStyle = "rgba(241,247,250,0.90)"
                    ctx.beginPath(); ctx.arc(cx, cy, 4, 0, 2*Math.PI); ctx.fill()
                    ctx.strokeStyle = "rgba(6,19,31,1)"
                    ctx.lineWidth = 1
                    ctx.stroke()
                }
            }

            // ── Heading numeric (hero value below compass) ─────────────
            Row {
                id: headingRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: compassCanvas.bottom
                anchors.topMargin: 10
                spacing: 4

                Text {
                    id: headingVal
                    text:  Telemetry.headingDeg.toFixed(0)
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontDisplay  // 34px — prominent
                    font.bold:      true
                    font.family:    Theme.fontFamily
                }
                Column {
                    anchors.bottom: headingVal.bottom
                    anchors.bottomMargin: 6
                    spacing: 0
                    Text {
                        text:  "°"
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontBody
                        font.family:    Theme.fontFamily
                    }
                }
            }

            // Cardinal direction label
            Text {
                id: cardinalText
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: headingRow.bottom
                anchors.topMargin: 2
                text: ["B","ĐB","Đ","ĐN","N","TN","T","TB"][
                          Math.round(Telemetry.headingDeg / 45) % 8]
                color:          Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.letterSpacing: 2.0
                font.family:    Theme.fontFamily
            }
        }

        // ── Divider ────────────────────────────────────────────────────────
        ThinDivider {
            id: div1
            anchors.top:   headingSection.bottom
            anchors.topMargin: 12
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.leftMargin:  12
            anchors.rightMargin: 12
        }

        // ── Section: TỐC ĐỘ ───────────────────────────────────────────────
        Item {
            id: speedSection
            anchors.top:   div1.bottom
            anchors.topMargin: 12
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.leftMargin:  14
            anchors.rightMargin: 14
            height: speedLabel.height + speedRow.height + 6

            Text {
                id: speedLabel
                text:  qsTr("TỐC ĐỘ")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.family:    Theme.fontFamily
                font.letterSpacing: 2.0
            }

            Row {
                id: speedRow
                anchors.top: speedLabel.bottom
                anchors.topMargin: 6
                spacing: 5

                Text {
                    id: speedVal
                    text:  Telemetry.speedKmh.toFixed(1)
                    color: Telemetry.speedKmh > 0 ? Theme.cyan : Theme.textPrimary
                    font.pixelSize: Theme.fontDisplay
                    font.bold:      true
                    font.family:    Theme.fontFamily
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }
                Text {
                    text:  "km/h"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    font.family:    Theme.fontFamily
                    anchors.bottom: speedVal.bottom
                    anchors.bottomMargin: 4
                }
            }
        }

        // ── Divider ────────────────────────────────────────────────────────
        ThinDivider {
            id: div2
            anchors.top:   speedSection.bottom
            anchors.topMargin: 12
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.leftMargin:  12
            anchors.rightMargin: 12
        }

        // ── Section: VỊ TRÍ ───────────────────────────────────────────────
        Item {
            id: posSection
            anchors.top:   div2.bottom
            anchors.topMargin: 12
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.leftMargin:  14
            anchors.rightMargin: 14
            height: posLabel.height + latRow.height + lonRow.height + 14

            Text {
                id: posLabel
                text:  qsTr("VỊ TRÍ")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.family:    Theme.fontFamily
                font.letterSpacing: 2.0
            }

            // LAT row
            Item {
                id: latRow
                anchors.top: posLabel.bottom
                anchors.topMargin: 8
                anchors.left:  parent.left
                anchors.right: parent.right
                height: 18
                Text {
                    text:  "LAT"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    font.family:    Theme.fontFamily
                    anchors.left:            parent.left
                    anchors.verticalCenter:  parent.verticalCenter
                }
                Text {
                    text:  Telemetry.latitude.toFixed(5) + "° N"
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontMicro
                    font.bold:      true
                    font.family:    Theme.fontFamily
                    anchors.right:           parent.right
                    anchors.verticalCenter:  parent.verticalCenter
                }
            }

            // LON row
            Item {
                id: lonRow
                anchors.top: latRow.bottom
                anchors.topMargin: 6
                anchors.left:  parent.left
                anchors.right: parent.right
                height: 18
                Text {
                    text:  "LON"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontNano
                    font.family:    Theme.fontFamily
                    anchors.left:            parent.left
                    anchors.verticalCenter:  parent.verticalCenter
                }
                Text {
                    text:  Telemetry.longitude.toFixed(5) + "° E"
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontMicro
                    font.bold:      true
                    font.family:    Theme.fontFamily
                    anchors.right:           parent.right
                    anchors.verticalCenter:  parent.verticalCenter
                }
            }
        }

        // ── Divider ────────────────────────────────────────────────────────
        ThinDivider {
            id: div3
            anchors.top:   posSection.bottom
            anchors.topMargin: 12
            anchors.left:  parent.left
            anchors.right: parent.right
            anchors.leftMargin:  12
            anchors.rightMargin: 12
        }

        // ── Section: TRẠNG THÁI GPS ────────────────────────────────────────
        Row {
            anchors.top:  div3.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.leftMargin: 14
            spacing: 8

            StatusDot {
                level:    Telemetry.gpsConnected ? "ok" : "err"
                animated: !Telemetry.gpsConnected
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text:  "GPS"
                color: Theme.textSecondary
                font.pixelSize: Theme.fontNano
                font.family:    Theme.fontFamily
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text:  Telemetry.gpsConnected ? qsTr("Kết nối") : qsTr("Mất tín hiệu")
                color: Telemetry.gpsConnected ? Theme.green : Theme.red
                font.pixelSize: Theme.fontNano
                font.bold:      true
                font.family:    Theme.fontFamily
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
