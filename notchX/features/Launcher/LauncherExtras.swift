//
//  LauncherExtras.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import EventKit
import SwiftUI

// MARK: - Emoji

enum EmojiIndex {
    struct Emoji {
        let character: String
        let name: String
    }

    /// Built from Unicode data on the Mac, so no extra files are shipped.
    static let all: [Emoji] = {
        let ranges: [ClosedRange<UInt32>] = [0x1F300...0x1F5FF, 0x1F600...0x1F64F, 0x1F680...0x1F6FF,
                                              0x1F900...0x1F9FF, 0x1FA70...0x1FAFF, 0x2600...0x27BF, 0x2B50...0x2B55]
        var result: [Emoji] = []
        for range in ranges {
            for value in range {
                guard let scalar = Unicode.Scalar(value), scalar.properties.isEmojiPresentation,
                      let name = scalar.properties.name else { continue }
                result.append(Emoji(character: String(scalar), name: name.lowercased()))
            }
        }
        return result
    }()

    /// A few Turkish words for common emoji.
    private static let turkish: [String: String] = [
        "kalp": "heart", "gülen": "smil", "gulen": "smil", "gülme": "laugh", "ağla": "cry", "agla": "cry",
        "ateş": "fire", "ates": "fire", "yıldız": "star", "yildiz": "star", "el": "hand", "kedi": "cat",
        "köpek": "dog", "kopek": "dog", "güneş": "sun", "gunes": "sun", "ay": "moon", "çiçek": "flower",
        "cicek": "flower", "onay": "check", "tik": "check", "uyarı": "warning", "uyari": "warning",
        "roket": "rocket", "parti": "party", "para": "money", "kahve": "coffee", "yemek": "food",
        "kitap": "book", "müzik": "music", "muzik": "musical", "telefon": "phone", "bilgisayar": "computer",
        "ev": "house", "araba": "car", "uçak": "airplane", "ucak": "airplane", "saat": "clock", "hediye": "gift",
        "beğen": "thumbs up", "begen": "thumbs up", "alkış": "clapping", "alkis": "clapping", "göz": "eye",
        "domates": "tomato", "kar": "snow", "yağmur": "rain", "yagmur": "rain", "bulut": "cloud", "öpücük": "kiss",
    ]

    static func search(_ query: String, limit: Int = 24) -> [Emoji] {
        let q = FuzzyMatcher.normalize(query)
        let term = turkish[q] ?? q
        guard !term.isEmpty else { return Array(all.prefix(limit)) }
        let words = term.split(separator: " ").map(String.init)
        return all
            .filter { e in words.allSatisfy { e.name.contains($0) } }
            .sorted { $0.name.count < $1.name.count }
            .prefix(limit)
            .map { $0 }
    }
}

// MARK: - Colors

enum ColorTools {
    /// Parses "#FF8800", "#f80", "ff8800" or "rgb(255, 136, 0)".
    static func parse(_ input: String) -> NSColor? {
        let s = input.trimmingCharacters(in: .whitespaces).lowercased()
        if s.hasPrefix("rgb(") && s.hasSuffix(")") {
            let parts = s.dropFirst(4).dropLast().split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard parts.count == 3, parts.allSatisfy({ (0...255).contains($0) }) else { return nil }
            return NSColor(srgbRed: parts[0] / 255, green: parts[1] / 255, blue: parts[2] / 255, alpha: 1)
        }
        var hex = s
        if hex.hasPrefix("#") { hex.removeFirst() } else if hex.count != 6 { return nil }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard hex.count == 6, hex.allSatisfy(\.isHexDigit) else { return nil }
        return NSColor(hex: hex)
    }

    static func formats(_ color: NSColor) -> [(String, String)] {
        guard let c = color.usingColorSpace(.sRGB) else { return [] }
        let r = Int((c.redComponent * 255).rounded()), g = Int((c.greenComponent * 255).rounded()), b = Int((c.blueComponent * 255).rounded())
        var h: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &sat, brightness: &bri, alpha: &a)
        // HSL from HSB
        let l = bri * (1 - sat / 2)
        let sl = (l == 0 || l == 1) ? 0 : (bri - l) / min(l, 1 - l)
        return [
            ("HEX", c.hexString),
            ("RGB", "rgb(\(r), \(g), \(b))"),
            ("HSL", "hsl(\(Int((h * 360).rounded()) % 360), \(Int((sl * 100).rounded()))%, \(Int((l * 100).rounded()))%)"),
            ("SwiftUI", String(format: "Color(red: %.3f, green: %.3f, blue: %.3f)", c.redComponent, c.greenComponent, c.blueComponent)),
        ]
    }

    /// Opens the system magnifier to pick a color anywhere on screen, then copies its HEX.
    @MainActor
    static func pickFromScreen() {
        NSColorSampler().show { color in
            guard let color else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(color.hexString, forType: .string)
            RecentColors.add(color.hexString)
        }
    }
}

