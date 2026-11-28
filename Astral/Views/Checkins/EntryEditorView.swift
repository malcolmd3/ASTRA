import SwiftData
import SwiftUI

/// Edit a written entry by typing, record it again, or type a new one by hand.
struct EntryEditorView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let slot: Slot
    let day: Date
    /// Nil when typing a new entry.
    let entry: Entry?
    let onRecordAgain: () -> Void

    @State private var text = ""
    @State private var confirmDelete = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(palette.secondary)
                Spacer()
                TagText("\(slot.label) · Page \(DayMath.pageNumber(for: day))")
                Spacer()
                Button("Save", action: save)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.ink)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .font(.system(size: 15))
            .frame(minHeight: 44)
            Rule(strong: true).padding(.top, 4)

            Text(slot.prompt)
                .font(.prompt)
                .padding(.top, 20)

            TextEditor(text: $text)
                .font(.entry)
                .lineSpacing(7)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(.top, 8)
                .padding(.horizontal, -5)

            Rule()
            HStack(spacing: 20) {
                if DayMath.today() == day {
                    QuietButton(title: entry == nil ? "Record instead" : "Record again") {
                        onRecordAgain()
                    }
                }
                Spacer()
                if entry != nil {
                    QuietButton(title: "Delete", color: palette.accent) { confirmDelete = true }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .pageBackground()
        .onAppear {
            text = entry?.text ?? ""
            focused = entry == nil
        }
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete entry and recording", role: .destructive, action: delete)
        } message: {
            Text("This can't be undone.")
        }
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let entry {
            entry.text = trimmed
            entry.status = .done
            entry.lastError = nil
            entry.updatedAt = .now
        } else {
            let new = Entry(day: day, slot: slot)
            new.text = trimmed
            new.status = .done
            modelContext.insert(new)
            NotificationScheduler.cancel(slot, on: day)
        }
        try? modelContext.save()
        dismiss()
    }

    private func delete() {
        guard let entry else { return }
        if let url = entry.audioURL { try? FileManager.default.removeItem(at: url) }
        modelContext.delete(entry)
        try? modelContext.save()
        dismiss()
    }
}
