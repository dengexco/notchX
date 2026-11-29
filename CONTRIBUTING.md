# Contributing to notchX

Thanks for helping! notchX is a GPL-3.0 fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch).

## Getting started

Requirements: macOS 15.6+ and Xcode 26+.

```bash
git clone https://github.com/dengexco/notchX.git
cd notchX
open notchX.xcodeproj
```

Run with `⌘R`, test with `⌘U` (or `xcodebuild test -project notchX.xcodeproj -scheme notchX`).

## Where things live

| Folder | What's inside |
| --- | --- |
| `notchX/features/` | notchX's own features: Tasks, Pomodoro, Launcher, Notes, Theme, Weather, Dashboard, Branding |
| `notchX/components/`, `managers/`, `models/` | The notch UI and services inherited from Boring Notch (music, calendar, shelf, HUDs) |
| `notchXTests/` | Unit tests |
| `Configuration/icon/` | Logo and icon renderer |
| `docs/` | Releasing, extensions (quicklinks) |

Many types inherited from Boring Notch still have `Boring…` names (e.g. `BoringViewModel`).
They're internal and will be renamed gradually; new code uses notchX names.

## Guidelines

- **Privacy first.** No analytics. New network access must be opt-in and added to the
  README's Privacy table. Keep the app sandboxed.
- **Localize user-facing text.** Use `Text("…")` / `String(localized: "…")`, and add Turkish
  in `notchX/Localizable.xcstrings` (Xcode fills in new keys when you build).
- **Add tests** for logic (stores, parsing, calculations) in `notchXTests/`.
- **Screenshots:** `notchX --demo-data --snapshots` renders the main screens with sample
  data (never your real data) into the app's temporary folder.
- Keep pull requests focused, and describe how you tested them.

## Reporting bugs

Open an issue with the bug template. For security problems see [SECURITY.md](SECURITY.md).