enum RecentColors {
    static func add(_ hex: String) {
        var list = Defaults[.launcherRecentColors].filter { $0 != hex }
        list.insert(hex, at: 0)
        Defaults[.launcherRecentColors] = Array(list.prefix(8))
    }
}

// MARK: - Snippets

struct Snippet: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    var name: String
    var keyword: String
    var text: String

    /// Replaces {date}, {time}, {datetime} and {clipboard}.
    func expanded(now: Date = Date(), clipboard: String? = nil) -> String {
        text
            .replacingOccurrences(of: "{date}", with: now.formatted(date: .abbreviated, time: .omitted))
            .replacingOccurrences(of: "{time}", with: now.formatted(date: .omitted, time: .shortened))
            .replacingOccurrences(of: "{datetime}", with: now.formatted(date: .abbreviated, time: .shortened))
            .replacingOccurrences(of: "{clipboard}", with: clipboard ?? NSPasteboard.general.string(forType: .string) ?? "")
    }
}

@MainActor
final class SnippetStore: ObservableObject {
    static let shared = SnippetStore()

    @Published var snippets: [Snippet] { didSet { AppSupport.save(snippets, to: AppSupport.url(for: "snippets.json")) } }

    private init() {
        snippets = AppSupport.load([Snippet].self, from: AppSupport.url(for: "snippets.json")) ?? [
            Snippet(name: String(localized: "Today's date"), keyword: "date", text: "{date}"),
            Snippet(name: String(localized: "Thanks"), keyword: "thx", text: String(localized: "Thank you, have a great day!")),
        ]
    }

    func reload() {
        snippets = AppSupport.load([Snippet].self, from: AppSupport.url(for: "snippets.json")) ?? snippets
    }
}

// MARK: - Calendar

@MainActor
enum CalendarAgenda {
    private static let store = EKEventStore()

