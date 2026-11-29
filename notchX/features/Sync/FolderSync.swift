//
//  FolderSync.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Combine
import Defaults

extension Defaults.Keys {
    static let syncFolderBookmark = Key<Data?>("nx.syncFolderBookmark", default: nil)
}

@MainActor
final class FolderSync: ObservableObject {
    static let shared = FolderSync()

    static let files = ["tasks.json", "notes.json", "focus-history.json", "quicklinks.json", "snippets.json", "floating-note.md"]

    @Published private(set) var folder: URL?
    @Published private(set) var lastSync: Date?
    @Published private(set) var status: String?

    private var known: [String: Date] = [:]
    private var timer: AnyCancellable?
    private var activeObserver: NSObjectProtocol?

    private var syncDir: URL? { folder?.appendingPathComponent("notchX Sync", isDirectory: true) }

    private init() {
        guard !AppSupport.isDemo, !AppSupport.isTesting else { return }
        resolve()
        if folder != nil { start() }
    }

    // MARK: Setup

    func choose(_ url: URL) {
        guard let data = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) else {
            status = String(localized: "Couldn't use that folder.")
            return
        }
        folder?.stopAccessingSecurityScopedResource()
        Defaults[.syncFolderBookmark] = data
        known = [:]
        resolve()
        start()
        syncAll()
    }

    func stop() {
        timer?.cancel()
        timer = nil
        if let activeObserver { NotificationCenter.default.removeObserver(activeObserver) }
        activeObserver = nil
        folder?.stopAccessingSecurityScopedResource()
        folder = nil
        Defaults[.syncFolderBookmark] = nil
        status = String(localized: "Sync is off. Files already in the folder were left there.")
    }

    private func resolve() {
        guard let data = Defaults[.syncFolderBookmark] else { return }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) else {
            status = String(localized: "The sync folder can't be found. Choose it again.")
            return
        }
        _ = url.startAccessingSecurityScopedResource()
        folder = url
    }

    private func start() {
        timer = Timer.publish(every: 20, tolerance: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.pullChanges() }
        activeObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.pullChanges() }
        }
    }

    // MARK: Sync

    /// Called after notchX saves one of its files.
    func didSave(_ fileName: String) {
        guard Self.files.contains(fileName), let dir = syncDir else { return }
        push(fileName, to: dir)
    }

    func syncAll() {
        guard let dir = syncDir else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for name in Self.files {
            let local = AppSupport.url(for: name)
            let remote = dir.appendingPathComponent(name)
            let localDate = modified(local), remoteDate = modified(remote)
            if let remoteDate, remoteDate > (localDate ?? .distantPast) {
                pull(name, from: dir)
            } else if localDate != nil {
                push(name, to: dir)
            }
        }
        lastSync = Date()
        status = nil
    }

    func pullChanges() {
        guard let dir = syncDir else { return }
        for name in Self.files {
            guard let remoteDate = modified(dir.appendingPathComponent(name)) else { continue }
            if remoteDate > (known[name] ?? .distantPast), remoteDate > (modified(AppSupport.url(for: name)) ?? .distantPast) {
                pull(name, from: dir)
            }
        }
        lastSync = Date()
    }

    private func push(_ name: String, to dir: URL) {
        let local = AppSupport.url(for: name)
        guard let data = try? Data(contentsOf: local) else { return }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let remote = dir.appendingPathComponent(name)
            try data.write(to: remote, options: .atomic)
            known[name] = modified(remote)
            lastSync = Date()
        } catch {
            status = String(localized: "Couldn't write to the sync folder.")
        }
    }

    private func pull(_ name: String, from dir: URL) {
        let remote = dir.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: remote), data.count < 20_000_000 else { return }
        let local = AppSupport.url(for: name)
        try? FileManager.default.createDirectory(at: local.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? data.write(to: local, options: .atomic)) != nil else { return }
        known[name] = modified(remote)
        reload(name)
    }

    private func reload(_ name: String) {
        switch name {
        case "tasks.json": TodoStore.shared.reload()
        case "notes.json": QuickNotesStore.shared.reload()
        case "focus-history.json": FocusHistory.shared.reload()
        case "quicklinks.json": QuicklinkStore.shared.reload()
        case "snippets.json": SnippetStore.shared.reload()
        case "floating-note.md": FloatingNoteStore.shared.reload()
        default: break
        }
    }

    private func modified(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
