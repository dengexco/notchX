//
//  LauncherCommands.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import SwiftUI

struct LauncherCommand {
    let id: String
    let title: String
    let keywords: [String]
    let symbol: String
    let color: Color
    var section: LauncherSection = .commands
    var takesArgument = false
    var showInSuggestions = false
    /// Title when an argument is typed, e.g. "Add task “buy milk”".
    var titleWithArgument: ((String) -> String)?
    /// For commands that list several results (themes, clipboard).
    var expand: ((String) -> [LauncherItem])?
    let run: @MainActor (String) -> Bool

    func item(argument: String, score: Double) -> LauncherItem {
        let shownTitle = (!argument.isEmpty ? titleWithArgument?(argument) : nil) ?? title
        return LauncherItem(id: "cmd:\(id)", title: shownTitle, subtitle: nil, icon: .symbol(symbol, color),
                            section: section, accessory: section == .system ? "System" : "Command", score: score) {
            run(argument)
        }
    }

    func results(for query: String) -> [LauncherItem] {
        let lower = FuzzyMatcher.normalize(query)
        // Keyword + argument: "task buy milk", "tema ocean"
        for keyword in keywords {
            let k = FuzzyMatcher.normalize(keyword)
            if lower == k || lower.hasPrefix(k + " ") {
                let argument = String(query.dropFirst(keyword.count)).trimmingCharacters(in: .whitespaces)
                if let expand { return expand(argument) }
                return [item(argument: takesArgument ? argument : "", score: 1600)]
            }
        }
        // Otherwise fuzzy-match the title and keywords.
        let best = ([title] + keywords).compactMap { FuzzyMatcher.score(query, in: $0) }.max()
        guard let best, best > 15 else { return [] }
        if let expand, takesArgument { return expand("").map { var i = $0; i.score = best; return i } }
        return [item(argument: "", score: best)]
    }
}

@MainActor
enum LauncherCommands {
    /// AI actions. "ask" uses what you type; the others use typed text or, if none, the clipboard.
    static var aiCommands: [LauncherCommand] {
        AIAction.allCases.map { action in
            LauncherCommand(
                id: "ai.\(action.rawValue)", title: action.title, keywords: action.keywords,
                symbol: action.symbol, color: .purple, takesArgument: true,
                titleWithArgument: action == .ask ? { String(localized: "Ask AI: \($0)") } : nil,
                run: { text in
                    let input = action == .ask || !text.isEmpty ? text : (NSPasteboard.general.string(forType: .string) ?? "")
                    guard !(action == .ask && input.isEmpty) else { return true }
                    LauncherController.shared.presentDetail(title: action == .ask ? input : action.title, symbol: action.symbol, color: .purple) { detail in
                        do {
                            try await OnDeviceAI.run(action, text: input) { partial in detail.text = partial }
                        } catch {
                            detail.error = error.localizedDescription
                        }
                    }
                    return true
                })
        }
    }

