// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQC
import "Usage.js" as Usage

ConfigPage {
    id: page

    property string cfg_colorMode
    property bool cfg_useThemeColors
    property string cfg_normalColor
    property string cfg_warningColor
    property string cfg_criticalColor
    property alias cfg_warningAt: warningAt.value
    property alias cfg_criticalAt: criticalAt.value
    property alias cfg_trackOpacity: trackOpacity.value

    readonly property string palette: {
        if (cfg_useThemeColors)
            return "plasma";
        const now = [cfg_normalColor, cfg_warningColor, cfg_criticalColor].join().toUpperCase();
        const found = Usage.PALETTES.find(p => p.colors.join().toUpperCase() === now);
        return found ? found.name : "custom";
    }
    function apply(colors) {
        cfg_useThemeColors = false;
        [cfg_normalColor, cfg_warningColor, cfg_criticalColor] = colors;
    }

    component Swatch: QQC2.AbstractButton {
        id: swatch
        property var colors
        property bool active
        implicitWidth: Kirigami.Units.gridUnit * 7
        implicitHeight: Kirigami.Units.gridUnit * 3
        background: Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: swatch.hovered ? Kirigami.Theme.hoverColor : Kirigami.Theme.alternateBackgroundColor
            border { width: swatch.active || swatch.activeFocus ? 2 : 1; color: swatch.active || swatch.activeFocus ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2) }
        }
        contentItem: ColumnLayout {
            QQC2.Label { text: swatch.text; Layout.alignment: Qt.AlignHCenter; elide: Text.ElideRight; Layout.maximumWidth: swatch.width - 8 }
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                Repeater {
                    model: swatch.colors
                    Rectangle { required property var modelData; width: Kirigami.Units.gridUnit; height: width; radius: width / 2; color: modelData }
                }
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 4; text: page.t("palette") }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Swatch {
                text: "Plasma"
                colors: [Kirigami.Theme.highlightColor, Kirigami.Theme.neutralTextColor, Kirigami.Theme.negativeTextColor]
                active: page.palette === "plasma"
                onClicked: page.cfg_useThemeColors = true
            }
            Repeater {
                model: Usage.PALETTES
                Swatch {
                    required property var modelData
                    text: modelData.name
                    colors: modelData.colors
                    active: page.palette === modelData.name
                    onClicked: page.apply(modelData.colors)
                }
            }
        }

        Kirigami.FormLayout {
            Layout.fillWidth: true
            ConfigPage.Choice {
                Kirigami.FormData.label: page.t("colorBy") + ":"
                model: [
                    { text: page.t("byUsage"), value: "usage" },
                    { text: page.t("gradient"), value: "gradient" },
                    { text: page.t("account"), value: "account" }
                ]
                selected: page.cfg_colorMode
                onPicked: value => page.cfg_colorMode = value
            }
            KQC.ColorButton {
                Kirigami.FormData.label: page.t("normal") + ":"
                enabled: !page.cfg_useThemeColors
                color: page.cfg_normalColor
                onAccepted: c => page.cfg_normalColor = c.toString()
            }
            RowLayout {
                Kirigami.FormData.label: page.t("warning") + ":"
                KQC.ColorButton {
                    enabled: !page.cfg_useThemeColors
                    color: page.cfg_warningColor
                    onAccepted: c => page.cfg_warningColor = c.toString()
                }
                QQC2.Label { text: "≥" }
                ConfigPage.NumberField { id: warningAt; suffix: "%"; from: 1; to: 100 }
            }
            RowLayout {
                Kirigami.FormData.label: page.t("critical") + ":"
                KQC.ColorButton {
                    enabled: !page.cfg_useThemeColors
                    color: page.cfg_criticalColor
                    onAccepted: c => page.cfg_criticalColor = c.toString()
                }
                QQC2.Label { text: "≥" }
                ConfigPage.NumberField { id: criticalAt; suffix: "%"; from: 1; to: 100 }
            }
            ConfigPage.NumberField { id: trackOpacity; Kirigami.FormData.label: page.t("trackOpacity") + ":"; suffix: "%"; from: 0; to: 100; stepSize: 5 }
        }
    }
}
