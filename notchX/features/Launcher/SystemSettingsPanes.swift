//
//  SystemSettingsPanes.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import SwiftUI

enum SystemSettingsPanes {
    struct Pane {
        let en: String
        let tr: String
        let id: String
        let symbol: String
        var keywords: [String] = []
    }

    static let all: [Pane] = [
        Pane(en: "Wi-Fi", tr: "Wi-Fi", id: "com.apple.wifi-settings-extension", symbol: "wifi", keywords: ["wifi", "kablosuz"]),
        Pane(en: "Bluetooth", tr: "Bluetooth", id: "com.apple.BluetoothSettings", symbol: "dot.radiowaves.left.and.right"),
        Pane(en: "Network", tr: "Ağ", id: "com.apple.Network-Settings.extension", symbol: "network", keywords: ["ethernet", "vpn"]),
        Pane(en: "Notifications", tr: "Bildirimler", id: "com.apple.Notifications-Settings.extension", symbol: "bell.badge"),
        Pane(en: "Sound", tr: "Ses", id: "com.apple.Sound-Settings.extension", symbol: "speaker.wave.2", keywords: ["volume", "output", "çıkış"]),
        Pane(en: "Focus", tr: "Odak", id: "com.apple.Focus-Settings.extension", symbol: "moon"),
        Pane(en: "Screen Time", tr: "Ekran Süresi", id: "com.apple.Screen-Time-Settings.extension", symbol: "hourglass"),
        Pane(en: "General", tr: "Genel", id: "com.apple.systempreferences.GeneralSettings", symbol: "gear"),
        Pane(en: "Appearance", tr: "Görünüm", id: "com.apple.Appearance-Settings.extension", symbol: "circle.lefthalf.filled", keywords: ["dark mode", "koyu mod"]),
        Pane(en: "Accessibility", tr: "Erişilebilirlik", id: "com.apple.Accessibility-Settings.extension", symbol: "accessibility"),
        Pane(en: "Control Center", tr: "Denetim Merkezi", id: "com.apple.ControlCenter-Settings.extension", symbol: "switch.2"),
        Pane(en: "Desktop & Dock", tr: "Masaüstü ve Dock", id: "com.apple.Desktop-Settings.extension", symbol: "dock.rectangle", keywords: ["dock", "stage manager", "sahne yöneticisi"]),
        Pane(en: "Displays", tr: "Ekranlar", id: "com.apple.Displays-Settings.extension", symbol: "display", keywords: ["resolution", "çözünürlük", "monitor"]),
        Pane(en: "Wallpaper", tr: "Duvar Kâğıdı", id: "com.apple.Wallpaper-Settings.extension", symbol: "photo", keywords: ["duvar kagidi"]),
        Pane(en: "Screen Saver", tr: "Ekran Koruyucu", id: "com.apple.ScreenSaver-Settings.extension", symbol: "sparkles.tv"),
        Pane(en: "Battery", tr: "Pil", id: "com.apple.Battery-Settings.extension", symbol: "battery.75"),
        Pane(en: "Lock Screen", tr: "Kilitli Ekran", id: "com.apple.Lock-Screen-Settings.extension", symbol: "lock"),
        Pane(en: "Touch ID & Password", tr: "Touch ID ve Parola", id: "com.apple.Touch-ID-Settings.extension", symbol: "touchid"),
        Pane(en: "Users & Groups", tr: "Kullanıcılar ve Gruplar", id: "com.apple.Users-Groups-Settings.extension", symbol: "person.2"),
        Pane(en: "Passwords", tr: "Parolalar", id: "com.apple.Passwords-Settings.extension", symbol: "key"),
        Pane(en: "Internet Accounts", tr: "İnternet Hesapları", id: "com.apple.Internet-Accounts-Settings.extension", symbol: "at"),
        Pane(en: "Keyboard", tr: "Klavye", id: "com.apple.Keyboard-Settings.extension", symbol: "keyboard"),
        Pane(en: "Trackpad", tr: "İzleme Dörtgeni", id: "com.apple.Trackpad-Settings.extension", symbol: "rectangle.and.hand.point.up.left"),
        Pane(en: "Mouse", tr: "Fare", id: "com.apple.Mouse-Settings.extension", symbol: "computermouse"),
        Pane(en: "Printers & Scanners", tr: "Yazıcılar ve Tarayıcılar", id: "com.apple.Print-Scanner-Settings.extension", symbol: "printer"),
        Pane(en: "Privacy & Security", tr: "Gizlilik ve Güvenlik", id: "com.apple.settings.PrivacySecurity.extension", symbol: "hand.raised"),
        Pane(en: "Software Update", tr: "Yazılım Güncelleme", id: "com.apple.Software-Update-Settings.extension", symbol: "arrow.down.circle", keywords: ["update", "güncelle"]),
        Pane(en: "Storage", tr: "Depolama", id: "com.apple.settings.Storage", symbol: "internaldrive"),
        Pane(en: "Date & Time", tr: "Tarih ve Saat", id: "com.apple.Date-Time-Settings.extension", symbol: "clock"),
        Pane(en: "Sharing", tr: "Paylaşma", id: "com.apple.Sharing-Settings.extension", symbol: "square.and.arrow.up"),
        Pane(en: "Time Machine", tr: "Time Machine", id: "com.apple.Time-Machine-Settings.extension", symbol: "clock.arrow.circlepath", keywords: ["backup", "yedek"]),
        Pane(en: "Language & Region", tr: "Dil ve Bölge", id: "com.apple.Localization-Settings.extension", symbol: "globe"),
        Pane(en: "Login Items", tr: "Giriş Öğeleri", id: "com.apple.LoginItems-Settings.extension", symbol: "person.crop.circle.badge.checkmark", keywords: ["startup", "başlangıç"]),
    ]

    private static var prefersTurkish: Bool {
        (Locale.preferredLanguages.first ?? "").hasPrefix("tr")
    }

    @MainActor
    static func results(for query: String) -> [LauncherItem] {
        guard query.count >= 2 else { return [] }
        return all.compactMap { pane in
            let names = [pane.en, pane.tr] + pane.keywords
            guard let score = names.compactMap({ FuzzyMatcher.score(query, in: $0) }).max(), score > 20 else { return nil }
            let title = prefersTurkish ? pane.tr : pane.en
            return LauncherItem(id: "settings:\(pane.id)", title: title, subtitle: String(localized: "System Settings"),
                                icon: .symbol(pane.symbol, .gray), section: .system, accessory: "Open", score: score * 0.85) {
                let url = URL(string: "x-apple.systempreferences:\(pane.id)") ?? URL(string: "x-apple.systempreferences:")!
                NSWorkspace.shared.open(url)
                return false
            }
        }
    }
}
