import SwiftUI

/// One answer as a text action: the label, an optional hint, and a thin amber sweep under the label while it is held.
/// Yes carries the needs-you amber; every other answer is plain Moon Ink. No fill, no stroke.
struct QuestionActionRow: View {
    @Environment(\.panelScale) private var panelScale

    /// The 1-based number key, shown dim ahead of the label on ordinary questions; nil on permission requests.
    let number: Int?
    let title: String
    let description: String?
    let hint: String?
    let role: PanelTextActionRole
    /// How far the hold sweep has filled; nil when this row isn't being held.
    let holdProgress: CGFloat?
    /// Bumped to shake the hint, for a key press that can't act yet.
    var hintShake: CGFloat = 0
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        if cardPage == nil {
            text.contentShape(Rectangle())
        } else {
            text
                .padding(.horizontal, 11 * panelScale)
                .padding(.vertical, 8 * panelScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(askCardLift, in: RoundedRectangle(cornerRadius: ThemeStore.shared.resolved.corners.radius(12) * panelScale, style: .continuous))
                .contentShape(Rectangle())
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
                if let number {
                    Text("\(number)")
                        .panelFont(size: 10, weight: .semibold) { $0.monospacedDigit() }
                        .foregroundColor(TerminalColors.dimmedText)
                        .frame(width: 10 * panelScale, alignment: .trailing)
                }
                PanelTextActionLabel(title: "", role: role, verbatim: title, wraps: number != nil) {
                    if let hint {
                        Group {
                            if hint.hasPrefix("⌘") {
                                KeyCap(text: hint)
                            } else {
                                Text(hint)
                                    .panelFont(size: 10, weight: .medium)
                                    .foregroundColor(TerminalColors.secondaryText)
                            }
                        }
                        .modifier(QuestionHintShake(animatableData: hintShake))
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if let holdProgress {
                        Rectangle()
                            .fill(ThemeStore.shared.resolved.palette.needsYouInk)
                            .frame(height: 2)
                            .scaleEffect(x: holdProgress, y: 1, anchor: .leading)
                            .offset(y: 3)
                    }
                }
            }
            if let description {
                Text(description)
                    .panelFont(size: number == nil ? 10 : 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    // A question's options are read before choosing, so they show whole; a permission's rule can be a whole command.
                    .lineLimit(number == nil ? 3 : nil)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, number == nil ? 0 : 16 * panelScale)
            }
        }
    }
}
