<div align="center">

<img src="docs/banner.svg" alt="Usage for Claude: your Claude Code limits, live in your Plasma panel" width="100%">

[![Tests](https://github.com/jvwaldrich0/plasmoid-usage-for-claude/actions/workflows/tests.yml/badge.svg)](https://github.com/jvwaldrich0/plasmoid-usage-for-claude/actions/workflows/tests.yml)
![KDE Plasma 6](https://img.shields.io/badge/KDE_Plasma-6-1D99F3?logo=kde&logoColor=white)
![Wayland and X11](https://img.shields.io/badge/Wayland_%26_X11-tested-3DAEE9)
![41 languages](https://img.shields.io/badge/languages-41-D97757)
[![GPL-3.0-or-later license](https://img.shields.io/badge/license-GPL--3.0--or--later-green)](LICENSE)

**A KDE Plasma 6 widget that finds your Claude Code accounts by itself<br>and shows how much of each limit you have used.**

<sub>Unofficial community project, not affiliated with or endorsed by Anthropic.</sub>

[Install](#install) · [Charts](#charts) · [Make it yours](#make-it-yours) · [How it works](#how-it-works) · [Privacy](#privacy)

<a href="docs/demo.mp4"><img src="docs/demo.webp" alt="15-second tour: two accounts in the panel, the popup with every limit, the chart styles and palettes, and a usage alert" width="100%"></a>

</div>

## Why

You have a personal plan, a work plan, maybe one more. Each has a 5-hour session limit and a weekly limit, and the usual way to check them is to stop and type `/usage` in each account. This widget keeps all of them in sight.

- **No setup.** It finds `~/.claude`, any `~/.claude-*` folder and the profiles created by [Orca](https://github.com/stablyai/orca). The same account found twice shows up once.
- **All your limits.** Session, week and per-model weekly limits, with the time until each one resets.
- **History.** A small graph of recent usage under every limit.
- **Alerts.** Get a notification when a limit gets tight, or when it resets.
- **No tokens spent.** Reading your usage costs nothing.

<div align="center">
<img src="docs/popup-bar.png" alt="Popup with bars and usage history" width="32%">
<img src="docs/popup-rings.png" alt="Popup with concentric rings" width="32%">
<img src="docs/popup-liquid.png" alt="Popup with liquid charts" width="32%">
</div>

## Install

You need:

- **KDE Plasma 6**, on Wayland or X11 (developed and tested on 6.7)
- **[Claude Code](https://claude.com/claude-code)**, signed in with a subscription such as Pro, Max or Team. API keys have no session or weekly limits to show.
- **Python 3**, with no extra packages

```bash
git clone https://github.com/jvwaldrich0/plasmoid-usage-for-claude.git
cd plasmoid-usage-for-claude
./install.sh
```

Then right-click the panel, choose **Add Widgets** and search for **Usage for Claude**.

**Update:** run `git pull && ./install.sh`, then restart Plasma so it loads the new version:

```bash
systemctl --user restart plasma-plasmashell.service
```

**Remove:** `kpackagetool6 -t Plasma/Applet -r lu.waldrich.usageforclaude`

## Charts

Pick one for the panel and another for the popup.

| Chart | In the panel |
|---|---|
| Bar | <img src="docs/panel-bar.png" alt="Bar" width="480"> |
| Blocks | <img src="docs/panel-segments.png" alt="Blocks" width="480"> |
| Battery | <img src="docs/panel-battery.png" alt="Battery" width="480"> |
| Signal bars | <img src="docs/panel-signal.png" alt="Signal bars" width="480"> |
| Column | <img src="docs/panel-column.png" alt="Column" width="480"> |
| Ring | <img src="docs/panel-ring.png" alt="Ring" width="480"> |
| Concentric rings | <img src="docs/panel-rings.png" alt="Concentric rings" width="480"> |
| Gauge | <img src="docs/panel-gauge.png" alt="Gauge" width="480"> |
| Pie | <img src="docs/panel-pie.png" alt="Pie" width="480"> |
| Liquid | <img src="docs/panel-liquid.png" alt="Liquid" width="480"> |
| Number only | <img src="docs/panel-number.png" alt="Number only" width="480"> |

## Make it yours

Every change shows in a live preview before you apply it.

<div align="center">
<img src="docs/settings-appearance.png" alt="Appearance settings" width="49%">
<img src="docs/settings-colors.png" alt="Color settings with ready-made palettes" width="49%">
</div>

| | What you can change |
|---|---|
| **Colors** | Your Plasma theme, 11 palettes (Terracotta, Catppuccin, Dracula, Everforest, Gruvbox, Material, Neon, Nord, Rosé Pine, Solarized, Tokyo Night) or your own. Color by usage level, by gradient or by account. |
| **Icon** | The rings in your text color, in your palette or following your usage, or any icon from your system. |
| **Layout** | Horizontal and vertical panels, accounts side by side or stacked, account name beside or above the charts, one account at a time with the mouse wheel, and every size. |
| **Content** | Used or remaining, percentage, time until reset, and a marker for how much of the window has passed, so you can see if you are ahead of your pace. |
| **Accounts** | Nickname, color and order; choose which ones appear in the panel, in the popup, or nowhere. |
| **Motion** | Smooth transitions, and an optional pulse when a limit is critical. |
| **Alerts** | At the warning level, at the critical level, and when a busy limit resets. |

<div align="center"><img src="docs/notification.png" alt="Notification: Work, session 92% used" width="380"></div>

**Mouse:** click opens the popup, middle-click refreshes, and the wheel switches accounts when you show one at a time.

## Languages

The widget follows your system language, or you can choose one in the settings: US English, Brazilian Portuguese and 39 more European languages and variants.

The translations have not been reviewed by native speakers yet, so corrections are very welcome. They all live in [`Translations.js`](package/contents/ui/Translations.js).

## How it works

The widget never talks to Anthropic. **Claude Code does**, with its own sign-in:

1. A small Python script finds your Claude Code folders.
2. For each account it runs Claude Code's own command, `claude -p "/usage"`, which spends no tokens.
3. It reads the numbers Claude Code saved in its `.claude.json` file and hands them to the widget.

That file is internal to Claude Code, so an update there can break the widget until it is fixed here.

To use an account in another folder, add its `CLAUDE_CONFIG_DIR` under **Accounts**.

## Privacy

- The widget never opens the file with your sign-in (`.credentials.json`). A test checks that.
- It makes no network requests of its own and has no telemetry.
- From `.claude.json` it uses your account profile (name, email, plan) and the last usage reading. Nothing leaves your machine.
- Its cache in `~/.cache/usage-for-claude` holds usage numbers and account IDs.

## Contributing

Ideas, bug reports and translations are welcome in the [issues](https://github.com/jvwaldrich0/plasmoid-usage-for-claude/issues). To run the tests:

```bash
python3 -m unittest discover tests
```

## License

Copyright (C) 2026 Joao V. Waldrich

This program is free software: you can redistribute it and/or modify it under the terms of the [GNU General Public License](LICENSE) as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It comes with no warranty.

Usage for Claude is an independent, unofficial project. It is not affiliated with, sponsored by or endorsed by Anthropic. "Claude" and "Claude Code" are trademarks of Anthropic, mentioned here only to say what the widget works with.
