import SwiftUI

struct SessionRowView: View {
    let session: SessionData
    let title: String
    let isSelected: Bool
    let isHovered: Bool
    let onTap: () -> Void
    let onHover: (Bool) -> Void
    let onDelete: () -> Void

    @Environment(\.panelScale) private var panelScale
    @State private var isTrashHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                stateIndicator
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                            .panelFont(size: 12, weight: isSelected || isHovered ? .semibold : .medium)
                            .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                            .lineLimit(1)
                            .layoutPriority(1)

                        if let account = badgeAccount {
                            ClaudeAccountBadge(account: account)
                        }
                    }

                    if PetMood(task: session.state.task, isProcessing: session.isProcessing) == .needsYou {
                        Text(needsYouCaption)
                            .panelFont(size: 10, weight: .medium)
                            .foregroundColor(PetMood.needsYou.inkColor)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    } else if let preview = session.activityPreview {
                        Text(SetupState.abbreviatingHomeInText(preview))
                            .panelFont(size: 10)
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer()

                if let contextTokens = session.contextTokens {
                    ContextUsageBar(usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens))
                }

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .panelFont(size: 11)
                        .foregroundColor(isTrashHovered ? TerminalColors.red : TerminalColors.dimmedText)
                        .opacity(isHovered || isSelected || isTrashHovered ? 1 : 0)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Remove session"))
                .onHover { isTrashHovered = $0 }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8 * panelScale)
            .padding(.vertical, 4 * panelScale)
            .contentShape(Rectangle())
            .background(isSelected || isHovered ? TerminalColors.hoverBackground : Color.clear)
            .cornerRadius(themedRadius(6))
        }
        .buttonStyle(.plain)
        .onHover(perform: onHover)
        .accessibilityValue(PetMood(task: session.state.task, isProcessing: session.isProcessing).label)
        .accessibilityAction(named: String(localized: "Remove session"), onDelete)
    }

    /// Says what the agent needs, not only that it needs you.
    private var needsYouCaption: String {
        guard let ask = session.pendingQuestions.first?.question.trimmingCharacters(in: .whitespacesAndNewlines),
              !ask.isEmpty else { return PetMood.needsYou.label }
        return String(localized: "needs you · \(ask)")
    }

    /// Same colours as the session's creature: lime busy, amber needs you, slate resting.
    @ViewBuilder
    private var stateIndicator: some View {
        let mood = PetMood(task: session.state.task, isProcessing: session.isProcessing)
        if session.isProcessing && mood != .needsYou {
            ProcessingSpinner(color: mood.inkColor)
        } else {
            Circle()
                .fill(mood.color)
        }
    }

    private var badgeAccount: ClaudeAccount? {
        let accounts = ClaudeAccountStore.shared
        guard session.provider == .claude, accounts.showsAccountBadges else { return nil }
        return accounts.account(forSessionDirectory: session.claudeConfigDirectory)
    }
}

private struct ClaudeAccountBadge: View {
    let account: ClaudeAccount

    @Environment(\.panelScale) private var panelScale

    private static let horizontalPadding: CGFloat = 5
    private static let verticalPadding: CGFloat = 1
    private static let backgroundOpacity = 0.18

    var body: some View {
        let badgeShape = RoundedRectangle(cornerRadius: themedRadius(8 * panelScale))
        Text(account.name)
            .panelFont(size: 9, weight: .semibold)
            .foregroundColor(account.color.color)
            .lineLimit(1)
            .padding(.horizontal, Self.horizontalPadding * panelScale)
            .padding(.vertical, Self.verticalPadding * panelScale)
            .background(account.color.color.opacity(Self.backgroundOpacity), in: badgeShape)
            .fixedSize()
    }
}
