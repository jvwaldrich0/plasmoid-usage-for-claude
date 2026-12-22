.pragma library
// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later
.import "I18n.js" as I18n

function quote(text) {
    return "'" + String(text).replace(/'/g, "'\\''") + "'";
}

function prefs(json) {
    try {
        const parsed = JSON.parse(json);
        return parsed && typeof parsed === "object" ? parsed : {};
    } catch (e) {
        return {};
    }
}

function hasValue(limit) {
    return limit.percent !== null && limit.percent !== undefined;
}

// The limits the panel shows for an account.
function pick(limits, metric) {
    if (metric === "highest") {
        const known = limits.filter(l => hasValue(l) && l.key !== "extra");
        return known.length ? [known.reduce((a, b) => b.percent > a.percent ? b : a)] : limits.slice(0, 1);
    }
    return limits.filter(l => metric === "both" ? (l.key === "session" || l.key === "weekly") : l.key === metric);
}

const CHARTS = ["bar", "segments", "battery", "signal", "column", "ring", "rings", "gauge", "pie", "liquid"];

// normal, warning and critical colors
const PALETTES = [
    { name: "Terracotta", colors: ["#D97757", "#E5A50A", "#E01B24"] },
    { name: "Catppuccin", colors: ["#CBA6F7", "#F9E2AF", "#F38BA8"] },
    { name: "Dracula", colors: ["#BD93F9", "#FFB86C", "#FF5555"] },
    { name: "Everforest", colors: ["#A7C080", "#DBBC7F", "#E67E80"] },
    { name: "Gruvbox", colors: ["#B8BB26", "#FABD2F", "#FB4934"] },
    { name: "Material", colors: ["#4CAF50", "#FFC107", "#F44336"] },
    { name: "Neon", colors: ["#00F5D4", "#FEE440", "#FF006E"] },
    { name: "Nord", colors: ["#88C0D0", "#EBCB8B", "#BF616A"] },
    { name: "Rosé Pine", colors: ["#C4A7E7", "#F6C177", "#EB6F92"] },
    { name: "Solarized", colors: ["#268BD2", "#B58900", "#DC322F"] },
    { name: "Tokyo Night", colors: ["#7AA2F7", "#E0AF68", "#F7768E"] }
];

const ACCOUNT_COLORS = ["#D97757", "#3DAEE9", "#2ECC71", "#9B59B6", "#F67400", "#1ABC9C"];

// What a chart shows for an instant while accounts or limits are being removed.
const NO_LIMIT = { key: "", percent: null };
const NO_ACCOUNT = { title: "", plan: "", email: "", status: "ok", limits: [] };

const LOOK_KEYS = ["language", "metric", "chartStyle", "stacked", "oneAtATime", "showRemaining", "showIcon", "iconStyle",
    "iconName", "iconSize", "showAccountName", "nameOnTop", "showMetricName", "showPercent", "showReset", "paceMarker", "barWidth",
    "barHeight", "barRadius", "chartSize", "segmentCount", "accountSpacing", "trackOpacity", "fontSize", "boldText",
    "animations", "pulse", "colorMode", "useThemeColors", "normalColor", "warningColor", "criticalColor", "warningAt",
    "criticalAt"];

// Saved settings overlaid with the ones being edited on a config page (cfg_*).
function draft(saved, page) {
    const out = {};
    for (const key of LOOK_KEYS)
        out[key] = page["cfg_" + key] !== undefined ? page["cfg_" + key] : saved[key];
    return out;
}

function isRound(style) {
    return ["ring", "rings", "gauge", "pie", "liquid"].includes(style);
}

function isFlat(style) {
    return style === "bar" || style === "segments";
}

function clamped(limit) {
    return hasValue(limit) ? Math.max(0, Math.min(100, limit.percent)) : 0;
}

function highest(limits) {
    return limits.reduce((a, b) => clamped(b) > clamped(a) ? b : a);
}

function worst(accounts) {
    return Math.max(0, ...accounts.map(a => a.limits.length ? clamped(highest(a.limits)) : 0));
}

function windowSeconds(limit) {
    return limit.key === "session" ? 5 * 3600 : String(limit.key).startsWith("weekly") ? 7 * 86400 : 0;
}

function elapsed(limit, now) {
    const span = windowSeconds(limit);
    return span && limit.resetsAt ? Math.max(0, Math.min(1, 1 - (limit.resetsAt - now) / span)) : -1;
}

// Sessions show the last day; weekly limits, the last week.
function historySpan(limit) {
    return limit.key === "session" ? 86400 : 7 * 86400;
}

function shortDuration(seconds) {
    const minutes = Math.max(0, Math.round(seconds / 60));
    const d = Math.floor(minutes / 1440), h = Math.floor(minutes % 1440 / 60), m = minutes % 60;
    return d > 0 ? d + "d" + h + "h" : h > 0 ? h + "h" + String(m).padStart(2, "0") : m + "min";
}

// Applies nickname, color and order from the account preferences.
function arrange(accounts, prefs, sortOrder) {
    const list = accounts.map((a, i) => {
        const p = prefs[a.id] || {};
        return Object.assign({}, a, {
            title: p.alias || a.name,
            color: p.color || ACCOUNT_COLORS[i % ACCOUNT_COLORS.length],
            position: p.order !== undefined ? p.order : i
        });
    });
    return list.sort((a, b) => (sortOrder === "highest" ? worst([b]) - worst([a]) : 0) || a.position - b.position);
}

// What happened between two readings, for notifications: warning, critical or reset.
function alerts(before, after, settings) {
    const out = [];
    for (const account of after) {
        const old = before.find(a => a.id === account.id);
        if (!old)
            continue;
        for (const limit of account.limits) {
            const past = old.limits.find(l => l.key === limit.key);
            if (!past || !hasValue(past) || !hasValue(limit))
                continue;
            const crossed = level => past.percent < level && limit.percent >= level;
            if (settings.notifyCritical && crossed(settings.criticalAt))
                out.push({ kind: "critical", account: account, limit: limit });
            else if (settings.notifyWarning && crossed(settings.warningAt))
                out.push({ kind: "warning", account: account, limit: limit });
            else if (settings.notifyReset && past.percent >= settings.warningAt && limit.percent < past.percent
                     && (limit.resetsAt || Infinity) > (past.resetsAt || 0) + 60)
                out.push({ kind: "reset", account: account, limit: limit });
        }
    }
    return out;
}

function inPanel(pref) {
    return !pref || pref.panel !== false;
}

function inPopup(pref) {
    return !pref || pref.popup !== false;
}

// An account unchecked in both places is not requested at all.
function isOff(pref) {
    return !inPanel(pref) && !inPopup(pref);
}

function percentText(limit, remaining) {
    if (!hasValue(limit))
        return "–";
    const used = Math.round(limit.percent);
    return (remaining ? Math.max(0, 100 - used) : used) + "%";
}

function duration(seconds) {
    const minutes = Math.max(1, Math.round(seconds / 60));
    const d = Math.floor(minutes / 1440), h = Math.floor(minutes % 1440 / 60), m = minutes % 60;
    if (d > 0)
        return d + " d" + (h ? " " + h + " h" : "");
    return h > 0 ? h + " h" + (m ? " " + m + " min" : "") : m + " min";
}

function limitLabel(limit, lang) {
    if (limit.key === "session" || limit.key === "extra")
        return I18n.tr(lang, limit.key);
    if (limit.key === "weekly")
        return I18n.tr(lang, "week");
    return limit.model ? I18n.tr(lang, "week") + " · " + limit.model : limit.key.replace(/_/g, " ");
}

function resetText(limit, now, lang, locale) {
    if (!limit.resetsAt)
        return "";
    const date = new Date(limit.resetsAt * 1000);
    const sameDay = date.toDateString() === new Date(now * 1000).toDateString();
    const time = date.toLocaleTimeString(locale, 1); // Locale.ShortFormat
    return I18n.tr(lang, "resets", duration(limit.resetsAt - now),
        sameDay ? time : date.toLocaleDateString(locale, "ddd") + " " + time);
}

function agoText(updatedAt, now, lang) {
    if (!updatedAt)
        return I18n.tr(lang, "never");
    return now - updatedAt < 60 ? I18n.tr(lang, "updatedNow") : I18n.tr(lang, "updatedAgo", duration(now - updatedAt));
}

function problemText(account, lang) {
    return account.problem ? I18n.tr(lang, account.problem, account.detail) : "";
}
