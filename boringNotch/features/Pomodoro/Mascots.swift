//
//  Mascots.swift
//  notchX
//
//  Little focus buddies for the Pomodoro timer. They share one face (blinking eyes,
//  blush, mouth) and react to the timer: idle, focused (breathing) or relaxed
//  (happy closed eyes during breaks).
//

import Defaults
import SwiftUI

enum BuddyMood { case idle, focused, relaxed }

enum MascotKind: String, CaseIterable, Identifiable, Defaults.Serializable {
    case tomato, cat, ghost, frog, bunny, cloud

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tomato: return "Tomato"
        case .cat: return "Cat"
        case .ghost: return "Ghost"
        case .frog: return "Frog"
        case .bunny: return "Bunny"
        case .cloud: return "Cloud"
        }
    }

    var emoji: String {
        switch self {
        case .tomato: return "🍅"
        case .cat: return "🐱"
        case .ghost: return "👻"
        case .frog: return "🐸"
        case .bunny: return "🐰"
        case .cloud: return "☁️"
        }
    }
}

extension Defaults.Keys {
    static let pomodoroMascot = Key<MascotKind>("nx.pomodoroMascot", default: .tomato)
}

/// The user's chosen mascot. Kept under this name because the timer views use it.
struct TomatoBuddy: View {
    typealias Mood = BuddyMood
    let mood: Mood
    var size: CGFloat = 70
    @Default(.pomodoroMascot) private var kind

    var body: some View {
        FocusBuddy(kind: kind, mood: mood, size: size)
    }
}

struct FocusBuddy: View {
    let kind: MascotKind
    let mood: BuddyMood
    var size: CGFloat = 70

    @State private var blink = false
    @State private var breathe = false

    var body: some View {
        ZStack {
            MascotBody(kind: kind, size: size)
            BuddyFace(kind: kind, mood: mood, blink: blink, size: size)
                .offset(y: faceOffset)
        }
        .frame(width: size, height: size)
        .scaleEffect(breathe ? 1.04 : 1.0)
        .offset(y: kind == .ghost && breathe ? -size * 0.03 : 0)
        .animation(mood == .focused ? .easeInOut(duration: 2.2).repeatForever(autoreverses: true) : .smooth, value: breathe)
        .onAppear { breathe = mood == .focused }
        .onChange(of: mood) { _, newMood in breathe = newMood == .focused }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 2.5...5)))
                withAnimation(.easeInOut(duration: 0.08)) { blink = true }
                try? await Task.sleep(for: .milliseconds(120))
                withAnimation(.easeInOut(duration: 0.08)) { blink = false }
            }
        }
    }

    private var faceOffset: CGFloat {
        switch kind {
        case .tomato: return size * 0.04
        case .cat: return size * 0.08
        case .ghost: return -size * 0.02
        case .frog: return size * 0.1
        case .bunny: return size * 0.14
        case .cloud: return size * 0.06
        }
    }
}

// MARK: - Bodies

private struct MascotBody: View {
    let kind: MascotKind
    let size: CGFloat

    var body: some View {
        switch kind {
        case .tomato: tomato
        case .cat: cat
        case .ghost: ghost
        case .frog: frog
        case .bunny: bunny
        case .cloud: cloud
        }
    }

    private func shine(x: CGFloat, y: CGFloat) -> some View {
        Ellipse()
            .fill(.white.opacity(0.35))
            .frame(width: size * 0.16, height: size * 0.09)
            .rotationEffect(.degrees(-30))
            .offset(x: x, y: y)
    }

    private var tomato: some View {
        ZStack {
            Ellipse()
                .fill(RadialGradient(colors: [Color(hex: "#FF8A7A"), Color(hex: "#F2473A")],
                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2, endRadius: size * 0.7))
                .frame(width: size, height: size * 0.88)
            shine(x: -size * 0.24, y: -size * 0.22)
            ZStack {
                ForEach([-35.0, 0.0, 35.0], id: \.self) { angle in
                    Capsule()
                        .fill(Color(hex: "#3FA35B"))
                        .frame(width: size * 0.1, height: size * 0.24)
                        .offset(y: -size * 0.06)
                        .rotationEffect(.degrees(angle), anchor: .bottom)
                }
                Capsule().fill(Color(hex: "#2E7D45"))
                    .frame(width: size * 0.05, height: size * 0.12)
                    .offset(y: -size * 0.1)
            }
            .offset(y: -size * 0.43)
        }
    }

