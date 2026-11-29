//
//  FloatingNote.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Combine
import Defaults
import SwiftUI

extension Defaults.Keys {
    static let floatingNoteOnTop = Key<Bool>("nx.floatingNoteOnTop", default: true)
}

@MainActor
final class FloatingNoteStore: ObservableObject {
    static let shared = FloatingNoteStore()

    @Published var text: String {
        didSet { scheduleSave() }
    }

    private let fileURL = AppSupport.url(for: "floating-note.md")
    private var saveTask: Task<Void, Never>?

    private init() {
        text = (try? String(contentsOf: AppSupport.url(for: "floating-note.md"), encoding: .utf8)) ?? ""
    }

    func reload() {
        let disk = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
        if disk != text { text = disk }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            try? FileManager.default.createDirectory(at: self.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? self.text.write(to: self.fileURL, atomically: true, encoding: .utf8)
            FolderSync.shared.didSave("floating-note.md")
        }
    }
}

@MainActor
final class FloatingNoteController: NSObject, NSWindowDelegate {
    static let shared = FloatingNoteController()
    private var panel: NSPanel?
    private var observer: AnyCancellable?

    func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func toggle() {
        if panel?.isVisible == true { panel?.orderOut(nil) } else { show() }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 380),
                            styleMask: [.titled, .closable, .resizable, .utilityWindow, .fullSizeContentView],
                            backing: .buffered, defer: false)
        panel.title = String(localized: "Floating Note")
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = Defaults[.floatingNoteOnTop]
        panel.level = Defaults[.floatingNoteOnTop] ? .floating : .normal
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.setFrameAutosaveName("notchX.floatingNote")
        if panel.frame.origin == .zero { panel.center() }
        panel.minSize = NSSize(width: 240, height: 200)
        panel.contentView = NSHostingView(rootView: FloatingNoteView())
        panel.delegate = self
        observer = Defaults.publisher(.floatingNoteOnTop, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak panel] change in
                panel?.isFloatingPanel = change.newValue
                panel?.level = change.newValue ? .floating : .normal
            }
        return panel
    }
}

struct FloatingNoteView: View {
    @ObservedObject private var store = FloatingNoteStore.shared
    @Default(.floatingNoteOnTop) private var onTop
    @State private var preview = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Picker("", selection: $preview) {
                    Text("Edit").tag(false)
                    Text("Preview").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 150)
                Spacer()
                Toggle(isOn: $onTop) { Image(systemName: onTop ? "pin.fill" : "pin") }
                    .toggleStyle(.button)
                    .buttonStyle(.borderless)
                    .help("Keep above other windows")
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(store.text, forType: .string)
                } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.borderless)
                    .help("Copy")
            }
            .padding(.horizontal, 12)
            .padding(.top, 30)
            .padding(.bottom, 8)

            if preview {
                ScrollView {
                    MarkdownText(store.text.isEmpty ? String(localized: "Nothing here yet.") : store.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
            } else {
                TextEditor(text: $store.text)
                    .font(.system(size: 13, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 8)
            }
        }
        .background(.regularMaterial)
    }
}

/// Renders Markdown with headings, lists and links.
struct MarkdownText: View {
    let source: String
    init(_ source: String) { self.source = source }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(source.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                lineView(line)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func lineView(_ line: String) -> some View {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("### ") {
            Text(inline(String(trimmed.dropFirst(4)))).font(.headline)
        } else if trimmed.hasPrefix("## ") {
            Text(inline(String(trimmed.dropFirst(3)))).font(.title3.weight(.semibold))
        } else if trimmed.hasPrefix("# ") {
            Text(inline(String(trimmed.dropFirst(2)))).font(.title2.weight(.bold))
        } else if trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("- [x] ") {
            Label { Text(inline(String(trimmed.dropFirst(6)))) } icon: {
                Image(systemName: trimmed.hasPrefix("- [x] ") ? "checkmark.square.fill" : "square")
            }
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•")
                Text(inline(String(trimmed.dropFirst(2))))
            }
        } else if trimmed.isEmpty {
            Spacer().frame(height: 4)
        } else {
            Text(inline(line))
        }
    }

    private func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
