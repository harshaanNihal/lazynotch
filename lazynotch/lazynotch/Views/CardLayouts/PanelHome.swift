import SwiftUI

/// Where a pack's own home can lead.
struct HomeActions {
    /// The agent's conversation, with its terminal left alone.
    let openConversation: (String) -> Void
    let openPage: (AuxPage?) -> Void
    let openUsage: (AgentProvider) -> Void
    let openProviders: () -> Void
}

/// The Fleet page of a pack with its own layout: a row of pages, then the pack's cards.
struct PanelHome: View {
    let layout: PanelLayout
    let members: [FlockMember]
    let sessionStore: SessionStore
    /// Every quota window the app holds.
    let windows: [UsageWindow]
    let readHooklessAgentActivity: Bool
    let actions: HomeActions
    @State private var focus = HomeFocus()
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var look: PanelLook { ThemeStore.shared.resolved.look }

    var body: some View {
        let lead = focus.lead(of: members)
        VStack(alignment: .leading, spacing: look.space(10) * panelScale) {
            HomePageRow(members: members, openPage: actions.openPage)
            if let lead {
                let session = sessionStore.sortedSessions.first { $0.id == lead.id }
                switch layout {
                case .moment:
                    MomentHome(lead: lead, session: session, members: members, sessionStore: sessionStore, windows: windows, actions: actions, onPick: pick)
                case .focusCard, .standard:
                    FocusCardHome(lead: lead, session: session, members: members, sessionStore: sessionStore, windows: windows, actions: actions, onPick: pick)
                }
            } else {
                FleetEmptyState(
                    hasMembers: false, readHooklessAgentActivity: readHooklessAgentActivity,
                    jarNamespace: nil, onOpenSettings: actions.openProviders
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20 * panelScale)
            }
        }
        .panelContentInset()
        .padding(.top, 8 * panelScale)
        .padding(.bottom, 14 * panelScale)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: lead?.id)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: lead?.moment)
    }

    private func pick(_ id: String) {
        focus.pick(id, waiting: Set(members.filter { $0.mood == .needsYou }.map(\.id)))
    }
}

/// The pages as icons, what the agents are doing, and a new agent. The standard tab row belongs to the standard box.
private struct HomePageRow: View {
    let members: [FlockMember]
    let openPage: (AuxPage?) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let pages = PanelPageTabs.currentTabs()
        HStack(spacing: 6 * panelScale) {
            if pages.count > 1 {
                ForEach(pages, id: \.title) { tab in
                    HomeIconButton(symbol: Self.symbol(tab.page), label: tab.title, isOn: tab.page == nil) { openPage(tab.page) }
                }
            }
            Spacer(minLength: 0)
            if let summary = Self.summary(members.map(\.mood)) {
                Text(summary)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
            }
            if PanelPageTabs.canStartAgent {
                HomeIconButton(symbol: "plus", label: String(localized: "New agent")) { openPage(.ask) }
            }
        }
        .frame(minHeight: 28 * panelScale)
    }

    static func symbol(_ page: AuxPage?) -> String {
        switch page {
        case nil: "house"
        case .planner: "calendar"
        case .media: "music.note"
        case .clips: "camera.viewfinder"
        case .ask: "text.bubble"
        case .shelf: "tray"
        }
    }

    /// "1 needs you, 2 busy"; nil with nobody about.
    static func summary(_ moods: [PetMood]) -> String? {
        let counts = [PetMood.needsYou, .working, .idle, .asleep].compactMap { mood -> String? in
            let count = moods.filter { $0 == mood }.count
            return count == 0 ? nil : "\(count) \(mood.label)"
        }
        return counts.isEmpty ? nil : counts.joined(separator: ", ")
    }
}

private struct HomeIconButton: View {
    let symbol: String
    let label: String
    var isOn = false
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        Button(action: action) {
            Image(systemName: symbol)
                .panelIcon(size: 13, weight: .medium)
                .foregroundColor(isOn ? palette.inkPrimary : palette.inkSecondary)
                .frame(width: 32 * panelScale, height: 28 * panelScale)
                .background(isOn || isHovered ? palette.well : .clear, in: RoundedRectangle(cornerRadius: 9 * panelScale, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .help(label)
    }
}

/// The card both homes are built from.
struct HomeCard: ViewModifier {
    let radius: CGFloat
    let padding: CGFloat
    /// A quiet light from the bottom edge in the moment's colour; nil for none.
    var glow: Color? = nil
    @Environment(\.panelScale) private var panelScale

    func body(content: Content) -> some View {
        let theme = ThemeStore.shared.resolved
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(radius) * panelScale, style: .continuous)
        content
            .padding(padding * panelScale)
            .background {
                ZStack {
                    shape.fill(theme.palette.well)
                    if let glow, theme.glow != .off {
                        // Low enough that every ink on the well keeps its contrast (`CardLayoutTests`).
                        shape.fill(LinearGradient(colors: [glow.opacity(Self.glowOpacity), glow.opacity(0)], startPoint: .bottom, endPoint: .center))
                    }
                    shape.strokeBorder(theme.palette.inkPrimary.opacity(0.1), lineWidth: 1)
                }
            }
    }

    nonisolated static let glowOpacity = 0.08
}

/// The agent's creature, dressed the same everywhere on a home.
struct HomeCreature: View {
    let member: FlockMember
    let size: CGFloat
    /// Air above for a mark or a hat, so a large creature stays inside its card.
    var headroom: CGFloat = 0
    /// Busy with no tool running: it is thinking.
    var thinking = false
    /// Its limit is nearly used up.
    var sweating = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        GlowPet(
            mood: member.mood, size: size * panelScale, glowSpread: 0.2, label: member.title,
            waitingSince: member.waitingSince, mascotSlot: member.mascotSlot, emotion: member.shownEmotion, compacting: member.compacting,
            thinking: thinking, sweating: sweating, tint: unseenTint, badgeScale: size > 30 ? 0.6 : 1
        )
        .frame(width: size * 1.25 * panelScale, height: size * 1.2 * panelScale, alignment: .bottom)
        .padding(.top, headroom * panelScale)
        .accessibilityHidden(true)
    }

