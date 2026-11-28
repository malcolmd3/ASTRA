import SwiftData
import SwiftUI

/// Reminder times, night hours, API keys and the plain-text export.
struct SettingsView: View {
    @Environment(\.palette) private var palette
    @Environment(AppSettings.self) private var settings
    @Environment(EntryPipeline.self) private var pipeline
    @Query(sort: \Entry.day) private var entries: [Entry]

    @State private var anthropicKey = ""
    @State private var openAIKey = ""
    @State private var hasAnthropic = KeyStore.has(.anthropic)
    @State private var hasOpenAI = KeyStore.has(.transcription)
    @State private var exportURL: URL?
    @State private var exportError: String?

    var body: some View {
        @Bindable var settings = settings
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    BackButton()
                    Spacer()
                    TagText("Settings")
                }
                Rule(strong: true)
                TitleBlock(title: "Settings", subtitle: "Kept on this phone only")

                section("Reminders")
                timeRow("Morning · Gratitude", minutes: $settings.morningMinutes)
                timeRow("Evening · Reflection", minutes: $settings.eveningMinutes)
                note("The evening prompt opens at the evening reminder time.")

                section("Night pages")
                timeRow("Dark from", minutes: $settings.nightStartMinutes)
                timeRow("Light from", minutes: $settings.nightEndMinutes)

                section("Keys")
                keyRow(title: "Claude (Anthropic)", isSet: hasAnthropic, text: $anthropicKey,
                       placeholder: "sk-ant-…") {
                    KeyStore.set(anthropicKey, for: .anthropic)
                    anthropicKey = ""
                    hasAnthropic = KeyStore.has(.anthropic)
                    pipeline.retryPending(includeFailed: true)
                } clear: {
                    KeyStore.set(nil, for: .anthropic)
                    hasAnthropic = false
                }
                keyRow(title: "Speech-to-text (OpenAI Whisper)", isSet: hasOpenAI, text: $openAIKey,
                       placeholder: "sk-…") {
                    KeyStore.set(openAIKey, for: .transcription)
                    openAIKey = ""
                    hasOpenAI = KeyStore.has(.transcription)
                    pipeline.retryPending(includeFailed: true)
                } clear: {
                    KeyStore.set(nil, for: .transcription)
                    hasOpenAI = false
                }
                note("Keys are stored in the Keychain. Entries stay on this phone, but each recording is sent to OpenAI to transcribe, and each transcript to Anthropic to write the page.")

                section("Export")
                note("Every entry as plain text. With no sync, this and the phone's own backup are the only copies.")
                BlockButton(title: "Export all entries", filled: false, action: export)
                    .padding(.top, 10)
                if let exportError {
                    note(exportError)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .pageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: Binding(get: { exportURL.map(ExportFile.init) }, set: { exportURL = $0?.url })) { file in
            ShareSheet(items: [file.url])
        }
        .onChange(of: settings.morningMinutes) { _, _ in reschedule() }
        .onChange(of: settings.eveningMinutes) { _, _ in reschedule() }
    }

    private func section(_ title: String) -> some View {
        TagText(title).padding(.top, 28).padding(.bottom, 4)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(palette.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }

    private func timeRow(_ title: String, minutes: Binding<Int>) -> some View {
        HStack {
            Text(title).font(.entry).foregroundStyle(palette.ink)
            Spacer()
            DatePicker(title, selection: Binding(
                get: { DayMath.time(minutes: minutes.wrappedValue) },
                set: { minutes.wrappedValue = DayMath.minutesSinceMidnight($0) }
            ), displayedComponents: .hourAndMinute)
            .labelsHidden()
        }
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { Rule() }
    }

    private func keyRow(title: String, isSet: Bool, text: Binding<String>, placeholder: String,
                        save: @escaping () -> Void, clear: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.entry).foregroundStyle(palette.ink)
                Spacer()
                Text(isSet ? "Saved" : "Not set")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isSet ? palette.ink : palette.accent)
            }
            HStack(spacing: 12) {
                SecureField(isSet ? "Replace key" : placeholder, text: text)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight: 44)
                Button("Save", action: save)
                    .font(.system(size: 14, weight: .semibold))
                    .disabled(text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
                if isSet {
                    Button("Remove", action: clear)
                        .font(.system(size: 14))
                        .foregroundStyle(palette.secondary)
                }
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rule() }
    }

    private func export() {
        do {
            exportURL = try Exporter.file(for: entries)
            exportError = nil
        } catch {
            exportError = "Export failed: \(error.localizedDescription)"
        }
    }

    private func reschedule() {
        let recorded = Set(entries.map { NotificationScheduler.identifier($0.slot, on: $0.day) })
        Task { await NotificationScheduler.reschedule(settings: settings, recorded: recorded) }
    }
}

private struct ExportFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
