//
//  NotchTheme.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import Combine
import Defaults
import SwiftUI

/// How a palette is painted.
enum NotchBackgroundStyle: String, CaseIterable, Codable, Identifiable, Defaults.Serializable {
    /// Simple top-to-bottom gradient.
    case linear
    /// Soft, blended multi-color background, like a desktop wallpaper.
    case aurora

    var id: String { rawValue }
    var displayName: String { self == .linear ? String(localized: "Gradient") : String(localized: "Aurora") }
}

enum NotchTheme: String, CaseIterable, Identifiable, Defaults.Serializable {
    // Solid gradients
    case midnight, graphite, ocean, sunset, forest, lavender, candy
    // Aurora backgrounds
    case aurora, dusk, bloom, nebula, peach, glacier, ember, lagoon, prism
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .midnight: return String(localized: "Midnight")
        case .graphite: return String(localized: "Graphite")
        case .ocean: return String(localized: "Ocean")
        case .sunset: return String(localized: "Sunset")
        case .forest: return String(localized: "Forest")
        case .lavender: return String(localized: "Lavender")
        case .candy: return String(localized: "Candy")
        case .aurora: return String(localized: "Aurora")
        case .dusk: return String(localized: "Dusk")
        case .bloom: return String(localized: "Bloom")
        case .nebula: return String(localized: "Nebula")
        case .peach: return String(localized: "Peach")
        case .glacier: return String(localized: "Glacier")
        case .ember: return String(localized: "Ember")
        case .lagoon: return String(localized: "Lagoon")
        case .prism: return String(localized: "Prism")
        case .custom: return String(localized: "Custom")
        }
    }

    static var gradientThemes: [NotchTheme] { allCases.filter { $0 != .custom && $0.palette.style == .linear } }
    static var auroraThemes: [NotchTheme] { allCases.filter { $0 != .custom && $0.palette.style == .aurora } }

    var palette: NotchPalette {
        func p(_ hexes: [String], accent: String, _ style: NotchBackgroundStyle) -> NotchPalette {
            NotchPalette(colors: hexes.map(Color.init(hex:)), accent: Color(hex: accent), style: style)
        }
        switch self {
        case .midnight: return p(["#000000", "#000000"], accent: "#0A84FF", .linear)
        case .graphite: return p(["#000000", "#2C2C30"], accent: "#C7C7CC", .linear)
        case .ocean: return p(["#000000", "#0B3A5B"], accent: "#5AC8FA", .linear)
        case .sunset: return p(["#000000", "#5A2335"], accent: "#FF9F6B", .linear)
        case .forest: return p(["#000000", "#173D2A"], accent: "#7EE0A1", .linear)
        case .lavender: return p(["#000000", "#3A2F5B"], accent: "#B79CFF", .linear)
        case .candy: return p(["#000000", "#5B2550"], accent: "#FF8AD8", .linear)

        case .aurora: return p(["#0B1F3A", "#127566", "#3D2C8D", "#1B9C85"], accent: "#7CFFCB", .aurora)
        case .dusk: return p(["#1C1442", "#7A3B69", "#C8553D", "#2B2D6E"], accent: "#FFB38A", .aurora)
        case .bloom: return p(["#24105C", "#B4337A", "#3A5BD9", "#7B2FBF"], accent: "#FF9FE5", .aurora)
        case .nebula: return p(["#0D0628", "#5E1F8F", "#1F3B8F", "#A2297A"], accent: "#C79BFF", .aurora)
        case .peach: return p(["#3A1420", "#C2546A", "#E08A5B", "#7A2E4A"], accent: "#FFD0A8", .aurora)
        case .glacier: return p(["#081B2E", "#2A6F97", "#61A5C2", "#14406B"], accent: "#BDEBFF", .aurora)
        case .ember: return p(["#1F0805", "#A3261B", "#D9731A", "#5E1410"], accent: "#FFC266", .aurora)
        case .lagoon: return p(["#04232B", "#0E7C7B", "#2A9D8F", "#1D3557"], accent: "#8CF5E4", .aurora)
        case .prism: return p(["#1A1446", "#2D6CDF", "#C04ABC", "#F08A4B"], accent: "#FFE08A", .aurora)

        case .custom:
            return NotchPalette(
                colors: [Defaults[.notchCustomTopHex], Defaults[.notchCustomMiddleHex], Defaults[.notchCustomBottomHex]]
                    .map(Color.init(hex:)),
                accent: Color(hex: Defaults[.notchCustomAccentHex]),
                style: Defaults[.notchCustomStyle]
            )
        }
    }

    static var current: NotchPalette { Defaults[.notchTheme].palette }
}

