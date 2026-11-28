import SwiftData
import SwiftUI

/// Today's page: morning and evening check-ins, then earlier pages.
struct CheckinsView: View {
    @Environment(\.palette) private var palette
    @Environment(Router.self) private var router
    @Query(sort: \Entry.createdAt, order: .reverse) private var entries: [Entry]

    @State private var recording: RecordingRequest?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = Calendar.current.startOfDay(for: context.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PageHeader(trailing: "Page \(DayMath.pageNumber(for: today))")
                    TitleBlock(title: DayMath.weekday(today), subtitle: DayMath.longDate(today))

                    ForEach(Slot.allCases) { slot in
                        SlotSection(
                            slot: slot,
                            day: today,
                            now: context.date,
                            entry: entry(on: today, slot: slot),
                            onRecord: { recording = RecordingRequest(slot: slot, day: today) }
                        )
                        .padding(.top, slot == .morning ? 24 : 26)
                    }

                    EarlierPages(entries: entries.filter { $0.day < today })
                        .padding(.top, 30)
                }
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: DayLink.self) { link in
            DayPageView(day: link.day)
        }
        .fullScreenCover(item: $recording) { request in
            RecordingView(slot: request.slot, day: request.day)
                .environment(\.palette, palette)
        }
        .onAppear(perform: consumePendingRecord)
        .onChange(of: router.pendingRecordSlot) { _, _ in consumePendingRecord() }
    }

    private func entry(on day: Date, slot: Slot) -> Entry? {
        entries.first { $0.day == day && $0.slot == slot }
    }

    /// A tapped reminder opens today's page with that slot's recording ready.
    private func consumePendingRecord() {
        guard let slot = router.pendingRecordSlot else { return }
        router.pendingRecordSlot = nil
        let today = DayMath.today()
        if entry(on: today, slot: slot) == nil {
            recording = RecordingRequest(slot: slot, day: today)
        }
    }
}

struct RecordingRequest: Identifiable {
    let id = UUID()
    let slot: Slot
    let day: Date
}

struct DayLink: Hashable {
    let day: Date
}

/// One check-in on the page: prompt, then ruled lines + record, or the written entry.
struct SlotSection: View {
    @Environment(\.palette) private var palette
    @Environment(AppSettings.self) private var settings
    @Environment(EntryPipeline.self) private var pipeline

    let slot: Slot
    let day: Date
    let now: Date
    let entry: Entry?
    let onRecord: () -> Void

    @State private var editing: EditRequest?

    private var isToday: Bool { day == Calendar.current.startOfDay(for: now) }
    private var unlocked: Bool { !isToday || settings.isUnlocked(slot, at: now) }

    var body: some View {
        Group {
            if let entry {
                written(entry)
            } else if unlocked {
                open
            } else {
                locked
            }
        }
        .sheet(item: $editing) { request in
            EntryEditorView(slot: slot, day: day, entry: request.entry, onRecordAgain: {
                editing = nil
                // Let the sheet finish dismissing before presenting the recorder.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { onRecord() }
            })
            .environment(\.palette, palette)
        }
    }

    private var header: some View {
        TagText("\(slot.label) · \(slot.kind)")
    }

    // Not yet recorded, and open.
    private var open: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Text(slot.prompt)
                .font(.prompt)
                .lineSpacing(5) // 24 pt on 29 pt lines
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .bottom, spacing: 16) {
                RuledLines(hint: "Tap and speak. astral writes it down.")
                AccentCircleButton(systemImage: "mic", size: 68,
                                   label: "Record this \(slot.label.lowercased())'s entry",
                                   action: onRecord)
            }
            QuietButton(title: "Type instead", color: palette.secondary) {
                editing = EditRequest(entry: nil)
            }
        }
    }

    // Evening before its time.
    private var locked: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                header
                Text(slot.prompt)
                    .font(.serifItalic(20))
                    .foregroundStyle(palette.secondary)
            }
            Spacer()
            Text("Opens at \(DayMath.clockString(minutes: settings.reminderMinutes(for: slot)))")
                .font(.system(size: 12))
                .foregroundStyle(palette.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func written(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Text(slot.prompt)
                .font(.prompt)
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if pipeline.isWriting(entry) {
                StatusLine(title: "Writing your page", detail: nil)
            } else {
                switch entry.status {
                case .done:
                    Button { editing = EditRequest(entry: entry) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            EntryText(text: entry.text)
                            if !entry.themes.isEmpty || entry.moodWord != nil {
                                Text(tagLine(entry))
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.secondary)
                            }
                        }
                        .padding(.top, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit or record again")
                case .pending:
                    StatusLine(title: "Waiting to write this page",
                               detail: "Your recording is saved. It will be written when you're back online.")
                    QuietButton(title: "Try now") { Task { await pipeline.process(entry) } }
                case .failed:
                    StatusLine(title: "This page wasn't written",
                               detail: entry.lastError ?? "Something went wrong.")
                    HStack(spacing: 20) {
                        if entry.audioFileName != nil {
                            QuietButton(title: "Try again") { Task { await pipeline.process(entry) } }
                        }
                        QuietButton(title: "Record again", action: onRecord)
                        QuietButton(title: "Type it", color: palette.secondary) {
                            editing = EditRequest(entry: entry)
                        }
                    }
                }
            }
        }
    }

    private func tagLine(_ entry: Entry) -> String {
        var parts: [String] = []
        if let mood = entry.moodWord { parts.append(mood.capitalized) }
        parts.append(contentsOf: entry.themes)
        return parts.joined(separator: " · ")
    }
}

struct EditRequest: Identifiable {
    let id = UUID()
    let entry: Entry?
}

struct StatusLine: View {
    @Environment(\.palette) private var palette
    let title: String
    let detail: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.serifItalic(19))
                .foregroundStyle(palette.ink)
            if let detail {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rule() }
    }
}

/// Earlier pages, newest first. Tapping one opens that day.
struct EarlierPages: View {
    @Environment(\.palette) private var palette
    let entries: [Entry]

    private var days: [Date] {
        Array(Set(entries.map(\.day))).sorted(by: >)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TagText("Earlier pages")
            if days.isEmpty {
                Text("Your earlier pages will appear here.")
                    .font(.serif(15))
                    .foregroundStyle(palette.secondary)
                    .padding(.vertical, 12)
            }
            VStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    NavigationLink(value: DayLink(day: day)) {
                        row(day)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
        }
    }

    private func row(_ day: Date) -> some View {
        let dayEntries = entries.filter { $0.day == day }
        // Show the latest written entry of the day.
        let shown = dayEntries.filter(\.isWritten).max { $0.slot == .morning && $1.slot == .evening }
            ?? dayEntries.first
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DayMath.dayOfMonth(day))
                    .font(.serifFixed(28))
                    .foregroundStyle(palette.ink)
                TagText(DayMath.shortWeekday(day))
            }
            .frame(width: 48, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(preview(shown))
                    .font(.serif(15))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let shown {
                    Text(entryMeta(shown, includePage: true))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .overlay(alignment: .top) { Rule() }
    }

    private func preview(_ entry: Entry?) -> String {
        guard let entry else { return "" }
        if !entry.isWritten { return "Waiting to write this page." }
        return entry.text
    }
}
