import SwiftUI

struct SessionRowView: View {
    let session: SessionData
    let title: String
    let isSelected: Bool
    let isHovered: Bool
    /// The first agent that needs you: its name is set larger and its ask gets its own line.
    var isLead = false
    let onTap: () -> Void
    let onHover: (Bool) -> Void
    let onDelete: () -> Void

    @Environment(\.panelScale) private var panelScale
    @State private var isTrashHovered = false

    var body: some View {
        // The dismiss button overlays the trailing edge instead of owning a slot, so the text and the token meter run to the inset.
        ZStack(alignment: .trailing) {
            Button(action: onTap) {
                HStack(spacing: 10 * panelScale) {
                    // The row's creature, at the Focus pill's scale: it ties each row to its mood and strip column.
                    GlowPet(mood: mood, size: 12 * panelScale, onBand: false, mascotSlot: MascotSlot(session.provider), emotion: session.mascotEmotion, compacting: session.task == .compacting)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2 * panelScale) {
                        HStack(spacing: 6 * panelScale) {
                            // The name is what the eye scans for; the prompt it was given steps back.
                            Text(SessionStore.shared.displaySessionLabel(for: session))
                                .panelFont(size: 13, weight: .semibold)
                                .foregroundColor(TerminalColors.primaryText)
                                .lineLimit(1)
                                .layoutPriority(1)

                            if let detail = session.codexTitle ?? session.lastUserPrompt {
                                Text(detail.truncatedForPrompt())
                                    .panelFont(size: 12)
                                    .foregroundColor(TerminalColors.secondaryText)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }

                            if let account = badgeAccount {
                                // Every row's badge ends at the same column, not wherever its prompt stops.
                                Spacer(minLength: 0)
                                ClaudeAccountBadge(account: account)
                            }
                        }

                        if mood == .needsYou {
                            let layout = leads ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2 * panelScale)) : AnyLayout(HStackLayout(spacing: 6 * panelScale))
                            layout {
                                Text(PetMood.needsYou.label)
                                    .panelKicker(isNeedsYou: true)
                                    .foregroundColor(PetMood.needsYou.inkColor)
                                    .fixedSize()
                                if let ask = needsYouAsk {
                                    Text(ask)
                                        .panelMachineText(ink: PetMood.needsYou.inkColor)
                                        .truncationMode(.tail)
                                        .lineLimit(leads ? 2 : 1)
                                }
                            }
                            .lineLimit(leads ? 3 : 1)
                            .accessibilityElement(children: .ignore)
                        } else if let preview = session.activityPreview {
                            previewLine(SetupState.abbreviatingHomeInText(preview))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 0)

                    if let contextTokens = session.contextTokens {
                        ContextUsageBar(usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                // While the button shows, the last stretch dissolves beneath it rather than colliding with it.
                .mask(alignment: .trailing) {
                    HStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, showsDismiss ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 24 * panelScale)
                    }
                }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(title)
            .accessibilityValue(mood == .needsYou ? needsYouCaption : mood.label)
            .accessibilityAction(named: String(localized: "Remove session"), onDelete)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .panelIcon(size: 11)
                    .foregroundColor(isTrashHovered ? TerminalColors.red : TerminalColors.dimmedText)
                    .opacity(showsDismiss ? 1 : 0)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .allowsHitTesting(showsDismiss)
            .buttonStyle(PressableButtonStyle())
            .help(String(localized: "Dismiss from Notchfly (the agent keeps running)"))
            .accessibilityLabel(String(localized: "Dismiss from Notchfly"))
            .onHover { isTrashHovered = $0 }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 4 * panelScale)
        .background(isSelected || isHovered ? TerminalColors.hoverBackground : Color.clear)
        .cornerRadius(themedRadius(6))
        .onHover(perform: onHover)
    }

    /// A path preview gives way in its directory and keeps the file name whole.
    @ViewBuilder
    private func previewLine(_ text: String) -> some View {
        if !session.activityPreviewIsProse, let (head, file) = Self.splitFileName(text) {
            HStack(spacing: 0) {
                previewText(head, truncation: .middle)
                previewText(file, truncation: .tail).fixedSize()
            }
        } else {
            previewText(text, truncation: session.activityPreviewIsProse ? .tail : .middle)
        }
    }

    private func previewText(_ text: String, truncation: Text.TruncationMode) -> some View {
        Text(text)
            .modifier(PreviewType(isProse: session.activityPreviewIsProse))
            .foregroundColor(TerminalColors.dimmedText)
            .lineLimit(1)
            .truncationMode(truncation)
    }

    /// "Editing ~/a/b/File.swift" -> ("Editing ~/a/b/", "File.swift"); nil when it doesn't end in a file name.
    static func splitFileName(_ text: String) -> (head: String, file: String)? {
        guard let slash = text.lastIndex(of: "/") else { return nil }
        let file = text[text.index(after: slash)...]
        guard !file.isEmpty, !file.contains(where: \.isWhitespace) else { return nil }
        return (String(text[...slash]), String(file))
    }

    private var showsDismiss: Bool { isHovered || isSelected || isTrashHovered }

    private var leads: Bool { isLead && mood == .needsYou }

    private var mood: PetMood { PetMood(task: session.state.task, isProcessing: session.isProcessing) }

    /// Says what the agent needs, not only that it needs you.
    private var needsYouAsk: String? {
        guard let raw = session.pendingQuestions.first?.question.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }
        return SetupState.abbreviatingHomeInText(raw)
    }

    private var needsYouCaption: String {
        needsYouAsk.map { String(localized: "needs you · \($0)") } ?? PetMood.needsYou.label
    }

    private var badgeAccount: ClaudeAccount? {
        let accounts = ClaudeAccountStore.shared
        guard session.provider == .claude, accounts.showsAccountBadges else { return nil }
        return accounts.account(forSessionDirectory: session.claudeConfigDirectory)
    }
}

/// Tool descriptions are machine text; assistant prose is body-secondary.
private struct PreviewType: ViewModifier {
    let isProse: Bool

    func body(content: Content) -> some View {
        if isProse { content.panelFont(size: 12) } else { content.panelMachineText() }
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
            .panelFont(size: 10, weight: .semibold)
            .foregroundColor(account.color.color)
            .lineLimit(1)
            .padding(.horizontal, Self.horizontalPadding * panelScale)
            .padding(.vertical, Self.verticalPadding * panelScale)
            .background(account.color.color.opacity(Self.backgroundOpacity), in: badgeShape)
            .fixedSize()
    }
}
