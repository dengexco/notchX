//
//  NotchXSettings.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import Foundation

extension Defaults.Keys {
    // MARK: App presence
    /// Show notchX in the Dock and app switcher like a regular Mac app.
    static let showInDock = Key<Bool>("nx.showInDock", default: false)
    /// Bumped when notchX needs a permission the user hasn't been asked about yet.
    static let permissionsPromptVersion = Key<Int>("nx.permissionsPromptVersion", default: 0)

    // MARK: Tasks
    static let enableTodo = Key<Bool>("nx.enableTodo", default: true)
    static let todoHideCompleted = Key<Bool>("nx.todoHideCompleted", default: false)

    // MARK: Focus timer
    static let enablePomodoro = Key<Bool>("nx.enablePomodoro", default: true)
    static let pomodoroFocusMinutes = Key<Int>("nx.pomodoroFocusMinutes", default: 25)
    static let pomodoroShortBreakMinutes = Key<Int>("nx.pomodoroShortBreakMinutes", default: 5)
    static let pomodoroLongBreakMinutes = Key<Int>("nx.pomodoroLongBreakMinutes", default: 15)
    static let pomodoroSessionsBeforeLongBreak = Key<Int>("nx.pomodoroSessionsBeforeLongBreak", default: 4)
    static let pomodoroAutoStartNext = Key<Bool>("nx.pomodoroAutoStartNext", default: false)
    static let pomodoroPlaySound = Key<Bool>("nx.pomodoroPlaySound", default: true)
    static let pomodoroShowWhenClosed = Key<Bool>("nx.pomodoroShowWhenClosed", default: true)
    /// Day the weekly recap shows in the notch (Calendar weekday: 1 = Sunday … 7 = Saturday).
    static let weeklySummaryWeekday = Key<Int>("nx.weeklySummaryWeekday", default: 1)
    static let showWeeklySummary = Key<Bool>("nx.showWeeklySummary", default: true)

    // MARK: Theme
    static let notchTheme = Key<NotchTheme>("nx.notchTheme", default: .midnight)
    static let notchCustomTopHex = Key<String>("nx.notchCustomTopHex", default: "#1B1B1F")
    static let notchCustomBottomHex = Key<String>("nx.notchCustomBottomHex", default: "#3A2F5B")
    static let notchCustomMiddleHex = Key<String>("nx.notchCustomMiddleHex", default: "#5E1F8F")
    static let notchCustomStyle = Key<NotchBackgroundStyle>("nx.notchCustomStyle", default: .aurora)
    static let notchCustomAccentHex = Key<String>("nx.notchCustomAccentHex", default: "#B79CFF")
    /// On displays without a camera notch (Mac mini, external monitors), theme the closed notch too.
    static let notchThemeClosedWithoutCamera = Key<Bool>("nx.notchThemeClosedWithoutCamera", default: true)
    /// Use the theme's accent for tabs, checkboxes and the focus timer.
    static let notchUseThemeAccent = Key<Bool>("nx.notchUseThemeAccent", default: true)
}
