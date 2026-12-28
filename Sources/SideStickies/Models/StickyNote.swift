import AppKit
import Foundation

enum NoteStyleID: String, Codable, CaseIterable, Identifiable {
    case classic
    // P1 extension slots
    case lined
    case gradient
    case binder
    case tape

    var id: String { rawValue }

    var displayName: String {
        displayName(in: .english)
    }

    func displayName(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.classic, .english): return "Classic Solid"
        case (.lined, .english): return "Lined Paper"
        case (.gradient, .english): return "Gradient"
        case (.binder, .english): return "Ring Binder"
        case (.tape, .english): return "Washi Tape"
        case (.classic, .chinese): return "经典纯色"
        case (.lined, .chinese): return "横线纸"
        case (.gradient, .chinese): return "渐变"
        case (.binder, .chinese): return "活页本"
        case (.tape, .chinese): return "纸胶带"
        }
    }
}

enum VisibilityScope: String, Codable, CaseIterable, Identifiable {
    case everywhere
    case currentSpace

    var id: String { rawValue }

    var label: String {
        label(in: .english)
    }

    func label(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.everywhere, .english): return "All Spaces"
        case (.currentSpace, .english): return "This Space"
        case (.everywhere, .chinese): return "所有桌面"
        case (.currentSpace, .chinese): return "此桌面"
        }
    }

    var iconName: String {
        switch self {
        case .everywhere: return "globe"
        case .currentSpace: return "macwindow"
        }
    }

    var toggled: VisibilityScope {
        self == .everywhere ? .currentSpace : .everywhere
    }
}

struct StickyNote: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var content: String
    var color: NoteColor
    var style: NoteStyleID
    var visibility: VisibilityScope
    /// Bound macOS Desktop Space ID when visibility == .currentSpace
    var boundSpaceID: UInt64?
    var fontName: String?
    var fontSize: Double?
    var sortOrder: Int
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "New Note",
        content: String = "",
        color: NoteColor = .yellow,
        style: NoteStyleID = .classic,
        visibility: VisibilityScope = .everywhere,
        boundSpaceID: UInt64? = nil,
        fontName: String? = nil,
        fontSize: Double? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.color = color
        self.style = style
        self.visibility = visibility
        self.boundSpaceID = boundSpaceID
        self.fontName = fontName
        self.fontSize = fontSize
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "New Note"
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        color = try c.decodeIfPresent(NoteColor.self, forKey: .color) ?? .yellow
        style = try c.decodeIfPresent(NoteStyleID.self, forKey: .style) ?? .classic
        visibility = try c.decodeIfPresent(VisibilityScope.self, forKey: .visibility) ?? .everywhere
        boundSpaceID = try c.decodeIfPresent(UInt64.self, forKey: .boundSpaceID)
        fontName = try c.decodeIfPresent(String.self, forKey: .fontName)
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize)
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    static func welcomeNote(language: AppLanguage = .english) -> StickyNote {
        let l10n = L10n(language)
        return StickyNote(
            title: l10n.welcomeTitle,
            content: l10n.welcomeContent,
            color: .yellow,
            style: .classic,
            visibility: .everywhere,
            sortOrder: 0
        )
    }

    private static let fullDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    var formattedEditedTime: String {
        Self.fullDateFormatter.string(from: updatedAt)
    }
}

struct AppSettings: Codable, Equatable {
    /// nil means macOS system font (SF Pro / PingFang SC fallback)
    var defaultFontName: String? = nil
    var defaultFontSize: Double = 14.5
    /// Vertical top anchor ratio on screen visibleFrame (0.05 ... 0.75, measured from top)
    var ribbonVerticalRatio: Double = 0.24
    /// Card background opacity (0.50 ... 1.0)
    var cardOpacity: Double = 1.0
    var ribbonsVisible: Bool = true
    var globalHotKeyEnabled: Bool = true
    var language: AppLanguage = .english

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        defaultFontName = try c.decodeIfPresent(String.self, forKey: .defaultFontName)
        defaultFontSize = try c.decodeIfPresent(Double.self, forKey: .defaultFontSize) ?? 14.5
        ribbonVerticalRatio = try c.decodeIfPresent(Double.self, forKey: .ribbonVerticalRatio) ?? 0.24
        cardOpacity = try c.decodeIfPresent(Double.self, forKey: .cardOpacity) ?? 1.0
        ribbonsVisible = try c.decodeIfPresent(Bool.self, forKey: .ribbonsVisible) ?? true
        globalHotKeyEnabled = try c.decodeIfPresent(Bool.self, forKey: .globalHotKeyEnabled) ?? true
        if let rawLanguage = try c.decodeIfPresent(String.self, forKey: .language),
           let parsedLanguage = AppLanguage(rawValue: rawLanguage) {
            language = parsedLanguage
        } else {
            language = .english
        }
    }
}

enum FontCatalog {
    static let systemDefaultID = "__SYSTEM_DEFAULT__"

    static func availableFamilies() -> [String] {
        let all = NSFontManager.shared.availableFontFamilies
        let preferred = [
            "PingFang SC",
            "Hiragino Sans GB",
            "Songti SC",
            "Kaiti SC",
            "SF Pro",
            "Helvetica Neue",
            "Avenir Next",
            "Georgia",
            "Menlo",
            "JetBrains Mono"
        ]
        var seen = Set<String>()
        var ordered: [String] = []
        for name in preferred where all.contains(name) {
            if seen.insert(name).inserted {
                ordered.append(name)
            }
        }
        for name in all.sorted() where seen.insert(name).inserted {
            ordered.append(name)
        }
        return ordered
    }

    static func resolvedNSFont(family: String?, size: Double, weight: NSFont.Weight = .regular) -> NSFont {
        let cgSize = CGFloat(max(10, min(32, size)))
        if let family, !family.isEmpty, family != systemDefaultID {
            let traits: NSFontTraitMask = weight.rawValue >= NSFont.Weight.semibold.rawValue ? .boldFontMask : []
            if let font = NSFontManager.shared.font(withFamily: family, traits: traits, weight: weight.rawValue >= NSFont.Weight.semibold.rawValue ? 9 : 5, size: cgSize) {
                return font
            }
            if let fallback = NSFont(name: family, size: cgSize) {
                return fallback
            }
        }
        return NSFont.systemFont(ofSize: cgSize, weight: weight)
    }
}
