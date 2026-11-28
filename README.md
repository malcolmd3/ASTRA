# astral

A personal iPhone journal. Speak a short check-in each morning and evening, it becomes a written page, and Home shows what keeps coming up over weeks and months. A second mode plays a soundscape for sitting quietly.

Version 1: native SwiftUI, iOS 17+, one person, installed through TestFlight. Everything is stored on the phone (SwiftData). No accounts, no sync, no server.

## Build it

You need a Mac with Xcode 16 or later. The Xcode project is committed, so just open it:

```bash
open Astral.xcodeproj
```

The project uses folder-synced groups: any file added under `Astral/` joins the app target automatically. (`project.yml` is kept for anyone who prefers XcodeGen, but it is no longer needed.)

In Xcode:

1. Select the **Astral** target › Signing & Capabilities, pick your team, and change the bundle ID from `com.example.astral` to your own.
2. Run on your iPhone (the microphone and notifications need a real device to test properly).
3. In the app: Home › Settings › Keys. Paste an **Anthropic** API key and an **OpenAI** API key (for Whisper speech-to-text).

For TestFlight: Product › Archive, then Distribute App › TestFlight Internal Only.

## How it works

| Step | Where |
|---|---|
| Record mono AAC (.m4a, 5 min max) to Documents/Audio | `Services/AudioRecorder.swift` |
| Transcribe with OpenAI Whisper, behind a `TranscriptionService` protocol | `Services/TranscriptionService.swift` |
| Claude writes the entry and returns JSON: entry, gist, mood 1–5, mood word, 1–3 themes | `Services/ClaudeClient.swift` |
| Offline or a temporary failure leaves the entry *pending*; retried when the network returns or the app opens | `Services/EntryPipeline.swift` |
| Period summary for 7 days / 30 days / 3 months, cached until an entry in range changes | `Views/Home/HomeView.swift` |
| Two local reminders a day, scheduled 14 days ahead, topped up on open, cancelled once a slot is recorded | `Services/NotificationScheduler.swift` |
| Looping soundscape: 3 s fade in, crossfaded loop joins, 10 s fade out, bell; background audio; pauses on headphone unplug | `Services/SoundscapePlayer.swift` |
| Plain-text export | `Services/Exporter.swift` |

The Claude model name and every service URL live in one place: `Services/Config.swift`.

Claude's API does not accept audio, so Claude never hears the recording. It only gets the transcript.

API keys are stored in the Keychain and the app calls both services directly. That's fine for a personal build. An App Store version would need a small server in between so the keys aren't on the phone.

## Sounds

`Resources/Sounds/` holds **generated placeholder loops** (`.wav`, 24 s each) and `bell.wav`. To use real recordings, add a file with the same base name as an **`.m4a`**, e.g. `rain-on-glass.m4a`. The app prefers `.m4a` over `.wav` when both exist. Delete the placeholder `.wav` once its replacement is in.

| Sound | File base name |
|---|---|
| Rain on glass | `rain-on-glass` |
| Open ocean | `open-ocean` |
| Night field | `night-field` |
| Forest morning | `forest-morning` |
| Fireside | `fireside` |
| Low drone | `low-drone` |

Real loops should be seamless, 2–5 minutes long, stereo AAC at 256 kbps.

## Defaults (change in Settings)

- Reminders: 8:00 AM (gratitude) and 9:00 PM (reflection). The evening prompt opens at the evening reminder time.
- Night pages: 7:00 PM to 6:00 AM, by clock, not by the phone's appearance setting. The cover is black at all hours.
- Audio is kept after the page is written.

## Privacy

Entries stay on the phone. Each recording is sent to OpenAI to transcribe, and each transcript to Anthropic to write the page and the period summaries.

## Design package

`design/` holds the approved design package: `tokens/tokens.json` (source of truth for colours, type, spacing and sizes), logo SVGs, the app icon and its two alternates, and the reference markup of the four screens. `design/swift-starter/` is the package's starter Swift. It is kept for reference only and is not part of the build: the app's own `Astral/Design/` implements the same tokens.
