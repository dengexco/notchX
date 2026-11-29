//
//  LauncherModels.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    static let toggleLauncher = Self("nx.toggleLauncher", default: .init(.space, modifiers: [.command, .shift]))
}

enum WebSearchEngine: String, CaseIterable, Identifiable, Defaults.Serializable {
    case duckDuckGo, google, bing, startpage, ecosia

    var id: String { rawValue }

    var name: String {
        switch self {
        case .duckDuckGo: return "DuckDuckGo"
        case .google: return "Google"
        case .bing: return "Bing"
        case .startpage: return "Startpage"
        case .ecosia: return "Ecosia"
        }
    }

    func url(for query: String) -> URL? {
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        switch self {
        case .duckDuckGo: return URL(string: "https://duckduckgo.com/?q=\(q)")
        case .google: return URL(string: "https://www.google.com/search?q=\(q)")
        case .bing: return URL(string: "https://www.bing.com/search?q=\(q)")
        case .startpage: return URL(string: "https://www.startpage.com/do/search?q=\(q)")
        case .ecosia: return URL(string: "https://www.ecosia.org/search?q=\(q)")
        }
    }
}

extension Defaults.Keys {
    static let launcherEnabled = Key<Bool>("nx.launcherEnabled", default: true)
    static let launcherSearchEngine = Key<WebSearchEngine>("nx.launcherSearchEngine", default: .duckDuckGo)
    static let launcherIncludeClipboard = Key<Bool>("nx.launcherIncludeClipboard", default: true)
    static let launcherIncludeNotes = Key<Bool>("nx.launcherIncludeNotes", default: true)
}

enum LauncherSection: Int, Comparable {
    case top, calculator, colors, commands, applications, calendar, snippets, emoji, files, tasks, notes, clipboard, quicklinks, windows, system, web

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .top: return "Top Hit"
        case .calculator: return "Calculator"
        case .commands: return "notchX"
        case .applications: return "Applications"
        case .tasks: return "Tasks"
        case .notes: return "Notes"
        case .clipboard: return "Clipboard"
        case .quicklinks: return "Quicklinks"
        case .system: return "System"
        case .web: return "Web"
        case .colors: return "Color"
        case .calendar: return "Calendar"
        case .snippets: return "Snippets"
        case .emoji: return "Emoji"
        case .files: return "Files"
        case .windows: return "Window Management"
        }
    }
}

enum LauncherIcon {
    case image(NSImage)
    case text(String)
    case swatch(Color)
    case symbol(String, Color)
    case mark
}

struct LauncherItem: Identifiable {
    /// Stable id, also used to remember how often an item is picked.
    let id: String
    let title: String
    var subtitle: String?
    let icon: LauncherIcon
    let section: LauncherSection
    /// Text on the right, e.g. "Application" or "↩ Copy".
    var accessory: LocalizedStringKey?
    var score: Double
    /// Return true to keep the launcher open after running.
    let run: @MainActor () -> Bool
}

/// Remembers which results you pick, so they rank higher next time.
@MainActor
final class LauncherFrecency {
    static let shared = LauncherFrecency()

    private struct Entry: Codable {
        var count: Int
        var last: Date
    }

    private var entries: [String: Entry]
    private let url = AppSupport.url(for: "launcher-usage.json")

    private init() {
        entries = AppSupport.load([String: Entry].self, from: url) ?? [:]
    }

    func record(_ id: String) {
        var e = entries[id] ?? Entry(count: 0, last: .distantPast)
        e.count += 1
        e.last = Date()
        entries[id] = e
        // Keep the file small.
        if entries.count > 500 {
            let keep = entries.sorted { $0.value.last > $1.value.last }.prefix(400)
            entries = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
        AppSupport.save(entries, to: url)
    }

    /// Bonus added to a match score.
    func boost(for id: String) -> Double {
        guard let e = entries[id] else { return 0 }
        let days = Date().timeIntervalSince(e.last) / 86_400
        let recency = days < 1 ? 1.0 : days < 7 ? 0.6 : days < 30 ? 0.3 : 0.1
        return log2(Double(e.count) + 1) * 40 * recency
    }

    func clear() {
        entries.removeAll()
        AppSupport.save(entries, to: url)
    }
}

// MARK: - Quicklinks (extension system)

/// A user-defined command that opens a URL. `{query}` in the template is replaced
/// with whatever you type after the keyword, e.g. keyword "gh" + "swift" →
/// https://github.com/search?q=swift. Quicklinks only open links; they can't run code.
struct Quicklink: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    var name: String
    var keyword: String
    var urlTemplate: String
    var symbol: String = "link"

    var needsQuery: Bool { urlTemplate.contains("{query}") }

    func url(query: String) -> URL? {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let string = urlTemplate.replacingOccurrences(of: "{query}", with: encoded)
        guard let url = URL(string: string), let scheme = url.scheme?.lowercased(),
              ["https", "http", "mailto"].contains(scheme) else { return nil }
        return url
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && name.count <= 80 && keyword.count <= 30 && urlTemplate.count <= 2000
            && url(query: "test") != nil
    }
}

struct QuicklinkPack: Codable {
    var format = "notchX-quicklinks"
    var version = 1
    var quicklinks: [Quicklink]
}

@MainActor
final class QuicklinkStore: ObservableObject {
    static let shared = QuicklinkStore()

    @Published var links: [Quicklink] { didSet { AppSupport.save(links, to: url) } }
    private let url = AppSupport.url(for: "quicklinks.json")

    private init() {
        links = AppSupport.load([Quicklink].self, from: AppSupport.url(for: "quicklinks.json")) ?? Self.defaults
    }

    static let defaults: [Quicklink] = [
        Quicklink(name: "Search GitHub", keyword: "gh", urlTemplate: "https://github.com/search?q={query}", symbol: "chevron.left.forwardslash.chevron.right"),
        Quicklink(name: "Wikipedia", keyword: "wiki", urlTemplate: "https://en.wikipedia.org/w/index.php?search={query}", symbol: "book"),
        Quicklink(name: "YouTube", keyword: "yt", urlTemplate: "https://www.youtube.com/results?search_query={query}", symbol: "play.rectangle"),
        Quicklink(name: "Maps", keyword: "map", urlTemplate: "https://www.openstreetmap.org/search?query={query}", symbol: "map"),
    ]

    func add(_ link: Quicklink) { links.append(link) }

    func reload() {
        if let saved = AppSupport.load([Quicklink].self, from: url), saved != links { links = saved }
    }
    func remove(_ id: UUID) { links.removeAll { $0.id == id } }

    func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(QuicklinkPack(quicklinks: links))
    }

    /// Imports a pack; invalid entries are skipped. Returns how many were added.
    @discardableResult
    func importData(_ data: Data) throws -> Int {
        let pack = try JSONDecoder().decode(QuicklinkPack.self, from: data)
        guard pack.format == "notchX-quicklinks" else { throw CocoaError(.fileReadCorruptFile) }
        let fresh = pack.quicklinks.prefix(200).filter(\.isValid).map { link -> Quicklink in
            var copy = link
            copy.id = UUID()
            return copy
        }
        links.append(contentsOf: fresh)
        return fresh.count
    }
}
