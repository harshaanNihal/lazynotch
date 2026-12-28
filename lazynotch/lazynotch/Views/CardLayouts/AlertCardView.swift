import SwiftUI

/// The card under the closed notch: who, what happened, and one click to the agent. It sits on the band, so it reads the band roles.
struct AlertCardView: View {
    let card: EarReadout
    let sessionStore: SessionStore
    let onOpen: (String) -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    /// The ask for an agent that needs you, never its last message: a request that replaced another arrives without one.
    static func detail(_ card: EarReadout, session: SessionData?) -> String? {
        if let ask = card.ask { return ask }
        if card.status == .needsYou { return session?.pendingQuestions.first?.question }
        return session?.recentAssistantMessages.last.map { HomeText.oneParagraph($0.text) }
    }

    static func word(_ status: EarReadout.Status) -> String {
        switch status {
        case .needsYou, .quiet: String(localized: "Needs you")
        case .done: String(localized: "Finished")
        case .failed: String(localized: "Failed")
        }
    }

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let palette = theme.palette
        let session = sessionStore.sortedSessions.first { $0.id == card.sessionId }
        let tone = switch card.status {
        case .needsYou, .quiet: palette.bandNeedsYou
        case .failed: palette.bandFault
        case .done: palette.bandAlive
        }
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(16) * panelScale, style: .continuous)
        Button { onOpen(card.sessionId) } label: {
            HStack(spacing: 12 * panelScale) {
                GlowPet(
                    mood: card.status == .needsYou ? .needsYou : .idle, size: 34 * panelScale, glowSpread: 0.15, onBand: true, label: card.name,
                    mascotSlot: session?.mascotSlot,
                    emotion: card.status == .failed ? .sad : card.status == .done ? .happy : .neutral,
                    tint: card.status == .failed ? theme.palette.bandFault : card.status == .done ? theme.palette.bandAlive : nil
                )
                .frame(width: 44 * panelScale, height: 42 * panelScale)
                .padding(.top, 8 * panelScale)
                VStack(alignment: .leading, spacing: 3 * panelScale) {
                    HStack(spacing: 6 * panelScale) {
                        Text(card.name).foregroundColor(palette.bandInk).lineLimit(1)
                        Text(Self.word(card.status)).foregroundColor(tone).fixedSize()
                    }
                    .panelFont(size: 13, weight: .semibold)
                    if let detail = Self.detail(card, session: session) {
                        Text(detail)
                            .panelFont(size: 12)
                            .foregroundColor(palette.bandInkSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12 * panelScale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(palette.bandInk.opacity(isHovered ? 0.1 : 0.06), in: shape)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .environment(\.onBand, true)
        .onHover { isHovered = $0 }
        .padding(.horizontal, 10 * panelScale)
        .padding(.bottom, 10 * panelScale)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens lazyNotch")
        .id(card.sessionId)
        .transition(.opacity)
    }
}
