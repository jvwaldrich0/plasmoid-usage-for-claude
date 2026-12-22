// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.iconthemes as KIconThemes
import org.kde.kirigami as Kirigami
import "I18n.js" as I18n
import "Usage.js" as Usage

ConfigPage {
    id: page

    property string cfg_metric
    property string cfg_chartStyle
    property string cfg_popupStyle
    property string cfg_iconStyle
    property string cfg_iconName
    property alias cfg_stacked: stacked.checked
    property alias cfg_oneAtATime: oneAtATime.checked
    property alias cfg_showRemaining: showRemaining.checked
    property alias cfg_showIcon: showIcon.checked
    property alias cfg_showAccountName: showAccountName.checked
    property alias cfg_nameOnTop: nameOnTop.checked
    property alias cfg_showMetricName: showMetricName.checked
    property alias cfg_showPercent: showPercent.checked
    property alias cfg_showReset: showReset.checked
    property alias cfg_paceMarker: paceMarker.checked
    property alias cfg_showHistory: showHistory.checked
    property alias cfg_animations: animations.checked
    property alias cfg_pulse: pulse.checked
    property alias cfg_iconSize: iconSize.value
    property alias cfg_chartSize: chartSize.value
    property alias cfg_barWidth: barWidth.value
    property alias cfg_barHeight: barHeight.value
    property alias cfg_barRadius: barRadius.value
    property alias cfg_segmentCount: segmentCount.value
    property alias cfg_accountSpacing: accountSpacing.value
    property alias cfg_fontSize: fontSize.value
    property alias cfg_boldText: boldText.checked

    function charts(extra) {
        return Usage.CHARTS.concat(extra).map(c => ({ text: page.t(c), value: c }));
    }

    Kirigami.FormLayout {
        ConfigPage.Choice {
            Kirigami.FormData.label: page.t("language") + ":"
            model: [{ text: page.t("systemDefault"), value: "" }].concat(I18n.options())
            selected: page.cfg_language
            onPicked: value => page.cfg_language = value
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: page.t("content") }

        ConfigPage.Choice {
            Kirigami.FormData.label: page.t("panelChart") + ":"
            model: page.charts(["number"])
            selected: page.cfg_chartStyle
            onPicked: value => page.cfg_chartStyle = value
        }
        ConfigPage.Choice {
            Kirigami.FormData.label: page.t("popupChart") + ":"
            model: page.charts([])
            selected: page.cfg_popupStyle
            onPicked: value => page.cfg_popupStyle = value
        }
        ConfigPage.Choice {
            Kirigami.FormData.label: page.t("panelLimit") + ":"
            model: [
                { text: page.t("session") + " + " + page.t("week"), value: "both" },
                { text: page.t("session"), value: "session" },
                { text: page.t("week"), value: "weekly" },
                { text: page.t("highest"), value: "highest" }
            ]
            selected: page.cfg_metric
            onPicked: value => page.cfg_metric = value
        }
        QQC2.CheckBox { id: showRemaining; text: page.t("showRemaining") }
        QQC2.CheckBox { id: stacked; text: page.t("stacked") }
        QQC2.CheckBox { id: oneAtATime; text: page.t("oneAtATime") }
        QQC2.CheckBox { id: showAccountName; text: page.t("accountName") }
        QQC2.CheckBox { id: nameOnTop; text: page.t("nameOnTop"); enabled: showAccountName.checked }
        QQC2.CheckBox { id: showMetricName; text: page.t("limitName") }
        QQC2.CheckBox { id: showPercent; text: page.t("percentage"); enabled: page.cfg_chartStyle !== "number" }
        QQC2.CheckBox { id: showReset; text: page.t("showReset") }
        QQC2.CheckBox { id: paceMarker; text: page.t("paceMarker") }
        QQC2.CheckBox { id: showHistory; text: page.t("history") }
        QQC2.CheckBox { id: animations; text: page.t("animations") }
        QQC2.CheckBox { id: pulse; text: page.t("pulse"); enabled: animations.checked }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: page.t("icon") }

        QQC2.CheckBox { id: showIcon; text: page.t("show") }
        RowLayout {
            enabled: showIcon.checked
            ConfigPage.Choice {
                model: [
                    { text: page.t("iconPalette"), value: "palette" },
                    { text: page.t("iconTheme"), value: "theme" },
                    { text: page.t("iconUsage"), value: "usage" },
                    { text: page.t("iconOther"), value: "other" }
                ]
                selected: page.cfg_iconStyle
                onPicked: value => page.cfg_iconStyle = value
            }
            QQC2.Button {
                visible: page.cfg_iconStyle === "other"
                icon.name: page.cfg_iconName || "document-open"
                text: page.t("change")
                onClicked: iconDialog.open()
            }
        }
        ConfigPage.NumberField { id: iconSize; Kirigami.FormData.label: page.t("iconSize") + ":"; from: 0; to: 128; zeroText: page.t("automatic"); enabled: showIcon.checked }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: page.t("size") }

        ConfigPage.NumberField { id: barWidth; Kirigami.FormData.label: page.t("barWidth") + ":"; from: 16; to: 400; stepSize: 4; enabled: Usage.isFlat(page.cfg_chartStyle) }
        ConfigPage.NumberField { id: chartSize; Kirigami.FormData.label: page.t("chartSize") + ":"; from: 0; to: 128; zeroText: page.t("automatic"); enabled: !Usage.isFlat(page.cfg_chartStyle) && page.cfg_chartStyle !== "number" }
        ConfigPage.NumberField { id: barHeight; Kirigami.FormData.label: page.t("thickness") + ":"; from: 2; to: 40 }
        ConfigPage.NumberField { id: barRadius; Kirigami.FormData.label: page.t("corners") + ":"; from: 0; to: 20 }
        ConfigPage.NumberField { id: segmentCount; Kirigami.FormData.label: page.t("blocks") + ":"; from: 3; to: 40; suffix: "" }
        ConfigPage.NumberField { id: accountSpacing; Kirigami.FormData.label: page.t("spacing") + ":"; from: 0; to: 80 }
        ConfigPage.NumberField { id: fontSize; Kirigami.FormData.label: page.t("font") + ":"; from: 0; to: 32; zeroText: page.t("automatic") }
        QQC2.CheckBox { id: boldText; text: page.t("boldText") }
    }

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: name => { if (name) page.cfg_iconName = name; }
    }
}