    static var all: [LauncherCommand] {
        [
            LauncherCommand(
                id: "addTask", title: String(localized: "Add Task…"),
                keywords: ["task", "todo", "görev", "gorev", "add task"], symbol: "checklist", color: .green,
                takesArgument: true, showInSuggestions: true,
                titleWithArgument: { String(localized: "Add task “\($0)”") },
                run: { text in
                    if text.isEmpty { SettingsWindowController.shared.showWindow(); return false }
                    TodoStore.shared.add(text)
                    return false
                }),
            LauncherCommand(
                id: "addNote", title: String(localized: "Quick Note…"),
                keywords: ["note", "not"], symbol: "note.text", color: .yellow,
                takesArgument: true, showInSuggestions: true,
                titleWithArgument: { String(localized: "Save note “\($0)”") },
                run: { text in
                    guard !text.isEmpty else { return true }
                    QuickNotesStore.shared.add(text)
                    return false
                }),
            LauncherCommand(
                id: "floatingNote", title: String(localized: "Open Floating Note"),
                keywords: ["floating note", "yüzen not", "scratchpad", "karalama"], symbol: "note.text.badge.plus", color: .yellow,
                run: { _ in FloatingNoteController.shared.show(); return false }),
            LauncherCommand(
                id: "focus", title: PomodoroManager.shared.isRunning ? String(localized: "Pause Focus") : String(localized: "Start Focus"),
                keywords: ["focus", "odaklan", "pomodoro", "timer", "zamanlayıcı"], symbol: "timer", color: .red,
                showInSuggestions: true,
                run: { _ in PomodoroManager.shared.toggle(); return false }),
            LauncherCommand(
                id: "skipFocus", title: String(localized: "Skip to Next Session"),
                keywords: ["break", "mola", "skip", "atla"], symbol: "forward.end.fill", color: .red,
                run: { _ in PomodoroManager.shared.skip(); return false }),
            LauncherCommand(
                id: "today", title: String(localized: "Open Today"),
                keywords: ["today", "bugün", "bugun", "dashboard", "istatistik", "stats"], symbol: "sun.max.fill", color: .orange,
                showInSuggestions: true,
                run: { _ in SettingsWindowController.shared.showWindow(); return false }),
            LauncherCommand(
                id: "settings", title: String(localized: "notchX Settings"),
                keywords: ["settings", "ayarlar", "preferences", "tercihler"], symbol: "gearshape.fill", color: .gray,
                run: { _ in SettingsWindowController.shared.showWindow(); return false }),
            LauncherCommand(
                id: "theme", title: String(localized: "Change Theme"),
                keywords: ["theme", "tema"], symbol: "paintpalette.fill", color: .purple, takesArgument: true,
                expand: { arg in
                    NotchTheme.allCases.filter { $0 != .custom }.compactMap { theme in
                        let s = arg.isEmpty ? 100 : (FuzzyMatcher.score(arg, in: theme.displayName) ?? -1)
                        guard s >= 0 else { return nil }
                        return LauncherItem(id: "theme:\(theme.rawValue)", title: String(localized: "Theme: \(theme.displayName)"),
                                            subtitle: nil, icon: .symbol("paintpalette.fill", theme.palette.accent),
                                            section: .commands, accessory: "Apply", score: 1600 + s) {
                            Defaults[.notchTheme] = theme
                            return true
                        }
                    }
                },
                run: { _ in true }),
            LauncherCommand(
                id: "clipboard", title: String(localized: "Search Clipboard"),
                keywords: ["clip", "clipboard", "pano"], symbol: "doc.on.clipboard", color: .orange, takesArgument: true,
                expand: { arg in
                    guard Defaults[.clipboardHistoryEnabled] else {
                        return [LauncherItem(id: "clip:enable", title: String(localized: "Turn On Clipboard History"), subtitle: nil,
                                             icon: .symbol("doc.on.clipboard", .orange), section: .clipboard, accessory: "Enable",
                                             score: 1600) {
                            Defaults[.clipboardHistoryEnabled] = true
                            return true
                        }]
                    }
                    let q = FuzzyMatcher.normalize(arg)
                    return ClipboardHistory.shared.entries
                        .filter { q.isEmpty || FuzzyMatcher.normalize($0.text).contains(q) }
                        .enumerated()
                        .map { index, entry in
                            LauncherItem(id: "clip:\(entry.id)", title: entry.text.replacingOccurrences(of: "\n", with: " "),
                                         subtitle: entry.sourceApp, icon: .symbol("doc.on.clipboard", .orange), section: .clipboard,
                                         accessory: "Copy", score: 1600 - Double(index)) {
                                ClipboardHistory.shared.copy(entry)
                                return false
                            }
                        }
                },
                run: { _ in true }),

            // On-device AI and translation
        ] + aiCommands + [
            LauncherCommand(
                id: "translate", title: String(localized: "Translate…"),
                keywords: ["translate", "çevir", "cevir", "tercüme"], symbol: "character.bubble", color: .teal,
                takesArgument: true,
                titleWithArgument: { String(localized: "Translate “\($0)”") },
                run: { text in
                    let input = text.isEmpty ? (NSPasteboard.general.string(forType: .string) ?? "") : text
                    LauncherController.shared.presentDetail(title: String(localized: "Translation"), symbol: "character.bubble", color: .teal) { detail in
                        do {
                            let (result, direction) = try await OnDeviceTranslator.translate(input)
                            detail.text = result
                            detail.error = nil
                            _ = direction
                        } catch {
                            detail.error = error.localizedDescription
                        }
                    }
                    return true
                }),

            // System
            LauncherCommand(
                id: "lock", title: String(localized: "Lock Screen"),
                keywords: ["lock", "kilitle", "ekranı kilitle", "screen saver", "ekran koruyucu"], symbol: "lock.fill", color: .gray,
                section: .system,
                run: { _ in
                    // Starts the screen saver; macOS locks it if "Require password" is on.
                    let url = URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app")
                    NSWorkspace.shared.openApplication(at: url, configuration: .init())
                    return false
                }),
            LauncherCommand(
                id: "dndOn", title: String(localized: "Turn On Do Not Disturb"),
                keywords: ["dnd", "do not disturb", "rahatsız etme", "rahatsiz etme"], symbol: "moon.fill", color: .indigo,
                section: .system,
                run: { _ in FocusModeController.shared.run(Defaults[.focusModeOnShortcut]); return false }),
            LauncherCommand(
                id: "dndOff", title: String(localized: "Turn Off Do Not Disturb"),
                keywords: ["dnd off", "rahatsız etme kapat"], symbol: "moon", color: .indigo,
                section: .system,
                run: { _ in FocusModeController.shared.run(Defaults[.focusModeOffShortcut]); return false }),
            LauncherCommand(
                id: "shortcut", title: String(localized: "Run Shortcut…"),
                keywords: ["shortcut", "kestirme"], symbol: "square.2.layers.3d.fill", color: .pink,
                section: .system, takesArgument: true,
                titleWithArgument: { String(localized: "Run shortcut “\($0)”") },
                run: { name in
                    guard !name.isEmpty else { return true }
                    FocusModeController.shared.run(name)
                    return false
                }),
            LauncherCommand(
                id: "systemSettings", title: String(localized: "Open System Settings"),
                keywords: ["system settings", "sistem ayarları", "sistem ayarlari"], symbol: "gear", color: .gray,
                section: .system,
                run: { _ in
                    if let url = URL(string: "x-apple.systempreferences:") { NSWorkspace.shared.open(url) }
                    return false
                }),
            LauncherCommand(
                id: "quit", title: String(localized: "Quit notchX"),
                keywords: ["quit notchx", "notchx kapat"], symbol: "power", color: .red,
                section: .system,
                run: { _ in NSApp.terminate(nil); return false }),
        ]
    }
}
