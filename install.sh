#!/bin/sh
# SPDX-FileCopyrightText: 2026 Joao V. Waldrich
# SPDX-License-Identifier: GPL-3.0-or-later
# Installs or upgrades the widget for the current user. No sudo needed.
set -e
cd "$(dirname "$0")"
id=lu.waldrich.usageforclaude
if kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet -u package
    echo "Upgraded. If the widget is already on a panel, reload Plasma to use the new version:"
    echo "  systemctl --user restart plasma-plasmashell.service"
else
    kpackagetool6 -t Plasma/Applet -i package
    echo "Installed. Right-click your panel, choose Add Widgets and search for Usage for Claude."
fi
