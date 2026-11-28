import SwiftUI

/// The four-point spark, from the brief's path on a 56 × 56 grid:
/// M28 4 C30 20 36 26 52 28 C36 30 30 36 28 52 C26 36 20 30 4 28 C20 26 26 20 28 4z
struct SparkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 56
        let ox = rect.midX - 28 * s
        let oy = rect.midY - 28 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }

        var path = Path()
        path.move(to: p(28, 4))
        path.addCurve(to: p(52, 28), control1: p(30, 20), control2: p(36, 26))
        path.addCurve(to: p(28, 52), control1: p(36, 30), control2: p(30, 36))
        path.addCurve(to: p(4, 28), control1: p(26, 36), control2: p(20, 30))
        path.addCurve(to: p(28, 4), control1: p(20, 26), control2: p(26, 20))
        path.closeSubpath()
        return path
    }
}

struct Spark: View {
    var size: CGFloat
    var color: Color
    var body: some View {
        SparkShape()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Lowercase italic "astral" with the red spark at the top right of the final letter.
/// Design tokens: header 26 pt with a 9 pt spark, cover 84 pt with a 24 pt spark.
struct Wordmark: View {
    @Environment(\.palette) private var palette
    var size: CGFloat = 26
    var color: Color? = nil

    private var sparkSize: CGFloat {
        switch size {
        case 26: 9
        case 84: 24
        default: size * (size < 50 ? 0.35 : 0.29)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: size * 0.06) {
            Text("astral")
                .font(.custom(Typeface.serifItalic, fixedSize: size))
                .foregroundStyle(color ?? palette.ink)
            Spark(size: sparkSize, color: palette.accent)
                .padding(.top, size * 0.08)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("astral")
    }
}
