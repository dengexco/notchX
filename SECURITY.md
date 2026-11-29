# Security policy

## Reporting a vulnerability

Please report security problems **privately** through
[GitHub Security Advisories](https://github.com/dengexco/notchX/security/advisories/new),
not as a public issue. Include steps to reproduce and the notchX and macOS versions.
We aim to reply within a week.

## How notchX protects you

- **App Sandbox.** notchX runs sandboxed. It can't read your files except ones you pick
  (shelf, theme or quicklink import) and it can't run shell commands or scripts.
- **Data stays on your Mac.** Tasks, notes, focus history, launcher ranking, quicklinks and
  themes are plain JSON files in the app's container
  (`~/Library/Containers/com.dengexco.notchX/Data/Library/Application Support/notchX`).
  There are no accounts, analytics or telemetry.
- **Opt-in network.** Every network connection is listed in the README's Privacy table.
  Weather, lyrics and Reminders sync are off until you turn them on.
- **Clipboard history** is off by default, lives in memory only, and skips items password
  managers mark as concealed or transient.
- **Shared files are untrusted.** Theme and quicklink imports are size-limited and validated;
  quicklinks can only open `https`, `http` or `mailto` links.
- **Signed updates.** Updates are delivered with Sparkle over HTTPS and must be signed with
  the notchX EdDSA key (see [docs/RELEASING.md](docs/RELEASING.md)).

## Supported versions

Only the latest release receives security fixes.
