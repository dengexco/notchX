//
//  NotchXLogo.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import SwiftUI

enum NotchXBrand {
    static let navyTop = Color(red: 0x0B / 255, green: 0x1E / 255, blue: 0x3F / 255)
    static let navyBottom = Color(red: 0x0A / 255, green: 0x2E / 255, blue: 0x66 / 255)
    static let cyan = Color(red: 0x00 / 255, green: 0xD4 / 255, blue: 0xFF / 255)
    static let blue = Color(red: 0x1F / 255, green: 0x5B / 255, blue: 0xFF / 255)
    static let deepBlue = Color(red: 0x00 / 255, green: 0x3D / 255, blue: 0xF5 / 255)
    static let lightTop = Color.white
    static let lightBottom = Color(red: 0xB9 / 255, green: 0xCC / 255, blue: 0xFF / 255)

    static var xGradient: LinearGradient {
        LinearGradient(colors: [cyan, blue], startPoint: .topTrailing, endPoint: .bottomLeading)
    }
}

/// One piece of the mark, as a polygon in the 120 × 60 design box.
struct LogoPiece: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 120, sy = rect.height / 60
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: CGPoint(x: rect.minX + first.x * sx, y: rect.minY + first.y * sy))
        for point in points.dropFirst() {
            p.addLine(to: CGPoint(x: rect.minX + point.x * sx, y: rect.minY + point.y * sy))
        }
        p.closeSubpath()
        return p
    }

    // N: slanted stems and diagonal
    static let nLeft = LogoPiece(points: [.init(x: 0, y: 60), .init(x: 13, y: 60), .init(x: 25, y: 0), .init(x: 12, y: 0)])
    static let nDiagonal = LogoPiece(points: [.init(x: 12, y: 0), .init(x: 25, y: 0), .init(x: 47, y: 60), .init(x: 34, y: 60)])
    static let nRight = LogoPiece(points: [.init(x: 34, y: 60), .init(x: 47, y: 60), .init(x: 59, y: 0), .init(x: 46, y: 0)])
    // X: the long stroke (bottom-left → top-right)
    static let xRise = LogoPiece(points: [.init(x: 60, y: 60), .init(x: 75, y: 60), .init(x: 114, y: 0), .init(x: 99, y: 0)])
    // X: the second stroke, split around the crossing
    static let xTop = LogoPiece(points: [.init(x: 62, y: 0), .init(x: 77, y: 0), .init(x: 89.5, y: 21), .init(x: 74.5, y: 21)])
    static let xBottom = LogoPiece(points: [.init(x: 85, y: 39), .init(x: 100, y: 39), .init(x: 112, y: 60), .init(x: 97, y: 60)])
}

/// The notchX mark. `progress` (0…1) builds the pieces in one after another,
/// used by the launch animation; 1 shows the finished mark.
struct NotchXMark: View {
    var onDark = false
    var progress: Double = 1

    private func appear(_ index: Int, of count: Int = 6) -> Double {
        let start = Double(index) / Double(count + 2)
        let span = 3.0 / Double(count + 2)
        return min(1, max(0, (progress - start) / span))
    }

    private var nFill: LinearGradient {
        onDark
            ? LinearGradient(colors: [NotchXBrand.lightTop, NotchXBrand.lightBottom], startPoint: .top, endPoint: .bottom)
            : LinearGradient(colors: [NotchXBrand.navyTop, NotchXBrand.navyBottom], startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                piece(LogoPiece.nLeft, fill: nFill, index: 0, slide: CGSize(width: 0, height: h * 0.3))
                piece(LogoPiece.nDiagonal, fill: nFill, index: 1, slide: CGSize(width: -h * 0.2, height: -h * 0.2))
                piece(LogoPiece.nRight, fill: nFill, index: 2, slide: CGSize(width: 0, height: -h * 0.3))
                piece(LogoPiece.xTop, fill: LinearGradient(colors: onDark ? [NotchXBrand.blue, NotchXBrand.cyan.opacity(0.9)] : [NotchXBrand.navyBottom, NotchXBrand.blue],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                      index: 3, slide: CGSize(width: -h * 0.2, height: -h * 0.3))
                piece(LogoPiece.xRise, fill: NotchXBrand.xGradient, index: 4, slide: CGSize(width: -h * 0.4, height: h * 0.4))
                piece(LogoPiece.xBottom, fill: LinearGradient(colors: [NotchXBrand.blue, NotchXBrand.deepBlue], startPoint: .top, endPoint: .bottom),
                      index: 5, slide: CGSize(width: h * 0.25, height: h * 0.3))
            }
        }
        .aspectRatio(2, contentMode: .fit)
    }

    private func piece(_ shape: LogoPiece, fill: LinearGradient, index: Int, slide: CGSize) -> some View {
        let t = appear(index)
        let eased = 1 - pow(1 - t, 3)
        return shape
            .fill(fill)
            .opacity(t)
            .offset(x: slide.width * (1 - eased), y: slide.height * (1 - eased))
    }
}

/// "notch" + gradient "X".
struct NotchXWordmark: View {
    var onDark = false
    var size: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: "notch")
                .foregroundStyle(onDark ? Color.white : NotchXBrand.navyTop)
            Text(verbatim: "X")
                .foregroundStyle(NotchXBrand.xGradient)
        }
        .font(.system(size: size, weight: .semibold, design: .rounded))
        .kerning(size * 0.02)
    }
}

/// Mark and wordmark side by side, like the brand lockup.
struct NotchXLockup: View {
    var onDark = false
    var height: CGFloat = 44

    var body: some View {
        HStack(spacing: height * 0.45) {
            NotchXMark(onDark: onDark)
                .frame(height: height)
            NotchXWordmark(onDark: onDark, size: height * 0.72)
        }
    }
}
