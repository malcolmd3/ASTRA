import SwiftUI

// astral design tokens. Values mirror tokens/tokens.json.

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

struct AstralTheme: Equatable {
    let page: Color
    let ink: Color
    let secondary: Color
    let rule: Color
    let accent: Color
    let onAccent: Color

    static let day = AstralTheme(
        page: Color(hex: 0xF6F5F1), ink: Color(hex: 0x111111),
        secondary: Color(hex: 0x4A4A4A), rule: Color(hex: 0xD9D8D4),
        accent: Color(hex: 0xC8102E), onAccent: .white)

    static let night = AstralTheme(
        page: Color(hex: 0x111111), ink: Color(hex: 0xF6F5F1),
        secondary: Color(hex: 0xB8B8B4), rule: Color(hex: 0x3A3A3A),
        accent: Color(hex: 0xC8102E), onAccent: .white)

    /// The cover is black at all hours.
    static let cover = night

    /// Night colours by clock, not by system appearance.
    /// Defaults: 19:00 to 06:00. Read the real hours from Settings.
    static func current(at date: Date = .now, nightStartHour: Int = 19, nightEndHour: Int = 6,
                        calendar: Calendar = .current) -> AstralTheme {
        let hour = calendar.component(.hour, from: date)
        let isNight = nightStartHour > nightEndHour
            ? (hour >= nightStartHour || hour < nightEndHour)
            : (hour >= nightStartHour && hour < nightEndHour)
        return isNight ? .night : .day
    }
}

private struct AstralThemeKey: EnvironmentKey {
    static let defaultValue = AstralTheme.day
}

extension EnvironmentValues {
    var astral: AstralTheme {
        get { self[AstralThemeKey.self] }
        set { self[AstralThemeKey.self] = newValue }
    }
}

enum AstralFont {
    /// Times New Roman ships with iOS.
    static func serif(_ size: CGFloat, italic: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(italic ? "TimesNewRomanPS-ItalicMT" : "TimesNewRomanPSMT", size: size, relativeTo: style)
    }

    static let pageTitle = serif(58, relativeTo: .largeTitle)      // tracking -0.025 em
    static let prompt = serif(24, italic: true, relativeTo: .title2)
    static let promptLocked = serif(20, italic: true, relativeTo: .title3)
    static let summary = serif(21, italic: true, relativeTo: .title3)
    static let entry = serif(17, relativeTo: .body)                // line height 24
    static let stat = serif(40, relativeTo: .largeTitle)
    static let soundName = serif(23, relativeTo: .title3)
    static let nowPlaying = serif(30, relativeTo: .title)

    static let tag = Font.system(size: 11, weight: .regular)       // uppercase, tracking 0.14 em
    static let tagActive = Font.system(size: 11, weight: .semibold)
    static let meta = Font.system(size: 12)
    static let button = Font.system(size: 16, weight: .semibold)
}

enum AstralMetric {
    static let screenPaddingX: CGFloat = 24
    static let screenPaddingTop: CGFloat = 26
    static let sectionGap: CGFloat = 24
    static let ruledLineHeight: CGFloat = 32
    static let recordButton: CGFloat = 68
    static let playButton: CGFloat = 72
    static let tabBarHeight: CGFloat = 64
    static let buttonHeight: CGFloat = 56
    static let buttonRadius: CGFloat = 6
    static let soundRowHeight: CGFloat = 46
}

/// Small uppercase sans label used for tags, tab labels and section headers.
struct TagText: View {
    @Environment(\.astral) private var theme
    let text: String
    var active = false

    var body: some View {
        Text(text.uppercased())
            .font(active ? AstralFont.tagActive : AstralFont.tag)
            .tracking(11 * 0.14)
            .foregroundStyle(active ? theme.ink : theme.secondary)
    }
}
