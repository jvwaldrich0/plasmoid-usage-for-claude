// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "Usage.js" as Usage

// Draws one limit, or a group of them as concentric rings, in the chosen style.
Item {
    id: chart

    required property var group
    required property var settings
    property string style: "bar"
    property string accountColor: ""
    property int now: 0
    property bool big: false
    property real stroke: Math.min(settings.barHeight, Math.min(width, height) / (style === "rings" ? 4.4 * group.length : 4))

    readonly property var limit: group[0]
    readonly property bool known: Usage.hasValue(limit)
    readonly property real used: Usage.clamped(limit)
    readonly property real target: settings.showRemaining && known ? 100 - used : used
    property real shown: target
    Behavior on shown {
        enabled: chart.settings.animations
        NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
    }

    readonly property color fillColor: tone(used)
    readonly property color trackColor: Qt.alpha(Kirigami.Theme.textColor, settings.trackOpacity / 100)
    // Share of the window already gone, or -1 when there is no marker to draw.
    readonly property real pace: settings.paceMarker && now > 0 ? Usage.elapsed(limit, now) : -1
    readonly property real pacePosition: settings.showRemaining ? 1 - pace : pace

    // The color follows usage even when the chart shows what is left.
    function tone(percent) {
        const s = settings, theme = s.useThemeColors;
        const normal = theme ? Kirigami.Theme.highlightColor : Qt.color(s.normalColor);
        const warning = theme ? Kirigami.Theme.neutralTextColor : Qt.color(s.warningColor);
        const critical = theme ? Kirigami.Theme.negativeTextColor : Qt.color(s.criticalColor);
        if (s.colorMode === "account" && accountColor)
            return Qt.color(accountColor);
        if (s.colorMode === "gradient")
            return percent <= s.warningAt ? mix(normal, warning, percent / s.warningAt)
                : mix(warning, critical, (percent - s.warningAt) / Math.max(1, s.criticalAt - s.warningAt));
        return percent >= s.criticalAt ? critical : percent >= s.warningAt ? warning : normal;
    }
    function mix(a, b, t) {
        const k = Math.max(0, Math.min(1, t));
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }

    SequentialAnimation on opacity {
        running: chart.settings.pulse && chart.settings.animations && chart.visible
            && chart.group.some(l => Usage.clamped(l) >= chart.settings.criticalAt)
        loops: Animation.Infinite
        onRunningChanged: if (!running) chart.opacity = 1
        NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({ segments: segments, signal: signalBars, battery: battery, pie: pie, liquid: liquid,
            ring: arcs, rings: arcs, gauge: arcs })[chart.style] || bar
    }

    component PaceMark: Rectangle {
        property bool upright: false
        visible: chart.pace >= 0
        color: Kirigami.Theme.textColor
        x: upright ? -1 : Math.round((parent.width - width) * chart.pacePosition)
        y: upright ? Math.round((parent.height - height) * (1 - chart.pacePosition)) : -1
        width: upright ? parent.width + 2 : 2
        height: upright ? 2 : parent.height + 2
    }

    component Fill: Rectangle {
        property bool upright: false
        gradient: Gradient {
            orientation: upright ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0; color: chart.settings.colorMode === "gradient" ? chart.tone(upright ? chart.used : 0) : chart.fillColor }
            GradientStop { position: 0.5; color: chart.settings.colorMode === "gradient" ? chart.tone(chart.used / 2) : chart.fillColor }
            GradientStop { position: 1; color: chart.settings.colorMode === "gradient" ? chart.tone(upright ? 0 : chart.used) : chart.fillColor }
        }
    }

    Component {
        id: bar
        Item {
            id: rail
            readonly property bool upright: chart.style === "column"
            readonly property real corner: Math.min(chart.settings.barRadius, Math.min(width, height) / 2)
            Rectangle { anchors.fill: parent; radius: rail.corner; color: chart.trackColor }
            Fill {
                upright: rail.upright
                anchors.bottom: parent.bottom
                radius: rail.corner
                visible: chart.shown > 0
                width: rail.upright ? rail.width : Math.max(rail.height, rail.width * chart.shown / 100)
                height: rail.upright ? Math.max(rail.width, rail.height * chart.shown / 100) : rail.height
            }
            PaceMark { upright: rail.upright }
        }
    }

    Component {
        id: segments
        Item {
            Row {
                id: blocks
                readonly property int count: Math.max(2, chart.settings.segmentCount)
                spacing: Math.max(1, Math.round(chart.width / count / 6))
                Repeater {
                    model: blocks.count
                    Rectangle {
                        required property int index
                        // A block lights up as soon as it starts: 1% must not look like zero.
                        readonly property bool lit: chart.shown > index * 100 / blocks.count
                        width: (chart.width - blocks.spacing * (blocks.count - 1)) / blocks.count
                        height: chart.height
                        radius: Math.min(chart.settings.barRadius, width / 2, height / 2)
                        color: !lit ? chart.trackColor : chart.settings.colorMode === "gradient"
                            ? chart.tone((index + 1) * 100 / blocks.count) : chart.fillColor
                    }
                }
            }
            PaceMark {}
        }
    }

    Component {
        id: signalBars
        Row {
            id: steps
            readonly property int count: 5
            spacing: Math.max(1, chart.width / 16)
            Repeater {
                model: steps.count
                Rectangle {
                    required property int index
                    readonly property bool lit: chart.shown > index * 100 / steps.count
                    anchors.bottom: parent.bottom
                    width: (chart.width - steps.spacing * (steps.count - 1)) / steps.count
                    height: chart.height * (index + 1.5) / (steps.count + 0.5)
                    radius: Math.min(chart.settings.barRadius, width / 3)
                    color: !lit ? chart.trackColor : chart.settings.colorMode === "gradient"
                        ? chart.tone((index + 1) * 100 / steps.count) : chart.fillColor
                }
            }
        }
    }

    Component {
        id: battery
        Item {
            id: cell
            readonly property real line: chart.big ? 2 : 1.5
            Rectangle {
                id: shell
                width: parent.width - nub.width - 1
                height: parent.height
                radius: Math.min(height / 3, chart.settings.barRadius + cell.line)
                color: "transparent"
                border { width: cell.line; color: Qt.alpha(Kirigami.Theme.textColor, 0.6) }
                Item {
                    anchors { fill: parent; margins: cell.line + 1.5 }
                    Fill {
                        height: parent.height
                        width: parent.width * chart.shown / 100
                        radius: Math.min(chart.settings.barRadius, height / 4, width / 2)
                    }
                    PaceMark {}
                }
            }
            Rectangle {
                id: nub
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.max(2, parent.height / 7)
                height: parent.height * 0.4
                radius: width / 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.6)
            }
        }
    }

    Component {
        id: arcs
        Item {
            Repeater {
                model: chart.style === "rings" ? chart.group.length : 1

                Shape {
                    id: dial
                    required property int index
                    readonly property var modelData: chart.group[index] || chart.limit
                    readonly property bool gauge: chart.style === "gauge"
                    readonly property real start: gauge ? 150 : -90
                    readonly property real sweep: gauge ? 240 : 360
                    readonly property real r: Math.max(1, Math.min(width, height) / 2 - chart.stroke / 2 - index * chart.stroke * 1.35)
                    readonly property real used: Usage.clamped(modelData)
                    property real shown: chart.settings.showRemaining && Usage.hasValue(modelData) ? 100 - used : used
                    Behavior on shown {
                        enabled: chart.settings.animations
                        NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
                    }
                    readonly property real pace: chart.pace >= 0 ? Usage.elapsed(modelData, chart.now) : -1

                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: chart.trackColor
                        strokeWidth: chart.stroke
                        fillColor: "transparent"
                        capStyle: dial.gauge ? ShapePath.RoundCap : ShapePath.FlatCap
                        PathAngleArc { centerX: dial.width / 2; centerY: dial.height / 2; radiusX: dial.r; radiusY: dial.r; startAngle: dial.start; sweepAngle: dial.sweep }
                    }
                    ShapePath {
                        strokeColor: dial.shown > 0 ? chart.tone(dial.used) : "transparent"
                        strokeWidth: chart.stroke
                        fillColor: "transparent"
                        // Flat cap on rings: a round one makes 95% look like a full circle.
                        capStyle: dial.gauge ? ShapePath.RoundCap : ShapePath.FlatCap
                        PathAngleArc { centerX: dial.width / 2; centerY: dial.height / 2; radiusX: dial.r; radiusY: dial.r; startAngle: dial.start; sweepAngle: dial.sweep * dial.shown / 100 }
                    }
                    ShapePath {
                        strokeColor: dial.pace >= 0 ? Kirigami.Theme.textColor : "transparent"
                        strokeWidth: chart.stroke + 2
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathAngleArc {
                            centerX: dial.width / 2; centerY: dial.height / 2; radiusX: dial.r; radiusY: dial.r
                            startAngle: dial.start + dial.sweep * (chart.settings.showRemaining ? 1 - dial.pace : dial.pace) - sweepAngle / 2
                            sweepAngle: Math.min(20, 115 / dial.r)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: pie
        Item {
            id: disc
            readonly property real r: Math.min(width, height) / 2
            Rectangle { anchors.centerIn: parent; width: disc.r * 2; height: width; radius: disc.r; color: chart.trackColor }
            // An arc stroked as wide as the radius fills the slice, 100% included.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: chart.shown > 0 ? chart.fillColor : "transparent"
                    strokeWidth: disc.r
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap
                    PathAngleArc { centerX: disc.width / 2; centerY: disc.height / 2; radiusX: disc.r / 2; radiusY: disc.r / 2; startAngle: -90; sweepAngle: 360 * chart.shown / 100 }
                }
            }
        }
    }

    Component {
        id: liquid
        Canvas {
            id: tank
            property real phase: 0
            readonly property real level: chart.shown
            readonly property color water: chart.fillColor
            readonly property color glass: chart.trackColor
            onLevelChanged: requestPaint()
            onWaterChanged: requestPaint()
            onGlassChanged: requestPaint()
            onPhaseChanged: requestPaint()
            // Waves only move in the popup: a panel that repaints forever would drain the battery.
            NumberAnimation on phase {
                running: chart.big && chart.settings.animations && tank.visible
                from: 0; to: 2 * Math.PI; duration: 2600; loops: Animation.Infinite
            }
            onPaint: {
                const ctx = getContext("2d");
                const r = Math.min(width, height) / 2, cx = width / 2, cy = height / 2;
                ctx.reset();
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                ctx.fillStyle = glass;
                ctx.fill();
                if (level <= 0)
                    return;
                ctx.clip();
                const swell = level >= 100 ? 0 : r * 0.07, top = cy + r - 2 * r * level / 100;
                for (const layer of [0, 1]) {
                    ctx.globalAlpha = layer ? 1 : 0.45;
                    ctx.beginPath();
                    ctx.moveTo(cx - r, cy + r);
                    for (let x = -r; x <= r; x += 1)
                        ctx.lineTo(cx + x, top + swell * Math.sin(x / r * Math.PI * 1.3 + phase + (layer ? 0 : 2)) - (layer ? 0 : swell * 0.6));
                    ctx.lineTo(cx + r, cy + r);
                    ctx.closePath();
                    ctx.fillStyle = water;
                    ctx.fill();
                }
            }
        }
    }
}
