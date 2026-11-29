//
//  FocusModeController.swift
//  notchX
//
//  Turns macOS Focus (e.g. Do Not Disturb) on while a pomodoro runs.
//
//  macOS has no public API for apps to switch Focus, so notchX runs two Shortcuts
//  the user creates once ("Set Focus → Do Not Disturb → On / Off"). They run through
//  the shortcuts:// URL scheme, which works inside the app sandbox.
//

import AppKit
import Defaults

extension Defaults.Keys {
    static let focusModeEnabled = Key<Bool>("nx.focusModeEnabled", default: false)
    static let focusModeOnShortcut = Key<String>("nx.focusModeOnShortcut", default: "notchX Focus On")
    static let focusModeOffShortcut = Key<String>("nx.focusModeOffShortcut", default: "notchX Focus Off")
}

@MainActor
final class FocusModeController {
    static let shared = FocusModeController()

    /// Whether notchX turned Focus on and still owes an "off".
    private(set) var isOn = false

    /// Call whenever the timer state changes.
    func sync(timerRunning: Bool, phase: PomodoroManager.Phase) {
        let shouldBeOn = Defaults[.focusModeEnabled] && timerRunning && phase == .focus
        if shouldBeOn && !isOn {
            isOn = true
            run(Defaults[.focusModeOnShortcut])
        } else if !shouldBeOn && isOn {
            isOn = false
            run(Defaults[.focusModeOffShortcut])
        }
    }

    /// Make sure Focus is turned back off when quitting mid-session.
    func turnOffIfNeeded() {
        guard isOn else { return }
        isOn = false
        run(Defaults[.focusModeOffShortcut])
    }

    func run(_ shortcutName: String) {
        let name = shortcutName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "shortcuts://run-shortcut?name=\(encoded)")
        else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(url, configuration: config) { _, error in
            if let error { NSLog("notchX: could not run shortcut \(name): \(error.localizedDescription)") }
        }
    }

    func openShortcutsApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }
}