struct NotchPalette: Equatable {
    var colors: [Color]
    var accent: Color
    var style: NotchBackgroundStyle

    var top: Color { colors.first ?? .black }
    var bottom: Color { colors.last ?? .black }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// Left-to-right blend, used for the thin closed notch.
    var band: LinearGradient {
        LinearGradient(colors: colors.count > 1 ? Array(colors.dropFirst()) : colors, startPoint: .leading, endPoint: .trailing)
    }
}

/// Paints a palette. Aurora uses a mesh gradient on macOS 15+ and blurred color
/// blobs on macOS 14. `fadeTop` darkens the top edge so the panel melts into the menu bar.
struct NotchPaletteBackground: View {
    let palette: NotchPalette
    var fadeTop: Bool = true

    var body: some View {
        ZStack {
            switch palette.style {
            case .linear:
                palette.gradient
            case .aurora:
                AuroraView(colors: palette.colors)
                if fadeTop {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.55), location: 0.18), .init(color: .clear, location: 0.5)],
                        startPoint: .top, endPoint: .bottom)
                }
            }
        }
    }
}

private struct AuroraView: View {
    let colors: [Color]

    private func color(_ i: Int) -> Color { colors.isEmpty ? .black : colors[i % colors.count] }

    var body: some View {
        if #available(macOS 15.0, *) {
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.55], [0.45, 0.5], [1, 0.45],
                    [0, 1], [0.6, 1], [1, 1],
                ],
                colors: [
                    color(0), color(0), color(0),
                    color(1), color(2), color(3),
                    color(3), color(1), color(2),
                ],
                smoothsColors: true
            )
        } else {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                ZStack {
                    color(0)
                    blob(color(1), x: 0.15, y: 0.85, r: 0.55, w: w, h: h)
                    blob(color(2), x: 0.55, y: 0.65, r: 0.5, w: w, h: h)
                    blob(color(3), x: 0.9, y: 0.9, r: 0.5, w: w, h: h)
                }
                .blur(radius: min(w, h) * 0.25)
                .clipped()
            }
        }
    }

    private func blob(_ c: Color, x: CGFloat, y: CGFloat, r: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        Ellipse()
            .fill(c)
            .frame(width: w * r, height: h * r * 1.6)
            .position(x: w * x, y: h * y)
    }
}

extension Color {
    /// Accent used by notchX's own notch views (tasks, focus timer, tabs).
    static var notchAccent: Color {
        Defaults[.notchUseThemeAccent] ? NotchTheme.current.accent : .effectiveAccent
    }

    init(hex: String) {
        self.init(nsColor: NSColor(hex: hex) ?? .black)
    }

    var hexString: String {
        NSColor(self).hexString
    }
}

