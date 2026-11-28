import Foundation
import Network
import Observation
import SwiftData

/// Audio → transcript → written entry. The audio is already on disk before this runs,
/// so nothing is lost if a step fails; every step can be retried.
@MainActor
@Observable
final class EntryPipeline {
    /// Entries currently being transcribed or written ("Writing your page").
    private(set) var inFlight: Set<UUID> = []
    private(set) var isOnline = true

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var isDraining = false

    private var context: ModelContext { container.mainContext }

    init(container: ModelContainer) {
        self.container = container
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self else { return }
                let cameBack = online && !self.isOnline
                self.isOnline = online
                if cameBack { self.retryPending() }
            }
        }
        monitor.start(queue: DispatchQueue(label: "astral.network"))
    }

    func isWriting(_ entry: Entry) -> Bool { inFlight.contains(entry.id) }

    /// Run the remaining steps for one entry.
    func process(_ entry: Entry) async {
        guard !inFlight.contains(entry.id) else { return }
        inFlight.insert(entry.id)
        defer { inFlight.remove(entry.id) }

        entry.status = .pending
        entry.lastError = nil
        save()

        do {
            if (entry.rawTranscript ?? "").isEmpty {
                guard let url = entry.audioURL, FileManager.default.fileExists(atPath: url.path) else {
                    throw ServiceError.badResponse("the recording file is missing")
                }
                let transcript = try await TranscriptionServices.current.transcribe(audioURL: url)
                entry.rawTranscript = transcript
                save()
            }

            let transcript = entry.rawTranscript ?? ""
            guard !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                entry.status = .failed
                entry.lastError = "Nothing was heard in this recording. Record again?"
                save()
                return
            }

            let written = try await ClaudeClient().writeEntry(
                transcript: transcript,
                slot: entry.slot,
                existingThemes: allThemes(excluding: entry)
            )
            entry.text = written.entry.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.gist = written.gist
            entry.moodScore = min(5, max(1, written.moodScore))
            entry.moodWord = written.moodWord.lowercased()
            entry.themes = Array(
                written.themes
                    .map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .prefix(3)
            )
            entry.status = .done
            entry.lastError = nil
            entry.updatedAt = .now
        } catch let error as ServiceError where error.isTransient {
            // Offline or a temporary server problem: stay pending, retried when the network returns.
            entry.status = .pending
            entry.lastError = nil
        } catch {
            entry.status = .failed
            entry.lastError = error.localizedDescription
        }
        save()
    }

    /// Retry everything still pending (and, if asked, failed entries too: e.g. after keys are added).
    func retryPending(includeFailed: Bool = false) {
        guard !isDraining else { return }
        let pending = EntryStatus.pending.rawValue
        let failed = EntryStatus.failed.rawValue
        let descriptor = FetchDescriptor<Entry>(sortBy: [SortDescriptor(\.createdAt)])
        let entries = ((try? context.fetch(descriptor)) ?? []).filter {
            $0.audioFileName != nil && ($0.statusRaw == pending || (includeFailed && $0.statusRaw == failed))
        }
        guard !entries.isEmpty else { return }
        isDraining = true
        Task {
            for entry in entries { await process(entry) }
            isDraining = false
        }
    }

    /// Every theme used so far, most frequent first, for Claude to reuse.
    private func allThemes(excluding entry: Entry) -> [String] {
        let all = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        var counts: [String: Int] = [:]
        for e in all where e.id != entry.id {
            for t in e.themes { counts[t, default: 0] += 1 }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map(\.key)
    }

    private func save() {
        try? context.save()
    }
}