    static var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    static func upcoming(limit: Int = 12) -> [EKEvent] {
        guard hasAccess else { return [] }
        let start = Calendar.current.startOfDay(for: Date())
        guard let end = Calendar.current.date(byAdding: .day, value: 2, to: start) else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate)
            .filter { !$0.isAllDay && $0.endDate > Date() }
            .sorted { $0.startDate < $1.startDate }
            .prefix(limit)
            .map { $0 }
    }

    /// Finds a video-call link in the event's URL, location or notes.
    static func meetingLink(for event: EKEvent) -> URL? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "whereby.com", "facetime.apple.com"]
        let haystack = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: " ")
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let matches = detector.matches(in: haystack, range: NSRange(haystack.startIndex..., in: haystack))
        return matches.compactMap(\.url).first { url in hosts.contains { url.host?.hasSuffix($0) == true } }
    }

    static func open(_ event: EKEvent) {
        if let link = meetingLink(for: event) {
            NSWorkspace.shared.open(link)
        } else if let id = event.calendarItemIdentifier.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                  let url = URL(string: "ical://ekevent/\(id)?method=show&options=more") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - File search

/// Searches file names inside folders the user picked (sandbox-friendly: access comes
/// from security-scoped bookmarks the user granted in Settings).
@MainActor
final class FileSearchIndex: ObservableObject {
    static let shared = FileSearchIndex()

    struct Entry {
        let name: String
        let url: URL
    }

    @Published private(set) var folders: [URL] = []
    @Published private(set) var isIndexing = false
    private(set) var entries: [Entry] = []
    private var lastIndexed = Date.distantPast
    private static let maxFiles = 40_000

    private init() {
        resolveBookmarks()
    }

    func addFolder(_ url: URL) {
        guard let data = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        Defaults[.launcherFileFolders].append(data)
        resolveBookmarks()
        reindex(force: true)
    }

    func removeFolder(_ url: URL) {
        url.stopAccessingSecurityScopedResource()
        if let index = folders.firstIndex(of: url) {
            var bookmarks = Defaults[.launcherFileFolders]
            if bookmarks.indices.contains(index) { bookmarks.remove(at: index) }
            Defaults[.launcherFileFolders] = bookmarks
        }
        resolveBookmarks()
        reindex(force: true)
    }

    private func resolveBookmarks() {
        folders = Defaults[.launcherFileFolders].compactMap { data in
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
            _ = url.startAccessingSecurityScopedResource()
            return url
        }
    }

    func reindex(force: Bool = false) {
        guard !folders.isEmpty, !isIndexing, force || Date().timeIntervalSince(lastIndexed) > 300 else { return }
        isIndexing = true
        lastIndexed = Date()
        let roots = folders
        Task.detached(priority: .utility) {
            var found: [Entry] = []
            let keys: [URLResourceKey] = [.isDirectoryKey]
            for root in roots {
                guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys,
                                                                      options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
                for case let url as URL in enumerator {
                    if found.count >= Self.maxFiles { break }
                    let name = url.lastPathComponent
                    if name == "node_modules" || name == ".git" || name == "DerivedData" {
                        enumerator.skipDescendants()
                        continue
                    }
                    found.append(Entry(name: name, url: url))
                }
            }
            await MainActor.run {
                self.entries = found
                self.isIndexing = false
            }
        }
    }

    func search(_ query: String, limit: Int = 12) -> [(Entry, Double)] {
        entries.compactMap { entry in
            FuzzyMatcher.score(query, in: entry.name).map { (entry, $0) }
        }
        .sorted { $0.1 > $1.1 }
        .prefix(limit)
        .map { $0 }
    }
}

// MARK: - Window layouts

enum WindowLayout: String, CaseIterable {
    case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds, maximize, almostMaximize, center

    var title: String {
        switch self {
        case .left: return String(localized: "Left Half")
        case .right: return String(localized: "Right Half")
        case .top: return String(localized: "Top Half")
        case .bottom: return String(localized: "Bottom Half")
        case .topLeft: return String(localized: "Top Left Quarter")
        case .topRight: return String(localized: "Top Right Quarter")
        case .bottomLeft: return String(localized: "Bottom Left Quarter")
        case .bottomRight: return String(localized: "Bottom Right Quarter")
        case .leftThird: return String(localized: "Left Third")
        case .centerThird: return String(localized: "Center Third")
        case .rightThird: return String(localized: "Right Third")
        case .leftTwoThirds: return String(localized: "Left Two Thirds")
        case .rightTwoThirds: return String(localized: "Right Two Thirds")
        case .maximize: return String(localized: "Maximize")
        case .almostMaximize: return String(localized: "Almost Maximize")
        case .center: return String(localized: "Center")
        }
    }

    var keywords: [String] {
        switch self {
        case .left: return ["left half", "sol yarı", "sola"]
        case .right: return ["right half", "sağ yarı", "sağa"]
        case .top: return ["top half", "üst yarı"]
        case .bottom: return ["bottom half", "alt yarı"]
        case .topLeft: return ["top left", "sol üst"]
        case .topRight: return ["top right", "sağ üst"]
        case .bottomLeft: return ["bottom left", "sol alt"]
        case .bottomRight: return ["bottom right", "sağ alt"]
        case .leftThird: return ["left third", "sol üçte bir"]
        case .centerThird: return ["center third", "orta üçte bir"]
        case .rightThird: return ["right third", "sağ üçte bir"]
        case .leftTwoThirds: return ["left two thirds", "sol üçte iki"]
        case .rightTwoThirds: return ["right two thirds", "sağ üçte iki"]
        case .maximize: return ["maximize", "büyüt", "tam ekran", "ekranı doldur"]
        case .almostMaximize: return ["almost maximize", "neredeyse büyüt"]
        case .center: return ["center", "ortala"]
        }
    }

    var symbol: String {
        switch self {
        case .left: return "rectangle.lefthalf.filled"
        case .right: return "rectangle.righthalf.filled"
        case .top: return "rectangle.tophalf.filled"
        case .bottom: return "rectangle.bottomhalf.filled"
        case .topLeft: return "rectangle.inset.topleft.filled"
        case .topRight: return "rectangle.inset.topright.filled"
        case .bottomLeft: return "rectangle.inset.bottomleft.filled"
        case .bottomRight: return "rectangle.inset.bottomright.filled"
        case .leftThird, .leftTwoThirds: return "rectangle.leadingthird.inset.filled"
        case .centerThird: return "rectangle.center.inset.filled"
        case .rightThird, .rightTwoThirds: return "rectangle.trailingthird.inset.filled"
        case .maximize: return "rectangle.fill"
        case .almostMaximize: return "rectangle.inset.filled"
        case .center: return "rectangle.center.inset.filled"
        }
    }

    /// Moves the window of the app you were using. Asks for Accessibility the first time.
    @MainActor
    func apply() {
        LauncherController.shared.hide()
        Task {
            if await !XPCHelperClient.shared.isAccessibilityAuthorized() {
                XPCHelperClient.shared.requestAccessibilityAuthorization()
                return
            }
            try? await Task.sleep(for: .milliseconds(150))
            _ = await XPCHelperClient.shared.arrangeFrontWindow(rawValue)
        }
    }
}

extension Defaults.Keys {
    static let launcherRecentColors = Key<[String]>("nx.launcherRecentColors", default: [])
    static let launcherFileFolders = Key<[Data]>("nx.launcherFileFolders", default: [])
}
