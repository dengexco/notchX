<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/lockup-dark.png">
    <img src="docs/screenshots/lockup-light.png" alt="notchX" width="420">
  </picture>
</p>

<p align="center">
  <b>Your notch, supercharged.</b><br>
  Tasks, a Pomodoro focus timer, a keyboard launcher and beautiful themes, living in your Mac's notch.<br>
  Open source, private by design.<br>
  <sub>Created by <b>dengeX</b></sub>
</p>

<p align="center">
  <a href="https://github.com/dengexco/notchX/actions/workflows/ci.yml"><img src="https://github.com/dengexco/notchX/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14+">
  <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL-3.0">
  <img src="https://img.shields.io/badge/languages-English%20·%20Türkçe-lightgrey" alt="English and Turkish">
  <a href="https://buymeacoffee.com/ronnich"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>
</p>

<p align="center"><img src="docs/screenshots/notch-tasks.png" width="640" alt="Tasks in the notch"></p>

## Features

**In the notch**
- **Tasks**: add, check off and focus on to-dos right from the notch. Optional two-way sync with Apple Reminders.
- **Focus timer**: Pomodoro sessions with a cute focus buddy (tomato, cat, ghost, frog, bunny or cloud), per-task pomodoro counts, a closed-notch countdown and optional Do Not Disturb.
- **Notes**: quick notes with Markdown, a floating note window that stays on top, and an opt-in clipboard history that can be saved encrypted.
- Music controls with a visualizer, calendar, file shelf with AirDrop, camera mirror, battery and system HUD replacements, and optional weather.

**Launcher** (`⌘⇧ Space`, changeable in Settings): a command bar that drops down from the notch. Everything that's a paid extra elsewhere is free here.
- **Apps**: fuzzy search; the ones you use most rise to the top.
- **On-device AI**: `ai …`, `summarize`, `fix grammar`, `shorter`, `explain` on what you type or your clipboard, using Apple Intelligence on your Mac. Nothing is sent to a server.
- **Translation**: `translate …` / `çevir …`, on-device.
- **Calculator and units** as you type: `12*(4+3)`, `10 km to mi`, `100 f in c`.
- **Window management**: `left half`, `maximize`, `center`, thirds and quarters.
- **Snippets** with `{date}`, `{time}` and `{clipboard}` placeholders, pasted straight into your app.
- **Emoji search**, **color picker and converter** (`#ff8800`, `rgb(…)`, pick from screen), **today's meetings** with one-click join, and **file search** in folders you choose.
- notchX commands: `task …`, `note …`, `focus`, `theme …`, `clip …`, `floating note`, plus lock screen, Do Not Disturb and running Shortcuts. English and Turkish keywords.
- **Quicklinks**, a simple and safe extension system: keyword + link packs you can share. See [docs/EXTENSIONS.md](docs/EXTENSIONS.md).

**A real Mac app**
- Lives in the notch and menu bar, with no Dock clutter (turn the Dock icon on in Settings if you like). It can open at login and asks for its permissions once, on first launch.
- An animated launch screen and a **Today** dashboard with pomodoros, streaks, a 7-day chart and a weekly recap.
- **Themes**: gradients and soft aurora backgrounds. On a Mac mini or external display, the closed notch can be colored too; on MacBooks it stays black to match the camera. Export and share themes as files.
- **Sync without a server**: point notchX at a folder in iCloud Drive or Dropbox and your tasks, notes, focus history, snippets and quicklinks follow you to your other Mac.
- English and Turkish.

<p align="center">
  <img src="docs/screenshots/notch-focus.png" width="420" alt="Focus timer">
  <img src="docs/screenshots/notch-notes.png" width="420" alt="Notes and clipboard">
</p>
<p align="center">
  <img src="docs/screenshots/launcher.png" width="420" alt="Launcher calculator">
  <img src="docs/screenshots/launcher-window.png" width="420" alt="Window management">
</p>
<p align="center">
  <img src="docs/screenshots/launcher-color.png" width="420" alt="Color converter">
  <img src="docs/screenshots/launcher-search.png" width="420" alt="Launcher search">
</p>
<p align="center"><img src="docs/screenshots/mascots.png" width="640" alt="Focus buddies"></p>
<p align="center"><img src="docs/screenshots/themes.png" width="640" alt="Themes"></p>
<p align="center"><img src="docs/screenshots/today.png" width="480" alt="Today dashboard"></p>

## Privacy

Your data stays on your Mac. notchX has no accounts, analytics or telemetry, and it runs in the macOS App Sandbox.

The app only connects to the network in these cases:

| Feature | Destination | When |
| --- | --- | --- |
| Update check | the notchX appcast (HTTPS, EdDSA-signed updates) | periodically, can be turned off in Settings |
| Album artwork | the artwork URL your player (Spotify, YouTube Music) provides | while music plays |
| Lyrics (off by default) | lrclib.net — receives song title and artist | only if you turn on lyrics |
| Custom visualizers | the Lottie URL you add yourself | only if you add one |
| YouTube Music | `localhost` (Pear Desktop) | only if you choose YouTube Music |
| Weather (off by default) | Open-Meteo — receives the city you picked, rounded to ~1 km; no location permission is used | every 30 min, only if you turn weather on |
| Launcher: web search, links, quicklinks | opens your browser | only when you pick that result |
| AI and translation | nothing — Apple's on-device models | — |
| Folder sync (off by default) | only the folder you choose (e.g. iCloud Drive) | when your data changes |

Tasks, notes, focus history, launcher ranking, snippets, quicklinks and themes are plain files in the app's sandbox container. Clipboard history (off by default) lives in memory unless you choose to keep it, in which case it's encrypted with a key in your Keychain; items password managers mark as private are never recorded. File search only sees folders you add. Window management and pasting use Accessibility permission, which you grant in System Settings. Reminders sync (off by default) goes through Apple's Reminders on your Mac. Anonymous system profiling in the updater is disabled.

## Install

notchX doesn't have signed downloads yet, so for now build it from source (below). Signed, notarized releases with automatic updates are planned; see [docs/RELEASING.md](docs/RELEASING.md).

Requirements: macOS 14 Sonoma or later, Apple Silicon or Intel.

## Building from source

Requires macOS 15.6+ and Xcode 26+.

```bash
git clone https://github.com/dengexco/notchX.git
cd notchX
open notchX.xcodeproj
```

Press `⌘R` to run and `⌘U` to run the tests.

## Support notchX

notchX is free, with no ads and no tracking. If it saves you time, you can support its development:

<a href="https://buymeacoffee.com/ronnich"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee" height="36"></a>

Starring the repo and sharing notchX helps too.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security issues: [SECURITY.md](SECURITY.md).

## License and credits

notchX is created by **dengeX** and licensed under the [GNU General Public License v3.0](LICENSE). Any redistribution, including modified versions, must stay under GPL-3.0 and ship its source.

> notchX is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch) by TheBoredTeam and contributors. It is an independent project and is not affiliated with or endorsed by the Boring Notch team.

- [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter) (BSD-3-Clause) — Now Playing on macOS 15.4+
- [NotchDrop](https://github.com/Lakr233/NotchDrop), [DynamicNotchKit](https://github.com/MrKai77/DynamicNotchKit), [Calendr](https://github.com/pakerwreah/Calendr) (MIT)
- Weather data by [Open-Meteo](https://open-meteo.com) (CC BY 4.0)

Full third-party notices: [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).
