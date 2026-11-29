//
//  SnapshotRenderer.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import SwiftUI

@MainActor
enum SnapshotRenderer {
    static var isRequested: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("--snapshots") && args.contains("--demo-data")
    }

    static func run() {
        let out = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("notchX-snapshots", isDirectory: true)
        try? FileManager.default.removeItem(at: out)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        let savedTheme = Defaults[.notchTheme]
        let savedMascot = Defaults[.pomodoroMascot]
        let savedClipboard = Defaults[.clipboardHistoryEnabled]
        seedDemoData()

        var jobs: [(String, AnyView, CGSize)] = []
        func notch(_ theme: NotchTheme, _ content: some View) -> AnyView {
            AnyView(DemoNotch(theme: theme) { content })
        }
        jobs.append(("notch-tasks", notch(.aurora, TodoNotchView()), CGSize(width: 640, height: 210)))
        jobs.append(("notch-focus", notch(.nebula, PomodoroNotchView()), CGSize(width: 640, height: 210)))
        jobs.append(("notch-notes", notch(.lagoon, NotesNotchView()), CGSize(width: 640, height: 210)))
        jobs.append(("notch-tasks-midnight", notch(.midnight, TodoNotchView()), CGSize(width: 640, height: 210)))
        jobs.append(("mascots", AnyView(MascotGallery()), CGSize(width: 640, height: 150)))
        jobs.append(("themes", AnyView(ThemeGallery()), CGSize(width: 900, height: 420)))
        jobs.append(("splash", AnyView(LaunchSplashView(onFinish: {}, fixedTime: 1.5).background(Color(white: 0.12))), CGSize(width: 440, height: 300)))
        jobs.append(("today", AnyView(TodayDashboard(scrolls: false).frame(width: 700).background(Color(nsColor: .windowBackgroundColor))), CGSize(width: 700, height: 1180)))
        let launcherModel = LauncherViewModel()
        jobs.append(("launcher", AnyView(LauncherView(model: launcherModel, onClose: {}).background(Color(white: 0.2))),
                     CGSize(width: LauncherController.width, height: LauncherController.height)))

        Task { @MainActor in
            LauncherSearch.shared.reindexAppsIfNeeded()
            try? await Task.sleep(for: .seconds(3))
            for (name, view, size) in jobs {
                if name == "launcher" {
                    launcherModel.isPresented = true
                    launcherModel.query = "12*(4+3)"
                }
                Defaults[.notchTheme] = themeFor(name)
                await render(view, size: size, to: out.appendingPathComponent("\(name).png"))
            }
            // More launcher shots.
            for (file, query) in [("launcher-search", "fo"), ("launcher-emoji", "emoji rocket"),
                                  ("launcher-color", "#FF8800"), ("launcher-window", "left"),
                                  ("launcher-snippet", "snippet")] {
                launcherModel.query = query
                await render(jobs.last!.1, size: jobs.last!.2, to: out.appendingPathComponent("\(file).png"))
            }

            Defaults[.notchTheme] = savedTheme
            Defaults[.pomodoroMascot] = savedMascot
            Defaults[.clipboardHistoryEnabled] = savedClipboard
            print("notchX snapshots: \(out.path)")
            NSApp.terminate(nil)
        }
    }

    private static func themeFor(_ name: String) -> NotchTheme {
        switch name {
        case "notch-tasks": return .aurora
        case "notch-focus": return .nebula
        case "notch-notes": return .lagoon
        case "launcher", "launcher-search": return .bloom
        default: return .midnight
        }
    }

    private static func render(_ view: AnyView, size: CGSize, to url: URL) async {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height).environment(\.colorScheme, .dark))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.appearance = NSAppearance(named: .darkAqua)
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .milliseconds(700))
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        window.orderOut(nil)
    }

    private static func seedDemoData() {
        Defaults[.clipboardHistoryEnabled] = true
        let tasks = TodoStore.shared
        for item in tasks.items { tasks.delete(item.id) }
        ["Design the launch screen", "Write release notes", "Review pull requests", "Plan next sprint", "Call the bank"].forEach { tasks.add($0) }
        if let first = tasks.items.first { tasks.toggle(first.id); tasks.addPomodoro(to: first.id); tasks.addPomodoro(to: first.id) }
        if let second = tasks.items.dropFirst().first { tasks.addPomodoro(to: second.id) }

        let notes = QuickNotesStore.shared
        notes.clear()
        ["Wi-Fi at the café: ask for the code", "Gift idea: film camera", "Book flight before Friday"].reversed().forEach { notes.add($0) }

        ClipboardHistory.shared.loadDemo([
            ("https://github.com/dengexco/notchX", "Safari"),
            ("Meeting moved to 15:30", "Messages"),
            ("brew install --cask notchx", "Terminal"),
        ])

        var sessions: [FocusSession] = []
        let cal = Calendar.current
        let counts = [3, 5, 2, 6, 4, 1, 4]
        for (offset, count) in counts.enumerated() {
            guard let day = cal.date(byAdding: .day, value: offset - 6, to: cal.startOfDay(for: Date())) else { continue }
            for n in 0..<count {
                let end = day.addingTimeInterval(Double(9 * 3600 + n * 1800 + 1500))
                guard end < Date() else { continue }
                sessions.append(FocusSession(start: end.addingTimeInterval(-1500), end: end, focusedSeconds: 1500,
                                             taskID: tasks.items.first?.id, taskTitle: tasks.items.first?.title))
            }
        }
        FocusHistory.shared.loadDemo(sessions)
    }
}

/// The open notch shape with a theme, for screenshots.
private struct DemoNotch<Content: View>: View {
    let theme: NotchTheme
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ForEach(["house.fill", "checklist", "timer", "note.text"], id: \.self) { Image(systemName: $0).foregroundStyle(.gray) }
                Spacer()
                Image(systemName: "sun.max.fill").symbolRenderingMode(.multicolor)
                Text("18°").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 26)
            .frame(height: 34)
            content
                .padding(.horizontal, 22)
                .padding(.bottom, 14)
        }
        .background(NotchPaletteBackground(palette: theme.palette))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

private struct MascotGallery: View {
    var body: some View {
        HStack(spacing: 18) {
            ForEach(MascotKind.allCases) { kind in
                VStack(spacing: 8) {
                    FocusBuddy(kind: kind, mood: kind == .ghost || kind == .cloud ? .relaxed : .idle, size: 64)
                    Text(kind.displayName).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.06))
    }
}

private struct ThemeGallery: View {
    var body: some View {
        let themes = NotchTheme.auroraThemes + Array(NotchTheme.gradientThemes.dropFirst().prefix(3))
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 14) {
            ForEach(themes) { theme in
                VStack(spacing: 6) {
                    NotchPaletteBackground(palette: theme.palette, fadeTop: false)
                        .frame(height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Text(theme.displayName).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.75))
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.06))
    }
}
