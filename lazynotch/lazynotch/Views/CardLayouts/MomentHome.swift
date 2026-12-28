import SwiftUI

/// The moment layout, after omarchy-clawdius: the most urgent moment on a wide card, the other agents small beside it, and the limits.
struct MomentHome: View {
    let lead: FlockMember
    let session: SessionData?
    let members: [FlockMember]
    let sessionStore: SessionStore
    let windows: [UsageWindow]
    let actions: HomeActions
    let onPick: (String) -> Void
    @Environment(\.panelScale) private var panelScale

    private var look: PanelLook { ThemeStore.shared.resolved.look }
    private var palette: ThemePalette { ThemeStore.shared.resolved.palette }
    private var others: [FlockMember] { members.filter { $0.id != lead.id } }

    private var size: PanelSize { ThemeStore.shared.resolved.size }
    /// Only the Large card has room for the other agents beside the words.
    private var railBeside: Bool { size == .large }

    var body: some View {
        let gap = ThemeStore.shared.resolved.material.gap
        let split = size.sideWidth == nil ? AnyLayout(VStackLayout(alignment: .leading, spacing: gap * panelScale)) : AnyLayout(HStackLayout(alignment: .top, spacing: look.space(gap) * panelScale))
        split {
            momentCard
            LimitsCard(
                windows: LimitsCard.shown(windows, provider: session?.provider ?? AppSettings.lastUsedAgentProvider), look: look, actions: actions
            )
                .frame(width: size.sideWidth.map { $0 * panelScale })
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var momentCard: some View {
        let small = look == .dense || !railBeside
        return VStack(alignment: .leading, spacing: look.space(14) * panelScale) {
            HStack(alignment: .top, spacing: look.space(small ? 14 : 18) * panelScale) {
                HomeCreature(
                    member: lead, size: small ? 46 : 66, headroom: small ? 8 : 14,
                    thinking: HomeText.isThinking(session), sweating: HomeText.isNearLimit(session, windows: windows)
                )
                VStack(alignment: .leading, spacing: look.space(8) * panelScale) {
                    if let session, !session.pendingQuestions.isEmpty {
                        HomeRequest(lead: lead, session: session, sessionStore: sessionStore)
                    } else {
                        words
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                if !others.isEmpty, railBeside { rail }
            }
            if !others.isEmpty, !railBeside {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58 * panelScale), spacing: 4 * panelScale)], alignment: .leading, spacing: look.space(10) * panelScale) {
                    ForEach(others) { member in RailAgent(member: member, since: since(member)) { onPick(member.id) } }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(HomeCard(radius: look.radius(24), padding: look.space(18), glow: lead.moment.glow(palette)))
    }

    @ViewBuilder
    private var words: some View {
        let moment = lead.moment
        Button { actions.openConversation(lead.id) } label: {
            VStack(alignment: .leading, spacing: look.space(8) * panelScale) {
                HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                    Text(lead.title)
                        .panelFont(size: 15, weight: .bold)
                        .foregroundColor(palette.inkPrimary)
                        .lineLimit(1)
                    Text(moment.word)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(moment.ink(palette))
                        .fixedSize()
                    if let since = HomeText.since(lead, session: session) {
                        HomeSince(date: since)
                            .panelFont(size: 12)
                            .foregroundColor(palette.inkDimText)
                            .fixedSize()
                    }
                }
                if let text = HomeText.body(session: session, member: lead) {
                    Text(text)
                        .panelFont(size: 13)
                        .foregroundColor(palette.inkSecondary)
                        .lineLimit(moment == .working ? 2 : 4)
                        .multilineTextAlignment(.leading)
                }
                if moment == .working, let session {
                    VStack(alignment: .leading, spacing: look.space(5) * panelScale) {
                        ForEach(session.recentEvents.suffix(3)) { HomeStepLine(event: $0) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the conversation")
        if let session {
            HomeCapsule(title: "Open in terminal", icon: "terminal") { TerminalJumpService.shared.jump(to: session) }
        }
    }

    /// Two columns past four, so eight agents fit beside a short moment.
    private var rail: some View {
        HStack(alignment: .top, spacing: look.space(12) * panelScale) {
            Rectangle().fill(palette.inkPrimary.opacity(0.1)).frame(width: 1)
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(58 * panelScale), spacing: 4 * panelScale), count: others.count > 3 ? 2 : 1),
                spacing: look.space(14) * panelScale
            ) {
                ForEach(others) { member in RailAgent(member: member, since: since(member)) { onPick(member.id) } }
            }
            .fixedSize()
        }
    }

    private func since(_ member: FlockMember) -> Date? {
        HomeText.since(member, session: sessionStore.sortedSessions.first { $0.id == member.id })
    }
}

private struct RailAgent: View {
    let member: FlockMember
    let since: Date?
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        Button(action: action) {
            VStack(spacing: 2 * panelScale) {
                HomeCreature(member: member, size: 24)
                    .overlay(alignment: .topTrailing) {
                        if let since {
                            HomeSince(date: since)
                                .panelFont(size: 9, weight: .semibold)
                                .foregroundColor(member.moment.ink(palette))
                                .padding(.horizontal, 4 * panelScale)
                                .background(palette.ground, in: Capsule())
                                .fixedSize()
                                .offset(x: 21 * panelScale, y: -4 * panelScale)
                        }
                    }
                Text(member.title)
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(palette.inkSecondary)
                    .lineLimit(1)
            }
            .frame(width: 58 * panelScale)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(member.title)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(member.title), \(member.moment.word)")
        .accessibilityAddTraits(.isButton)
    }
}

/// The agent's short window and its week.
struct LimitsCard: View {
    let windows: [UsageWindow]
    let look: PanelLook
    let actions: HomeActions
    @Environment(\.panelScale) private var panelScale

    /// The provider's fullest short window, then its fullest week, over all its accounts. A provider with neither falls back to the fullest one's.
    static func shown(_ windows: [UsageWindow], provider: AgentProvider) -> [UsageWindow] {
        let source = windows.contains { $0.source == provider } ? provider : UsageWindow.tightest(windows, preferring: provider)?.source
        let own = windows.filter { $0.source == source }
        let fullest = { (weekly: Bool) in own.filter { $0.isWeekly == weekly }.max { $0.percentage < $1.percentage } }
        return [fullest(false), fullest(true)].compactMap { $0 }
    }

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        VStack(alignment: .leading, spacing: look.space(12) * panelScale) {
            HStack {
                Text("Limits")
                    .panelFont(size: 13, weight: .bold)
                    .foregroundColor(palette.inkPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let source = windows.first?.source {
                    PanelTextAction(title: "Stats", role: .quiet, size: .small) { actions.openUsage(source) }
                }
            }
            if windows.isEmpty {
                Text("Turn on usage for an agent to see its limits here.")
                    .panelFont(size: 12)
                    .foregroundColor(palette.inkDimText)
                    .fixedSize(horizontal: false, vertical: true)
                PanelTextAction(title: "Open Providers", role: .normal, size: .small) { actions.openProviders() }
            }
            ForEach(windows, id: \.name) { window in
                VStack(alignment: .leading, spacing: look.space(5) * panelScale) {
                    HStack {
                        Text(window.title).foregroundColor(palette.inkSecondary).lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(window.percentage)%").monospacedDigit()
                            .foregroundColor(TerminalColors.usageColor(forPercentUsed: window.percentage))
                    }
                    .panelFont(size: 12, weight: .medium)
                    HomeBar(
                        fraction: Double(window.percentage) / 100,
                        tint: TerminalColors.usageColor(forPercentUsed: window.percentage), height: 6,
                        tick: UsageMetrics.paceFraction(for: window)
                    )
                    if let reset = window.period.formattedResetTime {
                        Text("resets in \(reset)")
                            .panelFont(size: 11)
                            .foregroundColor(palette.inkDimText)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(HomeCard(radius: look.radius(24), padding: look.space(18)))
    }
}
