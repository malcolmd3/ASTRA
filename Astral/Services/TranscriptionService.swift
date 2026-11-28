import Foundation

/// Speech-to-text. Swap the provider by adding another conforming type
/// and changing `TranscriptionServices.current`.
protocol TranscriptionService {
    func transcribe(audioURL: URL) async throws -> String
}

enum TranscriptionServices {
    static var current: TranscriptionService { WhisperTranscriptionService() }
}

/// OpenAI Whisper (`/v1/audio/transcriptions`), which accepts .m4a directly.
struct WhisperTranscriptionService: TranscriptionService {
    func transcribe(audioURL: URL) async throws -> String {
        guard let key = KeyStore.get(.transcription) else {
            throw ServiceError.missingKey("OpenAI (speech-to-text)")
        }
        let audio = try Data(contentsOf: audioURL)
        let boundary = "astral-\(UUID().uuidString)"

        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        field("model", Config.transcriptionModel)
        field("response_format", "json")
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(audioURL.lastPathComponent)\"\r\n")
        body.append("Content-Type: audio/mp4\r\n\r\n")
        body.append(audio)
        body.append("\r\n--\(boundary)--\r\n")

        var request = URLRequest(url: Config.transcriptionURL, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.upload(for: request, from: body)
        } catch {
            throw ServiceError.wrap(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ServiceError.http(service: "Speech-to-text", status: status, message: Self.errorMessage(data))
        }

        struct Result: Decodable { let text: String }
        guard let result = try? JSONDecoder().decode(Result.self, from: data) else {
            throw ServiceError.badResponse("transcription")
        }
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func errorMessage(_ data: Data) -> String {
        struct Envelope: Decodable { struct E: Decodable { let message: String? }; let error: E? }
        return (try? JSONDecoder().decode(Envelope.self, from: data))?.error?.message
            ?? String(data: data, encoding: .utf8)?.prefix(200).description
            ?? "unknown"
    }
}

extension Data {
    mutating func append(_ string: String) {
        append(Data(string.utf8))
    }
}
