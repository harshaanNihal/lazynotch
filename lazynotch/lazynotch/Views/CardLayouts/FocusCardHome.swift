import SwiftUI

/// The focus-card layout, after omarchy-agent-notch: one agent on a card, the others as chips, limits as hairlines.
struct FocusCardHome: View {
    let lead: FlockMember
    let session: SessionData?
    let members: [FlockMember]
    let sessionStore: SessionStore
    let windows: [UsageWindow]
    let actions: HomeActions
    let onPick: (String) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 12 * panelScale) {
            // Alone, the agent is already on the card.
            CardSplit(sideIsCard: false, hasSide: members.count > 1) {
                if let session, !session.pendingQuestions.isEmpty {
                    HomeRequest(lead: lead, session: session, sessionStore: sessionStore)
                } else {
                    focusCard
                }
            } side: {
                AgentChips(members: members, selectedId: lead.id, onPick: onPick)
            }
            HomeHairlines(session: session, windows: windows, openUsage: actions.openUsage)
        }
    }

    private var focusCard: some View {
        let palette = ThemeStore.shared.resolved.palette
        let moment = lead.moment
        return VStack(alignment: .leading, spacing: 10 * panelScale) {
            Button { actions.openConversation(lead.id) } label: {
                VStack(alignment: .leading, spacing: 10 * panelScale) {
                    HStack(spacing: 12 * panelScale) {
                        HomeCreature(member: lead, size: 44, headroom: 8, thinking: HomeText.isThinking(session), sweating: HomeText.isNearLimit(session, windows: windows))
                        VStack(alignment: .leading, spacing: 3 * panelScale) {
                            Text(lead.title)
                                .panelFont(size: 14, weight: .semibold)
                                .foregroundColor(palette.inkPrimary)
                                .lineLimit(1)
                            HStack(spacing: 6 * panelScale) {
                                Text(moment.word).foregroundColor(moment.ink(palette))
                                if let since = HomeText.since(lead, session: session) {
                                    HomeSince(date: since).foregroundColor(palette.inkDimText)
                                }
                                if let fraction = lead.planFraction {
                                    Text(fraction).monospacedDigit().foregroundColor(palette.inkDimText)
                                }
                            }
                            .panelFont(size: 11, weight: .semibold)
                        }
                        Spacer(minLength: 0)
                    }
                    if let text = HomeText.body(session: session, member: lead) {
                        Text(text)
                            .panelFont(size: 12)
                            .foregroundColor(palette.inkSecondary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if moment == .working, let session {
                        VStack(alignment: .leading, spacing: 4 * panelScale) {
                            ForEach(session.recentEvents.suffix(2)) { HomeStepLine(event: $0) }
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens the conversation")

            if let session {
                HomeCapsule(title: "Open in terminal", icon: "terminal") { TerminalJumpService.shared.jump(to: session) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Every agent as a chip: a column beside the card, two columns under it at the Normal size.
struct AgentChips: View {
    let members: [FlockMember]
    let selectedId: String?
    let onPick: (String) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let stacks = ThemeStore.shared.resolved.size.sideWidth == nil
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6 * panelScale), count: stacks ? 2 : 1), spacing: 5 * panelScale) {
            ForEach(members) { member in
                AgentChip(member: member, isSelected: member.id == selectedId, isCompact: stacks ? members.count > 6 : members.count > 4) { onPick(member.id) }
            }
        }
    }
}

private struct AgentChip: View {
    let member: FlockMember
    let isSelected: Bool
    /// One line, the state in the creature and its colour, once two-line chips would outgrow the card.
    let isCompact: Bool
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(12) * panelScale, style: .continuous)
        Button(action: action) {
            HStack(spacing: 8 * panelScale) {
                HomeCreature(member: member, size: 16)
                let words = isCompact ? AnyLayout(HStackLayout(spacing: 6 * panelScale)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
                words {
                    Text(member.title)
                        .panelFont(size: 12, weight: .medium)
                        .foregroundColor(palette.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(member.moment.word)
                        .panelFont(size: 11)
                        .foregroundColor(member.moment.ink(palette))
                        .fixedSize()
                }
                .lineLimit(1)
            }
            .padding(.horizontal, 9 * panelScale)
            .frame(minHeight: (isCompact ? 27 : 38) * panelScale)
            .background(palette.well.opacity(isSelected || isHovered ? 1 : 0.55), in: shape)
            .overlay { if isSelected { shape.strokeBorder(palette.inkDim, lineWidth: 1) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct HomeCapsule: View {
    let title: LocalizedStringKey
    let icon: String
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(14) * panelScale, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6 * panelScale) {
                Image(systemName: icon).panelIcon(size: 11, weight: .medium)
                Text(title).panelFont(size: 12, weight: .medium).fixedSize()
            }
            .foregroundColor(theme.palette.inkPrimary)
            .padding(.horizontal, 12 * panelScale)
            .frame(height: 28 * panelScale)
            .background(theme.palette.inkPrimary.opacity(isHovered ? 0.14 : 0.08), in: shape)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
    }
}

/// Context and the fullest limit, two thin lines.
private struct HomeHairlines: View {
    let session: SessionData?
    let windows: [UsageWindow]
    let openUsage: (AgentProvider) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let context = session.flatMap { session in
            session.contextTokens.map { ContextUsage(usedTokens: $0, windowTokens: session.contextWindowTokens) }
        }
        let window = UsageWindow.tightest(windows, preferring: session?.provider ?? AppSettings.lastUsedAgentProvider)
        VStack(spacing: 6 * panelScale) {
            if let context {
                line(String(localized: "Context"), fraction: context.fraction, trailing: context.usedLabel, tint: context.tint)
            }
            if let window {
                Button { openUsage(window.source) } label: {
                    line(window.name, fraction: Double(window.percentage) / 100, trailing: "\(window.percentage)%",
                         tint: TerminalColors.usageColor(forPercentUsed: window.percentage))
                    .widenHitArea(v: 6 * panelScale)
                }
                .buttonStyle(PressableButtonStyle())
                .help(window.tooltip())
            }
        }
    }

    private func line(_ label: String, fraction: Double, trailing: String, tint: Color) -> some View {
        HStack(spacing: 10 * panelScale) {
            Text(label)
                .foregroundColor(TerminalColors.dimmedText)
                .lineLimit(1)
                .frame(width: 104 * panelScale, alignment: .leading)
            HomeBar(fraction: fraction, tint: tint, height: 2)
            Text(trailing)
                .monospacedDigit()
                .foregroundColor(tint)
                .frame(width: 44 * panelScale, alignment: .trailing)
        }
        .panelFont(size: 11, weight: .medium)
        .accessibilityElement(children: .combine)
    }
}

/// A usage track, with a tick where an even pace would be.
struct HomeBar: View {
    let fraction: Double
    let tint: Color
    let height: CGFloat
    var tick: Double? = nil
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let ink = ThemeStore.shared.resolved.palette.inkPrimary
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(ink.opacity(0.14))
                Capsule().fill(tint).frame(width: space.size.width * min(1, max(0, fraction)))
                if let tick {
                    Capsule().fill(ink).frame(width: 1.5, height: (height + 4) * panelScale)
                        .offset(x: space.size.width * min(1, max(0, tick)))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: height * panelScale)
        .accessibilityHidden(true)
    }
}
