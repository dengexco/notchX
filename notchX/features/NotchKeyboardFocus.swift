//
//  NotchKeyboardFocus.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import SwiftUI

enum NotchKeyboardFocus {
    @MainActor static var isAllowed = false

    @MainActor static func allow() {
        isAllowed = true
    }

    @MainActor static func revoke() {
        isAllowed = false
        for window in NSApp.windows where window is BoringNotchSkyLightWindow && window.isKeyWindow {
            window.resignKey()
        }
    }
}

extension View {
    /// Lets the notch window accept keyboard input while this view is on screen.
    func allowsNotchKeyboardInput() -> some View {
        onAppear { NotchKeyboardFocus.allow() }
            .onDisappear { NotchKeyboardFocus.revoke() }
    }
}
