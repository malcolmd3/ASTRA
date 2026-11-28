import Foundation

enum DayMath {
    static var calendar: Calendar { .current }

    static func today() -> Date { calendar.startOfDay(for: .now) }

    /// Page number = day of the year.
    static func pageNumber(for date: Date) -> Int {
        calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }

    /// Consecutive days with at least one entry, ending today.
    /// If today has no entry yet, the streak still counts through yesterday.
    static func streak(entryDays: Set<Date>, today: Date = today()) -> Int {
        var day = today
        if !entryDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  entryDays.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while entryDays.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The days of a range, oldest first, ending today.
    static func days(in range: SummaryRange, today: Date = today()) -> [Date] {
        (0..<range.days).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    static func rangeStart(_ range: SummaryRange, today: Date = today()) -> Date {
        calendar.date(byAdding: .day, value: -(range.days - 1), to: today) ?? today
    }

    /// "326, 328–331" from a list of page numbers.
    static func pageList(_ pages: [Int]) -> String {
        let sorted = Array(Set(pages)).sorted()
        guard !sorted.isEmpty else { return "" }
        var parts: [String] = []
        var start = sorted[0]
        var end = sorted[0]
        for page in sorted.dropFirst() {
            if page == end + 1 {
                end = page
            } else {
                parts.append(start == end ? "\(start)" : "\(start)–\(end)")
                start = page
                end = page
            }
        }
        parts.append(start == end ? "\(start)" : "\(start)–\(end)")
        let prefix = sorted.count == 1 ? "p." : "pp."
        return "\(prefix) " + parts.joined(separator: ", ")
    }

    static func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide))
    }

    static func shortWeekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated))
    }

    static func weekdayInitial(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.narrow))
    }

    /// "28 November 2026"
    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year())
    }

    static func dayOfMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day())
    }

    /// Minutes after midnight → Date today.
    static func time(minutes: Int, on day: Date = today()) -> Date {
        calendar.date(byAdding: .minute, value: minutes, to: calendar.startOfDay(for: day)) ?? day
    }

    static func minutesSinceMidnight(_ date: Date) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// "9:00 PM"
    static func clockString(minutes: Int) -> String {
        time(minutes: minutes).formatted(date: .omitted, time: .shortened)
    }
}
