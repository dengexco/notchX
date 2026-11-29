//
//  LauncherSearch.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import EventKit
import SwiftUI

struct LauncherResultGroup: Identifiable {
    let section: LauncherSection
    let items: [LauncherItem]
    var id: Int { section.rawValue }
}

@MainActor
final class LauncherSearch {
    static let shared = LauncherSearch()

    struct AppEntry {
        let name: String
        let url: URL
        let bundleID: String?
        /// Other names to match, e.g. "Calendar" for "Takvim".
        var aliases: [String] = []
    }

    private(set) var apps: [AppEntry] = []
    private var lastIndexed: Date = .distantPast
    private var iconCache: [URL: NSImage] = [:]

    // MARK: App index

    /// Rescans application folders at most once a minute.
    func reindexAppsIfNeeded() {
        guard Date().timeIntervalSince(lastIndexed) > 60 else { return }
        lastIndexed = Date()
        Task.detached(priority: .utility) {
            let found = Self.scanApplications()
            await MainActor.run { self.apps = found }
        }
    }

    nonisolated private static func scanApplications() -> [AppEntry] {
        var roots = ["/Applications", "/Applications/Utilities", "/System/Applications",
                     "/System/Applications/Utilities", "/System/Library/CoreServices/Applications"]
        if let home = getpwuid(getuid())?.pointee.pw_dir {
            roots.append(String(cString: home) + "/Applications")
        }
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppEntry] = []

