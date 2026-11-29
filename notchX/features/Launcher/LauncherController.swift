//
//  LauncherController.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI

final class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class LauncherController: NSObject, NSWindowDelegate {
    static let shared = LauncherController()

    private var panel: LauncherPanel?
    private let model = LauncherViewModel()
    static let width: CGFloat = 680
    static let height: CGFloat = 440

    var isVisible: Bool { panel?.isVisible == true }

    /// Registers the global shortcut. Call once at launch.
    func start() {
        KeyboardShortcuts.onKeyDown(for: .toggleLauncher) { [weak self] in
            guard Defaults[.launcherEnabled] else { return }
            self?.toggle()
        }
        LauncherSearch.shared.reindexAppsIfNeeded()
    }

    func toggle() { isVisible ? hide() : show() }

    /// Shows a text result in the launcher and fills it asynchronously.
    func presentDetail(title: String, symbol: String, color: Color,
                       work: @escaping @MainActor (LauncherDetail) async -> Void) {
        let detail = LauncherDetail(title: title, symbol: symbol, color: color)
        model.detail = detail
        Task { @MainActor in
            await work(detail)
            detail.isLoading = false
        }
    }

    /// Copies text and, when Accessibility is allowed, pastes it into the app you were using.
    func copyAndPaste(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        hide()
        Task {
            guard await XPCHelperClient.shared.isAccessibilityAuthorized() else { return }
            try? await Task.sleep(for: .milliseconds(220))
            _ = await XPCHelperClient.shared.pasteIntoFrontApp()
        }
    }

    func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        LauncherSearch.shared.reindexAppsIfNeeded()
        model.reset()

        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let screen {
            let frame = screen.frame
            let x = frame.midX - Self.width / 2
            let y = frame.maxY - Self.height
            panel.setFrame(NSRect(x: x, y: y, width: Self.width, height: Self.height), display: false)
        }
        panel.alphaValue = 1
        panel.makeKeyAndOrderFront(nil)
        model.isPresented = true
    }

    func hide() {
        model.isPresented = false
        guard let panel else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            guard !self.model.isPresented else { return }
            panel.orderOut(nil)
        }
    }

    private func makePanel() -> LauncherPanel {
        let panel = LauncherPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: Self.height),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .mainMenu + 4
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: LauncherView(model: model, onClose: { [weak self] in self?.hide() }))
        return panel
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        Task { @MainActor in self.hide() }
    }
}

@MainActor
final class LauncherViewModel: ObservableObject {
    @Published var query = "" { didSet { if detail == nil { refresh() } } }
    /// A result that shows text (AI answer, translation…) instead of the list.
    @Published var detail: LauncherDetail?
    @Published private(set) var groups: [LauncherResultGroup] = []
    @Published var selection = 0
    @Published var isPresented = false

    var flatItems: [LauncherItem] { groups.flatMap(\.items) }

    func reset() {
        detail = nil
        query = ""
        refresh()
    }

    func closeDetail() {
        detail = nil
        refresh()
    }

    func refresh() {
        groups = LauncherSearch.shared.search(query)
        selection = 0
    }

    func move(_ delta: Int) {
        let count = flatItems.count
        guard count > 0 else { return }
        selection = (selection + delta + count) % count
    }

    /// Runs the selected item. Returns true if the launcher should close.
    func runSelected() -> Bool {
        let items = flatItems
        guard items.indices.contains(selection) else { return false }
        return run(items[selection])
    }

    func run(_ item: LauncherItem) -> Bool {
        LauncherFrecency.shared.record(item.id)
        let keepOpen = item.run()
        if keepOpen { refresh() }
        return !keepOpen
    }
}

@MainActor
final class LauncherDetail: ObservableObject, Identifiable {
    let id = UUID()
    let title: String
    let symbol: String
    let color: Color
    @Published var text = ""
    @Published var isLoading = true
    @Published var error: String?

    init(title: String, symbol: String, color: Color) {
        self.title = title
        self.symbol = symbol
        self.color = color
    }
}
