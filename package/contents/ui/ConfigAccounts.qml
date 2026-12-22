// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQC
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import "I18n.js" as I18n
import "Usage.js" as Usage

KCM.SimpleKCM {
    id: page

    property string cfg_accountPrefs
    property var cfg_extraDirs: []
    property string cfg_sortOrder
    property alias cfg_showEmail: showEmail.checked

    readonly property string lang: I18n.resolve(Plasmoid.configuration.language)
    function t(key) {
        return I18n.tr(lang, key);
    }

    property var found: []
    property bool loaded: false

    function pref(id) {
        return Usage.prefs(cfg_accountPrefs)[id] || {};
    }
    function setPref(id, key, value) {
        const all = Usage.prefs(cfg_accountPrefs);
        all[id] = Object.assign({}, all[id], { [key]: value });
        cfg_accountPrefs = JSON.stringify(all);
    }
    readonly property var sorted: Usage.arrange(found, Usage.prefs(cfg_accountPrefs), "manual")
    // Rows follow this list, so typing a nickname does not rebuild the field being edited.
    property var rows: []
    function move(index, step) {
        const ids = rows.map(a => a.id);
        ids.splice(index + step, 0, ids.splice(index, 1)[0]);
        ids.forEach((id, i) => setPref(id, "order", i));
        rows = sorted;
    }
    function list() {
        const script = decodeURIComponent(Qt.resolvedUrl("../code/usage_for_claude.py").toString().replace(/^file:\/\//, ""));
        const command = ["/usr/bin/env", "python3", "-I", script, "--list"];
        for (const dir of cfg_extraDirs || [])
            if (dir) command.push("--extra=" + dir);
        runner.connectSource(command.map(Usage.quote).join(" "));
    }
    onCfg_extraDirsChanged: list()
    Component.onCompleted: list()

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            try { page.found = JSON.parse(data.stdout).accounts; } catch (e) { page.found = []; }
            page.rows = page.sorted;
            page.loaded = true;
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.t("accountsHint")
        }
        QQC2.Label {
            visible: page.loaded && page.found.length === 0
            text: page.t("noData")
        }

        Repeater {
            model: page.rows

            RowLayout {
                id: row
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                QQC2.ToolButton {
                    icon.name: "go-up"
                    display: QQC2.AbstractButton.IconOnly
                    text: page.t("moveUp")
                    enabled: row.index > 0
                    onClicked: page.move(row.index, -1)
                }
                QQC2.ToolButton {
                    icon.name: "go-down"
                    display: QQC2.AbstractButton.IconOnly
                    text: page.t("moveDown")
                    enabled: row.index < page.rows.length - 1
                    onClicked: page.move(row.index, 1)
                }
                KQC.ColorButton {
                    color: row.modelData.color
                    onAccepted: c => page.setPref(row.modelData.id, "color", c.toString())
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: row.modelData.name + (row.modelData.plan ? " · " + row.modelData.plan : "")
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        text: (row.modelData.email ? row.modelData.email + " · " : "") + row.modelData.origins.join(", ")
                    }
                }
                QQC2.TextField {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                    placeholderText: page.t("nickname")
                    Component.onCompleted: text = page.pref(row.modelData.id).alias || ""
                    onTextEdited: page.setPref(row.modelData.id, "alias", text.trim())
                }
                QQC2.CheckBox {
                    text: page.t("panel")
                    Component.onCompleted: checked = Usage.inPanel(page.pref(row.modelData.id))
                    onToggled: page.setPref(row.modelData.id, "panel", checked)
                }
                QQC2.CheckBox {
                    text: page.t("popup")
                    Component.onCompleted: checked = Usage.inPopup(page.pref(row.modelData.id))
                    onToggled: page.setPref(row.modelData.id, "popup", checked)
                }
            }
        }

        Kirigami.Separator { Layout.fillWidth: true }

        RowLayout {
            QQC2.Label { text: page.t("order") + ":" }
            QQC2.ComboBox {
                textRole: "text"
                valueRole: "value"
                model: [{ text: page.t("manual"), value: "manual" }, { text: page.t("highest"), value: "highest" }]
                currentIndex: model.findIndex(o => o.value === page.cfg_sortOrder)
                onActivated: page.cfg_sortOrder = currentValue
            }
        }
        QQC2.CheckBox { id: showEmail; text: page.t("showEmail") }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.t("extraDirs")
        }
        QQC2.TextArea {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 4
            placeholderText: "~/claude-2"
            Component.onCompleted: text = Array.from(page.cfg_extraDirs || []).join("\n")
            onEditingFinished: page.cfg_extraDirs = text.split("\n").map(s => s.trim()).filter(s => s)
        }
    }
}
