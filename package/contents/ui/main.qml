// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notification
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import "I18n.js" as I18n
import "Usage.js" as Usage

PlasmoidItem {
    id: root

    readonly property var settings: Plasmoid.configuration
    readonly property string lang: I18n.resolve(settings.language)
    readonly property var accountPrefs: Usage.prefs(settings.accountPrefs)
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    property var rawAccounts: []
    property string error: ""
    property bool loading: false
    property int now: Math.floor(Date.now() / 1000)

    readonly property var accounts: Usage.arrange(rawAccounts, accountPrefs, settings.sortOrder)
        .filter(a => !Usage.isOff(accountPrefs[a.id]))
    readonly property var panelAccounts: accounts.filter(a => Usage.inPanel(accountPrefs[a.id]))
    readonly property var popupAccounts: accounts.filter(a => Usage.inPopup(accountPrefs[a.id]))

    // Only changes to which accounts are read trigger a new reading.
    readonly property string scope: JSON.stringify([
        Array.from(settings.extraDirs || []), Object.keys(accountPrefs).filter(id => Usage.isOff(accountPrefs[id]))])
    onScopeChanged: refresh(false)

    function refresh(force) {
        const script = decodeURIComponent(Qt.resolvedUrl("../code/usage_for_claude.py").toString().replace(/^file:\/\//, ""));
        const command = ["/usr/bin/env", "python3", "-I", script];
        for (const dir of settings.extraDirs || [])
            if (dir) command.push("--extra=" + dir);
        for (const id in accountPrefs)
            if (Usage.isOff(accountPrefs[id])) command.push("--hidden=" + id);
        if (force) command.push("--force");
        loading = true;
        runner.connectSource(command.map(Usage.quote).join(" "));
    }

    // Last percentages that were real: a failed or empty reading must not hide a crossing.
    property var lastSeen: []
    function remember() {
        for (const alert of Usage.alerts(lastSeen, accounts, settings))
            notify(alert);
        lastSeen = accounts.map(account => {
            const old = lastSeen.find(a => a.id === account.id);
            const limits = account.limits.map(l => Usage.hasValue(l) ? l
                : (old && old.limits.find(o => o.key === l.key)) || l);
            return { id: account.id, limits: limits };
        });
    }
    function notify(alert) {
        const label = Usage.limitLabel(alert.limit, lang);
        const popup = notification.createObject(root, {
            title: alert.account.title,
            text: alert.kind === "reset" ? I18n.tr(lang, "resetDone", label)
                : label + ": " + I18n.tr(lang, "used", Math.round(alert.limit.percent) + "%")
                    + "\n" + Usage.resetText(alert.limit, now, lang, I18n.locale(settings.language)),
            urgency: alert.kind === "critical" ? Notification.HighUrgency : Notification.NormalUrgency
        });
        popup.sendEvent();
    }
    Component {
        id: notification
        Notification {
            componentName: "plasma_workspace"
            eventId: "notification"
            iconName: "speedometer"
            autoDelete: true
        }
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            root.loading = connectedSources.length > 0;
            root.now = Math.floor(Date.now() / 1000);
            try {
                root.rawAccounts = JSON.parse(data.stdout).accounts;
                root.remember();
                root.error = "";
            } catch (e) {
                root.error = String(data.stderr).trim().split("\n").pop() || "python3";
            }
        }
    }

    Timer {
        interval: Math.max(1, root.settings.refreshMinutes) * 60000
        running: true
        repeat: true
        onTriggered: root.refresh(false)
    }
    Timer {
        interval: 30000
        running: root.expanded || root.settings.showReset || root.settings.paceMarker
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Math.floor(Date.now() / 1000)
    }
    Component.onCompleted: refresh(false)

    Plasmoid.icon: "speedometer"
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: I18n.tr(root.lang, "refresh")
            icon.name: "view-refresh"
            onTriggered: root.refresh(true)
        }
    ]

    toolTipMainText: I18n.tr(lang, "title")
    toolTipSubText: error ? I18n.tr(lang, "failed", error) : accounts.map(a => a.title + ": "
        + (a.limits.map(l => Usage.limitLabel(l, lang) + " " + Usage.percentText(l, settings.showRemaining)).join(", ") || Usage.problemText(a, lang) || I18n.tr(lang, "noData"))
    ).join("\n")
    toolTipTextFormat: Text.PlainText

    compactRepresentation: CompactView {
        accounts: root.panelAccounts
        settings: root.settings
        now: root.now
        vertical: root.vertical
        thickness: root.vertical ? width : height
        Layout.minimumWidth: root.vertical ? 0 : implicitWidth
        Layout.maximumWidth: root.vertical ? Infinity : implicitWidth
        Layout.minimumHeight: root.vertical ? implicitHeight : 0
        Layout.maximumHeight: root.vertical ? implicitHeight : Infinity
        onToggled: root.expanded = !root.expanded
        onRefreshRequested: root.refresh(true)
    }

    fullRepresentation: FullView {
        accounts: root.popupAccounts
        settings: root.settings
        error: root.error
        loading: root.loading
        now: root.now
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 12
        Layout.preferredWidth: Kirigami.Units.gridUnit * 21
        Layout.preferredHeight: Kirigami.Units.gridUnit * Math.min(38, 5 + ((sideBySide ? 11 : 9) + (root.settings.showHistory ? (sideBySide ? 2 : 3.5) : 0)) * Math.max(1, root.popupAccounts.length))
        onRefreshRequested: root.refresh(true)
        onConfigureRequested: Plasmoid.internalAction("configure").trigger()
    }
}
