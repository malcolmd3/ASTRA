import SwiftData
import SwiftUI

/// Looking back: stats, the period in a sentence, mood sparks and the theme index.
struct HomeView: View {
    @Environment(\.palette) private var palette
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Entry.createdAt) private var allEntries: [Entry]
    @Query private var sessions: [MeditationSession]
    @Query private var summaries: [PeriodSummary]

    @AppStorage("homeRange") private var rangeRaw = SummaryRange.week.rawValue
    @State private var summaryError: String?
    @State private var isSummarizing = false

    private var range: SummaryRange { SummaryRange(rawValue: rangeRaw) ?? .week }
    private var today: Date { DayMath.today() }
    private var start: Date { DayMath.rangeStart(range) }

    private var entries: [Entry] {
        allEntries.filter { $0.day >= start && $0.isWritten }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(trailing: "Pages \(DayMath.pageNumber(for: start))–\(DayMath.pageNumber(for: today))")
                TitleBlock(title: "Looking back", subtitle: "What keeps coming up")

                UnderlineSwitch(options: SummaryRange.allCases, selection: Binding(
                    get: { range }, set: { rangeRaw = $0.rawValue }
                ), label: \.label)
                .padding(.top, 10)

                stats.padding(.top, 14)

                TagText(range.sentenceLabel).padding(.top, 24)
                summaryText.padding(.top, 8)

                TagText("Mood · Larger spark, lighter day").padding(.top, 24)
                MoodSparks(range: range, entries: entries)
                    .padding(.top, 10)

                TagText("Themes").padding(.top, 24)
                ThemeIndex(entries: entries).padding(.top, 6)

                NavigationLink {
                    SettingsView()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "gearshape").font(.system(size: 12))
                        TagText("Settings", color: palette.ink)
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .padding(.top, 28)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(range.rawValue)|\(signature)") { await refreshSummary() }
    }

    // MARK: Stats

    private var stats: some View {
        let streak = DayMath.streak(entryDays: Set(allEntries.filter(\.isWritten).map(\.day)))
        let minutes = sessions.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.secondsCompleted } / 60
        return HStack(alignment: .top, spacing: 12) {
            stat("\(streak)", "Day streak")
            stat("\(entries.count)", "Entries")
            stat("\(minutes)", "Min sat")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.serifFixed(40)).foregroundStyle(palette.ink)
            TagText(label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Summary

    @ViewBuilder
    private var summaryText: some View {
        let cached = summaries.first { $0.rangeRaw == range.rawValue }
        if entries.isEmpty {
            placeholder("Nothing written in these days yet.")
        } else if let cached {
            Text(cached.text)
                .font(.serifItalic(21))
                .lineSpacing(6)
                .foregroundStyle(palette.ink)
                .opacity(cached.signature == signature ? 1 : 0.55)
                .fixedSize(horizontal: false, vertical: true)
        } else if isSummarizing {
            placeholder("Reading these pages…")
        } else if let summaryError {
            placeholder(summaryError)
        } else {
            placeholder("Reading these pages…")
        }
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.serifItalic(19))
            .foregroundStyle(palette.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Fingerprint of the entries in range: a new or edited entry changes it.
    private var signature: String {
        let newest = entries.map(\.updatedAt).max()?.timeIntervalSince1970 ?? 0
        return "\(entries.count)-\(Int(newest))-\(start.timeIntervalSince1970)"
    }

    private func refreshSummary() async {
        let range = range
        let signature = signature
        let cached = summaries.first { $0.rangeRaw == range.rawValue }
        guard !entries.isEmpty, cached?.signature != signature else { return }
        guard KeyStore.has(.anthropic) else {
            summaryError = "Add your Claude key in Settings to see this."
            return
        }

        isSummarizing = true
        defer { isSummarizing = false }
        let inputs = entries.map {
            ClaudeClient.SummaryInput(date: $0.day, slot: $0.slot, moodWord: $0.moodWord, moodScore: $0.moodScore,
                                      themes: $0.themes, text: $0.text, gist: $0.gist)
        }
        do {
            let text = try await ClaudeClient().summarize(range: range, entries: inputs)
            if let cached {
                cached.text = text
                cached.signature = signature
                cached.generatedAt = .now
                cached.newestEntryCovered = entries.map(\.createdAt).max()
            } else {
                modelContext.insert(PeriodSummary(range: range, text: text, signature: signature,
                                                  newestEntryCovered: entries.map(\.createdAt).max()))
            }
            try? modelContext.save()
            summaryError = nil
        } catch is CancellationError {
            return
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            summaryError = (error as? ServiceError)?.isTransient == true
                ? "This will be written when you're back online."
                : error.localizedDescription
        }
    }
}

// MARK: - Mood sparks

/// One spark per day, larger on lighter days. 7 days: a row. 30 days and 3 months: a calendar grid.
struct MoodSparks: View {
    @Environment(\.palette) private var palette
    let range: SummaryRange
    let entries: [Entry]

    private var moodByDay: [Date: Double] {
        var sums: [Date: (Int, Int)] = [:]
        for e in entries {
            guard let score = e.moodScore else { continue }
            let s = sums[e.day] ?? (0, 0)
            sums[e.day] = (s.0 + score, s.1 + 1)
        }
        return sums.mapValues { Double($0.0) / Double($0.1) }
    }

    var body: some View {
        let days = DayMath.days(in: range)
        let moods = moodByDay
        if range == .week {
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    let isToday = day == DayMath.today()
                    VStack(spacing: 6) {
                        mark(moods[day], isToday: isToday, minSize: 10, maxSize: 30, hasEntry: hasEntry(day))
                            .frame(height: 30)
                        Text(DayMath.weekdayInitial(day))
                            .font(.system(size: 11, weight: isToday ? .semibold : .regular))
                            .foregroundStyle(isToday ? palette.ink : palette.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilitySummary(days, moods))
        } else {
            calendar(days: days, moods: moods)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilitySummary(days, moods))
        }
    }

    private func hasEntry(_ day: Date) -> Bool { entries.contains { $0.day == day } }

    @ViewBuilder
    private func mark(_ mood: Double?, isToday: Bool, minSize: CGFloat, maxSize: CGFloat, hasEntry: Bool) -> some View {
        if let mood {
            let t = (mood - 1) / 4
            Spark(size: minSize + (maxSize - minSize) * t, color: isToday ? palette.accent : palette.ink)
        } else if hasEntry {
            Spark(size: minSize, color: isToday ? palette.accent : palette.secondary)
        } else {
            Circle().fill(palette.rule).frame(width: 6, height: 6)
        }
    }

    private func calendar(days: [Date], moods: [Date: Double]) -> some View {
        let cal = Calendar.current
        // Leading blanks so columns line up with weekdays.
        let firstWeekday = cal.component(.weekday, from: days.first ?? .now)
        let lead = (firstWeekday - cal.firstWeekday + 7) % 7
        let cells: [Date?] = Array(repeating: nil, count: lead) + days.map { Optional($0) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        let cellHeight: CGFloat = range == .month ? 34 : 22
        let maxSize: CGFloat = range == .month ? 22 : 15
        let headerDays = (0..<7).compactMap { cal.date(byAdding: .day, value: $0 - lead, to: days.first ?? .now) }

        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(headerDays, id: \.self) { d in
                Text(DayMath.weekdayInitial(d))
                    .font(.system(size: 10))
                    .foregroundStyle(palette.secondary)
                    .frame(height: 16)
            }
            ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                Group {
                    if let day {
                        mark(moods[day], isToday: day == DayMath.today(), minSize: 6, maxSize: maxSize,
                             hasEntry: hasEntry(day))
                    } else {
                        Color.clear
                    }
                }
                .frame(height: cellHeight)
            }
        }
    }

    private func accessibilitySummary(_ days: [Date], _ moods: [Date: Double]) -> String {
        let withMood = days.compactMap { d in moods[d].map { (d, $0) } }
        guard let lightest = withMood.max(by: { $0.1 < $1.1 }) else { return "No mood recorded in this period." }
        return "Mood by day. \(withMood.count) days recorded. Lightest on \(DayMath.weekday(lightest.0)), \(DayMath.longDate(lightest.0))."
    }
}

