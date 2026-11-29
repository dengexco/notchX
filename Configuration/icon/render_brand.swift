import SwiftUI
import AppKit

struct IconView: View {
    var body: some View {
        ZStack {
            Color.clear
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.06, green: 0.09, blue: 0.2), Color(red: 0.02, green: 0.03, blue: 0.08)], startPoint: .top, endPoint: .bottom))
                .overlay(
                    RadialGradient(colors: [NotchXBrand.blue.opacity(0.35), .clear], center: .init(x: 0.62, y: 0.52), startRadius: 0, endRadius: 420)
                        .clipShape(RoundedRectangle(cornerRadius: 186, style: .continuous))
                )
                .overlay(RoundedRectangle(cornerRadius: 186, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 3))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.4), radius: 14, y: 10)
            // notch tab
            UnevenRoundedRectangle(bottomLeadingRadius: 54, bottomTrailingRadius: 54, style: .continuous)
                .fill(.black)
                .frame(width: 300, height: 74)
                .offset(y: -375)
            NotchXMark(onDark: true)
                .frame(width: 560)
                .shadow(color: NotchXBrand.cyan.opacity(0.35), radius: 30)
                .offset(y: -10)
            NotchXWordmark(onDark: true, size: 74)
                .offset(y: 320)
        }
        .frame(width: 1024, height: 1024)
    }
}

@MainActor func save<V: View>(_ v: V, _ name: String, scale: CGFloat = 1) {
    let r = ImageRenderer(content: v)
    r.scale = scale
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { print("fail", name); return }
    try! png.write(to: URL(fileURLWithPath: name))
    print("wrote", name)
}

@main struct Render { @MainActor static func main() {
    save(NotchXLockup(height: 120).padding(60).background(Color.white), "lockup_light.png")
    save(NotchXLockup(onDark: true, height: 120).padding(60).background(Color(red: 0.04, green: 0.05, blue: 0.1)), "lockup_dark.png")
    save(IconView(), "icon_1024.png")
}
}
