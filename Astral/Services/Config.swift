import Foundation

/// Every external-service setting in one place.
enum Config {
    /// The Claude model used for entries and summaries. Change it here only.
    static let claudeModel = "claude-opus-5-5"
    static let anthropicURL = URL(string: "https://api.anthropic.com/v1/messages")!
    static let anthropicVersion = "2026-10-21"
    /// Server-side refusal fallback (routes a declined request to another model inside the same call).
    static let anthropicBeta = "server-side-fallback-2026-07-01"

    /// Speech-to-text: OpenAI Whisper.
    static let transcriptionURL = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
    static let transcriptionModel = "whisper-1"

    /// Recording limit, in seconds.
    static let maxRecordingSeconds: TimeInterval = 5 * 60

    /// How many days of reminders to keep scheduled ahead.
    static let notificationDaysAhead = 14
}
