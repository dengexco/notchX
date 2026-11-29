//
//  FocusHistory.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Foundation

struct FocusSession: Identifiable, Codable, Equatable {
    let id: UUID
    let start: Date
    let end: Date
    /// Time actually spent focusing (pauses excluded), in seconds.
    let focusedSeconds: TimeInterval
    /// The task this session was for, if any.
    var taskID: UUID?
    var taskTitle: String?

    init(start: Date, end: Date, focusedSeconds: TimeInterval, taskID: UUID? = nil, taskTitle: String? = nil) {
        self.id = UUID()
        self.start = start
        self.end = end
        self.focusedSeconds = focusedSeconds
        self.taskID = taskID
        self.taskTitle = taskTitle
    }

    var minutes: Int { Int((focusedSeconds / 60).rounded()) }
}

struct FocusDay: Identifiable, Equatable {
    let date: Date
    let count: Int
    let minutes: Int
    var id: Date { date }
}

@MainActor
final class FocusHistory: ObservableObject {
    static let shared = FocusHistory()

    @Published private(set) var sessions: [FocusSession] = []

    /// History older than this is dropped to keep the file small.
    private let retentionDays = 400
    private let fileURL: URL
    private var calendar: Calendar { .current }

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? AppSupport.url(for: "focus-history.json")
        load()
    }

    func record(start: Date, end: Date, focusedSeconds: TimeInterval, taskID: UUID? = nil, taskTitle: String? = nil) {
        guard focusedSeconds >= 30 else { return }
        sessions.append(FocusSession(start: start, end: end, focusedSeconds: focusedSeconds, taskID: taskID, taskTitle: taskTitle))
        prune()
        save()
    }

    func clear() {
        sessions.removeAll()
        save()
    }

    /// Replaces history with sample sessions (demo mode only).
    func loadDemo(_ demo: [FocusSession]) {
        guard AppSupport.isDemo else { return }
        sessions = demo
        save()
    }

    // MARK: Stats

    func sessions(on day: Date) -> [FocusSession] {
        sessions.filter { calendar.isDate($0.end, inSameDayAs: day) }.sorted { $0.end < $1.end }
    }

    func count(on day: Date) -> Int { sessions(on: day).count }

    func minutes(on day: Date) -> Int {
        Int((sessions(on: day).reduce(0) { $0 + $1.focusedSeconds } / 60).rounded())
    }

    func minutes(forTask id: UUID) -> Int {
        Int((sessions.filter { $0.taskID == id }.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded())
    }

    var todayCount: Int { count(on: Date()) }
    var todayMinutes: Int { minutes(on: Date()) }
    var totalCount: Int { sessions.count }
    var totalMinutes: Int { Int((sessions.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded()) }

    /// The last `days` days, oldest first, including today.
    func recentDays(_ days: Int = 7) -> [FocusDay] {
        let today = calendar.startOfDay(for: Date())
        return (0..<days).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return FocusDay(date: day, count: count(on: day), minutes: minutes(on: day))
        }
    }

    /// Consecutive days with at least one session, ending today (or yesterday if
    /// nothing has been done yet today, so the streak isn't "lost" in the morning).
    var streak: Int {
        let days = Set(sessions.map { calendar.startOfDay(for: $0.end) })
        var day = calendar.startOfDay(for: Date())
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day), days.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    struct WeekSummary {
        let start: Date
        let count: Int
        let minutes: Int
        let activeDays: Int
        let bestDay: FocusDay?
        let topTask: (title: String, count: Int)?
        let previousWeekMinutes: Int

        var hoursText: String {
            minutes < 60 ? String(localized: "\(minutes) min") : String(localized: "\(String(format: "%.1f", Double(minutes) / 60)) h")
        }

        /// Change compared with the previous week, e.g. +20%.
        var trendPercent: Int? {
            guard previousWeekMinutes > 0 else { return nil }
            return Int(((Double(minutes) - Double(previousWeekMinutes)) / Double(previousWeekMinutes) * 100).rounded())
        }
    }

    func weekSummary(containing date: Date = Date()) -> WeekSummary {
        let week = calendar.dateInterval(of: .weekOfYear, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 7 * 86_400)
        let inWeek = sessions.filter { week.contains($0.end) }
        let previousStart = calendar.date(byAdding: .day, value: -7, to: week.start) ?? week.start
        let previous = sessions.filter { $0.end >= previousStart && $0.end < week.start }

        let byDay = Dictionary(grouping: inWeek) { calendar.startOfDay(for: $0.end) }
        let best = byDay.map { day, items in
            FocusDay(date: day, count: items.count, minutes: Int((items.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded()))
        }.max { $0.minutes < $1.minutes }

        let byTask = Dictionary(grouping: inWeek.compactMap { $0.taskTitle }) { $0 }
        let top = byTask.max { $0.value.count < $1.value.count }.map { (title: $0.key, count: $0.value.count) }

        return WeekSummary(
            start: week.start,
            count: inWeek.count,
            minutes: Int((inWeek.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded()),
            activeDays: byDay.count,
            bestDay: best,
            topTask: top,
            previousWeekMinutes: Int((previous.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded())
        )
    }

    var bestDay: FocusDay? {
        let grouped = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.end) }
        return grouped.map { day, items in
            FocusDay(date: day, count: items.count, minutes: Int((items.reduce(0) { $0 + $1.focusedSeconds } / 60).rounded()))
        }
        .max { $0.count == $1.count ? $0.minutes < $1.minutes : $0.count < $1.count }
    }

    // MARK: Persistence

    private func prune() {
        guard let cutoff = calendar.date(byAdding: .day, value: -retentionDays, to: Date()) else { return }
        sessions.removeAll { $0.end < cutoff }
    }

    private func load() {
        sessions = AppSupport.load([FocusSession].self, from: fileURL) ?? []
    }

    func reload() { load() }

    private func save() {
        AppSupport.save(sessions, to: fileURL)
    }
}

/// Small helper for notchX's local JSON files.
enum AppSupport {
    /// `--demo-data` (used for screenshots) keeps everything in a separate folder so the
    /// user's real tasks, notes and history are never shown or touched.
    static let isDemo = ProcessInfo.processInfo.arguments.contains("--demo-data")
    /// True inside unit tests: the app skips its normal startup and never touches Reminders.
    static let isTesting = NSClassFromString("XCTestCase") != nil

    static func url(for fileName: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent(isDemo ? "notchX-demo" : "notchX", isDirectory: true).appendingPathComponent(fileName)
    }

    static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(type, from: data)
        } catch {
            // Keep the unreadable file aside instead of overwriting the user's data.
            let backup = url.deletingPathExtension()
                .appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: url, to: backup)
            NSLog("notchX: could not read \(url.lastPathComponent), moved to \(backup.lastPathComponent): \(error)")
            return nil
        }
    }

    static func save<T: Encodable>(_ value: T, to url: URL) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(value).write(to: url, options: [.atomic])
            let name = url.lastPathComponent
            Task { @MainActor in FolderSync.shared.didSave(name) }
        } catch {
            NSLog("notchX: could not save \(url.lastPathComponent): \(error)")
        }
    }
}