    private var cat: some View {
        let fur = Color(hex: "#F4A259"), inner = Color(hex: "#FFC9A3")
        return ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                ZStack {
                    Triangle().fill(fur).frame(width: size * 0.32, height: size * 0.34)
                    Triangle().fill(inner).frame(width: size * 0.16, height: size * 0.18).offset(y: size * 0.05)
                }
                .rotationEffect(.degrees(side * 14))
                .offset(x: side * size * 0.26, y: -size * 0.32)
            }
            Ellipse()
                .fill(RadialGradient(colors: [Color(hex: "#FFC07A"), fur], center: UnitPoint(x: 0.4, y: 0.3),
                                     startRadius: 2, endRadius: size * 0.7))
                .frame(width: size * 0.92, height: size * 0.8)
                .offset(y: size * 0.06)
            // Stripes
            ForEach([-0.1, 0.0, 0.1], id: \.self) { dx in
                Capsule().fill(Color(hex: "#D9822B"))
                    .frame(width: size * 0.04, height: size * 0.12)
                    .offset(x: size * dx, y: -size * 0.25)
            }
            // Whiskers
            ForEach([-1.0, 1.0], id: \.self) { side in
                VStack(spacing: size * 0.04) {
                    Capsule().frame(width: size * 0.16, height: max(1, size * 0.012))
                    Capsule().frame(width: size * 0.16, height: max(1, size * 0.012))
                }
                .foregroundStyle(Color(hex: "#7A3E12").opacity(0.6))
                .offset(x: side * size * 0.4, y: size * 0.18)
            }
        }
    }

    private var ghost: some View {
        ZStack {
            GhostShape()
                .fill(LinearGradient(colors: [.white, Color(hex: "#DDE3FF")], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.82, height: size * 0.92)
                .shadow(color: Color(hex: "#9DB2FF").opacity(0.6), radius: size * 0.08)
            shine(x: -size * 0.2, y: -size * 0.28)
        }
    }

    private var frog: some View {
        let green = Color(hex: "#6CCB5F")
        return ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                Circle().fill(green).frame(width: size * 0.34)
                    .offset(x: side * size * 0.24, y: -size * 0.26)
            }
            Ellipse()
                .fill(RadialGradient(colors: [Color(hex: "#9BE38C"), green], center: UnitPoint(x: 0.4, y: 0.3),
                                     startRadius: 2, endRadius: size * 0.7))
                .frame(width: size, height: size * 0.72)
                .offset(y: size * 0.1)
            Ellipse().fill(Color(hex: "#D7F5C8"))
                .frame(width: size * 0.5, height: size * 0.22)
                .offset(y: size * 0.32)
        }
    }

    private var bunny: some View {
        let fur = Color(hex: "#F7F2F5"), pink = Color(hex: "#FFB8CF")
        return ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                ZStack {
                    Capsule().fill(fur).frame(width: size * 0.2, height: size * 0.5)
                    Capsule().fill(pink).frame(width: size * 0.09, height: size * 0.36)
                }
                .rotationEffect(.degrees(side * 10))
                .offset(x: side * size * 0.14, y: -size * 0.3)
            }
            Circle()
                .fill(RadialGradient(colors: [.white, fur, Color(hex: "#E4DCE3")], center: UnitPoint(x: 0.4, y: 0.35),
                                     startRadius: 1, endRadius: size * 0.55))
                .frame(width: size * 0.8)
                .offset(y: size * 0.12)
        }
    }

    private var cloud: some View {
        let top = Color.white, bottom = Color(hex: "#CFE3FF")
        return ZStack {
            Group {
                Circle().frame(width: size * 0.5).offset(x: -size * 0.22, y: size * 0.06)
                Circle().frame(width: size * 0.62).offset(x: size * 0.04, y: -size * 0.08)
                Circle().frame(width: size * 0.46).offset(x: size * 0.27, y: size * 0.08)
                Capsule().frame(width: size * 0.9, height: size * 0.4).offset(y: size * 0.18)
            }
            .foregroundStyle(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            .shadow(color: Color(hex: "#7FB2FF").opacity(0.5), radius: size * 0.06)
        }
    }
}

// MARK: - Face