// MARK: - Theme index

/// Themes set like a book index, most frequent first, each with its page numbers.
struct ThemeIndex: View {
    @Environment(\.palette) private var palette
    let entries: [Entry]

    struct Item: Identifiable {
        let theme: String
        let entries: [Entry]
        var id: String { theme }
    }

    private var index: [Item] {
        var map: [String: [Entry]] = [:]
        for e in entries {
            for t in Set(e.themes) { map[t, default: []].append(e) }
        }
        return map
            .map { Item(theme: $0.key, entries: $0.value.sorted { $0.day < $1.day }) }
            .sorted { $0.entries.count == $1.entries.count ? $0.theme < $1.theme : $0.entries.count > $1.entries.count }
    }

    var body: some View {
        let index = index
        VStack(alignment: .leading, spacing: 0) {
            if index.isEmpty {
                Text("Themes appear as pages are written.")
                    .font(.serif(15))
                    .foregroundStyle(palette.secondary)
                    .padding(.vertical, 6)
            }
            ForEach(index) { item in
                NavigationLink {
                    ThemeEntriesView(theme: item.theme, entries: item.entries)
                } label: {
                    HStack(alignment: .lastTextBaseline, spacing: 8) {
                        Text(item.theme.prefix(1).uppercased() + item.theme.dropFirst())
                            .font(.entry)
                            .foregroundStyle(palette.ink)
                        DottedLeader()
                        Text(DayMath.pageList(item.entries.map(\.pageNumber)))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondary)
                    }
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct DottedLeader: View {
    @Environment(\.palette) private var palette
    var body: some View {
        Line()
            .stroke(palette.secondary, style: StrokeStyle(lineWidth: 1, dash: [1, 3]))
            .frame(height: 1)
            .offset(y: -4)
            .accessibilityHidden(true)
    }

    struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

/// Entries for one theme.
struct ThemeEntriesView: View {
    @Environment(\.palette) private var palette
    let theme: String
    let entries: [Entry]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    BackButton()
                    Spacer()
                    TagText(DayMath.pageList(entries.map(\.pageNumber)))
                }
                Rule(strong: true)
                TitleBlock(title: theme.prefix(1).uppercased() + theme.dropFirst(),
                           subtitle: "\(entries.count) \(entries.count == 1 ? "entry" : "entries")")

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries.reversed()) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            TagText("\(DayMath.weekday(entry.day)), \(DayMath.longDate(entry.day)) · p. \(entry.pageNumber)")
                            Text(entryMeta(entry))
                                .font(.system(size: 11))
                                .foregroundStyle(palette.secondary)
                            EntryText(text: entry.text)
                        }
                        .padding(.vertical, 14)
                        .overlay(alignment: .top) { Rule() }
                    }
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}
