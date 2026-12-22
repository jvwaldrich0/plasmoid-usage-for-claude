// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "I18n.js" as I18n
import "Usage.js" as Usage

ColumnLayout {
    id: full

    required property var accounts
    required property var settings
    required property string error
    required property bool loading
    required property int now

    readonly property bool sideBySide: !Usage.isFlat(settings.popupStyle)

    readonly property string lang: I18n.resolve(settings.language)

    function valueText(limit) {
        const percent = Usage.percentText(limit, settings.showRemaining);
        return Usage.hasValue(limit) ? I18n.tr(lang, settings.showRemaining ? "left" : "used", percent) : percent;
    }
    function windowText(limit) {
        return Usage.hasValue(limit) ? Usage.resetText(limit, now, lang, I18n.locale(settings.language)) : I18n.tr(lang, "windowOver");
    }

    signal refreshRequested()
    signal configureRequested()

    spacing: Kirigami.Units.largeSpacing

    RowLayout {
        Layout.fillWidth: true
        WidgetIcon {
            settings: full.settings
            usageColor: Usage.worst(full.accounts) >= full.settings.criticalAt ? full.settings.criticalColor
                : Usage.worst(full.accounts) >= full.settings.warningAt ? full.settings.warningColor : full.settings.normalColor
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }
        Kirigami.Heading {
            Layout.fillWidth: true
            level: 3
            text: I18n.tr(full.lang, "title")
        }
        PC.BusyIndicator {
            visible: full.loading
            running: visible
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
        }
        PC.ToolButton {
            icon.name: "view-refresh"
            display: PC.AbstractButton.IconOnly
            text: I18n.tr(full.lang, "refresh")
            enabled: !full.loading
            onClicked: full.refreshRequested()
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
        }
        PC.ToolButton {
            icon.name: "configure"
            display: PC.AbstractButton.IconOnly
            text: I18n.tr(full.lang, "configure")
            onClicked: full.configureRequested()
            PC.ToolTip.text: text
            PC.ToolTip.visible: hovered
        }
    }

    PC.Label {
        visible: text !== ""
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: full.error !== "" ? I18n.tr(full.lang, "failed", full.error)
            : full.accounts.length === 0 && !full.loading
                ? I18n.tr(full.lang, "noAccounts") : ""
    }

    PC.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            // Counting instead of passing the list keeps the charts alive between readings, so they animate.
            Repeater {
                model: full.accounts.length

                ColumnLayout {
                    id: card
                    required property int index
                    readonly property var modelData: full.accounts[index] || Usage.NO_ACCOUNT
                    readonly property var tiles: !full.sideBySide || !modelData.limits.length ? []
                        : full.settings.popupStyle === "rings" ? [modelData.limits] : modelData.limits.map(l => [l])
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Separator {
                        visible: card.index > 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PC.Label {
                            text: card.modelData.title
                            textFormat: Text.PlainText
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        PC.Label {
                            text: card.modelData.plan
                            opacity: 0.7
                        }
                    }
                    PC.Label {
                        visible: full.settings.showEmail && text !== ""
                        Layout.fillWidth: true
                        text: card.modelData.email
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        elide: Text.ElideMiddle
                    }

                    Flow {
                        visible: full.sideBySide
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.largeSpacing

                        Repeater {
                            model: card.tiles.length

                            Column {
                                id: tile
                                required property int index
                                readonly property var modelData: card.tiles[index] || [Usage.NO_LIMIT]
                                readonly property string style: full.settings.popupStyle
                                width: modelData.length > 1 ? card.width : (card.width - Kirigami.Units.largeSpacing) / 2
                                spacing: 2

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Kirigami.Units.gridUnit * 5
                                    height: width
                                    UsageChart {
                                        id: dial
                                        anchors.centerIn: parent
                                        width: tile.style === "column" ? Kirigami.Units.gridUnit : parent.width
                                        height: tile.style === "battery" ? parent.height * 0.5 : tile.style === "signal" ? parent.height * 0.8 : parent.height
                                        stroke: 9
                                        big: true
                                        style: tile.style
                                        group: tile.modelData
                                        settings: full.settings
                                        accountColor: card.modelData.color || ""
                                        now: full.now
                                    }
                                    PC.Label {
                                        anchors.centerIn: parent
                                        visible: ["ring", "gauge", "liquid"].includes(tile.style)
                                        font.bold: true
                                        style: tile.style === "liquid" ? Text.Outline : Text.Normal
                                        styleColor: Kirigami.Theme.backgroundColor
                                        text: Usage.percentText(tile.modelData[0], full.settings.showRemaining)
                                    }
                                }
                                Grid {
                                    id: captions
                                    columns: Math.min(2, tile.modelData.length)
                                    spacing: Kirigami.Units.largeSpacing
                                    Repeater {
                                        model: tile.modelData.length
                                        Column {
                                            id: caption
                                            required property int index
                                            readonly property var modelData: tile.modelData[index] || Usage.NO_LIMIT
                                            width: (tile.width - captions.spacing * (captions.columns - 1)) / captions.columns
                                            PC.Label {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                                text: Usage.limitLabel(caption.modelData, full.lang) + " · " + full.valueText(caption.modelData)
                                            }
                                            PC.Label {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                wrapMode: Text.Wrap
                                                font: Kirigami.Theme.smallFont
                                                opacity: 0.7
                                                text: full.windowText(caption.modelData)
                                            }
                                            HistoryLine {
                                                visible: full.settings.showHistory && points.length > 1
                                                width: parent.width
                                                height: Kirigami.Units.gridUnit * 1.4
                                                points: caption.modelData.history || []
                                                lineColor: dial.tone(Usage.clamped(caption.modelData))
                                                now: full.now
                                                span: Usage.historySpan(caption.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Repeater {
                        model: full.sideBySide ? 0 : card.modelData.limits.length

                        ColumnLayout {
                            id: entry
                            required property int index
                            readonly property var modelData: card.modelData.limits[index] || Usage.NO_LIMIT
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                PC.Label {
                                    text: Usage.limitLabel(entry.modelData, full.lang)
                                    textFormat: Text.PlainText
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                PC.Label { text: full.valueText(entry.modelData) }
                            }
                            UsageChart {
                                id: strip
                                Layout.fillWidth: true
                                implicitHeight: 8
                                big: true
                                style: full.settings.popupStyle
                                group: [entry.modelData]
                                settings: full.settings
                                accountColor: card.modelData.color || ""
                                now: full.now
                            }
                            PC.Label {
                                visible: text !== ""
                                text: full.windowText(entry.modelData)
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                            }
                            HistoryLine {
                                visible: full.settings.showHistory && points.length > 1
                                Layout.fillWidth: true
                                implicitHeight: Kirigami.Units.gridUnit * 1.4
                                points: entry.modelData.history || []
                                lineColor: strip.fillColor
                                now: full.now
                                span: Usage.historySpan(entry.modelData)
                            }
                        }
                    }

                    PC.Label {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        wrapMode: Text.Wrap
                        font: Kirigami.Theme.smallFont
                        readonly property bool failed: !!card.modelData.problem
                        color: failed ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                        opacity: failed ? 1 : 0.5
                        text: (failed ? Usage.problemText(card.modelData, full.lang) + " · " : "")
                            + Usage.agoText(card.modelData.updatedAt, full.now, full.lang)
                    }
                }
            }
        }
    }
}
