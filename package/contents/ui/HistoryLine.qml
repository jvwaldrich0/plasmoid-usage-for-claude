// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// Area chart of past readings: points are [timestamp, percent].
Item {
    id: line
    required property var points
    required property color lineColor
    required property int now
    required property int span

    readonly property var path: points.map(p => Qt.point(
        Math.max(0, width * (1 - (now - p[0]) / span)), 1 + (height - 2) * (1 - Math.min(100, p[1]) / 100)))

    Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: Kirigami.Theme.textColor; opacity: 0.15 }
    Shape {
        anchors.fill: parent
        visible: line.path.length > 1
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: Qt.alpha(line.lineColor, 0.2)
            PathPolyline {
                path: line.path.length > 1 ? [Qt.point(line.path[0].x, line.height)].concat(line.path,
                    [Qt.point(line.path[line.path.length - 1].x, line.height)]) : []
            }
        }
        ShapePath {
            strokeColor: line.lineColor
            strokeWidth: 1.5
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: line.path }
        }
    }
}
