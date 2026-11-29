//
//  NotesNotchView.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import SwiftUI

struct NotesNotchView: View {
    @ObservedObject private var notes = QuickNotesStore.shared
    @ObservedObject private var clipboard = ClipboardHistory.shared
    @ObservedObject private var themeStore = ThemeStore.shared
    @Default(.clipboardHistoryEnabled) private var clipboardEnabled
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            notesColumn
            Rectangle().fill(.white.opacity(0.08)).frame(width: 1)
            clipboardColumn
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsNotchKeyboardInput()
    }

    // MARK: Notes

    private var notesColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                ColumnHeader(title: "Quick notes", symbol: "note.text")
                Spacer()
                Button {
                    FloatingNoteController.shared.show()
                } label: {
                    Image(systemName: "macwindow.on.rectangle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.notchAccent)
                }
                .buttonStyle(.plain)
                .help("Open floating note")
            }
            HStack(spacing: 8) {
                Image(systemName: "square.and.pencil")
                    .foregroundStyle(Color.notchAccent)
                TextField("Jot something down…", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.white)
                    .focused($fieldFocused)
                    .onSubmit {
                        withAnimation(.smooth) { notes.add(draft) }
                        draft = ""
                        fieldFocused = true
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(fieldFocused ? 0.14 : 0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { fieldFocused = true }

            if notes.notes.isEmpty {
                EmptyHint(text: "Notes stay on this Mac.")
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(notes.notes) { note in
                            CompactRow(text: note.text, detail: nil,
                                       onTap: { copyToClipboard(note.text) },
                                       onDelete: { withAnimation(.smooth) { notes.delete(note.id) } },
                                       tapHelp: "Copy note")
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Clipboard

    private var clipboardColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                ColumnHeader(title: "Clipboard", symbol: "doc.on.clipboard")
                Spacer()
                if clipboardEnabled && !clipboard.entries.isEmpty {
                    Button("Clear") { withAnimation(.smooth) { clipboard.clear() } }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.notchAccent)
                }
            }
            if !clipboardEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Keep the last things you copied, ready to reuse. Kept in memory only and never saved.")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Turn on") { clipboardEnabled = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.notchAccent.opacity(0.25), in: Capsule())
                        .foregroundStyle(.white)
                }
            } else if clipboard.entries.isEmpty {
                EmptyHint(text: "Copy some text and it shows up here.")
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(clipboard.entries) { entry in
                            CompactRow(text: entry.text,
                                       detail: entry.copiedAt.formatted(.relative(presentation: .numeric, unitsStyle: .narrow)),
                                       onTap: { clipboard.copy(entry) },
                                       onDelete: { withAnimation(.smooth) { clipboard.delete(entry.id) } },
                                       tapHelp: "Copy again")
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

private struct ColumnHeader: View {
    let title: LocalizedStringKey
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.75))
    }
}

private struct EmptyHint: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.45))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }
}

private struct CompactRow: View {
    let text: String
    let detail: String?
    let onTap: () -> Void
    let onDelete: () -> Void
    let tapHelp: LocalizedStringKey
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        HStack(spacing: 6) {
            Text((try? AttributedString(markdown: text.replacingOccurrences(of: "\n", with: " "))) ?? AttributedString(text))
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if copied {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.notchAccent)
            } else if hovering {
                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .help("Remove")
            } else if let detail {
                Text(detail)
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(.white.opacity(0.35))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(hovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
            withAnimation(.smooth) { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(.smooth) { copied = false }
            }
        }
        .onHover { hovering = $0 }
        .help(tapHelp)
    }
}
