//
//  LauncherSettings.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import KeyboardShortcuts
import SwiftUI
import UniformTypeIdentifiers

struct LauncherSettings: View {
    @ObservedObject private var quicklinks = QuicklinkStore.shared
    @Default(.launcherSearchEngine) private var engine
    @State private var editing: Quicklink?
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .launcherEnabled) { Text("Enable launcher") }
                KeyboardShortcuts.Recorder("Open launcher:", name: .toggleLauncher)
                Button("Open launcher now") { LauncherController.shared.show() }
            } footer: {
                Text("Type to open apps, run notchX commands (task, note, focus, theme, clip), calculate (\"12*7\", \"10 km to mi\"), open links or search the web. Everything runs on your Mac.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Results") {
                Picker("Web search", selection: $engine) {
                    ForEach(WebSearchEngine.allCases) { Text($0.name).tag($0) }
                }
                Defaults.Toggle(key: .launcherIncludeNotes) { Text("Include quick notes") }
                Defaults.Toggle(key: .launcherIncludeClipboard) { Text("Include clipboard history") }
                Button("Reset ranking") { LauncherFrecency.shared.clear() }
            }

            AISection()
            SnippetsSection()
            FileSearchSection()
            WindowSection()

            Section {
                ForEach(quicklinks.links) { link in
                    HStack {
                        Image(systemName: link.symbol).frame(width: 20)
                        VStack(alignment: .leading) {
                            Text(link.name)
                            Text(link.urlTemplate).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        if !link.keyword.isEmpty {
                            Text(link.keyword)
                                .font(.system(.caption, design: .monospaced))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                        }
                        Button { editing = link } label: { Image(systemName: "pencil") }.buttonStyle(.borderless)
                        Button { quicklinks.remove(link.id) } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                    }
                }
                HStack {
                    Button("Add Quicklink") { editing = Quicklink(name: "", keyword: "", urlTemplate: "https://") }
                    Spacer()
                    Button("Import…", action: importLinks)
                    Button("Export…", action: exportLinks)
                }
                if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
            } header: {
                Text("Quicklinks")
            } footer: {
                Text("Quicklinks are notchX's simple extension system: a keyword plus a link. Use {query} where your text should go, e.g. https://github.com/search?q={query}. They only open links and can't run code, so shared packs are safe to import.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Launcher")
        .sheet(item: $editing) { link in
            QuicklinkEditor(link: link) { saved in
                if let index = quicklinks.links.firstIndex(where: { $0.id == saved.id }) {
                    quicklinks.links[index] = saved
                } else {
                    quicklinks.add(saved)
                }
                editing = nil
            } onCancel: { editing = nil }
        }
    }

    private func exportLinks() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "notchX Quicklinks.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try quicklinks.exportData().write(to: url, options: .atomic)
            message = String(localized: "Exported \(quicklinks.links.count) quicklinks.")
        } catch {
            message = String(localized: "Couldn't export quicklinks.")
        }
    }

    private func importLinks() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let size = (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size < 512_000 else { message = String(localized: "That file is too large."); return }
            let added = try quicklinks.importData(Data(contentsOf: url))
            message = String(localized: "Imported \(added) quicklinks.")
        } catch {
            message = String(localized: "That file isn't a notchX quicklinks pack.")
        }
    }
}

private struct QuicklinkEditor: View {
    @State var link: Quicklink
    let onSave: (Quicklink) -> Void
    let onCancel: () -> Void

