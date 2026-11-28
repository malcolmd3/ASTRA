import Foundation

/// Calls the Anthropic Messages API directly (personal build; an App Store build
/// would need a small server in between so the key isn't on the phone).
/// Claude does not take audio, so it only ever sees the transcript.
struct ClaudeClient {
    struct WrittenEntry: Decodable {
        let entry: String
        let gist: String
        let moodScore: Int
        let moodWord: String
        let themes: [String]

        enum CodingKeys: String, CodingKey {
            case entry, gist, themes
            case moodScore = "mood_score"
            case moodWord = "mood_word"
        }
    }

    // MARK: Entry

    func writeEntry(transcript: String, slot: Slot, existingThemes: [String]) async throws -> WrittenEntry {
        let system = """
        You turn a short spoken journal check-in into a written journal entry for one person, Malcolm.

        Rules for the entry:
        - First person, in his own words and rhythm.
        - Remove filler, false starts and repetition. Add nothing he did not say.
        - No advice, no interpretation, no closing moral.
        - Length follows the recording: a 30-second note is a few sentences.
        - Plain prose paragraphs. No headings, no lists, no quotation marks around the whole entry.

        Also return:
        - gist: one short line (under 15 words) saying what the entry is about, plain and observational.
        - mood_score: 1 (very heavy day) to 5 (very light day), judged from what he said.
        - mood_word: one lowercase word for the mood, such as calm, tired, grateful, restless.
        - themes: one to three short lowercase noun phrases, such as "rest" or "time outside". \
        Reuse a theme from the existing list whenever one fits; only add a new one when none does.
        """

        let themeList = existingThemes.isEmpty ? "(none yet)" : existingThemes.joined(separator: ", ")
        let user = """
        Slot: \(slot.label.lowercased()) (\(slot.kind.lowercased()))
        Prompt shown: \(slot.prompt)
        Existing themes: \(themeList)

        Transcript:
        \(transcript)
        """

        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "entry": ["type": "string"],
                "gist": ["type": "string"],
                "mood_score": ["type": "integer", "enum": [1, 2, 3, 4, 5]],
                "mood_word": ["type": "string"],
                "themes": ["type": "array", "items": ["type": "string"]],
            ],
            "required": ["entry", "gist", "mood_score", "mood_word", "themes"],
            "additionalProperties": false,
        ]

        let text = try await send(system: system, user: user, schema: schema, effort: "low")
        guard let data = text.data(using: .utf8),
              let result = try? JSONDecoder().decode(WrittenEntry.self, from: data) else {
            throw ServiceError.badResponse("entry JSON")
        }
        return result
    }

    // MARK: Period summary

    struct SummaryInput {
        let date: Date
        let slot: Slot
        let moodWord: String?
        let moodScore: Int?
        let themes: [String]
        let text: String
        let gist: String?
    }

    func summarize(range: SummaryRange, entries: [SummaryInput]) async throws -> String {
        let system = """
        You read one person's journal entries for a period and describe the period in one or two sentences.
        Tone: observational and plain. Say what came up and when (for example, mornings versus evenings, \
        or the start versus the end of the period). Never diagnostic, never advice, no encouragement, \
        no second person. Write it as a quiet observation, like a line in a printed journal.
        """

        let lines: [String] = entries.map { e in
            let date = e.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
            let mood = [e.moodWord, e.moodScore.map { "\($0)/5" }].compactMap { $0 }.joined(separator: " ")
            let themes = e.themes.joined(separator: ", ")
            if range == .week {
                return "\(date), \(e.slot.label.lowercased()) · mood \(mood) · themes: \(themes)\n\(e.text)"
            } else {
                return "\(date), \(e.slot.label.lowercased()) · mood \(mood) · themes: \(themes) · \(e.gist ?? String(e.text.prefix(100)))"
            }
        }

        let user = """
        Period: the last \(range.label).
        Entries, oldest first:

        \(lines.joined(separator: range == .week ? "\n\n" : "\n"))
        """

        let schema: [String: Any] = [
            "type": "object",
            "properties": ["summary": ["type": "string"]],
            "required": ["summary"],
            "additionalProperties": false,
        ]

        let text = try await send(system: system, user: user, schema: schema, effort: "low")
        struct Result: Decodable { let summary: String }
        guard let data = text.data(using: .utf8),
              let result = try? JSONDecoder().decode(Result.self, from: data) else {
            throw ServiceError.badResponse("summary JSON")
        }
        return result.summary.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Transport

    /// Sends one Messages request with structured JSON output and returns the text of the reply.
    private func send(system: String, user: String, schema: [String: Any], effort: String) async throws -> String {
        guard let key = KeyStore.get(.anthropic) else { throw ServiceError.missingKey("Claude (Anthropic)") }

        let body: [String: Any] = [
            "model": Config.claudeModel,
            "max_tokens": 8000,
            "system": system,
            "messages": [["role": "user", "content": user]],
            "output_config": [
                "effort": effort,
                "format": ["type": "json_schema", "schema": schema],
            ],
            // If a safety classifier declines, the API re-runs the request on a fallback model.
            "fallbacks": "default",
        ]

        var request = URLRequest(url: Config.anthropicURL, timeoutInterval: 180)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue(Config.anthropicVersion, forHTTPHeaderField: "anthropic-version")
        request.setValue(Config.anthropicBeta, forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw ServiceError.wrap(error)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        guard (200..<300).contains(status) else {
            let message = ((json?["error"] as? [String: Any])?["message"] as? String) ?? "unknown"
            throw ServiceError.http(service: "Claude", status: status, message: message)
        }
        guard let json else { throw ServiceError.badResponse("not JSON") }

        let stopReason = json["stop_reason"] as? String
        if stopReason == "refusal" { throw ServiceError.refused }
        if stopReason == "max_tokens" { throw ServiceError.badResponse("reply was cut off") }

        // Content may include thinking and fallback blocks; only text blocks carry the JSON.
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
        guard !text.isEmpty else { throw ServiceError.badResponse("empty reply") }
        return text
    }
}
