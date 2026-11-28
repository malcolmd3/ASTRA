import SwiftUI
import UIKit

/// Wordmark on the left, a small tag on the right, black rule beneath.
struct PageHeader: View {
    @Environment(\.palette) private var palette
    var trailing: String
    var onWordmarkTap: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                if let onWordmarkTap {
                    Button(action: onWordmarkTap) { Wordmark(size: 26) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("astral, show cover")
                } else {
                    Wordmark(size: 26)
                }
                Spacer()
                TagText(trailing)
            }
            Rule(strong: true)
        }
    }
}

/// Weekday-style page title with a tag line beneath.
struct TitleBlock: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PageTitle(title)
            TagText(subtitle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 22)
    }
}

/// Red circle with a white icon (record and play), 68–72 pt.
struct AccentCircleButton: View {
    @Environment(\.palette) private var palette
    let systemImage: String
    var size: CGFloat = 68
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.34, weight: .regular))
                .foregroundStyle(palette.onAccent)
                .frame(width: size, height: size)
                .background(Circle().fill(palette.accent))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

/// Rectangular button: 6 pt corners, 56 pt tall.
struct BlockButton: View {
    @Environment(\.palette) private var palette
    let title: String
    var filled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.button)
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(filled ? palette.page : palette.ink)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(filled ? palette.ink : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(palette.ink, lineWidth: filled ? 0 : 1)
                )
        }
        .buttonStyle(PressStyle())
    }
}

/// Small text button in sans, used for secondary actions.
struct QuietButton: View {
    @Environment(\.palette) private var palette
    let title: String
    var color: Color? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(color ?? palette.ink)
                .underline(true, color: (color ?? palette.ink).opacity(0.35))
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Underlined segmented switch ("7 days · 30 days · 3 months", "5 min · 10 min …").
struct UnderlineSwitch<Value: Hashable>: View {
    @Environment(\.palette) private var palette
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        HStack(spacing: 22) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(label(option))
                        .font(.system(size: 14, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? palette.ink : palette.secondary)
                        .padding(.vertical, 6)
                        .overlay(alignment: .bottom) {
                            if selected {
                                Rectangle().fill(palette.ink).frame(height: 2)
                            }
                        }
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/// Three ruled lines, the first optionally carrying a hint.
struct RuledLines: View {
    @Environment(\.palette) private var palette
    var hint: String? = nil
    var count = 3

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                ZStack(alignment: .bottomLeading) {
                    Color.clear.frame(height: 32)
                    if i == 0, let hint {
                        Text(hint)
                            .font(.serifFixed(15))
                            .foregroundStyle(palette.secondary)
                            .padding(.bottom, 5)
                    }
                }
                .overlay(alignment: .bottom) { Rule() }
            }
        }
    }
}

/// "‹ Back" in tag style, for pushed pages (the system bar is hidden).
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    var body: some View {
        Button {
            dismiss()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                TagText("Back", color: palette.ink, weight: .semibold)
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

/// Entry text: 17 pt Times New Roman on 24 pt lines.
struct EntryText: View {
    @Environment(\.palette) private var palette
    let text: String
    var body: some View {
        Text(text)
            .font(.entry)
            .lineSpacing(7)
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Plain page background for every screen except the cover.
struct PageBackground: ViewModifier {
    @Environment(\.palette) private var palette
    func body(content: Content) -> some View {
        content
            .background(palette.page.ignoresSafeArea())
            .foregroundStyle(palette.ink)
            .tint(palette.ink)
    }
}

extension View {
    func pageBackground() -> some View { modifier(PageBackground()) }
}

/// UIActivityViewController for the export.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// "Evening · Calm · p. 331"-style metadata line.
func entryMeta(_ entry: Entry, includePage: Bool = false) -> String {
    var parts = [entry.slot.label]
    if let mood = entry.moodWord, !mood.isEmpty { parts.append(mood.capitalized) }
    if includePage { parts.append("p. \(entry.pageNumber)") }
    return parts.joined(separator: " · ")
}
