// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import "I18n.js" as I18n
import "Usage.js" as Usage

MouseArea {
    id: compact

    required property var accounts
    required property var settings
    property int now: 0
    property bool vertical: false
    property real thickness: 0
    property int current: 0

    // One at a time: the wheel moves through the accounts.
    readonly property var visibleAccounts: settings.oneAtATime && accounts.length > 1
        ? [accounts[((current % accounts.length) + accounts.length) % accounts.length]] : accounts
    readonly property real cross: thickness > 0 ? thickness : (vertical ? width : height)
    // A vertical panel fits one account per row, with charts as wide as the panel.
    readonly property bool stacked: vertical || settings.stacked
    readonly property string style: settings.chartStyle
    readonly property bool round: Usage.isRound(style)
    // These use the full height, so an account's limits sit side by side.
    readonly property bool sideBySide: !Usage.isFlat(style)
    readonly property int rows: Math.max(1, sideBySide ? (stacked ? visibleAccounts.length : 1) : stacked
        ? visibleAccounts.reduce((sum, a) => sum + Math.max(1, groups(a).length), 0)
        : visibleAccounts.reduce((most, a) => Math.max(most, groups(a).length), 1))
    readonly property real rowHeight: vertical
        ? (sideBySide && style !== "number" ? Math.min(cross - 4, Kirigami.Units.gridUnit * 2) : Kirigami.Units.gridUnit * 0.9)
        : (cross - nameHeight * (stacked ? visibleAccounts.length : 1)) / rows
    // The name takes its own line above the charts, so the charts shrink to leave room.
    readonly property bool nameOnTop: settings.nameOnTop && settings.showAccountName && !vertical
    readonly property real nameHeight: !nameOnTop ? 0
        : Math.min(baseFont.font.pixelSize * 1.2, cross / (stacked ? Math.max(1, visibleAccounts.length) : 1) * 0.36)
    // Width over height of the charts that are not flat bars.
    readonly property real aspect: style === "signal" ? 1.1 : style === "battery" ? 1.5 : 1
    readonly property bool showNumber: settings.showPercent || style === "number"
    readonly property real besideNumber: cross - 4 - (showNumber ? percentSize.width + Kirigami.Units.smallSpacing : 0)
    // A narrow vertical panel has no room beside the chart, so the number goes below it.
    readonly property bool numberBelow: vertical && showNumber && style !== "number" && besideNumber < Kirigami.Units.gridUnit * 1.2
    readonly property real chartSpace: !vertical ? Infinity : numberBelow ? cross - 4 : besideNumber
    readonly property real dialSize: Math.min(chartSpace / aspect,
        settings.chartSize > 0 ? Math.min(settings.chartSize, rowHeight) : rowHeight * 0.85)
    readonly property int fontPixels: settings.fontSize > 0 ? settings.fontSize
        : Math.round(Math.max(8, Math.min(baseFont.font.pixelSize, rowHeight * 0.75, cross * 0.4)))
    readonly property string lang: I18n.resolve(settings.language)

    signal toggled()
    signal refreshRequested()

    // Each group is one chart: a single limit, or all of them for concentric rings.
    function groups(account) {
        const limits = Usage.pick(account.limits, settings.metric);
        return settings.chartStyle === "rings" ? (limits.length ? [limits] : []) : limits.map(l => [l]);
    }
    function chartWidth() {
        if (vertical && !sideBySide)
            return chartSpace;
        return style === "column" ? Math.max(4, settings.barHeight) : sideBySide ? dialSize * aspect : settings.barWidth;
    }
    function chartHeight() {
        return round ? dialSize : style === "column" || style === "signal" ? dialSize * 0.9
            : style === "battery" ? dialSize * 0.65 : Math.min(settings.barHeight, rowHeight - 1);
    }

    implicitWidth: vertical ? thickness : content.implicitWidth + Kirigami.Units.smallSpacing * 2
    implicitHeight: vertical ? content.implicitHeight + Kirigami.Units.smallSpacing * 2 : thickness

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => mouse.button === Qt.MiddleButton ? refreshRequested() : toggled()
    property int wheelLeft: 0
    onWheel: wheel => {
        if (!settings.oneAtATime) {
            wheel.accepted = false;
            return;
        }
        // Touchpads send many small steps; one notch is 120.
        wheelLeft += wheel.angleDelta.y;
        while (Math.abs(wheelLeft) >= 120) {
            current += wheelLeft > 0 ? -1 : 1;
            wheelLeft += wheelLeft > 0 ? -120 : 120;
        }
    }

    component Label: Text {
        textFormat: Text.PlainText
        color: Kirigami.Theme.textColor
        font { family: Kirigami.Theme.defaultFont.family; pixelSize: compact.fontPixels; bold: compact.settings.boldText }
    }

    Grid {
        id: content
        anchors.centerIn: parent
        columns: compact.vertical ? 1 : 2
        spacing: Kirigami.Units.smallSpacing * 1.5
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        WidgetIcon {
            visible: compact.settings.showIcon || compact.accounts.length === 0
            settings: compact.settings
            usageColor: probe.tone(Usage.worst(compact.accounts))
            width: Math.min(compact.cross - 2, compact.settings.iconSize > 0 ? compact.settings.iconSize : Kirigami.Units.iconSizes.medium)
            height: width
        }

        Grid {
            visible: compact.visibleAccounts.length > 0
            columns: compact.stacked ? 1 : Math.max(1, compact.visibleAccounts.length)
            columnSpacing: compact.settings.accountSpacing
            rowSpacing: compact.vertical ? compact.settings.accountSpacing : 0
            verticalItemAlignment: Grid.AlignVCenter

            // Counting instead of passing the list keeps the charts alive between readings, so they animate.
            Repeater {
                model: compact.visibleAccounts.length

                Grid {
                    id: cell
                    required property int index
                    readonly property var modelData: compact.visibleAccounts[index] || Usage.NO_ACCOUNT
                    readonly property var groups: compact.groups(modelData)

                    columns: compact.vertical || compact.nameOnTop ? 1 : 2
                    columnSpacing: Kirigami.Units.smallSpacing
                    verticalItemAlignment: Grid.AlignVCenter
                    horizontalItemAlignment: compact.vertical ? Grid.AlignHCenter : Grid.AlignLeft
                    // Stale numbers (expired sign-in, no network) are dimmed.
                    opacity: modelData.status === "ok" ? 1 : 0.55

                    Label {
                        visible: compact.settings.showAccountName
                        text: cell.modelData.title
                        elide: Text.ElideRight
                        font.pixelSize: compact.nameOnTop && compact.settings.fontSize === 0 ? Math.max(7, compact.nameHeight * 0.85) : compact.fontPixels
                        height: compact.nameOnTop ? compact.nameHeight : implicitHeight
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: compact.vertical ? Text.AlignHCenter : Text.AlignLeft
                        width: compact.vertical ? compact.cross - 4
                            : compact.stacked && !compact.nameOnTop ? names.width : Math.min(implicitWidth, Kirigami.Units.gridUnit * 8)
                    }

                    Grid {
                        columns: compact.sideBySide && !compact.vertical ? Math.max(1, cell.groups.length) : 1
                        columnSpacing: Kirigami.Units.smallSpacing * 1.5

                        Label {
                            visible: cell.modelData.limits.length === 0
                            text: I18n.tr(compact.lang, "noData")
                            opacity: 0.6
                        }
                        Repeater {
                            model: cell.groups.length

                            Item {
                                id: line
                                required property int index
                                readonly property var modelData: cell.groups[index] || [Usage.NO_LIMIT]
                                readonly property var main: Usage.highest(modelData)
                                implicitWidth: parts.implicitWidth
                                implicitHeight: compact.numberBelow ? parts.implicitHeight : compact.rowHeight

                                Grid {
                                    id: parts
                                    anchors.centerIn: parent
                                    columns: compact.numberBelow ? 1 : 4
                                    columnSpacing: Kirigami.Units.smallSpacing
                                    horizontalItemAlignment: Grid.AlignHCenter
                                    verticalItemAlignment: Grid.AlignVCenter

                                    Label {
                                        visible: compact.settings.showMetricName && !compact.vertical && line.modelData.length === 1
                                        width: Math.max(shortName.width, implicitWidth)
                                        text: line.main.short
                                        opacity: 0.7
                                    }
                                    UsageChart {
                                        visible: compact.style !== "number"
                                        style: compact.style
                                        group: line.modelData
                                        settings: compact.settings
                                        accountColor: cell.modelData.color || ""
                                        now: compact.now
                                        width: compact.chartWidth()
                                        height: compact.chartHeight()
                                    }
                                    Label {
                                        visible: compact.showNumber
                                        width: percentSize.width
                                        horizontalAlignment: compact.numberBelow ? Text.AlignHCenter : compact.sideBySide ? Text.AlignLeft : Text.AlignRight
                                        text: Usage.percentText(line.main, compact.settings.showRemaining)
                                    }
                                    Label {
                                        visible: compact.settings.showReset && !compact.vertical
                                        width: Math.max(resetSize.width, implicitWidth)
                                        opacity: 0.7
                                        text: line.main.resetsAt && compact.now ? Usage.shortDuration(line.main.resetsAt - compact.now) : ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Only lends its color scale to the icon.
    UsageChart { id: probe; visible: false; group: [{ percent: 0 }]; settings: compact.settings }

    // Fixed widths keep the bars aligned across rows.
    Text { id: baseFont; visible: false; font.pixelSize: Kirigami.Theme.defaultFont.pixelSize > 0 ? Kirigami.Theme.defaultFont.pixelSize : 13 }
    Label { id: percentSize; visible: false; text: "100%" }
    Label { id: shortName; visible: false; text: "5h" }
    Label { id: resetSize; visible: false; text: "4h59" }
    Column {
        id: names
        visible: false
        Repeater {
            model: compact.visibleAccounts
            Label {
                required property var modelData
                text: modelData.title
                width: Math.min(implicitWidth, Kirigami.Units.gridUnit * 8)
            }
        }
    }
}
