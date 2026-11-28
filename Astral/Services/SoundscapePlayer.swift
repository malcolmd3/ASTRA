import AVFoundation
import Observation

struct Soundscape: Identifiable, Hashable {
    let id: String      // file name without extension, in Resources/Sounds
    let name: String

    static let all: [Soundscape] = [
        Soundscape(id: "rain-on-glass", name: "Rain on glass"),
        Soundscape(id: "open-ocean", name: "Open ocean"),
        Soundscape(id: "night-field", name: "Night field"),
        Soundscape(id: "forest-morning", name: "Forest morning"),
        Soundscape(id: "fireside", name: "Fireside"),
        Soundscape(id: "low-drone", name: "Low drone"),
    ]

    /// Real loops (.m4a) take priority over the bundled placeholders (.wav).
    var url: URL? {
        Bundle.main.url(forResource: id, withExtension: "m4a")
            ?? Bundle.main.url(forResource: id, withExtension: "wav")
    }
}

/// Plays one looping soundscape for a set length: 3 s fade in, short crossfade at each loop join,
/// 10 s fade out at the end, then one soft bell. Keeps playing with the screen locked.
@MainActor
@Observable
final class SoundscapePlayer {
    enum State { case idle, playing, paused, finished }

    private(set) var state: State = .idle
    private(set) var remaining: TimeInterval = 0
    private(set) var sound: Soundscape?
    private(set) var plannedMinutes = 0

    /// Called once when a session ends (finished or ended early) with the seconds actually sat.
    @ObservationIgnored var onSessionEnded: ((_ startedAt: Date, _ planned: Int, _ seconds: Int, _ sound: Soundscape) -> Void)?

    @ObservationIgnored private var players: [AVAudioPlayer] = []
    @ObservationIgnored private var active = 0
    @ObservationIgnored private var bell: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var sat: TimeInterval = 0
    @ObservationIgnored private var startedAt = Date.now
    @ObservationIgnored private var fadingOut = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private let fadeIn: TimeInterval = 3
    private let fadeOut: TimeInterval = 10
    private let crossfade: TimeInterval = 2.5
    private let volume: Float = 0.9

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            // Headphones unplugged or Bluetooth disconnected.
            if reason == .oldDeviceUnavailable {
                Task { @MainActor in self?.pause() }
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            if type == .began {
                Task { @MainActor in self?.pause() }
            }
        })
    }

    func start(_ sound: Soundscape, minutes: Int) {
        stopPlayers()
        guard let url = sound.url else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            players = try (0..<2).map { _ in
                let p = try AVAudioPlayer(contentsOf: url)
                p.numberOfLoops = 0
                p.prepareToPlay()
                return p
            }
        } catch {
            return
        }

        if let bellURL = Bundle.main.url(forResource: "bell", withExtension: "wav") {
            bell = try? AVAudioPlayer(contentsOf: bellURL)
            bell?.prepareToPlay()
        }

        self.sound = sound
        plannedMinutes = minutes
        remaining = TimeInterval(minutes * 60)
        sat = 0
        startedAt = .now
        fadingOut = false
        active = 0

        let first = players[0]
        first.volume = 0
        first.currentTime = 0
        first.play()
        first.setVolume(volume, fadeDuration: fadeIn)

        state = .playing
        startTimer()
    }

    func pause() {
        guard state == .playing else { return }
        tick()
        players.forEach { $0.pause() }
        timer?.invalidate()
        timer = nil
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        let p = players[active]
        p.volume = 0
        p.play()
        p.setVolume(fadingOut ? 0 : volume, fadeDuration: fadingOut ? remaining : 1.5)
        state = .playing
        startTimer()
    }

    /// End early.
    func end() {
        guard state == .playing || state == .paused else { return }
        if state == .playing { tick() }
        finish(playBell: false)
    }

    func reset() {
        stopPlayers()
        state = .idle
        sound = nil
    }

    // MARK: Internals

    private func startTimer() {
        lastTick = .now
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard state == .playing else { return }
        let now = Date.now
        let delta = now.timeIntervalSince(lastTick ?? now)
        lastTick = now
        sat += delta
        remaining = max(0, TimeInterval(plannedMinutes * 60) - sat)

        // Final fade.
        if !fadingOut && remaining <= fadeOut {
            fadingOut = true
            players.forEach { $0.setVolume(0, fadeDuration: max(0.1, remaining)) }
        }

        // Crossfade into the other player just before the loop ends.
        let current = players[active]
        if current.duration > crossfade * 2, current.duration - current.currentTime <= crossfade {
            let nextIndex = 1 - active
            let next = players[nextIndex]
            next.currentTime = 0
            next.volume = 0
            next.play()
            next.setVolume(fadingOut ? 0 : volume, fadeDuration: crossfade)
            current.setVolume(0, fadeDuration: crossfade)
            active = nextIndex
        } else if !current.isPlaying {
            // Very short placeholder file: restart without a crossfade.
            current.currentTime = 0
            current.play()
        }

        if remaining <= 0 {
            finish(playBell: true)
        }
    }

    private func finish(playBell: Bool) {
        timer?.invalidate()
        timer = nil
        players.forEach { $0.stop() }
        if playBell { bell?.play() }
        state = .finished
        if let sound {
            onSessionEnded?(startedAt, plannedMinutes, Int(sat.rounded()), sound)
        }
    }

    private func stopPlayers() {
        timer?.invalidate()
        timer = nil
        players.forEach { $0.stop() }
        players = []
    }
}
