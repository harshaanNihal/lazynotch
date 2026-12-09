import AppKit
import SwiftUI

enum HooklessAgentTarget: Equatable {
    case process(pid: pid_t, name: String, cwd: String, mood: PetMood, activity: HooklessActivity)
    case herdr(paneId: String, kind: String, cwd: String, mood: PetMood, activity: HooklessActivity)

    var memberId: String {
        switch self {
        case .process(let pid, _, _, _, _): FlockMemberID.process(pid: pid).raw
        case .herdr(let paneId, _, _, _, _): FlockMemberID.herdr(paneId: paneId).raw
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
    let onBack: () -> Void

    @Environment(\.panelScale) private var panelScale
    @State private var didCopyPath = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            headerRow
            metadataRow
            messagesScrollView
            Spacer(minLength: 0)
            actionsRow
            if let paneId = target.herdrPaneId {
                AgentReplyField(target: .herdr(paneId: paneId))
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var headerRow: some View {
        HStack(spacing: 8 * panelScale) {
            Button(action: onBack) {
                HStack(spacing: 5 * panelScale) {
                    Image(systemName: "chevron.left")
                        .panelFont(size: 11, weight: .semibold)
                    Text("Back")
                        .panelFont(size: 12, weight: .medium)
                }
                .foregroundColor(NightPalette.ink.opacity(0.7))
                .frame(minHeight: 22 * panelScale)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Back"))

            Spacer(minLength: 6)

            Text(ExpandedPanelView.folderName(target.cwd, fallback: target.agentKind))
                .panelFont(size: 12, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)

            Text(target.agentKind)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
        }
    }

    private var metadataRow: some View {
        HStack(spacing: 8 * panelScale) {
            HStack(spacing: 4) {
                Circle()
                    .fill(target.mood.color)
                    .frame(width: 5, height: 5)
                Text(target.mood.label)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(stateColor)
            }

            if let startedAt = target.activity.startedAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(Self.formattedUptime(from: startedAt, now: context.date))
                        .panelFont(size: 11) { $0.monospacedDigit() }
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                }
            }

            if let modelName = target.activity.shortModelName {
                Text(modelName)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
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
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(NightPalette.slate)
                                .frame(width: 5, height: 5)
                                .padding(.top, 6)
                            Text(FileChipText.inlineAttributed(reply))
                                .panelFont(size: 12)
                                .foregroundColor(TerminalColors.primaryText)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var actionsRow: some View {
        HStack(spacing: 8) {
            PanelPillButton(title: "Jump", systemImage: "arrow.up.forward.app", action: jump)
                .accessibilityLabel(String(localized: "Jump"))

            if !target.cwd.isEmpty {
                PanelPillButton(
                    title: didCopyPath ? "Copied" : "Copy path",
                    systemImage: didCopyPath ? "checkmark" : "doc.on.doc",
                    action: copyPath
                )
                .accessibilityLabel(String(localized: "Copy path"))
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
