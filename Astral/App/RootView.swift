import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(EntryPipeline.self) private var pipeline
    @Environment(SoundscapePlayer.self) private var player
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showCover = true

    var body: some View {
        // Re-evaluated every minute so the night palette switches by clock.
        TimelineView(.everyMinute) { context in
            let palette = settings.isNight(at: context.date) ? Palette.night : Palette.day
            ZStack {
                if showCover {
                    CoverView(onOpen: openToday)
                        .environment(\.palette, .cover)
                        .transition(.opacity)
                        .zIndex(1)
                } else {
                    MainTabsView()
                        .environment(\.palette, palette)
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(showCover || palette == .night ? .dark : .light)
        }
        .onAppear {
            showCover = settings.shouldShowCoverToday && !router.skipCover
            player.onSessionEnded = { startedAt, planned, seconds, sound in
                guard seconds > 0 else { return }
                modelContext.insert(MeditationSession(startedAt: startedAt, plannedMinutes: planned,
                                                      secondsCompleted: seconds, sound: sound.name))
                try? modelContext.save()
            }
            refreshOnOpen()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // First open of a new day shows the cover again.
            if settings.shouldShowCoverToday && !router.skipCover { showCover = true }
            refreshOnOpen()
        }
        .onChange(of: router.skipCover) { _, skip in
            if skip {
                settings.markCoverOpened()
                showCover = false
                router.skipCover = false
            }
        }
    }

    private func openToday() {
        settings.markCoverOpened()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            showCover = false
        }
        // Ask for notification permission after the first cover, not at launch.
        if !settings.hasAskedForNotifications {
            settings.hasAskedForNotifications = true
            Task {
                _ = await NotificationScheduler.requestPermission()
                await rescheduleNotifications()
            }
        }
    }

    private func refreshOnOpen() {
        pipeline.retryPending()
        Task { await rescheduleNotifications() }
    }

    private func rescheduleNotifications() async {
        let entries = (try? modelContext.fetch(FetchDescriptor<Entry>())) ?? []
        let recorded = Set(entries.map { NotificationScheduler.identifier($0.slot, on: $0.day) })
        await NotificationScheduler.reschedule(settings: settings, recorded: recorded)
    }
}

struct MainTabsView: View {
    @Environment(Router.self) private var router
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch router.tab {
                case .checkins: NavigationStack { CheckinsView() }
                case .home: NavigationStack { HomeView() }
                case .meditate: NavigationStack { MeditateView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            TabBar()
        }
        .pageBackground()
    }
}

/// Three tabs. The active one carries a small red spark before its label.
struct TabBar: View {
    @Environment(Router.self) private var router
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            Rule(strong: true)
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    let title = tab.title
                    let active = router.tab == tab
                    Button {
                        router.tab = tab
                    } label: {
                        HStack(spacing: 6) {
                            if active { Spark(size: 11, color: palette.accent) }
                            TagText(title, color: active ? palette.ink : palette.secondary,
                                    weight: active ? .semibold : .regular)
                        }
                        .frame(maxWidth: .infinity, minHeight: 63) // 64 pt bar including the rule
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .background(palette.page)
    }
}