extension NSColor {
    convenience init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let rgb = UInt32(value, radix: 16) else { return nil }
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }

    var hexString: String {
        guard let c = usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int((c.redComponent * 255).rounded())
        let g = Int((c.greenComponent * 255).rounded())
        let b = Int((c.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

/// How the notch should be painted for the current state and display.
enum NotchFill: Equatable {
    case black
    case band(NotchPalette)
    case panel(NotchPalette)

    /// - MacBook (camera notch): closed stays black to match the cutout; open is themed.
    /// - No camera notch (Mac mini, external display): open is themed and, if enabled,
    ///   the closed notch is themed as well.
    static func resolve(theme: NotchTheme, isOpen: Bool, hasCameraNotch: Bool, themeClosed: Bool) -> NotchFill {
        guard theme != .midnight else { return .black }
        if isOpen { return .panel(theme.palette) }
        if !hasCameraNotch && themeClosed { return .band(theme.palette) }
        return .black
    }

    /// Fill for the 1px seam along the top edge.
    var topEdge: AnyShapeStyle {
        switch self {
        case .black: return AnyShapeStyle(Color.black)
        case .band(let palette): return AnyShapeStyle(palette.band)
        case .panel(let palette): return AnyShapeStyle(palette.style == .aurora ? .black : palette.top)
        }
    }
}

/// Reads every theme-related setting so views redraw when any of them changes.
private struct ThemeInputs: DynamicProperty {
    @Default(.notchTheme) var theme
    @Default(.notchThemeClosedWithoutCamera) var themeClosed
    @Default(.notchCustomTopHex) var customTop
    @Default(.notchCustomMiddleHex) var customMiddle
    @Default(.notchCustomBottomHex) var customBottom
    @Default(.notchCustomStyle) var customStyle
}

/// Background of the notch panel.
struct NotchBackgroundView: View {
    let isOpen: Bool
    let hasCameraNotch: Bool
    private let inputs = ThemeInputs()
    @ObservedObject private var store = ThemeStore.shared

    private var fill: NotchFill {
        .resolve(theme: inputs.theme, isOpen: isOpen, hasCameraNotch: hasCameraNotch, themeClosed: inputs.themeClosed)
    }

    var body: some View {
        ZStack {
            Color.black
            switch fill {
            case .black:
                EmptyView()
            case .band(let palette):
                palette.band.transition(.opacity)
            case .panel(let palette):
                NotchPaletteBackground(palette: palette).transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.3), value: fill)
    }
}

/// Thin seam at the very top of the notch, matched to the fill so no black line shows.
struct NotchTopEdgeView: View {
    let isOpen: Bool
    let hasCameraNotch: Bool
    private let inputs = ThemeInputs()
    @ObservedObject private var store = ThemeStore.shared

    var body: some View {
        Rectangle().fill(
            NotchFill.resolve(theme: inputs.theme, isOpen: isOpen, hasCameraNotch: hasCameraNotch, themeClosed: inputs.themeClosed).topEdge
        )
    }
}

// MARK: - Theme files (export / import)

/// A theme saved to a `.notchxtheme` file so it can be shared.
struct NotchThemeFile: Codable {
    var format = "notchX-theme"
    var version = 1
    var name: String
    var style: NotchBackgroundStyle
    /// Exactly three colors: top, middle, bottom ("#RRGGBB").
    var colors: [String]
    var accent: String

    static let fileExtension = "notchxtheme"

    init(name: String, palette: NotchPalette) {
        self.name = name
        self.style = palette.style
        let hexes = palette.colors.map(\.hexString)
        // Normalize to top / middle / bottom.
        let middle = hexes.count > 2 ? hexes[hexes.count / 2] : (hexes.last ?? "#000000")
        self.colors = [hexes.first ?? "#000000", middle, hexes.last ?? "#000000"]
        self.accent = palette.accent.hexString
    }

    /// Validates a decoded file; untrusted input, so only well-formed colors are accepted.
    var isValid: Bool {
        format == "notchX-theme" && colors.count == 3
            && (colors + [accent]).allSatisfy { NSColor(hex: $0) != nil }
            && name.count <= 80
    }

    /// Loads this theme into the Custom slot and selects it.
    func apply() {
        Defaults[.notchCustomTopHex] = colors[0]
        Defaults[.notchCustomMiddleHex] = colors[1]
        Defaults[.notchCustomBottomHex] = colors[2]
        Defaults[.notchCustomAccentHex] = accent
        Defaults[.notchCustomStyle] = style
        Defaults[.notchTheme] = .custom
    }
}

// MARK: - Live theme

/// Publishes the current palette whenever any theme setting changes, so every notch
/// view (background, tabs, checkboxes, timer) updates the moment a theme is picked.
@MainActor
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()

    @Published private(set) var theme: NotchTheme = Defaults[.notchTheme]
    @Published private(set) var palette: NotchPalette = NotchTheme.current
    @Published private(set) var accent: Color = .notchAccent

    private var cancellable: AnyCancellable?

    private init() {
        cancellable = Defaults.publisher(
            keys: .notchTheme, .notchCustomTopHex, .notchCustomMiddleHex, .notchCustomBottomHex,
            .notchCustomAccentHex, .notchCustomStyle, .notchUseThemeAccent, .notchThemeClosedWithoutCamera,
            options: []
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.refresh() }
    }

    private func refresh() {
        withAnimation(.smooth(duration: 0.35)) {
            theme = Defaults[.notchTheme]
            palette = theme.palette
            accent = .notchAccent
        }
    }
}
