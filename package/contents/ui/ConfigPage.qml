// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "I18n.js" as I18n
import "Usage.js" as Usage

// Settings page with a live preview of the panel on top.
KCM.SimpleKCM {
    id: page

    property string cfg_language: Plasmoid.configuration.language
    readonly property var draft: Usage.draft(Plasmoid.configuration, page)
    // Follows the picker right away, before Apply.
    readonly property string lang: I18n.resolve(cfg_language)
    function t(key) {
        return I18n.tr(lang, key);
    }

    component NumberField: QQC2.SpinBox {
        property string suffix: " px"
        property string zeroText: ""
        textFromValue: v => v === 0 && zeroText ? zeroText : v + suffix
        valueFromText: text => parseInt(text) || from
    }
    // Options: [{ text, value }]
    component Choice: QQC2.ComboBox {
        property string selected
        signal picked(string value)
        textRole: "text"
        valueRole: "value"
        currentIndex: model.findIndex(o => o.value === selected)
        onActivated: picked(currentValue)
    }

    header: QQC2.Control {
        padding: Kirigami.Units.largeSpacing
        contentItem: Rectangle {
            implicitHeight: 40 + Kirigami.Units.largeSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: Kirigami.Theme.alternateBackgroundColor
            clip: true
            CompactView {
                anchors.centerIn: parent
                width: implicitWidth
                height: 40
                thickness: 40
                // Shrinks to fit when the settings make it wider than the page.
                scale: Math.min(1, (parent.width - Kirigami.Units.largeSpacing) / Math.max(1, implicitWidth))
                settings: page.draft
                now: 1000000
                accounts: [
                    { title: "Personal", status: "ok", color: Usage.ACCOUNT_COLORS[0], limits: [
                        { key: "session", short: "5h", percent: 32, resetsAt: 1007000 }, { key: "weekly", short: "7d", percent: 78, resetsAt: 1250000 }] },
                    { title: "Work", status: "ok", color: Usage.ACCOUNT_COLORS[1], limits: [
                        { key: "session", short: "5h", percent: 94, resetsAt: 1002500 }, { key: "weekly", short: "7d", percent: 51, resetsAt: 1400000 }] }
                ]
            }
        }
    }
}
