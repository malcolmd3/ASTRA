import Foundation
import UserNotifications

/// Two local notifications a day, scheduled individually for the next 14 days
/// and topped up whenever the app opens. No server.
enum NotificationScheduler {
    static let slotKey = "slot"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func identifier(_ slot: Slot, on day: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return "astral.\(slot.rawValue).\(f.string(from: day))"
    }

    /// Rebuild the schedule. `recorded` holds identifiers of slots that already have an entry.
    static func reschedule(settings: AppSettings, recorded: Set<String>) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix("astral.") })

        let now = Date.now
        let today = DayMath.today()
        for offset in 0..<Config.notificationDaysAhead {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: today) else { continue }
            for slot in Slot.allCases {
                let id = identifier(slot, on: day)
                let fire = DayMath.time(minutes: settings.reminderMinutes(for: slot), on: day)
                guard fire > now, !recorded.contains(id) else { continue }

                let content = UNMutableNotificationContent()
                content.title = "astral"
                content.body = slot.prompt
                content.sound = .default
                content.userInfo = [slotKey: slot.rawValue]

                let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }

    /// When a check-in is recorded, cancel that slot's notification for the day.
    static func cancel(_ slot: Slot, on day: Date) {
        let id = identifier(slot, on: day)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
