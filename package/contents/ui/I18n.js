.pragma library
// SPDX-FileCopyrightText: 2026 Joao V. Waldrich
// SPDX-License-Identifier: GPL-3.0-or-later
.import "Translations.js" as Translations

const FALLBACK = "en-US";

function match(tag) {
    const all = Translations.LANGUAGES;
    const parts = String(tag).replace(/_/g, "-").split("-");
    const base = { no: "nb", nn: "nb", sh: "sr-Latn" }[parts[0]] || parts[0];
    if (base === "en")
        return FALLBACK;
    if (base === "pt")
        return parts.length === 1 || parts.includes("BR") ? "pt-BR" : "pt-PT";
    if (base === "sr" && parts.includes("Latn"))
        return "sr-Latn";
    return all[base] ? base : "";
}

// "" means the system default: its first language we have a translation for, else English.
function resolve(setting) {
    if (setting && Translations.LANGUAGES[setting])
        return setting;
    for (const tag of Qt.locale().uiLanguages) {
        const found = match(tag);
        if (found)
            return found;
    }
    return FALLBACK;
}

function tr(lang, key, a, b) {
    const text = (Translations.LANGUAGES[lang] || {})[key] || Translations.LANGUAGES[FALLBACK][key] || key;
    return text.replace(/%([12])/g, (_, n) => n === "1" ? a : b);
}

function options() {
    const all = Translations.LANGUAGES;
    return Object.keys(all).map(code => ({ text: all[code].name, value: code }))
        .sort((x, y) => x.text.localeCompare(y.text));
}

// A chosen language brings its own time format; the default keeps the system's.
function locale(setting) {
    return setting ? Qt.locale(setting) : Qt.locale();
}
