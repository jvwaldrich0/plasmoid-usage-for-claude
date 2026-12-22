// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "I18n.js" as I18n

KCM.SimpleKCM {
    id: page

    property alias cfg_notifyWarning: notifyWarning.checked
    property alias cfg_notifyCritical: notifyCritical.checked
    property alias cfg_notifyReset: notifyReset.checked
    property alias cfg_refreshMinutes: refreshMinutes.value

    readonly property string lang: I18n.resolve(Plasmoid.configuration.language)
    function t(key) {
        return I18n.tr(lang, key);
    }

    Kirigami.FormLayout {
        QQC2.CheckBox { id: notifyWarning; Kirigami.FormData.label: page.t("notifications") + ":"; text: page.t("notifyWarning") + " (" + Plasmoid.configuration.warningAt + "%)" }
        QQC2.CheckBox { id: notifyCritical; text: page.t("notifyCritical") + " (" + Plasmoid.configuration.criticalAt + "%)" }
        QQC2.CheckBox { id: notifyReset; text: page.t("notifyReset") }
        QQC2.SpinBox {
            id: refreshMinutes
            Kirigami.FormData.label: page.t("every") + ":"
            from: 1
            to: 120
            textFromValue: v => v + " min"
            valueFromText: text => parseInt(text) || from
        }
    }
}
