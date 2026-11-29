# Extending the launcher with quicklinks

Quicklinks are notchX's simple extension system. A quicklink is a keyword plus a link;
`{query}` is replaced with what you type after the keyword.

| Typed in the launcher | Opens |
| --- | --- |
| `gh swiftui` | `https://github.com/search?q=swiftui` |
| `wiki istanbul` | `https://en.wikipedia.org/w/index.php?search=istanbul` |

Add, edit, import and export them in **Settings › Launcher › Quicklinks**.

## Sharing a pack

Export writes a JSON file you can share or commit to a repository:

```json
{
  "format": "notchX-quicklinks",
  "version": 1,
  "quicklinks": [
    {
      "id": "6F1C2C3E-0000-4000-8000-000000000001",
      "name": "Search MDN",
      "keyword": "mdn",
      "urlTemplate": "https://developer.mozilla.org/search?q={query}",
      "symbol": "book"
    }
  ]
}
```

- `symbol` is an [SF Symbol](https://developer.apple.com/sf-symbols/) name.
- Only `https`, `http` and `mailto` links are accepted, so a pack can't run code or open files.
- Imports are limited to 200 quicklinks and 500 KB; invalid entries are skipped.

## Built-in commands

| Type | Does |
| --- | --- |
| `task <text>` / `görev <text>` | Adds a task |
| `note <text>` / `not <text>` | Saves a quick note |
| `focus` / `odaklan` | Starts or pauses the focus timer |
| `theme <name>` / `tema <name>` | Switches the notch theme |
| `clip <text>` / `pano <text>` | Searches clipboard history |
| `shortcut <name>` / `kestirme <name>` | Runs a macOS Shortcut |
| `lock`, `dnd`, `system settings` | System actions |
| `12*7`, `10 km to mi`, `100 f in c` | Calculator and unit conversion |
