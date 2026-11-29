//
//  StoreTests.swift
//  notchXTests
//
//  Created by dengeX on 29.11.2026.
//

import XCTest
@testable import notchX

@MainActor
final class TodoStoreTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        super.setUp()
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchX-tests-\(UUID().uuidString)")
            .appendingPathComponent("tasks.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

    func testAddTrimsAndIgnoresEmpty() {
        let store = TodoStore(fileURL: fileURL)
        store.add("  Buy milk  ")
        store.add("   ")
        store.add("")
        XCTAssertEqual(store.items.map(\.title), ["Buy milk"])
    }

    func testLongTitlesAreCapped() {
        let store = TodoStore(fileURL: fileURL)
        store.add(String(repeating: "a", count: 1000))
        XCTAssertEqual(store.items.first?.title.count, TodoStore.maxTitleLength)
    }

    func testToggleSetsCompletionDateAndSortsDoneLast() throws {
        let store = TodoStore(fileURL: fileURL)
        store.add("First")
        store.add("Second")
        let first = try XCTUnwrap(store.items.first)
        store.toggle(first.id)
        XCTAssertNotNil(store.item(first.id)?.completedAt)
        XCTAssertEqual(store.sortedItems.map(\.title), ["Second", "First"])
        XCTAssertEqual(store.remainingCount, 1)
        store.toggle(first.id)
        XCTAssertNil(store.item(first.id)?.completedAt)
    }

    func testPersistsAcrossInstances() throws {
        let store = TodoStore(fileURL: fileURL)
        store.add("Persist me")
        let id = try XCTUnwrap(store.items.first?.id)
        store.addPomodoro(to: id)
        store.addPomodoro(to: id)

        let reloaded = TodoStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.first?.title, "Persist me")
        XCTAssertEqual(reloaded.items.first?.pomodoros, 2)
    }

    func testClearCompletedAndDelete() throws {
        let store = TodoStore(fileURL: fileURL)
        ["A", "B", "C"].forEach(store.add)
        store.toggle(try XCTUnwrap(store.items.first).id)
        store.clearCompleted()
        XCTAssertEqual(store.items.map(\.title), ["B", "C"])
        store.delete(try XCTUnwrap(store.items.first).id)
        XCTAssertEqual(store.items.map(\.title), ["C"])
    }

    func testCorruptFileIsKeptAsideNotOverwritten() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: fileURL)
        let store = TodoStore(fileURL: fileURL)
        XCTAssertTrue(store.items.isEmpty)
        let siblings = try FileManager.default.contentsOfDirectory(atPath: fileURL.deletingLastPathComponent().path)
        XCTAssertTrue(siblings.contains { $0.contains("corrupt") }, "unreadable data should be preserved as a backup")
    }

    func testApplyRemoteMergesReminders() {
        let store = TodoStore(fileURL: fileURL)
        store.applyRemote([(reminderID: "r1", title: "From Reminders", isDone: false, completedAt: nil)])
        XCTAssertEqual(store.items.first?.title, "From Reminders")
        store.applyRemote([(reminderID: "r1", title: "Renamed", isDone: true, completedAt: Date())])
        XCTAssertEqual(store.items.first?.title, "Renamed")
        XCTAssertEqual(store.items.first?.isDone, true)
        store.applyRemote([])
        XCTAssertTrue(store.items.isEmpty, "deleted in Reminders → deleted here")
    }
}

@MainActor
final class FocusHistoryTests: XCTestCase {
    private var fileURL: URL!
    private let cal = Calendar.current

    override func setUp() {
        super.setUp()
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchX-tests-\(UUID().uuidString)")
            .appendingPathComponent("focus.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

    private func day(_ offset: Int, hour: Int = 10) -> Date {
        let start = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: Date()))!
        return start.addingTimeInterval(Double(hour * 3600))
    }

    func testIgnoresTinySessions() {
        let history = FocusHistory(fileURL: fileURL)
        history.record(start: Date(), end: Date(), focusedSeconds: 10)
        XCTAssertEqual(history.totalCount, 0)
    }

