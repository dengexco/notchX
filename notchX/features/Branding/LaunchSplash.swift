//
//  LaunchSplash.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Defaults
import SwiftUI

extension Defaults.Keys {
    static let showLaunchAnimation = Key<Bool>("nx.showLaunchAnimation", default: true)
}

@MainActor
enum LaunchSplash {
    private static var window: NSWindow?
    static let duration: TimeInterval = 2.1

    static func showIfEnabled() {
        guard Defaults[.showLaunchAnimation], window == nil,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let size = NSSize(width: 440, height: 300)
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.contentView = NSHostingView(rootView: LaunchSplashView(onFinish: { close() }))
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2 + frame.height * 0.08))
        }
        panel.orderFrontRegardless()
        window = panel
    }

    private static func close() {
        window?.orderOut(nil)
        window = nil
    }
}

struct LaunchSplashView: View {
    let onFinish: () -> Void
    /// Freeze the animation at a moment (used for screenshots).
    var fixedTime: Double?
    @State private var start = Date()

    var body: some View {
        if let fixedTime {
            content(fixedTime)
        } else {
            animated
        }
    }

    private var animated: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            content(t)
        }
        .task {
            try? await Task.sleep(for: .seconds(LaunchSplash.duration))
            onFinish()
        }
    }

    private func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
    private func easeOut(_ v: Double) -> Double { 1 - pow(1 - clamp(v), 3) }

    @ViewBuilder
    private func content(_ t: Double) -> some View {
        let cardIn = easeOut(t / 0.35)
        let markProgress = clamp((t - 0.15) / 0.85)
        let sweep = clamp((t - 0.95) / 0.45)
        let wordIn = easeOut((t - 1.0) / 0.4)
        let out = easeOut((t - 1.7) / 0.4)

        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.black.opacity(0.82))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.18), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                }
                .overlay {
                    // Soft brand glow behind the mark
                    RadialGradient(colors: [NotchXBrand.blue.opacity(0.35 * markProgress), .clear],
                                   center: .init(x: 0.5, y: 0.42), startRadius: 0, endRadius: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                }

            VStack(spacing: 22) {
                NotchXMark(onDark: true, progress: markProgress)
                    .frame(height: 92)
                    .overlay {
                        // Light sweep across the finished mark
                        GeometryReader { geo in
                            LinearGradient(colors: [.clear, .white.opacity(0.75), .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: geo.size.width * 0.35)
                                .rotationEffect(.degrees(18))
                                .offset(x: -geo.size.width * 0.4 + geo.size.width * 1.4 * sweep)
                                .opacity(sweep > 0 && sweep < 1 ? 1 : 0)
                        }
                        .mask(NotchXMark(onDark: true).frame(height: 92))
                        .blendMode(.plusLighter)
                    }
                    .shadow(color: NotchXBrand.cyan.opacity(0.45 * markProgress), radius: 18)

                VStack(spacing: 6) {
                    NotchXWordmark(onDark: true, size: 30)
                    Text("Your notch, supercharged")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(verbatim: "Created by dengeX")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.35))
                        .padding(.top, 4)
                }
                .opacity(wordIn)
                .offset(y: 12 * (1 - wordIn))
            }
        }
        .frame(width: 360, height: 240)
        .scaleEffect((0.92 + 0.08 * cardIn) * (1 + 0.04 * out))
        .opacity(cardIn * (1 - out))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
    }
}
