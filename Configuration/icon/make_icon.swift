import AppKit

// Renders the notchX app icon at 1024x1024.
let size: CGFloat = 1024
let out = CommandLine.arguments[1]

func c(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Flip so y grows downward (easier to think about "top notch").
cg.translateBy(x: 0, y: size)
cg.scaleBy(x: 1, y: -1)

// macOS icon grid: 824pt body inset 100pt, continuous corners.
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

// Drop shadow
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: 14), blur: 28, color: c(0x000000, 0.45).cgColor)
c(0x15112A).setFill()
bodyPath.fill()
cg.restoreGState()

// Background gradient
cg.saveGState()
bodyPath.addClip()
let bg = NSGradient(colors: [c(0x2B2257), c(0x1A1536), c(0x0D0B18)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
bg.draw(in: body, angle: -90) // flipped: -90 goes top->bottom visually
// Soft lavender glow behind the X
let glow = NSGradient(colors: [c(0xB79CFF, 0.45), c(0xFF8AD8, 0.12), c(0xB79CFF, 0)], atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
glow.draw(fromCenter: CGPoint(x: 512, y: 540), radius: 0, toCenter: CGPoint(x: 512, y: 540), radius: 400, options: [])

// The notch: hangs from the top edge, rounded at the bottom.
let notchW: CGFloat = 400, notchH: CGFloat = 118
let notchRect = CGRect(x: 512 - notchW / 2, y: body.minY - 40, width: notchW, height: notchH + 40)
let notch = NSBezierPath(roundedRect: notchRect, xRadius: 58, yRadius: 58)
c(0x000000).setFill()
notch.fill()
// Tiny "live activity" dots inside the notch: tomato + check
c(0xFF6B5E).setFill()
NSBezierPath(ovalIn: CGRect(x: notchRect.minX + 46, y: body.minY + 34, width: 30, height: 30)).fill()
let check = NSBezierPath()
check.move(to: CGPoint(x: notchRect.maxX - 82, y: body.minY + 50))
check.line(to: CGPoint(x: notchRect.maxX - 70, y: body.minY + 62))
check.line(to: CGPoint(x: notchRect.maxX - 46, y: body.minY + 36))
check.lineWidth = 9
check.lineCapStyle = .round
check.lineJoinStyle = .round
c(0xB79CFF).setStroke()
check.stroke()
cg.restoreGState()

// The X: two rounded strokes with a gradient.
func xPath(inset: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let cx: CGFloat = 512, cy: CGFloat = 530, r: CGFloat = 150 - inset
    p.move(to: CGPoint(x: cx - r, y: cy - r)); p.addLine(to: CGPoint(x: cx + r, y: cy + r))
    p.move(to: CGPoint(x: cx + r, y: cy - r)); p.addLine(to: CGPoint(x: cx - r, y: cy + r))
    return p.copy(strokingWithWidth: 96, lineCap: .round, lineJoin: .round, miterLimit: 10)
}
cg.saveGState()
cg.setShadow(offset: .zero, blur: 40, color: c(0xC9A8FF, 0.8).cgColor)
cg.addPath(xPath(inset: 0)); cg.setFillColor(c(0xC9A8FF).cgColor); cg.fillPath()
cg.restoreGState()
cg.saveGState()
cg.addPath(xPath(inset: 0)); cg.clip()
let xg = NSGradient(colors: [c(0xF3EDFF), c(0xC9A8FF), c(0xFF8AD8)], atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
xg.draw(in: CGRect(x: 250, y: 260, width: 524, height: 540), angle: -60)
cg.restoreGState()

// Inner rim highlight
cg.saveGState()
let rim = NSBezierPath(roundedRect: body.insetBy(dx: 2, dy: 2), xRadius: 184, yRadius: 184)
rim.lineWidth = 3
c(0xFFFFFF, 0.10).setStroke()
rim.stroke()
cg.restoreGState()

// Small wordmark at the bottom.
cg.saveGState()
cg.translateBy(x: 0, y: size); cg.scaleBy(x: 1, y: -1) // unflip for text
let font = NSFont.systemFont(ofSize: 64, weight: .semibold)
let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 64) } ?? font
let para = NSMutableParagraphStyle(); para.alignment = .center
let text = NSAttributedString(string: "notchX", attributes: [
    .font: rounded, .foregroundColor: c(0xFFFFFF, 0.78), .paragraphStyle: para, .kern: 1.5,
])
text.draw(in: CGRect(x: 100, y: size - 900, width: 824, height: 80))
cg.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote", out)
