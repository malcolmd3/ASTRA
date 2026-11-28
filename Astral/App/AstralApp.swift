import SwiftData
import SwiftUI
import UserNotifications

@main
struct AstralApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private let container: ModelContainer
    @State private var settings = AppSettings()
    @State private var pipeline: EntryPipeline
    @State private var player = SoundscapePlayer()
    @State private var router = Router.shared

    init() {
        do {
            container = try ModelContainer(for: Entry.self, MeditationSession.self, PeriodSummary.self)
        } catch {
            fatalError("Could not open the journal store: \(error)")
        }
        _pipeline = State(initialValue: EntryPipeline(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(pipeline)
                .environment(player)
                .environment(router)
        }
        .modelContainer(container)
    }
}

enum AppTab: Hashable, CaseIterable {
    case checkins, home, meditate

    var title: String {
        switch self {
        case .checkins: "Check-ins"
        case .home: "Home"
        case .meditate: "Meditate"
        }
    }
}

/// App-wide navigation state, also driven by notification taps.
@MainActor
@Observable
final class Router {
    static let shared = Router()

    var tab: AppTab = .checkins
    /// Set when a reminder is tapped: open today's page with this slot's recorder ready.
    var pendingRecordSlot: Slot?
    /// Set when a reminder is tapped so the cover doesn't stand in the way.
    var skipCover = false
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        let raw = response.notification.request.content.userInfo[NotificationScheduler.slotKey] as? String
        await MainActor.run {
            Router.shared.tab = .checkins
            Router.shared.skipCover = true
            Router.shared.pendingRecordSlot = raw.flatMap(Slot.init(rawValue:))
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
