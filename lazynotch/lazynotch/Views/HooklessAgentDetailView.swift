import AppKit
import SwiftUI

enum HooklessAgentTarget: Equatable {
    case process(pid: pid_t, name: String, cwd: String, mood: PetMood, activity: HooklessActivity)
    case herdr(paneId: String, kind: String, cwd: String, mood: PetMood, activity: HooklessActivity)

    var memberId: String {
        switch self {
        case .process(let pid, _, _, _, _): AgentID.process(pid).raw
        case .herdr(let paneId, _, _, _, _): AgentID.herdrPane(paneId).raw
        }
    }

    var agentKind: String {
        switch self {
        case .process(_, let name, _, _, _): name
        case .herdr(_, let kind, _, _, _): kind
        }
    }

    var cwd: String {
        switch self {
        case .process(_, _, let cwd, _, _): cwd
        case .herdr(_, _, let cwd, _, _): cwd
        }
    }

    var mood: PetMood {
        switch self {
        case .process(_, _, _, let mood, _): mood
        case .herdr(_, _, _, let mood, _): mood
        }
    }

    var activity: HooklessActivity {
        switch self {
        case .process(_, _, _, _, let activity): activity
        case .herdr(_, _, _, _, let activity): activity
        }
    }

    var herdrPaneId: String? {
        switch self {
        case .herdr(let paneId, _, _, _, _): paneId
        case .process: nil
        }
    }
}

struct HooklessAgentDetailView: View {
    let target: HooklessAgentTarget

    @Environment(\.panelScale) private var panelScale
    @State private var didCopyPath = false
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            headerRow
            metadataRow
            messagesScrollView
                .layoutPriority(cardPage == nil ? 0 : 1)
            Spacer(minLength: 0)
            actionsRow
            if let paneId = target.herdrPaneId {
                AgentReplyField(target: .herdr(paneId: paneId))
            }
        }
        .padding(.top, cardPage == nil ? 8 * panelScale : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var headerRow: some View {
        if cardPage != nil {
            cardTitle
        } else {
            classicHeader
        }
    }

    private var cardTitle: some View {
        let agentName = MascotSlot(agentName: target.agentKind)?.displayName ?? target.agentKind
        return AgentCardTitle(
            creature: { GlowPet(mood: target.mood, size: $0, mascotSlot: MascotSlot(agentName: target.agentKind)) },
            name: ExpandedPanelView.folderName(target.cwd, fallback: target.agentKind), openTerminal: jump
        ) {
            if let startedAt = target.activity.startedAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(verbatim: agentName + " · " + Self.formattedUptime(from: startedAt, now: context.date))
                }
            } else {
                Text(verbatim: agentName)
            }
        } badges: {}
    }

    private var classicHeader: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            let agentName = MascotSlot(agentName: target.agentKind)?.displayName ?? target.agentKind
            if let startedAt = target.activity.startedAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    PanelKickerLine(head: agentName, detail: " · " + Self.formattedUptime(from: startedAt, now: context.date))
                }
            } else {
                PanelKickerLine(head: agentName)
            }
            Text(ExpandedPanelView.folderName(target.cwd, fallback: target.agentKind))
                .panelHeadline()
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var metadataRow: some View {
        HStack(spacing: 8 * panelScale) {
            Text(target.mood.label)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(stateColor)

            if let modelName = target.activity.shortModelName {
                Text(modelName)
                    .panelMachineText()
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if let contextTokens = target.activity.contextTokens {
                ContextUsageBar(
                    usage: ContextUsage(
                        usedTokens: contextTokens,
                        windowTokens: Self.contextWindowTokens(for: contextTokens)
                    )
                )
            }
        }
    }

    @ViewBuilder
    private var messagesScrollView: some View {
        if target.activity.lastPrompt != nil || target.activity.lastReply != nil {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8 * panelScale) {
                    if let prompt = target.activity.lastPrompt {
                        UserPromptBubbleView(
                            text: prompt,
                            hasOtherAttachments: false,
                            imageAttachments: []
                        )
                    }

                    if let reply = target.activity.lastReply {
                        FileChipText.render(
                            attributed: FileChipText.displayAttributed(FileChipText.inlineAttributed(reply)),
                            surface: .panel,
                            baseColor: TerminalColors.primaryText,
                            fontSize: 13,
                            fontScale: PanelTypography.fontScale(panelScale: panelScale)
                        )
                        .panelFont(size: 13)
                        .lineSpacing(2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 2 * panelScale)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var actionsRow: some View {
        HStack(spacing: 12 * panelScale) {
            // On a card the header's Terminal button is the jump.
            if cardPage == nil {
                PanelTextAction(title: "Jump", role: .quiet, size: .small, action: jump)
            }

            if !target.cwd.isEmpty {
                PanelTextAction(
                    title: didCopyPath ? "Copied" : "Copy path", role: .quiet, size: .small,
                    accessibilityLabel: String(localized: "Copy path"), action: copyPath
                )
            }

            Spacer(minLength: 0)
        }
    }

    private var stateColor: Color {
        switch target.mood {
        case .needsYou: ThemeStore.shared.resolved.palette.needsYouInk
        case .working: NightPalette.glowInk
        case .idle, .asleep: TerminalColors.secondaryText
        }
    }

    private func jump() {
        switch target {
        case .process(let pid, _, _, _, _):
            TerminalJumpService.shared.jump(toProcess: pid)
        case .herdr(let paneId, _, _, _, _):
            HerdrService.shared.focus(paneId: paneId)
        }
    }

    private func copyPath() {
        guard !target.cwd.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(target.cwd, forType: .string)
        didCopyPath = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            didCopyPath = false
        }
    }

    static func contextWindowTokens(for usedTokens: Int) -> Int {
        usedTokens > SessionData.standardContextWindow
            ? SessionData.extendedContextWindow
            : SessionData.standardContextWindow
    }

    static func formattedUptime(from startedAt: Date, now: Date = Date()) -> String {
        let elapsed = max(0, Int(now.timeIntervalSince(startedAt)))
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.zeroFormattingBehavior = .dropAll
        formatter.maximumUnitCount = 2
        if elapsed < 60 {
            formatter.allowedUnits = [.second]
            return formatter.string(from: TimeInterval(max(elapsed, 1))) ?? "1s"
        }
        let hours = elapsed / 3600
        formatter.allowedUnits = hours >= 24 ? [.day, .hour] : (hours > 0 ? [.hour, .minute] : [.minute])
        return formatter.string(from: TimeInterval(elapsed)) ?? "1m"
    }
}
