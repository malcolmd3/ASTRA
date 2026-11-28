import Foundation
import Observation

/// Reminder and night-hour settings, stored as minutes after midnight in UserDefaults.
/// API keys are not here: they live in the Keychain (see `KeyStore`).
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard

    var morningMinutes: Int { didSet { save("morningMinutes", morningMinutes) } }
    var eveningMinutes: Int { didSet { save("eveningMinutes", eveningMinutes) } }
    var nightStartMinutes: Int { didSet { save("nightStartMinutes", nightStartMinutes) } }
    var nightEndMinutes: Int { didSet { save("nightEndMinutes", nightEndMinutes) } }

    /// The last day the cover was opened (start of day, as a time interval).
    var lastCoverDay: Double { didSet { defaults.set(lastCoverDay, forKey: "lastCoverDay") } }
    var hasAskedForNotifications: Bool {
        didSet { defaults.set(hasAskedForNotifications, forKey: "hasAskedForNotifications") }
    }

    init() {
        func int(_ key: String, _ fallback: Int) -> Int {
            UserDefaults.standard.object(forKey: key) == nil ? fallback : UserDefaults.standard.integer(forKey: key)
        }
        morningMinutes = int("morningMinutes", 8 * 60)        // 8:00 AM
        eveningMinutes = int("eveningMinutes", 21 * 60)       // 9:00 PM
        nightStartMinutes = int("nightStartMinutes", 19 * 60) // 7:00 PM
        nightEndMinutes = int("nightEndMinutes", 6 * 60)      // 6:00 AM
        lastCoverDay = UserDefaults.standard.double(forKey: "lastCoverDay")
        hasAskedForNotifications = UserDefaults.standard.bool(forKey: "hasAskedForNotifications")
    }

    private func save(_ key: String, _ value: Int) { defaults.set(value, forKey: key) }

    /// Night if the clock is inside [nightStart, nightEnd), wrapping past midnight.
    func isNight(at date: Date = .now) -> Bool {
        let m = DayMath.minutesSinceMidnight(date)
        if nightStartMinutes == nightEndMinutes { return false }
        if nightStartMinutes < nightEndMinutes {
            return m >= nightStartMinutes && m < nightEndMinutes
        }
        return m >= nightStartMinutes || m < nightEndMinutes
    }

    func isUnlocked(_ slot: Slot, at date: Date = .now) -> Bool {
        switch slot {
        case .morning: true
        case .evening: DayMath.minutesSinceMidnight(date) >= eveningMinutes
        }
    }

    func reminderMinutes(for slot: Slot) -> Int {
        slot == .morning ? morningMinutes : eveningMinutes
    }

    var shouldShowCoverToday: Bool {
        lastCoverDay != DayMath.today().timeIntervalSinceReferenceDate
    }

    func markCoverOpened() {
        lastCoverDay = DayMath.today().timeIntervalSinceReferenceDate
    }
}