    func testTodayCountsAndMinutes() {
        let history = FocusHistory(fileURL: fileURL)
        let end = min(Date(), day(0, hour: 23))
        history.record(start: end.addingTimeInterval(-1500), end: end, focusedSeconds: 1500)
        history.record(start: end.addingTimeInterval(-1500), end: end, focusedSeconds: 1500)
        XCTAssertEqual(history.todayCount, 2)
        XCTAssertEqual(history.todayMinutes, 50)
        XCTAssertEqual(history.recentDays(7).count, 7)
        XCTAssertEqual(history.recentDays(7).last?.count, 2)
    }

    func testStreakCountsConsecutiveDays() {
        let history = FocusHistory(fileURL: fileURL)
        for offset in [-3, -2, -1] {
            history.record(start: day(offset), end: day(offset).addingTimeInterval(1500), focusedSeconds: 1500)
        }
        XCTAssertEqual(history.streak, 3, "a streak ending yesterday still counts in the morning")
        history.record(start: day(-6), end: day(-6).addingTimeInterval(1500), focusedSeconds: 1500)
        XCTAssertEqual(history.streak, 3, "a gap breaks the streak")
    }

    func testPerTaskMinutesAndPersistence() {
        let history = FocusHistory(fileURL: fileURL)
        let task = UUID()
        history.record(start: day(-1), end: day(-1).addingTimeInterval(1500), focusedSeconds: 1500, taskID: task, taskTitle: "Write")
        XCTAssertEqual(history.minutes(forTask: task), 25)
        XCTAssertEqual(FocusHistory(fileURL: fileURL).totalCount, 1)
    }
}

final class SharingSafetyTests: XCTestCase {
    func testQuicklinkEncodesQueryAndRejectsScripts() throws {
        let link = Quicklink(name: "Search", keyword: "s", urlTemplate: "https://example.com/?q={query}")
        XCTAssertEqual(try XCTUnwrap(link.url(query: "a b&c")).absoluteString, "https://example.com/?q=a%20b&c")
        XCTAssertTrue(link.isValid)

        let script = Quicklink(name: "Bad", keyword: "x", urlTemplate: "javascript:alert(1)")
        XCTAssertNil(script.url(query: ""))
        XCTAssertFalse(script.isValid)

        let file = Quicklink(name: "File", keyword: "f", urlTemplate: "file:///etc/passwd")
        XCTAssertFalse(file.isValid)
    }

    func testThemeFileValidation() throws {
        let good = """
        {"format":"notchX-theme","version":1,"name":"Mine","style":"aurora","colors":["#000000","#112233","#AABBCC"],"accent":"#FF00FF"}
        """
        XCTAssertTrue(try JSONDecoder().decode(NotchThemeFile.self, from: Data(good.utf8)).isValid)

        let badColor = good.replacingOccurrences(of: "#112233", with: "red")
        XCTAssertFalse(try JSONDecoder().decode(NotchThemeFile.self, from: Data(badColor.utf8)).isValid)

        let wrongFormat = good.replacingOccurrences(of: "notchX-theme", with: "other")
        XCTAssertFalse(try JSONDecoder().decode(NotchThemeFile.self, from: Data(wrongFormat.utf8)).isValid)
    }

    @MainActor
    func testLinkDetection() {
        XCTAssertEqual(LauncherSearch.urlIfLink("github.com")?.absoluteString, "https://github.com")
        XCTAssertNotNil(LauncherSearch.urlIfLink("https://example.com/a?b=c"))
        XCTAssertNil(LauncherSearch.urlIfLink("hello world"))
        XCTAssertNil(LauncherSearch.urlIfLink("3.14"))
    }

    @MainActor
    func testTimerFormatting() {
        XCTAssertEqual(PomodoroManager.format(1500), "25:00")
        XCTAssertEqual(PomodoroManager.format(59.2), "01:00")
        XCTAssertEqual(PomodoroManager.format(0), "00:00")
    }
}
