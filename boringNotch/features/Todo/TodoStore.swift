//
//  TodoStore.swift
//  notchX
//
//  Local-only task list. Tasks are stored as JSON inside the app's sandboxed
//  Application Support folder and never leave the Mac.
//

import Foundation

struct TodoItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var isDone: Bool
    let createdAt: Date
    var completedAt: Date?
    /// Pomodoros completed while focusing on this task.
    var pomodoros: Int?
    /// Matching item in Apple Reminders, when Reminders sync is on.
    var reminderID: String?

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.isDone = false
        self.createdAt = Date()
        self.completedAt = nil
    }
}

@MainActor
final class TodoStore: ObservableObject {
    static let shared = TodoStore()

    @Published private(set) var items: [TodoItem] = []

    static let maxTitleLength = 200

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        load()
    }

    var remainingCount: Int { items.filter { !$0.isDone }.count }
    var completedCount: Int { items.count - remainingCount }

    /// Open tasks first (oldest first), then completed ones (most recently completed first).
    var sortedItems: [TodoItem] {
        let open = items.filter { !$0.isDone }.sorted { $0.createdAt < $1.createdAt }
        let done = items.filter { $0.isDone }.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        return open + done
    }

    func add(_ rawTitle: String) {
        let title = String(rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTitleLength))
        guard !title.isEmpty else { return }
        let item = TodoItem(title: title)
        items.append(item)
        save()
        RemindersSync.shared.push(item)
    }

    func toggle(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDone.toggle()
        items[index].completedAt = items[index].isDone ? Date() : nil
        save()
        RemindersSync.shared.push(items[index])
    }

    func rename(_ id: UUID, to rawTitle: String) {
        let title = String(rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTitleLength))
        guard !title.isEmpty, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].title = title
        save()
        RemindersSync.shared.push(items[index])
    }

    func item(_ id: UUID?) -> TodoItem? {
        guard let id else { return nil }
        return items.first { $0.id == id }
    }

    func addPomodoro(to id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pomodoros = (items[index].pomodoros ?? 0) + 1
        save()
    }

    func delete(_ id: UUID) {
        let removed = items.filter { $0.id == id }
        items.removeAll { $0.id == id }
        save()
        RemindersSync.shared.remove(removed)
    }

    func clearCompleted() {
        let removed = items.filter { $0.isDone }
        items.removeAll { $0.isDone }
        save()
        RemindersSync.shared.remove(removed)
    }

    // MARK: Reminders sync (no push back to Reminders from these)

    func setReminderID(_ reminderID: String?, for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].reminderID = reminderID
        save()
    }

    /// Applies the state of the linked Reminders list.
    func applyRemote(_ remote: [(reminderID: String, title: String, isDone: Bool, completedAt: Date?)]) {
        var changed = false
        let remoteIDs = Set(remote.map(\.reminderID))
        // Deleted in Reminders → delete here.
        let before = items.count
        items.removeAll { item in
            guard let rid = item.reminderID else { return false }
            return !remoteIDs.contains(rid)
        }
        changed = changed || items.count != before

        for entry in remote {
            if let index = items.firstIndex(where: { $0.reminderID == entry.reminderID }) {
                let title = String(entry.title.prefix(Self.maxTitleLength))
                if items[index].title != title && !title.isEmpty { items[index].title = title; changed = true }
                if items[index].isDone != entry.isDone {
                    items[index].isDone = entry.isDone
                    items[index].completedAt = entry.isDone ? (entry.completedAt ?? Date()) : nil
                    changed = true
                }
            } else if !entry.title.trimmingCharacters(in: .whitespaces).isEmpty {
                var item = TodoItem(title: String(entry.title.prefix(Self.maxTitleLength)))
                item.isDone = entry.isDone
                item.completedAt = entry.isDone ? (entry.completedAt ?? Date()) : nil
                item.reminderID = entry.reminderID
                items.append(item)
                changed = true
            }
        }
        if changed { save() }
    }

    /// Forget all links, e.g. when sync is turned off.
    func unlinkAllReminders() {
        for index in items.indices { items[index].reminderID = nil }
        save()
    }

    // MARK: Persistence

    private static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("notchX", isDirectory: true)
            .appendingPathComponent("tasks.json")
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            items = try JSONDecoder.todo.decode([TodoItem].self, from: data)
        } catch {
            // Keep the unreadable file aside instead of overwriting the user's data.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            NSLog("notchX: could not read tasks file, moved to \(backup.lastPathComponent): \(error)")
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder.todo.encode(items)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            NSLog("notchX: could not save tasks: \(error)")
        }
    }
}

private extension JSONEncoder {
    static let todo: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
}

private extension JSONDecoder {
    static let todo: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
