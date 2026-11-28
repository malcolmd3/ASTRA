import AVFoundation
import Observation

/// Records mono AAC (.m4a) into Documents/Audio, capped at five minutes.
@MainActor
@Observable
final class AudioRecorder: NSObject, AVAudioRecorderDelegate {
    private(set) var isRecording = false
    private(set) var elapsed: TimeInterval = 0
    /// 0…1, for a gentle level indicator.
    private(set) var level: Double = 0

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private(set) var fileName: String?
    @ObservationIgnored var onLimitReached: (() -> Void)?

    enum RecorderError: LocalizedError {
        case permissionDenied
        var errorDescription: String? {
            "astral needs the microphone. Turn it on in Settings › Privacy › Microphone."
        }
    }

    static func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start() async throws {
        guard await Self.requestPermission() else { throw RecorderError.permissionDenied }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)

        let name = AudioFiles.newFileName()
        let url = AudioFiles.directory.appendingPathComponent(name)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder.delegate = self
        recorder.isMeteringEnabled = true
        recorder.record(forDuration: Config.maxRecordingSeconds)

        self.recorder = recorder
        self.fileName = name
        self.elapsed = 0
        self.isRecording = true

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard let recorder, recorder.isRecording else { return }
        elapsed = recorder.currentTime
        recorder.updateMeters()
        let db = Double(recorder.averagePower(forChannel: 0)) // −160…0
        level = max(0, min(1, (db + 50) / 50))
    }

    /// Stops and returns the saved file name.
    @discardableResult
    func stop() -> String? {
        timer?.invalidate()
        timer = nil
        if let recorder {
            elapsed = recorder.currentTime > 0 ? recorder.currentTime : elapsed
            recorder.stop()
        }
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return fileName
    }

    /// Stops and deletes the file (recording cancelled).
    func discard() {
        let name = stop()
        if let name {
            try? FileManager.default.removeItem(at: AudioFiles.directory.appendingPathComponent(name))
        }
        fileName = nil
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            // Fires on its own when the five-minute limit is reached.
            if self.isRecording {
                self.timer?.invalidate()
                self.isRecording = false
                self.onLimitReached?()
            }
        }
    }
}
