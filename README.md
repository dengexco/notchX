# notchX

notchX turns your Mac's notch into a live control center, and works like a regular Mac app too:

- **Tasks** in the notch, linked to a **Pomodoro focus timer** with cute mascots, daily stats, streaks and a weekly recap
- **Themes**: gradients and soft "aurora" backgrounds; on displays without a camera notch (Mac mini, external monitors) the closed notch can be colored as well. Themes can be exported and shared.
- **Notes** tab with quick notes and an opt-in clipboard history
- Optional **weather**, **Apple Reminders sync** and **Do Not Disturb while focusing**
- A **Today** dashboard in the main window
- Music controls with a visualizer, calendar, a file shelf with AirDrop, a camera mirror, battery status and system HUD replacements

> notchX is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch) by TheBoredTeam and contributors, released under the GNU GPL v3. It is an independent project and is not affiliated with or endorsed by the Boring Notch team.

## Privacy

Your data stays on your Mac. notchX has no accounts, analytics or telemetry.

The app only connects to the network in these cases:

| Feature | Destination | When |
| --- | --- | --- |
| Update check | the notchX appcast (HTTPS, EdDSA-signed updates) | periodically, can be turned off in Settings |
| Album artwork | the artwork URL your player (Spotify, YouTube Music) provides | while music plays |
| Lyrics (off by default) | lrclib.net — receives song title and artist | only if you turn on lyrics |
| Custom visualizers | the Lottie URL you add yourself | only if you add one |
| YouTube Music | `localhost` (Pear Desktop) | only if you choose YouTube Music |
| Weather (off by default) | Open-Meteo — receives the city you picked, rounded to ~1 km; no location permission is used | every 30 min, only if you turn weather on |

Tasks, notes, focus history and themes are plain JSON files in the app's sandbox container on your Mac. Clipboard history (off by default) lives in memory only, is never written to disk, and skips items password managers mark as private. Reminders sync (off by default) goes through Apple's Reminders on your Mac.

System anonymous profiling in the updater is disabled.

## Requirements

- macOS 14 Sonoma or later
- Apple Silicon or Intel Mac

## Building from source

Requires macOS 15.6+ and Xcode 26+.

```bash
git clone https://github.com/dengexco/notchX.git
cd notchX
open boringNotch.xcodeproj
```

Then press `Cmd + R`. (Internal target and folder names still say `boringNotch`; the built app is `notchX.app`.)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License and credits

notchX is licensed under the [GNU General Public License v3.0](LICENSE). Any redistribution, including modified versions, must stay under GPL-3.0 and ship its source.

- Original project: [Boring Notch](https://github.com/TheBoredTeam/boring.notch) — TheBoredTeam and contributors
- [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter) (BSD-3-Clause) — Now Playing on macOS 15.4+
- [NotchDrop](https://github.com/Lakr233/NotchDrop), [DynamicNotchKit](https://github.com/MrKai77/DynamicNotchKit), [Calendr](https://github.com/pakerwreah/Calendr) (MIT)

Full third-party notices: [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).
