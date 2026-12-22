// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.configuration
import org.kde.plasma.plasmoid
import "../ui/I18n.js" as I18n

ConfigModel {
    id: categories
    readonly property string lang: I18n.resolve(Plasmoid.configuration.language)

    ConfigCategory { name: I18n.tr(categories.lang, "appearance"); icon: "preferences-desktop-theme-global"; source: "ConfigAppearance.qml" }
    ConfigCategory { name: I18n.tr(categories.lang, "colors"); icon: "preferences-desktop-color"; source: "ConfigColors.qml" }
    ConfigCategory { name: I18n.tr(categories.lang, "accounts"); icon: "system-users"; source: "ConfigAccounts.qml" }
    ConfigCategory { name: I18n.tr(categories.lang, "notifications"); icon: "preferences-desktop-notification"; source: "ConfigAlerts.qml" }
}
