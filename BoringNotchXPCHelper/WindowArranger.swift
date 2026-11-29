//
//  WindowArranger.swift
//  BoringNotchXPCHelper
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import ApplicationServices

enum WindowArranger {
    /// Layout names sent by the app.
    static func frame(for layout: String, in visible: CGRect, current: CGRect) -> CGRect? {
        let x = visible.minX, y = visible.minY, w = visible.width, h = visible.height
        switch layout {
        case "left": return CGRect(x: x, y: y, width: w / 2, height: h)
        case "right": return CGRect(x: x + w / 2, y: y, width: w / 2, height: h)
        case "top": return CGRect(x: x, y: y + h / 2, width: w, height: h / 2)
        case "bottom": return CGRect(x: x, y: y, width: w, height: h / 2)
        case "topLeft": return CGRect(x: x, y: y + h / 2, width: w / 2, height: h / 2)
        case "topRight": return CGRect(x: x + w / 2, y: y + h / 2, width: w / 2, height: h / 2)
        case "bottomLeft": return CGRect(x: x, y: y, width: w / 2, height: h / 2)
        case "bottomRight": return CGRect(x: x + w / 2, y: y, width: w / 2, height: h / 2)
        case "leftThird": return CGRect(x: x, y: y, width: w / 3, height: h)
        case "centerThird": return CGRect(x: x + w / 3, y: y, width: w / 3, height: h)
        case "rightThird": return CGRect(x: x + 2 * w / 3, y: y, width: w / 3, height: h)
        case "leftTwoThirds": return CGRect(x: x, y: y, width: 2 * w / 3, height: h)
        case "rightTwoThirds": return CGRect(x: x + w / 3, y: y, width: 2 * w / 3, height: h)
        case "maximize": return visible
        case "almostMaximize": return visible.insetBy(dx: w * 0.05, dy: h * 0.05)
        case "center":
            let size = CGSize(width: min(current.width, w), height: min(current.height, h))
            return CGRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2, width: size.width, height: size.height)
        default: return nil
        }
    }

    static func arrange(_ layout: String) -> Bool {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication else { return false }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
              let windowRef else { return false }
        let window = windowRef as! AXUIElement

        guard let current = currentFrame(of: window) else { return false }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        // AX uses top-left origin; AppKit uses bottom-left.
        let currentAppKit = CGRect(x: current.minX, y: primaryHeight - current.maxY, width: current.width, height: current.height)
        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: currentAppKit.midX, y: currentAppKit.midY)) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame,
              let target = frame(for: layout, in: visible, current: currentAppKit) else { return false }

        var origin = CGPoint(x: target.minX, y: primaryHeight - target.maxY)
        var size = target.size
        // Size, then position, then size again: some apps clamp size based on position.
        if let sizeValue = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        }
        if let posValue = AXValueCreate(.cgPoint, &origin) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, posValue)
        }
        if let sizeValue = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        }
        return true
    }

    private static func currentFrame(of window: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &point)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        return CGRect(origin: point, size: size)
    }

    /// Sends ⌘V to the frontmost app.
    static func paste() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey: CGKeyCode = 9
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false) else { return false }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }
}

extension BoringNotchXPCHelper {
    @objc func arrangeFrontWindow(_ layout: String, with reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { reply(WindowArranger.arrange(layout)) }
    }

    @objc func pasteIntoFrontApp(with reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { reply(WindowArranger.paste()) }
    }
}
