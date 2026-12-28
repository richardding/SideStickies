import AppKit
import SwiftUI

enum NoteColor: String, Codable, CaseIterable, Identifiable {
    case yellow
    case white
    case mint
    case sky
    case blush
    case lavender
    case peach

    var id: String { rawValue }

    var displayName: String {
        displayName(in: .english)
    }

    func displayName(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.yellow, .english): return "Warm Yellow"
        case (.white, .english): return "Paper White"
        case (.mint, .english): return "Mint"
        case (.sky, .english): return "Sky Blue"
        case (.blush, .english): return "Blush"
        case (.lavender, .english): return "Lavender"
        case (.peach, .english): return "Peach"
        case (.yellow, .chinese): return "暖黄"
        case (.white, .chinese): return "纸白"
        case (.mint, .chinese): return "薄荷"
        case (.sky, .chinese): return "天蓝"
        case (.blush, .chinese): return "樱粉"
        case (.lavender, .chinese): return "淡紫"
        case (.peach, .chinese): return "杏桃"
        }
    }

    var cardHex: UInt32 {
        switch self {
        case .yellow: return 0xFFE885
        case .white: return 0xF5F6F8
        case .mint: return 0xD3F5DC
        case .sky: return 0xD4ECFF
        case .blush: return 0xFFE0EA
        case .lavender: return 0xE6DFFF
        case .peach: return 0xFFE2C8
        }
    }

    var ribbonHex: UInt32 {
        switch self {
        case .yellow: return 0xF2CA3C
        case .white: return 0xECEEF2
        case .mint: return 0x89D9A3
        case .sky: return 0x7EC0F5
        case .blush: return 0xF49EB9
        case .lavender: return 0xB5A3F2
        case .peach: return 0xF4A86B
        }
    }

    var dotStrokeHex: UInt32 {
        switch self {
        case .yellow: return 0xC49F1C
        case .white: return 0xAEB4BF
        case .mint: return 0x4EA96D
        case .sky: return 0x4B93CC
        case .blush: return 0xC96C8B
        case .lavender: return 0x7E6BC9
        case .peach: return 0xC97A3D
        }
    }

    var cardBackground: Color { Color(hex: cardHex) }
    var ribbonBackground: Color { Color(hex: ribbonHex) }
    var dotStroke: Color { Color(hex: dotStrokeHex) }

    var ribbonNSColor: NSColor {
        NSColor(hex: ribbonHex)
    }

    var dotStrokeNSColor: NSColor {
        NSColor(hex: dotStrokeHex)
    }

    var primaryTextNSColor: NSColor {
        NSColor(srgbRed: 0.14, green: 0.13, blue: 0.11, alpha: 0.94)
    }

    var primaryTextColor: Color {
        Color(nsColor: primaryTextNSColor)
    }

    var secondaryTextColor: Color {
        Color(red: 0.25, green: 0.23, blue: 0.18).opacity(0.62)
    }

    var checkedTextNSColor: NSColor {
        NSColor(srgbRed: 0.25, green: 0.23, blue: 0.18, alpha: 0.50)
    }

    var dividerColor: Color {
        Color.black.opacity(0.09)
    }

    var pillBackground: Color {
        Color.black.opacity(0.07)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: alpha)
    }
}
