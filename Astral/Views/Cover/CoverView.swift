import SwiftData
import SwiftUI

/// Shown on the first open of each day. Black at all hours.
struct CoverView: View {
    @Environment(\.palette) private var palette
    @Query private var entries: [Entry]
    let onOpen: () -> Void

    private var today: Date { DayMath.today() }
    private var streak: Int { DayMath.streak(entryDays: Set(entries.map(\.day))) }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 18) {
                Spacer()
                Wordmark(size: 84)
                Rectangle().fill(palette.ink).frame(width: 40, height: 1).padding(.vertical, 6)
                Text(DayMath.weekday(today))
                    .font(.custom(Typeface.serifItalic, fixedSize: 26))
                    .foregroundStyle(palette.ink)
                TagText(DayMath.longDate(today))
                Spacer()
            }
            BlockButton(title: "Open today's page", action: onOpen)
            TagText(footer)
                .padding(.top, 16)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 28)
        .padding(.bottom, 32)
        .overlay(
            RoundedRectangle(cornerRadius: 22).stroke(palette.rule, lineWidth: 1)
        )
        .padding(14)
        .background(palette.page.ignoresSafeArea())
    }

    private var footer: String {
        let page = "Page \(DayMath.pageNumber(for: today))"
        switch streak {
        case 0: return page
        case 1: return "\(page) · Day 1"
        default: return "\(page) · Day \(streak) in a row"
        }
    }
}
