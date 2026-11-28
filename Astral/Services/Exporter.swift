import Foundation

/// Plain-text export of every entry: the safety net, since nothing is synced.
enum Exporter {
    static func text(for entries: [Entry]) -> String {
        let grouped = Dictionary(grouping: entries.filter { !$0.text.isEmpty }, by: \.day)
        var out = "astral\nExported \(Date.now.formatted(date: .long, time: .shortened))\n"
        for day in grouped.keys.sorted() {
            out += "\n\n\(DayMath.weekday(day)), \(DayMath.longDate(day)) · Page \(DayMath.pageNumber(for: day))\n"
            out += String(repeating: "—", count: 24) + "\n"
            for entry in (grouped[day] ?? []).sorted(by: { $0.slot == .morning && $1.slot == .evening }) {
                out += "\n\(entry.slot.label) · \(entry.slot.kind)\n"
                out += "\(entry.slot.prompt)\n\n"
                out += entry.text + "\n"
                var meta: [String] = []
                if let mood = entry.moodWord { meta.append("Mood: \(mood)\(entry.moodScore.map { " (\($0)/5)" } ?? "")") }
                if !entry.themes.isEmpty { meta.append("Themes: \(entry.themes.joined(separator: ", "))") }
                if !meta.isEmpty { out += meta.joined(separator: " · ") + "\n" }
            }
        }
        return out
    }

    /// Writes the export to a temporary file for the share sheet.
    static func file(for entries: [Entry]) throws -> URL {
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("astral-export-\(stamp).txt")
        try text(for: entries).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