        func visit(_ dir: URL, depth: Int) {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey],
                                                          options: [.skipsHiddenFiles]) else { return }
            for item in items {
                if item.pathExtension == "app" {
                    let bundle = Bundle(url: item)
                    let id = bundle?.bundleIdentifier
                    let key = id ?? item.path
                    guard !seen.contains(key) else { continue }
                    seen.insert(key)
                    let info = bundle?.infoDictionary
                    if info?["LSUIElement"] as? Bool == true || info?["LSBackgroundOnly"] as? Bool == true { continue }
                    let fileName = item.deletingPathExtension().lastPathComponent
                    // Finder's display name is localized ("Takvim" for Calendar on a Turkish Mac).
                    var name = (FileManager.default.displayName(atPath: item.path) as NSString).deletingPathExtension
                    if name.isEmpty { name = fileName }
                    let aliases = [fileName, info?["CFBundleName"] as? String, info?["CFBundleDisplayName"] as? String]
                        .compactMap { $0 }
                        .filter { $0 != name }
                    result.append(AppEntry(name: name, url: item, bundleID: id, aliases: Array(Set(aliases))))
                } else if depth < 1, (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    visit(item, depth: depth + 1)
                }
            }
        }
        for root in roots { visit(URL(fileURLWithPath: root), depth: 0) }
        // Finder lives in CoreServices with many hidden helpers, so add it on its own.
        let finder = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
        if !seen.contains("com.apple.finder") {
            result.append(AppEntry(name: FileManager.default.displayName(atPath: finder.path).replacingOccurrences(of: ".app", with: ""),
                                   url: finder, bundleID: "com.apple.finder", aliases: ["Finder"]))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func icon(for url: URL) -> NSImage {
        if let cached = iconCache[url] { return cached }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        iconCache[url] = image
        return image
    }

    // MARK: Search

    func search(_ rawQuery: String) -> [LauncherResultGroup] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        var items: [LauncherItem] = []

        if query.isEmpty {
            items += suggestions()
        } else {
            items += calculatorResults(query)
            items += commandResults(query)
            items += appResults(query)
            items += taskResults(query)
            items += noteResults(query)
            items += clipboardResults(query)
            items += quicklinkResults(query)
            items += webResults(query)
            items += extraResults(query)
            items += SystemSettingsPanes.results(for: query)
        }

        // Frecency boost
        let frecency = LauncherFrecency.shared
        items = items.map { var i = $0; i.score += frecency.boost(for: i.id); return i }

        return group(items)
    }

    private func group(_ items: [LauncherItem]) -> [LauncherResultGroup] {
        // One row per id, keeping the best-scored copy.
        var best: [String: LauncherItem] = [:]
        for item in items where (best[item.id]?.score ?? -.infinity) < item.score { best[item.id] = item }
        let items = Array(best.values)
        let bySection = Dictionary(grouping: items, by: \.section)
        let perSectionLimit: [LauncherSection: Int] = [.applications: 8, .clipboard: 5, .notes: 5, .tasks: 5]
        let groups = bySection.map { section, list in
            LauncherResultGroup(section: section,
                                items: Array(list.sorted { $0.score > $1.score }.prefix(perSectionLimit[section] ?? 10)))
        }
        // Calculator always first when present, web always last; others by best score.
        return groups.sorted { a, b in
            if a.section == .calculator { return true }
            if b.section == .calculator { return false }
            if a.section == .web { return false }
            if b.section == .web { return true }
            return (a.items.first?.score ?? 0) > (b.items.first?.score ?? 0)
        }
    }

    // MARK: Sources

    private func suggestions() -> [LauncherItem] {
        let frecency = LauncherFrecency.shared
        let recentApps = apps
            .map { ($0, frecency.boost(for: "app:\($0.bundleID ?? $0.url.path)")) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(5)
            .map { appItem($0.0, score: 100) }
        let core = LauncherCommands.all
            .filter { $0.showInSuggestions }
            .map { $0.item(argument: "", score: 50) }
        return Array(recentApps) + core
    }

    private func calculatorResults(_ q: String) -> [LauncherItem] {
        if let converted = UnitConverter.convert(q) {
            return [copyItem(id: "calc", title: converted.text, subtitle: q, symbol: "arrow.left.arrow.right", section: .calculator, score: 2000)]
        }
        if let value = Calculator.evaluate(q) {
            let text = Calculator.format(value)
            guard text != q.replacingOccurrences(of: " ", with: "") else { return [] }
            return [copyItem(id: "calc", title: text, subtitle: "= \(q)", symbol: "equal.square.fill", section: .calculator, score: 2000)]
        }
        return []
    }

    private func commandResults(_ q: String) -> [LauncherItem] {
        LauncherCommands.all.flatMap { $0.results(for: q) }
    }

    private func appResults(_ q: String) -> [LauncherItem] {
        apps.compactMap { app in
            let best = ([FuzzyMatcher.score(q, in: app.name)] + app.aliases.map { FuzzyMatcher.score(q, in: $0).map { $0 * 0.95 } })
                .compactMap { $0 }.max()
            guard let s = best else { return nil }
            return appItem(app, score: s)
        }
    }

    private func appItem(_ app: AppEntry, score: Double) -> LauncherItem {
        LauncherItem(id: "app:\(app.bundleID ?? app.url.path)", title: app.name, subtitle: nil,
                     icon: .image(icon(for: app.url)), section: .applications, accessory: "Application", score: score) {
            NSWorkspace.shared.openApplication(at: app.url, configuration: NSWorkspace.OpenConfiguration())
            return false
        }
    }

    private func taskResults(_ q: String) -> [LauncherItem] {
        TodoStore.shared.items.filter { !$0.isDone }.compactMap { task in
            guard let s = FuzzyMatcher.score(q, in: task.title), s > 20 else { return nil }
            return LauncherItem(id: "task:\(task.id)", title: task.title, subtitle: nil,
                                icon: .symbol("circle", .green), section: .tasks, accessory: "Mark done", score: s * 0.8) {
                TodoStore.shared.toggle(task.id)
                return false
            }
        }
    }

    private func noteResults(_ q: String) -> [LauncherItem] {
        guard Defaults[.launcherIncludeNotes], q.count >= 2 else { return [] }
        return QuickNotesStore.shared.notes.compactMap { note in
            guard FuzzyMatcher.normalize(note.text).contains(FuzzyMatcher.normalize(q)) else { return nil }
            return copyItem(id: "note:\(note.id)", title: note.text, subtitle: nil, symbol: "note.text", section: .notes, score: 60, color: .yellow)
        }
    }

    private func clipboardResults(_ q: String) -> [LauncherItem] {
        guard Defaults[.launcherIncludeClipboard], Defaults[.clipboardHistoryEnabled], q.count >= 2 else { return [] }
        return ClipboardHistory.shared.entries.compactMap { entry in
            guard FuzzyMatcher.normalize(entry.text).contains(FuzzyMatcher.normalize(q)) else { return nil }
            return LauncherItem(id: "clip:\(entry.id)", title: entry.text.replacingOccurrences(of: "\n", with: " "),
                                subtitle: entry.sourceApp, icon: .symbol("doc.on.clipboard", .orange), section: .clipboard,
                                accessory: "Copy", score: 55) {
                ClipboardHistory.shared.copy(entry)
                return false
            }
        }
    }

    private func quicklinkResults(_ q: String) -> [LauncherItem] {
        let lower = q.lowercased()
        return QuicklinkStore.shared.links.compactMap { link in
            let keyword = link.keyword.lowercased()
            var argument = ""
            var score: Double
            if !keyword.isEmpty, lower == keyword || lower.hasPrefix(keyword + " ") {
                argument = String(q.dropFirst(keyword.count)).trimmingCharacters(in: .whitespaces)
                score = 1500
            } else if let s = FuzzyMatcher.score(q, in: link.name) {
                score = s
            } else {
                return nil
            }
            let title = argument.isEmpty ? link.name : "\(link.name): \(argument)"
            return LauncherItem(id: "link:\(link.id)", title: title, subtitle: link.keyword.isEmpty ? nil : link.keyword,
                                icon: .symbol(link.symbol, .blue), section: .quicklinks, accessory: "Open", score: score) {
                if let url = link.url(query: argument) { NSWorkspace.shared.open(url) }
                return false
            }
        }
    }

    private func webResults(_ q: String) -> [LauncherItem] {
        var items: [LauncherItem] = []
        if let url = Self.urlIfLink(q) {
            items.append(LauncherItem(id: "url", title: url.absoluteString, subtitle: nil, icon: .symbol("safari", .blue),
                                      section: .web, accessory: "Open link", score: 1200) {
                NSWorkspace.shared.open(url)
                return false
            })
        }
        let engine = Defaults[.launcherSearchEngine]
        items.append(LauncherItem(id: "web:\(engine.rawValue)", title: q, subtitle: engine.name,
                                  icon: .symbol("magnifyingglass", .gray), section: .web, accessory: "Search the web", score: 1) {
            if let url = engine.url(for: q) { NSWorkspace.shared.open(url) }
            return false
        })
        return items
    }

    /// "github.com", "https://x.y/z" → URL. Plain words → nil.
    static func urlIfLink(_ q: String) -> URL? {
        guard !q.contains(" "), q.count <= 2000 else { return nil }
        if q.hasPrefix("http://") || q.hasPrefix("https://") { return URL(string: q) }
        let parts = q.split(separator: ".")
        guard parts.count >= 2, let tld = parts.last, tld.count >= 2, tld.allSatisfy(\.isLetter) else { return nil }
        return URL(string: "https://\(q)")
    }

    private func copyItem(id: String, title: String, subtitle: String?, symbol: String, section: LauncherSection,
                          score: Double, color: Color = .accentColor) -> LauncherItem {
        LauncherItem(id: id, title: title, subtitle: subtitle, icon: .symbol(symbol, color), section: section,
                     accessory: "Copy", score: score) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(title, forType: .string)
            return false
        }
    }
}

