//
//  RemindersSync.swift
//  notchX
//
//  Optional two-way sync between notchX tasks and a "notchX" list in Apple Reminders.
//  Everything goes through EventKit on this Mac; if your Reminders use iCloud, Apple
//  syncs them to your other devices. notchX itself sends nothing anywhere.
//

import Combine
import Defaults
import EventKit
import Foundation

extension Defaults.Keys {
    static let remindersSyncEnabled = Key<Bool>("nx.remindersSyncEnabled", default: false)
    static let remindersListID = Key<String?>("nx.remindersListID", default: nil)
}

@MainActor
final class RemindersSync: ObservableObject {
    static let shared = RemindersSync()
    static let listTitle = "notchX"

    @Published private(set) var status: String?
    @Published private(set) var lastSync: Date?

    private let store = EKEventStore()
    private var changeObserver: NSObjectProtocol?
    private var pullTask: Task<Void, Never>?

    private var isActive: Bool {
        Defaults[.remindersSyncEnabled] && EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    }

    private init() {
        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.schedulePull() }
        }
        if Defaults[.remindersSyncEnabled] {
            Task { await self.start() }
        }
    }

    // MARK: On / off

    /// Asks for access, finds or creates the list, then does a full sync.
    func enable() async {
        do {
            let granted = try await store.requestFullAccessToReminders()
            guard granted else {
                status = "notchX needs access to Reminders. You can allow it in System Settings › Privacy & Security › Reminders."
                Defaults[.remindersSyncEnabled] = false
                return
            }
        } catch {
            status = "Couldn't get access to Reminders."
            Defaults[.remindersSyncEnabled] = false
            return
        }
        Defaults[.remindersSyncEnabled] = true
        await start()
    }

    func disable() {
        Defaults[.remindersSyncEnabled] = false
        TodoStore.shared.unlinkAllReminders()
        status = "Sync is off. Your tasks and the \(Self.listTitle) list in Reminders were left as they are."
    }

    private func start() async {
        guard isActive else { return }
        guard ensureList() != nil else {
            status = "Couldn't create the \(Self.listTitle) list in Reminders."
            return
        }
        // Upload tasks that aren't linked yet, then pull the list.
        for item in TodoStore.shared.items where item.reminderID == nil {
            push(item)
        }
        await pull()
    }

    // MARK: List

    private func ensureList() -> EKCalendar? {
        if let id = Defaults[.remindersListID], let list = store.calendar(withIdentifier: id) {
            return list
        }
        if let existing = store.calendars(for: .reminder).first(where: { $0.title == Self.listTitle }) {
            Defaults[.remindersListID] = existing.calendarIdentifier
            return existing
        }
        guard let source = store.defaultCalendarForNewReminders()?.source
                ?? store.sources.first(where: { $0.sourceType == .local }) else { return nil }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = Self.listTitle
        list.source = source
        do {
            try store.saveCalendar(list, commit: true)
            Defaults[.remindersListID] = list.calendarIdentifier
            return list
        } catch {
            NSLog("notchX: could not create Reminders list: \(error)")
            return nil
        }
    }

    // MARK: Push (notchX → Reminders)

    func push(_ item: TodoItem) {
        guard isActive, let list = ensureList() else { return }
        let reminder: EKReminder
        if let rid = item.reminderID, let existing = store.calendarItem(withIdentifier: rid) as? EKReminder {
            reminder = existing
        } else {
            reminder = EKReminder(eventStore: store)
            reminder.calendar = list
        }
        guard reminder.title != item.title || reminder.isCompleted != item.isDone || item.reminderID == nil else { return }
        reminder.title = item.title
        reminder.isCompleted = item.isDone
        do {
            try store.save(reminder, commit: true)
            if item.reminderID != reminder.calendarItemIdentifier {
                TodoStore.shared.setReminderID(reminder.calendarItemIdentifier, for: item.id)
            }
        } catch {
            NSLog("notchX: could not save reminder: \(error)")
        }
    }

    func remove(_ items: [TodoItem]) {
        guard isActive else { return }
        for item in items {
            guard let rid = item.reminderID,
                  let reminder = store.calendarItem(withIdentifier: rid) as? EKReminder else { continue }
            try? store.remove(reminder, commit: false)
        }
        try? store.commit()
    }

    // MARK: Pull (Reminders → notchX)

    private func schedulePull() {
        guard isActive else { return }
        pullTask?.cancel()
        pullTask = Task {
            try? await Task.sleep(for: .milliseconds(400)) // coalesce bursts of change notifications
            guard !Task.isCancelled else { return }
            await pull()
        }
    }

    func pull() async {
        guard isActive, let list = ensureList() else { return }
        let predicate = store.predicateForReminders(in: [list])
        let reminders: [EKReminder] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { continuation.resume(returning: $0 ?? []) }
        }
        let remote = reminders.map {
            (reminderID: $0.calendarItemIdentifier, title: $0.title ?? "", isDone: $0.isCompleted, completedAt: $0.completionDate)
        }
        TodoStore.shared.applyRemote(remote)
        lastSync = Date()
        status = nil
    }
}
