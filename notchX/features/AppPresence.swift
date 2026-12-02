//
//  AppPresence.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Combine
import Defaults
import ServiceManagement

@MainActor
enum AppPresence {
    private static var observer: AnyCancellable?

    /// Call once at launch.
    static func start() {
        apply()
        refreshLoginItem()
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

    /// The login item remembers where the app was when it was turned on. Registering again
    /// points it at this copy, so moving the app doesn't silently break opening at login.
    private static func refreshLoginItem() {
        let service = SMAppService.mainApp
        guard service.status == .enabled || service.status == .requiresApproval else { return }
        try? service.register()
    }

    /// After a temporary window (settings, alerts) goes away.
    static func windowDidClose() {
        if !Defaults[.showInDock] {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