    private let symbols = ["link", "globe", "magnifyingglass", "book", "play.rectangle", "map", "cart", "doc.text",
                           "chevron.left.forwardslash.chevron.right", "character.bubble", "envelope", "star"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quicklink").font(.headline)
            Form {
                TextField("Name", text: $link.name)
                TextField("Keyword", text: $link.keyword)
                TextField("Link", text: $link.urlTemplate)
                Picker("Icon", selection: $link.symbol) {
                    ForEach(symbols, id: \.self) { Label($0, systemImage: $0).labelStyle(.iconOnly).tag($0) }
                }
            }
            .formStyle(.grouped)
            if !link.isValid && !link.name.isEmpty {
                Text("Use a link that starts with https://, http:// or mailto:.")
                    .font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Save") { onSave(link) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!link.isValid)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

// MARK: - AI

private struct AISection: View {
    var body: some View {
        Section {
            if let reason = OnDeviceAI.unavailableReason {
                Label(reason, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
            } else {
                Label("Ready. Try “ai …”, “summarize” or “translate” in the launcher.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        } header: {
            Text("On-device AI")
        } footer: {
            Text("AI and translation run on your Mac with Apple's on-device models. Your text is never sent anywhere. Translation languages can be downloaded in System Settings › General › Language & Region.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Snippets

private struct SnippetsSection: View {
    @ObservedObject private var store = SnippetStore.shared
    @State private var editing: Snippet?

    var body: some View {
        Section {
            ForEach(store.snippets) { snippet in
                HStack {
                    VStack(alignment: .leading) {
                        Text(snippet.name)
                        Text(snippet.text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    if !snippet.keyword.isEmpty {
                        Text(snippet.keyword)
                            .font(.system(.caption, design: .monospaced))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                    }
                    Button { editing = snippet } label: { Image(systemName: "pencil") }.buttonStyle(.borderless)
                    Button { store.snippets.removeAll { $0.id == snippet.id } } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                }
            }
            Button("Add Snippet") { editing = Snippet(name: "", keyword: "", text: "") }
        } header: {
            Text("Snippets")
        } footer: {
            Text("Type a snippet's keyword or name in the launcher and press Return to paste it. Placeholders: {date}, {time}, {datetime}, {clipboard}. Pasting into other apps needs Accessibility permission; without it the text is copied.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .sheet(item: $editing) { snippet in
            SnippetEditor(snippet: snippet) { saved in
                if let i = store.snippets.firstIndex(where: { $0.id == saved.id }) { store.snippets[i] = saved } else { store.snippets.append(saved) }
                editing = nil
            } onCancel: { editing = nil }
        }
    }
}

private struct SnippetEditor: View {
    @State var snippet: Snippet
    let onSave: (Snippet) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Snippet").font(.headline)
            Form {
                TextField("Name", text: $snippet.name)
                TextField("Keyword", text: $snippet.keyword)
            }
            .formStyle(.grouped)
            TextEditor(text: $snippet.text)
                .font(.system(.body, design: .monospaced))
                .frame(height: 140)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
            HStack {
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Save") { onSave(snippet) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(snippet.name.trimmingCharacters(in: .whitespaces).isEmpty || snippet.text.isEmpty || snippet.text.count > 20_000)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

// MARK: - File search

private struct FileSearchSection: View {
    @ObservedObject private var index = FileSearchIndex.shared

    var body: some View {
        Section {
            ForEach(index.folders, id: \.self) { folder in
                HStack {
                    Image(systemName: "folder")
                    Text((folder.path as NSString).abbreviatingWithTildeInPath).lineLimit(1)
                    Spacer()
                    Button { index.removeFolder(folder) } label: { Image(systemName: "minus.circle") }.buttonStyle(.borderless)
                }
            }
            HStack {
                Button("Add Folder…") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.allowsMultipleSelection = false
                    panel.prompt = String(localized: "Allow")
                    if panel.runModal() == .OK, let url = panel.url { index.addFolder(url) }
                }
                if index.isIndexing { ProgressView().controlSize(.small) }
            }
        } header: {
            Text("File Search")
        } footer: {
            Text("Type “find …” or “dosya …” in the launcher. notchX only sees the folders you add here, and the file list stays in memory.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Window management

private struct WindowSection: View {
    @State private var trusted = false

    var body: some View {
        Section {
            HStack {
                Label(trusted ? String(localized: "Accessibility permission granted") : String(localized: "Needs Accessibility permission"),
                      systemImage: trusted ? "checkmark.circle.fill" : "hand.raised")
                    .foregroundStyle(trusted ? .green : .secondary)
                Spacer()
                if !trusted {
                    Button("Allow…") { XPCHelperClient.shared.requestAccessibilityAuthorization() }
                }
            }
        } header: {
            Text("Window Management & Pasting")
        } footer: {
            Text("Type “left half”, “maximize”, “sol yarı” or “ortala” in the launcher to move the window you're using. The same permission lets snippets, emoji and AI results paste straight into your app.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .task {
            while !Task.isCancelled {
                trusted = await XPCHelperClient.shared.isAccessibilityAuthorized()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}

// MARK: - Sync

struct SyncSettings: View {
    @ObservedObject private var sync = FolderSync.shared

    var body: some View {
        Form {
            Section {
                if let folder = sync.folder {
                    LabeledContent("Folder", value: (folder.path as NSString).abbreviatingWithTildeInPath)
                    if let last = sync.lastSync {
                        LabeledContent("Last synced", value: last.formatted(date: .omitted, time: .shortened))
                    }
                    HStack {
                        Button("Sync Now") { sync.syncAll() }
                        Button("Change Folder…", action: choose)
                        Button("Stop Syncing", role: .destructive) { sync.stop() }
                    }
                } else {
                    Button("Choose Sync Folder…", action: choose)
                }
                if let status = sync.status {
                    Text(status).font(.caption).foregroundStyle(.secondary)
                }
            } footer: {
                Text("Pick a folder in iCloud Drive, Dropbox or any synced drive. notchX keeps a “notchX Sync” folder there with your tasks, notes, focus history, quicklinks, snippets and floating note. Point notchX on your other Mac to the same folder. notchX has no server: your files only go where you put them. Clipboard history is never synced.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Sync")
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "Use Folder")
        if panel.runModal() == .OK, let url = panel.url { sync.choose(url) }
    }
}