private struct BuddyFace: View {
    let kind: MascotKind
    let mood: BuddyMood
    let blink: Bool
    let size: CGFloat

    private var ink: Color {
        switch kind {
        case .tomato: return Color(hex: "#3B0F0B")
        case .cat: return Color(hex: "#4A2208")
        case .ghost: return Color(hex: "#2B2F5C")
        case .frog: return Color(hex: "#1F3B16")
        case .bunny: return Color(hex: "#3D2A33")
        case .cloud: return Color(hex: "#2C3E66")
        }
    }

    private var blush: Color {
        kind == .ghost || kind == .cloud ? Color(hex: "#FFB3D1") : Color(hex: "#FFB3C1")
    }

    var body: some View {
        ZStack {
            VStack(spacing: size * 0.06) {
                HStack(spacing: size * (kind == .frog ? 0.36 : 0.22)) {
                    eye
                    eye
                }
                .offset(y: kind == .frog ? -size * 0.33 : 0)
                mouth
            }
            HStack(spacing: size * 0.42) {
                Circle().fill(blush.opacity(0.7))
                Circle().fill(blush.opacity(0.7))
            }
            .frame(height: size * 0.11)
            .offset(y: size * 0.08)
        }
    }

    @ViewBuilder
    private var eye: some View {
        if mood == .relaxed {
            HappyEye()
                .stroke(ink, style: StrokeStyle(lineWidth: max(1.5, size * 0.03), lineCap: .round))
                .frame(width: size * 0.1, height: size * 0.05)
        } else {
            Capsule()
                .fill(ink)
                .frame(width: size * 0.075, height: blink ? size * 0.012 : size * (mood == .focused ? 0.09 : 0.1))
                .overlay(alignment: .topTrailing) {
                    if !blink {
                        Circle().fill(.white).frame(width: size * 0.025).offset(x: -size * 0.01, y: size * 0.015)
                    }
                }
        }
    }

    @ViewBuilder
    private var mouth: some View {
        if kind == .cat {
            CatMouth()
                .stroke(ink, style: StrokeStyle(lineWidth: max(1.5, size * 0.03), lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.16, height: size * 0.06)
        } else if kind == .ghost && mood == .focused {
            Ellipse().fill(ink).frame(width: size * 0.07, height: size * 0.09)
        } else {
            Smile(depth: mood == .focused ? 0.4 : 1.6)
                .stroke(ink, style: StrokeStyle(lineWidth: max(1.5, size * 0.03), lineCap: .round))
                .frame(width: size * 0.16, height: size * 0.07)
        }
    }
}

// MARK: - Shapes

private struct HappyEye: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height))
        return p
    }
}

private struct Smile: Shape {
    let depth: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.minY + rect.height * depth))
        return p
    }
}

/// The little "ω" cat mouth.
private struct CatMouth: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.width * 0.25, y: rect.maxY * 1.6))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.width * 0.75, y: rect.maxY * 1.6))
        return p
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Rounded top, wavy hem.
private struct GhostShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = rect.width / 2
        let hemY = rect.maxY - rect.height * 0.08
        p.move(to: CGPoint(x: rect.minX, y: hemY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: hemY))
        let waves = 4
        let w = rect.width / CGFloat(waves)
        for i in 0..<waves {
            let x0 = rect.maxX - CGFloat(i) * w
            p.addQuadCurve(to: CGPoint(x: x0 - w, y: hemY),
                           control: CGPoint(x: x0 - w / 2, y: i % 2 == 0 ? rect.maxY + rect.height * 0.04 : hemY - rect.height * 0.08))
        }
        p.closeSubpath()
        return p
    }
}

/// Picker used in Focus settings.
struct MascotPicker: View {
    @Default(.pomodoroMascot) private var selected

    var body: some View {
        HStack(spacing: 10) {
            ForEach(MascotKind.allCases) { kind in
                Button {
                    selected = kind
                } label: {
                    VStack(spacing: 4) {
                        FocusBuddy(kind: kind, mood: kind == selected ? .focused : .idle, size: 40)
                            .frame(width: 56, height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.black.opacity(0.85))
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(kind == selected ? Color.accentColor : .clear, lineWidth: 2.5)
                            }
                        Text(kind.displayName)
                            .font(.caption)
                            .foregroundStyle(kind == selected ? .primary : .secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