// MARK: - Extra sources

extension LauncherSearch {
    /// Splits "keyword rest" when the query starts with one of the keywords.
    fileprivate func argument(_ query: String, after keywords: [String]) -> String? {
        let lower = FuzzyMatcher.normalize(query)
        for k in keywords {
            let nk = FuzzyMatcher.normalize(k)
            if lower == nk { return "" }
            if lower.hasPrefix(nk + " ") { return String(query.dropFirst(k.count)).trimmingCharacters(in: .whitespaces) }
        }
        return nil
    }

    func extraResults(_ q: String) -> [LauncherItem] {
        var items: [LauncherItem] = []

        // Emoji: "emoji heart"
        if let arg = argument(q, after: ["emoji", "emoji ara"]) {
            for (i, e) in EmojiIndex.search(arg).enumerated() {
                items.append(LauncherItem(id: "emoji:\(e.character)", title: e.name.capitalized, subtitle: nil, icon: .text(e.character),
                                          section: .emoji, accessory: "Paste", score: 1700 - Double(i)) {
                    LauncherController.shared.copyAndPaste(e.character)
                    return false
                })
            }
        }

        // Colors: "#ff8800", "rgb(…)", "color picker", "colors"
        if let color = ColorTools.parse(q) {
            for (i, format) in ColorTools.formats(color).enumerated() {
                items.append(LauncherItem(id: "color:\(format.0)", title: format.1, subtitle: format.0, icon: .swatch(Color(nsColor: color)),
                                          section: .colors, accessory: "Copy", score: 1900 - Double(i)) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(format.1, forType: .string)
                    RecentColors.add(color.hexString)
                    return false
                })
            }
        }
        let pickScore = ([String(localized: "Pick Color"), "pick color", "color picker", "renk seç", "renk sec"]
            .compactMap { FuzzyMatcher.score(q, in: $0) }.max()) ?? 0
        if pickScore > 15 {
            items.append(LauncherItem(id: "color:pick", title: String(localized: "Pick Color from Screen"), subtitle: String(localized: "Copies the HEX code"),
                                      icon: .symbol("eyedropper", .pink), section: .colors, accessory: "Pick", score: pickScore) {
                LauncherController.shared.hide()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { ColorTools.pickFromScreen() }
                return false
            })
        }
        if argument(q, after: ["colors", "renkler", "recent colors"]) != nil {
            for (i, hex) in Defaults[.launcherRecentColors].enumerated() {
                items.append(LauncherItem(id: "color:recent:\(hex)", title: hex, subtitle: String(localized: "Recent color"), icon: .swatch(Color(hex: hex)),
                                          section: .colors, accessory: "Copy", score: 1600 - Double(i)) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(hex, forType: .string)
                    return false
                })
            }
        }

        // Snippets: keyword, "snippet …", or name match
        let snippetArg = argument(q, after: ["snippet", "snippets", "snip", "metin", "şablon"])
        for snippet in SnippetStore.shared.snippets {
            var score: Double?
            if let snippetArg {
                score = snippetArg.isEmpty ? 1500 : FuzzyMatcher.score(snippetArg, in: snippet.name).map { 1500 + $0 }
            } else if !snippet.keyword.isEmpty, FuzzyMatcher.normalize(q) == FuzzyMatcher.normalize(snippet.keyword) {
                score = 1650
            } else if q.count >= 2, let s = FuzzyMatcher.score(q, in: snippet.name), s > 20 {
                score = s * 0.7
            }
            guard let score else { continue }
            items.append(LauncherItem(id: "snippet:\(snippet.id)", title: snippet.name, subtitle: snippet.text.replacingOccurrences(of: "\n", with: " "),
                                      icon: .symbol("text.quote", .mint), section: .snippets, accessory: "Paste", score: score) {
                LauncherController.shared.copyAndPaste(snippet.expanded())
                return false
            })
        }

        // Calendar: "schedule", "takvim", "toplantı"
        if argument(q, after: ["schedule", "my schedule", "agenda", "meetings", "meeting", "takvimim", "ajanda", "toplantı", "toplanti", "toplantılarım"]) != nil {
            if !CalendarAgenda.hasAccess {
                items.append(LauncherItem(id: "cal:access", title: String(localized: "Allow Calendar Access"), subtitle: nil,
                                          icon: .symbol("calendar", .red), section: .calendar, accessory: "Allow", score: 1700) {
                    Task { _ = try? await EKEventStore().requestFullAccessToEvents() }
                    return true
                })
            } else {
                let events = CalendarAgenda.upcoming()
                if events.isEmpty {
                    items.append(LauncherItem(id: "cal:none", title: String(localized: "No more meetings today or tomorrow"), subtitle: nil,
                                              icon: .symbol("calendar", .red), section: .calendar, accessory: nil, score: 1700) { true })
                }
                for (i, event) in events.enumerated() {
                    let time = event.startDate.formatted(date: Calendar.current.isDateInToday(event.startDate) ? .omitted : .abbreviated, time: .shortened)
                    let hasLink = CalendarAgenda.meetingLink(for: event) != nil
                    items.append(LauncherItem(id: "cal:\(event.calendarItemIdentifier)", title: event.title ?? "", subtitle: time,
                                              icon: .symbol(hasLink ? "video.fill" : "calendar", Color(cgColor: event.calendar.cgColor)),
                                              section: .calendar, accessory: hasLink ? "Join" : "Open", score: 1700 - Double(i)) {
                        CalendarAgenda.open(event)
                        return false
                    })
                }
            }
        }

        // Files: "find report", "dosya fatura"
        if let arg = argument(q, after: ["find", "file", "files", "dosya", "bul"]) {
            let index = FileSearchIndex.shared
            index.reindex()
            if index.folders.isEmpty {
                items.append(LauncherItem(id: "files:setup", title: String(localized: "Choose Folders to Search…"),
                                          subtitle: String(localized: "notchX only searches folders you allow"),
                                          icon: .symbol("folder.badge.plus", .blue), section: .files, accessory: "Settings", score: 1700) {
                    SettingsWindowController.shared.showWindow()
                    return false
                })
            } else if !arg.isEmpty {
                for (entry, score) in index.search(arg) {
                    items.append(LauncherItem(id: "file:\(entry.url.path)", title: entry.name,
                                              subtitle: (entry.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath,
                                              icon: .image(NSWorkspace.shared.icon(forFile: entry.url.path)), section: .files,
                                              accessory: "Open", score: 1500 + score) {
                        NSWorkspace.shared.open(entry.url)
                        return false
                    })
                }
            }
        }

        // Window layouts
        for layout in WindowLayout.allCases {
            guard let s = ([layout.title] + layout.keywords).compactMap({ FuzzyMatcher.score(q, in: $0) }).max(), s > 25 else { continue }
            items.append(LauncherItem(id: "window:\(layout.rawValue)", title: layout.title, subtitle: nil,
                                      icon: .symbol(layout.symbol, .indigo), section: .windows, accessory: "Move Window", score: s * 0.9) {
                layout.apply()
                return false
            })
        }
        return items
    }
}
