import SwiftData
import SwiftUI

/// Full page with a timer and a red stop button. Five-minute limit.
/// After stopping: "Writing your page" until the entry appears.
struct RecordingView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(EntryPipeline.self) private var pipeline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var entries: [Entry]

    let slot: Slot
    let day: Date

    @State private var recorder = AudioRecorder()
    @State private var phase: Phase = .starting
    @State private var errorMessage: String?

    enum Phase { case starting, recording, writing, waiting, failed }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TagText("\(slot.label) · \(slot.kind)")
                Spacer()
                if phase == .recording || phase == .starting {
                    Button("Cancel") {
                        recorder.discard()
                        dismiss()
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .frame(minHeight: 44)
                }
            }
            Rule(strong: true).padding(.top, 4)

            Text(slot.prompt)
                .font(.prompt)
                .foregroundStyle(palette.ink)
                .padding(.top, 28)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            content
                .frame(maxWidth: .infinity)

            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .pageBackground()
        .task { await begin() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .starting, .recording:
            VStack(spacing: 28) {
                Text(timeString(recorder.elapsed))
                    .font(.serifFixed(64))
                    .monospacedDigit()
                    .foregroundStyle(palette.ink)
                    .accessibilityLabel("Recording, \(Int(recorder.elapsed)) seconds")
                TagText("of \(timeString(Config.maxRecordingSeconds))")
                ZStack {
                    Circle()
                        .stroke(palette.accent.opacity(0.35), lineWidth: 1)
                        .frame(width: 72 + (reduceMotion ? 0 : 40 * recorder.level),
                               height: 72 + (reduceMotion ? 0 : 40 * recorder.level))
                        .animation(.easeOut(duration: 0.12), value: recorder.level)
                    AccentCircleButton(systemImage: "stop.fill", size: 72, label: "Stop recording") {
                        finish()
                    }
                }
                .frame(height: 120)
            }
        case .writing:
            VStack(spacing: 16) {
                Spark(size: 22, color: palette.accent)
                Text("Writing your page")
                    .font(.serifItalic(26))
                    .foregroundStyle(palette.ink)
                QuietButton(title: "Close", color: palette.secondary) { dismiss() }
            }
        case .waiting:
            VStack(spacing: 16) {
                Text("Waiting to write this page")
                    .font(.serifItalic(26))
                    .foregroundStyle(palette.ink)
                Text("Your recording is saved. It will be written when you're back online.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                BlockButton(title: "Back to today's page") { dismiss() }
                    .padding(.top, 12)
            }
        case .failed:
            VStack(spacing: 16) {
                Text(errorMessage ?? "Something went wrong.")
                    .font(.serif(19))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.center)
                BlockButton(title: "Back to today's page") { dismiss() }
                    .padding(.top, 12)
            }
        }
    }

    private func begin() async {
        recorder.onLimitReached = { finish() }
        do {
            try await recorder.start()
            phase = .recording
        } catch {
            errorMessage = error.localizedDescription
            phase = .failed
        }
    }

    private func finish() {
        guard phase == .recording else { return }
        guard let fileName = recorder.stop() else {
            errorMessage = "The recording couldn't be saved."
            phase = .failed
            return
        }

        // One entry per slot per day: recording again replaces the audio and rewrites the page.
        let entry: Entry
        if let existing = entries.first(where: { $0.day == day && $0.slot == slot }) {
            if let old = existing.audioURL { try? FileManager.default.removeItem(at: old) }
            entry = existing
        } else {
            entry = Entry(day: day, slot: slot)
            modelContext.insert(entry)
        }
        entry.audioFileName = fileName
        entry.rawTranscript = nil
        entry.status = .pending
        entry.lastError = nil
        entry.updatedAt = .now
        try? modelContext.save()

        NotificationScheduler.cancel(slot, on: day)

        phase = .writing
        Task {
            await pipeline.process(entry)
            switch entry.status {
            case .done: dismiss()
            case .pending: phase = .waiting
            case .failed:
                errorMessage = entry.lastError
                phase = .failed
            }
        }
    }

    private func timeString(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
