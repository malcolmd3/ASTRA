import Foundation
import SwiftData

enum Slot: String, Codable, CaseIterable, Identifiable {
    case morning
    case evening

    var id: String { rawValue }

    var label: String { self == .morning ? "Morning" : "Evening" }
    var kind: String { self == .morning ? "Gratitude" : "Reflection" }
    var prompt: String {
        self == .morning ? "What are you grateful for this morning?" : "How was your day?"
    }
}

enum EntryStatus: String, Codable {
    /// Audio saved; transcription or writing not finished yet (offline, or not tried yet).
    case pending
    /// Written entry saved.
    case done
    /// A call failed in a way that won't fix itself (bad key, refusal). Tap to retry.
    case failed
}

@Model
final class Entry {
    @Attribute(.unique) var id: UUID
    /// Start of the calendar day the entry belongs to.
    var day: Date
    var slotRaw: String
    var createdAt: Date
    var updatedAt: Date
    /// File name inside Documents/Audio. Nil for entries typed by hand.
    var audioFileName: String?
    var rawTranscript: String?
    var text: String
    /// One line, used for 30-day and 3-month summaries.
    var gist: String?
    var moodScore: Int?
    var moodWord: String?
    var themes: [String]
    var statusRaw: String
    var lastError: String?

    init(day: Date, slot: Slot) {
        self.id = UUID()
        self.day = Calendar.current.startOfDay(for: day)
        self.slotRaw = slot.rawValue
        self.createdAt = .now
        self.updatedAt = .now
        self.text = ""
        self.themes = []
        self.statusRaw = EntryStatus.pending.rawValue
    }

    var slot: Slot {
        get { Slot(rawValue: slotRaw) ?? .morning }
        set { slotRaw = newValue.rawValue }
    }

    var status: EntryStatus {
        get { EntryStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }

    var audioURL: URL? {
        audioFileName.map { AudioFiles.directory.appendingPathComponent($0) }
    }

    var pageNumber: Int { DayMath.pageNumber(for: day) }

    var isWritten: Bool { status == .done && !text.isEmpty }
}

@Model
final class MeditationSession {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var plannedMinutes: Int
    var secondsCompleted: Int
    var sound: String

    init(startedAt: Date, plannedMinutes: Int, secondsCompleted: Int, sound: String) {
        self.id = UUID()
        self.startedAt = startedAt
        self.plannedMinutes = plannedMinutes
        self.secondsCompleted = secondsCompleted
        self.sound = sound
    }
}

enum SummaryRange: String, CaseIterable, Identifiable, Codable {
    case week
    case month
    case season

    var id: String { rawValue }
    var days: Int {
        switch self {
        case .week: 7
        case .month: 30
        case .season: 91
        }
    }
    var label: String {
        switch self {
        case .week: "7 days"
        case .month: "30 days"
        case .season: "3 months"
        }
    }
    var sentenceLabel: String {
        switch self {
        case .week: "The week in a sentence"
        case .month: "The month in a sentence"
        case .season: "Three months in a sentence"
        }
    }
}

/// Cached Claude summary for one range.
@Model
final class PeriodSummary {
    @Attribute(.unique) var rangeRaw: String
    var generatedAt: Date
    var text: String
    /// Fingerprint of the entries this summary covered (count + newest update).
    /// When it no longer matches, a new summary is requested.
    var signature: String
    var newestEntryCovered: Date?

    init(range: SummaryRange, text: String, signature: String, newestEntryCovered: Date?) {
        self.rangeRaw = range.rawValue
        self.generatedAt = .now
        self.text = text
        self.signature = signature
        self.newestEntryCovered = newestEntryCovered
    }
}

enum AudioFiles {
    static var directory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func newFileName() -> String { "\(UUID().uuidString).m4a" }
}
