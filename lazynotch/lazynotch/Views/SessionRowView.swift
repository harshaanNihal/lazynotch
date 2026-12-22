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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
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
                        ContextUsageBar(
                            usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens)
                        )
                        // Steps aside for the button, so the count can still be read.
                        .padding(.trailing, showsDismiss ? (Self.dismissSize + 2) * panelScale : 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                // The token meter makes room for the button. A row without one dissolves its text before the button instead.
                .mask(alignment: .trailing) {
                    let yields = showsDismiss && session.contextTokens == nil
                    HStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, yields ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 16 * panelScale)
                        Rectangle()
                            .fill(yields ? .clear : .black)
                            .frame(width: Self.dismissSize * panelScale)
                    }
                }
                .animation(dismissAnimation, value: showsDismiss)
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
                    .animation(dismissAnimation, value: showsDismiss)
                    .frame(width: Self.dismissSize * panelScale, height: Self.dismissSize * panelScale)
                    .contentShape(Rectangle())
            }
            .allowsHitTesting(showsDismiss)
            .buttonStyle(PressableButtonStyle())
            .help(String(localized: "Dismiss from lazyNotch (the agent keeps running)"))
            .accessibilityLabel(String(localized: "Dismiss from lazyNotch"))
            .onHover { isTrashHovered = $0 }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 3 * panelScale)
        .background(isSelected || isHovered ? TerminalColors.hoverBackground : Color.clear)
        .cornerRadius(themedRadius(6))
        .onHover(perform: onHover)
    }

    /// A tool description's verb is UI text; its argument is machine text.
    /// A path gives way in its directory and keeps the file name whole.
    @ViewBuilder
    private func previewLine(_ text: String) -> some View {
        if session.activityPreviewIsProse {
            previewText(text, truncation: .tail)
        } else if let (verb, rest) = Self.splitVerb(text) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verb)
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .fixedSize()
                machinePreview(rest)
            }
        } else {
            machinePreview(text)
        }
    }

    @ViewBuilder
    private func machinePreview(_ text: String) -> some View {
        if let (head, file) = Self.splitFileName(text) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                previewText(head, truncation: .middle)
                previewText(file, truncation: .tail).fixedSize()
            }
        } else {
            previewText(text, truncation: .middle)
        }
    }

    /// "Editing ~/a/File.swift" -> ("Editing ", "~/a/File.swift") using the localized formats the model builds; nil when none match.
    static func splitVerb(_ text: String) -> (verb: String, rest: String)? {
        let prefixes = [
            String(localized: "Reading \("")", comment: "Tool activity; the argument is a file path."),
            String(localized: "Writing \("")", comment: "Tool activity; the argument is a file path."),
            String(localized: "Editing \("")", comment: "Tool activity; the argument is a file path."),
            String(localized: "Searching: \("")", comment: "Tool activity searching file contents; the argument is the search pattern."),
            String(localized: "Finding: \("")", comment: "Tool activity finding files by name; the argument is a glob pattern."),
            String(localized: "Last: \("")"),
        ]
        for prefix in prefixes where !prefix.trimmingCharacters(in: .whitespaces).isEmpty && text.hasPrefix(prefix) && text.count > prefix.count {
            return (prefix, String(text.dropFirst(prefix.count)))
        }
        return nil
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

    private static let dismissSize: CGFloat = 24

    /// Only under the pointer: the last opened session stays selected, and its row should keep its count.
    private var showsDismiss: Bool { isHovered || isTrashHovered }

    private var dismissAnimation: Animation? {
        Motion.holds(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused) ? nil : .easeOut(duration: 0.16)
    }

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

/// Assistant prose and tool verbs are UI text; the rest of a tool description is machine text.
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
