import UIKit
import SwiftUI

struct MeditateView: View {
    @Environment(\.palette) private var palette
    @Environment(SoundscapePlayer.self) private var player

    @AppStorage("meditateSound") private var soundID = Soundscape.all[0].id
    @AppStorage("meditateMinutes") private var minutes = 10
    @State private var inSession = false

    private let lengths = [5, 10, 20, 30]
    private var sound: Soundscape { Soundscape.all.first { $0.id == soundID } ?? Soundscape.all[0] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(trailing: "Sit")
                TitleBlock(title: "Meditate", subtitle: "Headphones on. Nothing else to do.")

                HStack(spacing: 16) {
                    AccentCircleButton(systemImage: "play.fill", size: 72, label: "Begin session") {
                        player.start(sound, minutes: minutes)
                        inSession = true
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sound.name).font(.serifFixed(30)).foregroundStyle(palette.ink)
                        TagText("\(minutes) minutes")
                    }
                }
                .padding(.top, 24)

                TagText("Length").padding(.top, 24)
                UnderlineSwitch(options: lengths, selection: $minutes) { "\($0) min" }
                    .padding(.top, 4)

                TagText("Sound").padding(.top, 22)
                VStack(spacing: 0) {
                    ForEach(Array(Soundscape.all.enumerated()), id: \.element.id) { index, item in
                        soundRow(index: index, item: item)
                    }
                }
                .overlay(alignment: .bottom) { Rule() }
                .padding(.top, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $inSession) {
            SessionView(onClose: {
                player.reset()
                inSession = false
            })
            .environment(\.palette, palette)
        }
    }

    private func soundRow(index: Int, item: Soundscape) -> some View {
        let selected = item.id == soundID
        return Button {
            soundID = item.id
        } label: {
            HStack(spacing: 12) {
                Text(String(format: "%02d", index + 1))
                    .font(.system(size: 11))
                    .tracking(1.1)
                    .foregroundStyle(palette.secondary)
                    .frame(width: 20, alignment: .leading)
                Text(item.name)
                    .font(.serifFixed(23))
                    .foregroundStyle(palette.ink)
                Spacer()
                if selected {
                    Spark(size: 13, color: palette.accent)
                    Text("Selected").font(.system(size: 12, weight: .semibold)).foregroundStyle(palette.ink)
                }
            }
            .frame(height: 46)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Rule() }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// During a session the screen is almost empty: time remaining, pause and end.
struct SessionView: View {
    @Environment(\.palette) private var palette
    @Environment(SoundscapePlayer.self) private var player
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            if player.state == .finished {
                VStack(spacing: 18) {
                    Spark(size: 26, color: palette.accent)
                    Text("Done").font(.serifItalic(34)).foregroundStyle(palette.ink)
                    BlockButton(title: "Close", action: onClose).frame(width: 200)
                }
            } else {
                VStack(spacing: 10) {
                    Text(timeString(player.remaining))
                        .font(.serifFixed(72))
                        .monospacedDigit()
                        .foregroundStyle(palette.ink)
                    TagText(player.sound?.name ?? "")
                }
                .accessibilityElement(children: .combine)
                Spacer().frame(height: 60)
                HStack(spacing: 40) {
                    QuietButton(title: player.state == .paused ? "Resume" : "Pause") {
                        player.state == .paused ? player.resume() : player.pause()
                    }
                    QuietButton(title: "End", color: palette.secondary) { player.end() }
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .pageBackground()
        .persistentSystemOverlays(.hidden)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func timeString(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
