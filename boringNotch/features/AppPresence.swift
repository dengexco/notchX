//
//  AppPresence.swift
//  notchX
//
//  Controls whether notchX behaves like a regular Mac app (Dock icon, app switcher,
//  main window on click) or stays as a background menu bar utility.
//

import AppKit
import Combine
import Defaults

@MainActor
enum AppPresence {
    private static var observer: AnyCancellable?

    /// Call once at launch.
    static func start() {
        apply()
        observer = Defaults.publisher(.showInDock, options: [])
            .receive(on: DispatchQueue.main)
            .sink { _ in apply() }
    }

    static func apply() {
        if Defaults[.showInDock] {
            NSApp.setActivationPolicy(.regular)
        } else if !SettingsWindowController.shared.isWindowVisible {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    /// After a temporary window (settings, alerts) goes away.
    static func windowDidClose() {
        if !Defaults[.showInDock] {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
