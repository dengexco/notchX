//
//  LauncherView.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import SwiftUI

struct LauncherView: View {
    @ObservedObject var model: LauncherViewModel
    @ObservedObject private var themeStore = ThemeStore.shared
    let onClose: () -> Void
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            bar
                .frame(height: model.isPresented ? nil : 0, alignment: .top)
            Spacer(minLength: 0)
        }
        .frame(width: LauncherController.width, height: LauncherController.height, alignment: .top)
    }

    private var bar: some View {
        VStack(spacing: 0) {
            searchField
            Divider().overlay(.white.opacity(0.08))
            if let detail = model.detail {
                LauncherDetailView(detail: detail)
            } else {
                results
            }
            footer
        }
        .frame(width: LauncherController.width - 40)
        .frame(maxHeight: LauncherController.height - 24)
        .background {
            ZStack {
                Color.black
                if themeStore.theme != .midnight {
                    NotchPaletteBackground(palette: themeStore.palette).opacity(0.55)
                }
            }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: 0, style: .continuous))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: 0, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
        .scaleEffect(x: 1, y: model.isPresented ? 1 : 0.2, anchor: .top)
        .opacity(model.isPresented ? 1 : 0)
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: model.isPresented)
        .environment(\.colorScheme, .dark)
        .onAppear { fieldFocused = true }
        .onChange(of: model.isPresented) { _, shown in if shown { fieldFocused = true } }
    }

    // MARK: Search field

    private var searchField: some View {
        HStack(spacing: 12) {
            NotchXMark(onDark: true)
                .frame(height: 18)
            TextField("Search apps, commands, or calculate…", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .regular, design: .rounded))
                .foregroundStyle(.white)
                .focused($fieldFocused)
                .onSubmit {
                    if let detail = model.detail {
                        if !detail.text.isEmpty { LauncherController.shared.copyAndPaste(detail.text) }
                    } else if model.runSelected() {
                        onClose()
                    }
                }
                .onKeyPress(.downArrow) { model.move(1); return .handled }
                .onKeyPress(.upArrow) { model.move(-1); return .handled }
                .onKeyPress(.escape) {
                    if model.detail != nil { model.closeDetail() }
                    else if model.query.isEmpty { onClose() }
                    else { model.query = "" }
                    return .handled
                }
                .onKeyPress(keys: ["c"]) { press in
                    guard press.modifiers.contains(.command), let detail = model.detail, !detail.text.isEmpty else { return .ignored }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(detail.text, forType: .string)
                    onClose()
                    return .handled
                }
                .onKeyPress(.tab) { model.move(1); return .handled }
        }
        .padding(.horizontal, 20)
        .padding(.top, 34) // room for the camera notch above
        .padding(.bottom, 14)
    }

    // MARK: Results

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    let selectedID = model.flatItems.indices.contains(model.selection) ? model.flatItems[model.selection].id : nil
                    ForEach(model.groups) { group in
                        Text(group.section.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.horizontal, 14)
                            .padding(.top, 10)
                            .padding(.bottom, 2)
                        ForEach(group.items) { item in
                            LauncherRow(item: item, selected: item.id == selectedID)
                                .id(item.id)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if model.run(item) { onClose() }
                                }
                                .onHover { hovering in
                                    if hovering, let index = model.flatItems.firstIndex(where: { $0.id == item.id }) {
                                        model.selection = index
                                    }
                                }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .onChange(of: model.selection) { _, index in
                let items = model.flatItems
                guard items.indices.contains(index) else { return }
                withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(items[index].id) }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            NotchXWordmark(onDark: true, size: 12)
            Text(verbatim: "by dengeX")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.3))
            Spacer()
            if model.detail != nil {
                KeyHint(keys: "↩", label: "Paste")
                KeyHint(keys: "⌘C", label: "Copy")
                KeyHint(keys: "esc", label: "Back")
            } else if let item = model.flatItems.indices.contains(model.selection) ? model.flatItems[model.selection] : nil {
                KeyHint(keys: "↩", label: item.accessory ?? "Open")
            }
            if model.detail == nil {
                KeyHint(keys: "↑↓", label: "Navigate")
                KeyHint(keys: "esc", label: "Close")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(.white.opacity(0.04))
    }
}

private struct LauncherRow: View {
    let item: LauncherItem
    let selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 14, weight: item.section == .calculator ? .semibold : .regular, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let accessory = item.accessory {
                Text(accessory)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(selected ? 0.7 : 0.35))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selected ? Color.white.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var icon: some View {
        switch item.icon {
        case .image(let image):
            Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
        case .symbol(let name, let color):
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color.opacity(0.85).gradient)
                .overlay {
                    Image(systemName: name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
        case .mark:
            NotchXMark(onDark: true)
        case .text(let string):
            Text(string).font(.system(size: 20))
        case .swatch(let color):
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color)
                .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1) }
        }
    }
}

private struct KeyHint: View {
    let keys: String
    let label: LocalizedStringKey

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .foregroundStyle(.white.opacity(0.5))
            Text(keys)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
                .foregroundStyle(.white.opacity(0.7))
        }
        .font(.system(size: 11))
    }
}

/// Text result shown in place of the list (AI answers, translations).
private struct LauncherDetailView: View {
    @ObservedObject var detail: LauncherDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(detail.color.opacity(0.85).gradient)
                    .frame(width: 26, height: 26)
                    .overlay { Image(systemName: detail.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white) }
                Text(detail.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Spacer()
                if detail.isLoading {
                    ProgressView().controlSize(.small)
                }
            }
            ScrollView(.vertical, showsIndicators: true) {
                Group {
                    if let error = detail.error {
                        Text(error).foregroundStyle(.orange)
                    } else if detail.text.isEmpty && detail.isLoading {
                        Text("Thinking…").foregroundStyle(.white.opacity(0.45))
                    } else {
                        Text(Self.markdown(detail.text))
                            .foregroundStyle(.white.opacity(0.92))
                            .textSelection(.enabled)
                    }
                }
                .font(.system(size: 14, design: .rounded))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    static func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}
