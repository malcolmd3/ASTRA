import SwiftUI

/// The four-point spark. Drawn on a 56 x 56 grid and scaled to fit.
struct Spark: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 56
        let ox = rect.midX - 28 * s
        let oy = rect.midY - 28 * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }

        var p = Path()
        p.move(to: pt(28, 4))
        p.addCurve(to: pt(52, 28), control1: pt(30, 20), control2: pt(36, 26))
        p.addCurve(to: pt(28, 52), control1: pt(36, 30), control2: pt(30, 36))
        p.addCurve(to: pt(4, 28), control1: pt(26, 36), control2: pt(20, 30))
        p.addCurve(to: pt(28, 4), control1: pt(20, 26), control2: pt(26, 20))
        p.closeSubpath()
        return p
    }
}

/// Lowercase italic "astral" with a red spark at the top right.
/// Header: size 26. Cover: size 84.
struct Wordmark: View {
    @Environment(\.astral) private var theme
    var size: CGFloat = 26
    var color: Color? = nil

    var body: some View {
        HStack(alignment: .top, spacing: size * 0.06) {
            Text("astral")
                .font(AstralFont.serif(size, italic: true))
                .foregroundStyle(color ?? theme.ink)
            Spark()
                .fill(theme.accent)
                .frame(width: size * 0.3, height: size * 0.3)
                .padding(.top, size * 0.08)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("astral")
    }
}

/// Red circular button used for record (68 pt) and play (72 pt).
struct AccentCircleButton: View {
    @Environment(\.astral) private var theme
    let systemImage: String
    let label: String
    var diameter: CGFloat = AstralMetric.recordButton
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: diameter * 0.36, weight: .regular))
                .foregroundStyle(theme.onAccent)
                .frame(width: diameter, height: diameter)
                .background(theme.accent, in: Circle())
        }
        .accessibilityLabel(label)
    }
}

/// Mood for one day on Home. Score 1...5 maps to spark size 11...30 pt.
struct MoodSpark: View {
    @Environment(\.astral) private var theme
    let score: Int?
    var isToday = false

    var body: some View {
        Group {
            if let score {
                let size = 11 + CGFloat(max(1, min(5, score)) - 1) * (19.0 / 4.0)
                Spark().fill(isToday ? theme.accent : theme.ink).frame(width: size, height: size)
            } else {
                Circle().fill(theme.rule).frame(width: 6, height: 6)
            }
        }
        .frame(height: 30)
    }
}
