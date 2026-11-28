import SwiftUI

// MARK: - Colour

/// The six colour roles from the brief. Day and night are chosen by clock (see `NightClock`),
/// never by the phone's appearance setting.
struct Palette: Equatable {
    let page: Color
    let ink: Color
    let secondary: Color
    let rule: Color
    let accent: Color
    let onAccent: Color

    static let day = Palette(
        page: Color(hex: 0xF6F5F1),
        ink: Color(hex: 0x111111),
        secondary: Color(hex: 0x4A4A4A),
        rule: Color(hex: 0xD9D8D4),
        accent: Color(hex: 0xC8102E),
        onAccent: .white
    )

    static let night = Palette(
        page: Color(hex: 0x111111),
        ink: Color(hex: 0xF6F5F1),
        secondary: Color(hex: 0xB8B8B4),
        rule: Color(hex: 0x3A3A3A),
        accent: Color(hex: 0xC8102E),
        onAccent: .white
    )

    /// The cover is black at all hours.
    static let cover = night
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.day
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

// MARK: - Type

/// Times New Roman ships with iOS; these are its PostScript names.
enum Typeface {
    static let serif = "TimesNewRomanPSMT"
    static let serifItalic = "TimesNewRomanPS-ItalicMT"
}

extension Font {
    /// 58 pt page titles.
    static let pageTitle = Font.custom(Typeface.serif, fixedSize: 58)
    /// 24 pt italic prompts.
    static let prompt = Font.custom(Typeface.serifItalic, size: 24, relativeTo: .title2)
    /// 17 pt entry text and theme index. Scales with Dynamic Type.
    static let entry = Font.custom(Typeface.serif, size: 17, relativeTo: .body)
    static func serif(_ size: CGFloat) -> Font { .custom(Typeface.serif, size: size, relativeTo: .body) }
    static func serifFixed(_ size: CGFloat) -> Font { .custom(Typeface.serif, fixedSize: size) }
    static func serifItalic(_ size: CGFloat) -> Font { .custom(Typeface.serifItalic, size: size, relativeTo: .body) }
    /// 16 pt semibold system sans for buttons.
    static let button = Font.system(size: 16, weight: .semibold)
}

/// Small uppercase sans tag (11 pt, +14% tracking).
struct TagText: View {
    @Environment(\.palette) private var palette
    let text: String
    var color: Color? = nil
    var weight: Font.Weight = .regular

    init(_ text: String, color: Color? = nil, weight: Font.Weight = .regular) {
        self.text = text
        self.color = color
        self.weight = weight
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: weight))
            .tracking(11 * 0.14)
            .foregroundStyle(color ?? palette.secondary)
    }
}

/// Page title: 58 pt with −2.5% tracking.
struct PageTitle: View {
    @Environment(\.palette) private var palette
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.pageTitle)
            .tracking(-58 * 0.025)
            .foregroundStyle(palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// Hairline rule.
struct Rule: View {
    @Environment(\.palette) private var palette
    var strong = false
    var body: some View {
        Rectangle()
            .fill(strong ? palette.ink : palette.rule)
            .frame(height: 1)
    }
}
