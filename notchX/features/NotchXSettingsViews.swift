//
//  NotchXSettingsViews.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Theme

struct ThemeSettings: View {
    @Default(.notchTheme) private var theme
    @Default(.notchCustomTopHex) private var customTop
    @Default(.notchCustomMiddleHex) private var customMiddle
    @Default(.notchCustomBottomHex) private var customBottom
    @Default(.notchCustomAccentHex) private var customAccent
    @Default(.notchCustomStyle) private var customStyle
    @State private var importError: String?

    private let columns = [GridItem(.adaptive(minimum: 118), spacing: 12)]

    var body: some View {
        Form {
            Section {
                NotchThemePreview(palette: theme.palette)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .animation(.smooth(duration: 0.35), value: theme)
            }

            themeGrid(title: "Aurora", themes: NotchTheme.auroraThemes,
                      footer: "Soft, blended backgrounds like a desktop wallpaper.")
            themeGrid(title: "Gradients", themes: NotchTheme.gradientThemes + [.custom],
                      footer: "Simple gradients. Midnight keeps the classic all-black notch.")

            if theme == .custom {
                Section("Custom theme") {
                    Picker("Style", selection: $customStyle) {
                        ForEach(NotchBackgroundStyle.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    ColorPicker("Top", selection: hexBinding($customTop), supportsOpacity: false)
                    ColorPicker("Middle", selection: hexBinding($customMiddle), supportsOpacity: false)
                    ColorPicker("Bottom", selection: hexBinding($customBottom), supportsOpacity: false)
                    ColorPicker("Accent", selection: hexBinding($customAccent), supportsOpacity: false)
                }
            }

            Section {
                HStack {
                    Button("Export current theme…", action: exportTheme)
                    Button("Import theme…", action: importTheme)
                    Spacer()
                }
                if let importError {
                    Text(importError).font(.caption).foregroundStyle(.red)
                }
            } header: {
                Text("Share")
            } footer: {
                Text("Themes are saved as small .notchxtheme files you can send to friends. Importing a theme puts it in the Custom slot.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Defaults.Toggle(key: .notchThemeClosedWithoutCamera) {
                    Text("Color the closed notch on displays without a camera")
                }
                Defaults.Toggle(key: .notchUseThemeAccent) {
                    Text("Use theme accent for tabs, tasks and timer")
                }
            } footer: {
                Text(currentDisplayHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Theme")
    }

    private func themeGrid(title: LocalizedStringKey, themes: [NotchTheme], footer: LocalizedStringKey) -> some View {
        Section {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(themes) { option in
                    ThemeSwatch(theme: option, selected: option == theme) {
                        theme = option
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text(title)
        } footer: {
            Text(footer).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var currentDisplayHint: String {
        let screen = BoringViewCoordinator.shared.preferredScreenUUID.flatMap { NSScreen.screen(withUUID: $0) } ?? NSScreen.main
        if (screen?.safeAreaInsets.top ?? 0) > 0 {
            return String(localized: "This display has a camera notch: notchX colors the notch when it opens and keeps it black when closed.")
        }
        return String(localized: "This display has no camera notch (for example a Mac mini or external monitor), so the closed notch can be colored too.")
    }

    private func hexBinding(_ hex: Binding<String>) -> Binding<Color> {
        Binding(
            get: { Color(hex: hex.wrappedValue) },
            set: { hex.wrappedValue = $0.hexString }
        )
    }

    // MARK: Export / import

    private func exportTheme() {
        let file = NotchThemeFile(name: theme.displayName, palette: theme.palette)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(theme.displayName).\(NotchThemeFile.fileExtension)"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(file).write(to: url, options: .atomic)
        } catch {
            importError = String(localized: "Couldn't save the theme: \(error.localizedDescription)")
        }
    }

    private func importTheme() {
        importError = nil
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json, .data]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            // Theme files are tiny; refuse anything large.
            let size = (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size < 16_384 else { importError = String(localized: "That file is too large to be a notchX theme."); return }
            let file = try JSONDecoder().decode(NotchThemeFile.self, from: Data(contentsOf: url))
            guard file.isValid else { importError = String(localized: "That file isn't a valid notchX theme."); return }
            file.apply()
        } catch {
            importError = String(localized: "That file isn't a valid notchX theme.")
        }
    }
}

private struct ThemeSwatch: View {
    let theme: NotchTheme
    let selected: Bool
    let action: () -> Void
    @Default(.notchCustomTopHex) private var customTop
    @Default(.notchCustomMiddleHex) private var customMiddle
    @Default(.notchCustomBottomHex) private var customBottom
    @Default(.notchCustomStyle) private var customStyle

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    NotchPaletteBackground(palette: theme.palette, fadeTop: false)
                        .frame(height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Circle()
                        .fill(theme.palette.accent)
                        .frame(width: 12, height: 12)
                        .padding(8)
                    if theme == .custom {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(height: 60)
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : .white.opacity(0.1), lineWidth: selected ? 2.5 : 1)
                }
                Text(theme.displayName)
                    .font(.callout)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A miniature of the open notch to preview a palette.
struct NotchThemePreview: View {
    let palette: NotchPalette

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                ForEach(["house.fill", "checklist", "timer"], id: \.self) { icon in
                    Image(systemName: icon)
                        .foregroundStyle(icon == "checklist" ? palette.accent : .gray)
                }
                Spacer()
            }
            HStack(spacing: 12) {
                ProgressRing(progress: 0.6, accent: palette.accent, lineWidth: 4)
                    .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(0..<3) { index in
                        HStack(spacing: 6) {
                            Image(systemName: index == 0 ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(index == 0 ? palette.accent : .white.opacity(0.5))
                            RoundedRectangle(cornerRadius: 2)
                                .fill(.white.opacity(index == 0 ? 0.3 : 0.7))
                                .frame(width: CGFloat(110 - index * 18), height: 5)
                        }
                        .font(.system(size: 10))
                    }
                }
                Spacer()
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 20)
        .frame(width: 360)
        .background(NotchPaletteBackground(palette: palette))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Tasks

struct TodoSettings: View {
    @ObservedObject private var store = TodoStore.shared
    @State private var draft = ""

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .enableTodo) {
                    Text("Show Tasks tab in the notch")
                }
                Defaults.Toggle(key: .todoHideCompleted) {
                    Text("Hide completed tasks in the notch")
                }
            } footer: {
                Text("Tasks are saved only on this Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            RemindersSyncSection()

            Section {
                HStack {
                    TextField("New task", text: $draft)
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if store.items.isEmpty {
                    Text("No tasks yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.sortedItems) { item in
                        HStack {
                            Toggle(isOn: Binding(get: { item.isDone }, set: { _ in store.toggle(item.id) })) {
                                Text(item.title)
                                    .strikethrough(item.isDone)
                                    .foregroundStyle(item.isDone ? .secondary : .primary)
                            }
                            .toggleStyle(.checkbox)
                            Spacer()
                            Button {
                                store.delete(item.id)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("Delete task")
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Tasks")
                    Spacer()
                    if store.completedCount > 0 {
                        Button("Clear completed") { store.clearCompleted() }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Tasks")
    }

    private func add() {
        store.add(draft)
        draft = ""
    }
}

// MARK: - Focus

struct PomodoroSettings: View {
    @ObservedObject private var timer = PomodoroManager.shared
    @Default(.pomodoroFocusMinutes) private var focus
    @Default(.pomodoroShortBreakMinutes) private var shortBreak
    @Default(.pomodoroLongBreakMinutes) private var longBreak
    @Default(.pomodoroSessionsBeforeLongBreak) private var sessions
    @Default(.showWeeklySummary) private var showWeeklySummary
    @Default(.weeklySummaryWeekday) private var weeklySummaryWeekday

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    TomatoBuddy(mood: timer.isRunning ? (timer.phase.isBreak ? .relaxed : .focused) : .idle, size: 54)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(timer.phase.title).foregroundStyle(timer.phase.tint)
                        Text(timer.formattedRemaining)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    Spacer()
                    Button(timer.isRunning ? "Pause" : "Start") { timer.toggle() }
                    Button("Reset cycle") { timer.resetCycle() }
                }
                .padding(.vertical, 4)
            }

            Section("Focus buddy") {
                MascotPicker()
                    .padding(.vertical, 4)
            }

            Section {
                Defaults.Toggle(key: .enablePomodoro) {
                    Text("Show Focus tab in the notch")
                }
                Defaults.Toggle(key: .pomodoroShowWhenClosed) {
                    Text("Show remaining time beside the closed notch")
                }
                Defaults.Toggle(key: .pomodoroAutoStartNext) {
                    Text("Start the next session automatically")
                }
                Defaults.Toggle(key: .pomodoroPlaySound) {
                    Text("Play a sound when a session ends")
                }
                Defaults.Toggle(key: .showWeeklySummary) {
                    Text("Show a weekly recap in the notch")
                }
                if showWeeklySummary {
                    Picker("Recap day", selection: $weeklySummaryWeekday) {
                        ForEach(1...7, id: \.self) { day in
                            Text(Calendar.current.weekdaySymbols[day - 1]).tag(day)
                        }
                    }
                }
            }

            FocusModeSection()

            Section("Durations") {
                Stepper("Focus: \(focus) min", value: $focus, in: 1...120)
                Stepper("Short break: \(shortBreak) min", value: $shortBreak, in: 1...60)
                Stepper("Long break: \(longBreak) min", value: $longBreak, in: 1...90)
                Stepper("Long break after \(sessions) sessions", value: $sessions, in: 1...12)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Focus")
    }
}

/// Settings for turning macOS Focus on during pomodoros.
private struct FocusModeSection: View {
    @Default(.focusModeEnabled) private var enabled
    @Default(.focusModeOnShortcut) private var onName
    @Default(.focusModeOffShortcut) private var offName

    var body: some View {
        Section {
            Toggle("Turn on Do Not Disturb while focusing", isOn: $enabled)
            if enabled {
                TextField("Shortcut to turn Focus on", text: $onName)
                TextField("Shortcut to turn Focus off", text: $offName)
                HStack {
                    Button("Open Shortcuts") { FocusModeController.shared.openShortcutsApp() }
                    Button("Test on") { FocusModeController.shared.run(onName) }
                    Button("Test off") { FocusModeController.shared.run(offName) }
                }
            }
        } header: {
            Text("Do Not Disturb")
        } footer: {
            Text("macOS doesn't let apps change Focus directly. In the Shortcuts app, create two shortcuts with the \"Set Focus\" action: one that turns Do Not Disturb on and one that turns it off, named exactly as above. notchX runs them when a focus session starts and stops.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Notes & clipboard

struct NotesSettings: View {
    @ObservedObject private var notes = QuickNotesStore.shared
    @ObservedObject private var clipboard = ClipboardHistory.shared
    @Default(.clipboardHistoryLimit) private var limit
    @Default(.clipboardPersist) private var persist
    @Default(.clipboardRetentionDays) private var retention

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .enableNotesTab) {
                    Text("Show Notes tab in the notch")
                }
                HStack {
                    Button("Open Floating Note") { FloatingNoteController.shared.show() }
                    Defaults.Toggle(key: .floatingNoteOnTop) { Text("Keep above other windows") }
                }
            } footer: {
                Text("Quick notes are saved only on this Mac.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Defaults.Toggle(key: .clipboardHistoryEnabled) {
                    Text("Keep clipboard history")
                }
                Defaults.Toggle(key: .clipboardPersist) {
                    Text("Remember history after quitting (encrypted)")
                }
                if persist {
                    Picker("Keep items for", selection: $retention) {
                        Text("1 day").tag(1)
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                        Text("Until I clear it").tag(0)
                    }
                }
                Stepper("Remember the last \(limit) items", value: $limit, in: 5...(persist ? 1000 : 100), step: 5)
                Button("Clear clipboard history") { clipboard.clear() }
                    .disabled(clipboard.entries.isEmpty)
            } header: {
                Text("Clipboard")
            } footer: {
                Text("Only text is kept. By default history lives in memory only and is gone when notchX quits. If you choose to remember it, it's encrypted on disk with a key stored in your Keychain. Items that password managers mark as private are never recorded.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                if notes.notes.isEmpty {
                    Text("No notes yet.").foregroundStyle(.secondary)
                } else {
                    ForEach(notes.notes) { note in
                        HStack {
                            Text(note.text).lineLimit(2)
                            Spacer()
                            Text(note.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                            Button { notes.delete(note.id) } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Notes")
                    Spacer()
                    if !notes.notes.isEmpty {
                        Button("Delete all") { notes.clear() }.buttonStyle(.borderless)
                    }
                }
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Notes")
    }
}

// MARK: - Weather

struct WeatherSettings: View {
    @ObservedObject private var weather = WeatherService.shared
    @Default(.weatherEnabled) private var enabled
    @Default(.weatherCityName) private var city
    @Default(.weatherUnit) private var unit
    @State private var query = ""
    @State private var results: [WeatherPlace] = []
    @State private var searching = false

    var body: some View {
        Form {
            Section {
                Toggle("Show weather in the notch", isOn: $enabled)
                Picker("Units", selection: $unit) {
                    ForEach(TemperatureUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("Weather comes from Open-Meteo, a free, open-source service with no account. notchX never asks for your location: only the city you pick (rounded to about 1 km) is sent, every 30 minutes, over HTTPS.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if enabled {
                Section("City") {
                    if !city.isEmpty {
                        LabeledContent("Current", value: city)
                    }
                    HStack {
                        TextField("Search for a city", text: $query)
                            .onSubmit(search)
                        Button("Search", action: search)
                            .disabled(query.trimmingCharacters(in: .whitespaces).count < 2)
                        if searching { ProgressView().controlSize(.small) }
                    }
                    ForEach(results) { place in
                        Button {
                            weather.select(place)
                            results = []
                            query = ""
                        } label: {
                            Label(place.label, systemImage: "mappin.and.ellipse")
                        }
                        .buttonStyle(.borderless)
                    }
                }

                if let snapshot = weather.snapshot {
                    Section("Now") {
                        HStack(spacing: 12) {
                            Image(systemName: WeatherService.symbol(for: snapshot.code, isDay: snapshot.isDay))
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 28))
                            VStack(alignment: .leading) {
                                Text(WeatherService.format(snapshot.temperature))
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                Text(WeatherService.description(for: snapshot.code)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Refresh") { Task { await weather.refresh() } }
                        }
                    }
                } else if let error = weather.lastError {
                    Text(error).foregroundStyle(.red)
                }
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Weather")
    }

    private func search() {
        searching = true
        Task {
            results = await weather.searchPlaces(query)
            searching = false
        }
    }
}

/// Weather card for the Today page.
struct WeatherCard: View {
    @ObservedObject private var weather = WeatherService.shared
    @Default(.weatherCityName) private var city

    var body: some View {
        if let snapshot = weather.snapshot {
            HStack(spacing: 16) {
                Image(systemName: WeatherService.symbol(for: snapshot.code, isDay: snapshot.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 30))
                VStack(alignment: .leading, spacing: 2) {
                    Text(city).font(.headline)
                    Text("\(WeatherService.format(snapshot.temperature)) · \(WeatherService.description(for: snapshot.code))")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                ForEach(snapshot.days.prefix(4)) { day in
                    VStack(spacing: 3) {
                        Text(Calendar.current.isDateInToday(day.date) ? "Today" : day.date.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption).foregroundStyle(.secondary)
                        Image(systemName: WeatherService.symbol(for: day.code)).symbolRenderingMode(.multicolor)
                        Text("\(WeatherService.format(day.high)) \(WeatherService.format(day.low))")
                            .font(.caption).monospacedDigit()
                    }
                    .frame(width: 64)
                }
            }
            .padding(16)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator.opacity(0.5), lineWidth: 0.5)
            }
        }
    }
}

/// Settings for syncing tasks with Apple Reminders.
private struct RemindersSyncSection: View {
    @ObservedObject private var sync = RemindersSync.shared
    @Default(.remindersSyncEnabled) private var enabled

    var body: some View {
        Section {
            Toggle("Sync tasks with Reminders", isOn: Binding(
                get: { enabled },
                set: { on in
                    if on { Task { await sync.enable() } } else { sync.disable() }
                }
            ))
            if enabled {
                HStack {
                    if let last = sync.lastSync {
                        Text("Last synced \(last.formatted(date: .omitted, time: .shortened))")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Sync now") { Task { await sync.pull() } }
                }
            }
            if let status = sync.status {
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Apple Reminders")
        } footer: {
            Text("Tasks are kept in a list called \"\(RemindersSync.listTitle)\" in Reminders, in both directions. Sync happens on this Mac through Apple's Reminders; if you use iCloud Reminders, Apple syncs them to your other devices.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
