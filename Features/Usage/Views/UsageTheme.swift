import AppKit
import SwiftUI

/// Paleta e escala tipográfica do painel (claro/escuro), conforme o protótipo visual.
enum UsageTheme {
    static let brandSpark = Color(light: 0xC2591B, dark: 0xF08847)
    static let tierOK = Color(light: 0x15803D, dark: 0x34D399)
    static let tierWarn = Color(light: 0xB45309, dark: 0xF59E0B)
    static let tierCritical = Color(light: 0xB91C1C, dark: 0xF87171)
    static let warnInk = Color(light: 0x92400E, dark: 0xFCD34D)
    static let accent = Color(light: 0x2B50C7, dark: 0x4F75FF)
    static let inkMuted = Color(light: 0x475569, dark: 0x94A3B8)
    static let inkSubtle = Color(light: 0x526075, dark: 0x8A99AD)
    static let track = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.isDark ? NSColor.white.withAlphaComponent(0.12) : NSColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 0.09)
    })
    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.isDark ? NSColor.white.withAlphaComponent(0.10) : NSColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 0.09)
    })

    static let metricFont = Font.system(size: 24, weight: .semibold)
    static let bodyFont = Font.system(size: 15)
    static let smallFont = Font.system(size: 13)

    /// Cor da barra conforme os limiares: < 70, 70..<90, ≥ 90.
    static func tier(for percentage: Int) -> Color {
        switch percentage {
        case ..<70: tierOK
        case 70 ..< 90: tierWarn
        default: tierCritical
        }
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(hex: appearance.isDark ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

private extension NSAppearance {
    var isDark: Bool {
        bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}
