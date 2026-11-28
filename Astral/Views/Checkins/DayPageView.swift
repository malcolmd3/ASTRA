import SwiftData
import SwiftUI

/// One earlier day's full page.
struct DayPageView: View {
    @Environment(\.palette) private var palette
    @Query private var entries: [Entry]
    let day: Date

    @State private var editing: EditRequest?

    init(day: Date) {
        self.day = day
        _entries = Query(filter: #Predicate<Entry> { $0.day == day })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    BackButton()
                    Spacer()
                    TagText("Page \(DayMath.pageNumber(for: day))")
                }
                Rule(strong: true)
                TitleBlock(title: DayMath.weekday(day), subtitle: DayMath.longDate(day))

                ForEach(Slot.allCases) { slot in
                    VStack(alignment: .leading, spacing: 8) {
                        TagText("\(slot.label) · \(slot.kind)")
                        Text(slot.prompt)
                            .font(.prompt)
                            .fixedSize(horizontal: false, vertical: true)
                        if let entry = entries.first(where: { $0.slot == slot }) {
                            if entry.isWritten {
                                Button { editing = EditRequest(entry: entry) } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        EntryText(text: entry.text)
                                        if !entry.themes.isEmpty {
                                            Text(([entry.moodWord?.capitalized].compactMap { $0 } + entry.themes)
                                                .joined(separator: " · "))
                                                .font(.system(size: 12))
                                                .foregroundStyle(palette.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            } else {
                                StatusLine(title: "Waiting to write this page",
                                           detail: entry.lastError ?? "It will be written when you're back online.")
                            }
                        } else {
                            Text("Nothing written.")
                                .font(.serif(15))
                                .foregroundStyle(palette.secondary)
                                .padding(.vertical, 4)
                        }
                    }
                    .padding(.top, 26)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { request in
            if let entry = request.entry {
                EntryEditorView(slot: entry.slot, day: day, entry: entry, onRecordAgain: {})
                    .environment(\.palette, palette)
            }
        }
    }
}
