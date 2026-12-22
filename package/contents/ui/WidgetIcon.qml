// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// theme, palette and usage: the widget's own symbol, tinted. other: any system icon.
Kirigami.Icon {
    required property var settings
    property color usageColor: settings.normalColor

    readonly property bool symbol: settings.iconStyle !== "other" || !settings.iconName
    source: symbol ? Qt.resolvedUrl("../icons/rings.svg") : settings.iconName
    isMask: symbol
    color: !symbol ? "transparent" : settings.iconStyle === "theme" ? Kirigami.Theme.textColor
        : settings.iconStyle === "usage" ? usageColor
        : settings.useThemeColors ? Kirigami.Theme.highlightColor : settings.normalColor
}