    private var unseenTint: Color? {
        let palette = ThemeStore.shared.resolved.palette
        return switch member.moment {
        case .finished: palette.aliveFill
        case .failed: palette.fault
        default: nil
        }
    }
}

/// One tool step on a line: running steps in full ink, finished ones quiet, a failed one marked.
struct HomeStepLine: View {
    let event: SessionEvent
    var size: CGFloat = 12
    @Environment(\.panelScale) private var panelScale

    static func text(_ event: SessionEvent) -> String {
        let name = event.tool ?? event.type
        guard let description = event.description, !description.isEmpty else { return name }
        let shown = SetupState.abbreviatingHomeInText(description)
        return SessionEvent.selfDescribingTools.contains(name) ? shown : "\(name)  \(shown)"
    }

    var body: some View {
        HStack(spacing: 7 * panelScale) {
            ToolStatusMark(status: event.status, color: markColor).accessibilityHidden(true)
            Text(Self.text(event))
                .panelFont(size: size, weight: event.status == .running ? .medium : .regular)
                .foregroundColor(event.status == .running ? TerminalColors.primaryText : TerminalColors.dimmedText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var markColor: Color {
        switch event.status {
        case .running: NightPalette.glowInk
        case .success: NightPalette.slate
        case .error: TerminalColors.red
        }
    }
}

/// The colour that says the moment, as ink. Amber only for an agent that needs you.
extension HomeMoment {
    func ink(_ palette: ThemePalette) -> Color {
        switch self {
        case .needsYou: palette.needsYouInk
        case .failed: palette.fault
        case .finished, .working: palette.aliveInk
        case .resting, .asleep: palette.inkDimText
        }
    }

    func glow(_ palette: ThemePalette) -> Color? {
        switch self {
        case .needsYou: palette.needsYouFill
        case .failed: palette.fault
        case .finished, .working: palette.aliveFill
        case .resting, .asleep: nil
        }
    }
}

/// An agent's request on a home's card. The request itself never says whose it is, so its name goes above.
struct HomeRequest: View {
    let lead: FlockMember
    let session: SessionData
    let sessionStore: SessionStore
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            Text(lead.title)
                .panelFont(size: 14, weight: .semibold)
                .foregroundColor(ThemeStore.shared.resolved.palette.inkPrimary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            SessionRequestCard(session: session, sessionStore: sessionStore)
                .id(session.id)
        }
    }
}

/// What an agent's card says under its name.
enum HomeText {
    static func isThinking(_ session: SessionData?) -> Bool { session.map { $0.isProcessing && $0.runningToolName == nil } ?? false }

    static func isNearLimit(_ session: SessionData?, windows: [UsageWindow]) -> Bool {
        windows.contains { $0.source == session?.provider && !$0.isStale && $0.percentage >= ThemePalette.usageCriticalPercent }
    }

    /// The reply it ended on, else its last prompt; plain text in one paragraph.
    static func body(session: SessionData?, member: FlockMember) -> String? {
        guard let session else { return member.caption }
        switch member.moment {
        case .finished, .failed, .resting, .asleep:
            return session.recentAssistantMessages.last.map { oneParagraph($0.text) } ?? session.lastUserPrompt
        case .needsYou: return session.pendingQuestions.first?.question ?? member.caption
        case .working: return session.planProgress?.current ?? session.lastUserPrompt ?? member.caption
        }
    }

    static func oneParagraph(_ text: String) -> String {
        let plain = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            .map { String($0.characters) } ?? text
        return plain.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func since(_ member: FlockMember, session: SessionData?) -> Date? {
        switch member.moment {
        case .needsYou: member.waitingSince
        case .working: session?.promptSubmitTime ?? member.startedAt
        case .failed, .finished, .resting, .asleep: session?.lastTurnEndedAt ?? session?.lastActivity
        }
    }
}

/// "2m" that keeps itself right.
struct HomeSince: View {
    let date: Date

    var body: some View {
        TimelineView(.periodic(from: date, by: 60)) { context in
            Text(HomeTime.short(since: date, now: context.date)).monospacedDigit()
        }
    }
}
