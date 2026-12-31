import Foundation

/// Everything the closed notch's ears derive from the session list, as one `Equatable` value.
/// An event that leaves every ear value unchanged builds an equal model, so a view holding it as state
/// is not invalidated by it. Pure: the sessions arrive as an ordered list plus a settings snapshot,
/// so a store that merges more agents into the list can feed it unchanged.
struct EarModel: Equatable {
    typealias Sprite = NotchContentView.HeaderSpriteContent

    enum Side: Equatable { case left, right }

    /// The plain-defaults values the ears read, kept in the model so they refresh when it is rebuilt.
    struct Defaults: Equatable {
        var usageEnabled: Bool
        var showNowPlaying: Bool
        var closedNotch: ClosedNotchMode.Settings
    }

    /// The input snapshot: the two slots plus the plain-defaults reads.
    struct Settings {
        var left: NotchSlotContent
        var right: NotchSlotContent
        var usageEnabled: Bool
        var showNowPlaying: Bool
        var closedNotch: ClosedNotchMode.Settings
        var lastUsedProvider: AgentProvider
        /// The provider the ring is set to; nil is Automatic.
        var chosenRingProvider: AgentProvider? = nil

        @MainActor
        static func current(left: NotchSlotContent, right: NotchSlotContent, chosenRingProvider: AgentProvider?) -> Settings {
            Settings(
                left: left, right: right,
                usageEnabled: AppSettings.isUsageEnabled,
                showNowPlaying: AppSettings.showNowPlayingInNotch(in: .standard),
                closedNotch: .current(),
                lastUsedProvider: AppSettings.lastUsedAgentProvider,
                chosenRingProvider: chosenRingProvider
            )
        }
    }

    /// The user's pinned session, as `SessionStore` records it.
    struct Selection: Equatable {
        var key: ProviderSessionKey
        var at: Date?
    }

    var left: Sprite?
    var right: Sprite?
    /// True when `left` is a waiting agent's creature standing in for a slot that shows none (D1): the row draws it
    /// instead of the chosen content until the request is answered.
    var leftIsTemporary = false
    var needsYouCount: Int
    /// The ear whose creature carries the count; nil below two waiting agents or when no ear shows a waiting creature.
    var countSide: Side?
    var rollCallSide: Side
    /// Every session but the roll call's lead creature.
    var rollCallMoods: [PetMood]
    /// Parallel to `rollCallMoods`: the finished-but-unseen mark each dot carries.
    var rollCallUnseen: [UnseenFinish?]
    /// The up-to-four agents a side set to "Other agents" draws; empty when neither is.
    var others: [Sprite] = []
    /// How many roll-call dots show: none while a readout shows or the panel is expanded.
    var rollCallShown: Int
    var leakSide: NotchEarSide
    /// Before setup finishes there are no agents: the left ear shows a resting creature.
    var showsSetupPlaceholder: Bool
    var ringSessionId: String?
    var ringProvider: AgentProvider
    var defaults: Defaults

    /// - Parameters:
    ///   - sessions: Already ordered the way `SessionStore.sortedSessions` orders them.
    ///   - label: A session's short name, numbered when another shares it (`SessionStore.shortLabel(for:)`).
    static func make(
        sessions: [SessionData],
        selection: Selection?,
        label: (SessionData) -> String,
        readout: EarReadout?,
        settings: Settings,
        isExpanded: Bool,
        isSetupShowing: Bool
    ) -> EarModel {
        let picker = Picker(sessions: sessions, selection: selection)
        let labels = sessions.map(label)
        let numbers = MonogramLabel.numbers(for: labels)

        func sprite(_ content: NotchSlotContent, excluding excluded: AgentProvider?) -> Sprite? {
            picker.session(for: content, excluding: excluded, readout: readout).flatMap(sprite(of:))
        }

        func sprite(of session: SessionData) -> Sprite? {
            guard let index = sessions.firstIndex(where: { $0 === session }) else { return nil }
            return Sprite(
                state: session.state, isProcessing: session.isProcessing,
                label: labels[index], labelNumber: numbers[index],
                sessionId: session.id, waitingSince: session.waitingSince,
                provider: session.provider, emotion: session.mascotEmotion, unseen: session.unseen
            )
        }

        var left = sprite(settings.left, excluding: settings.right.spriteProvider)
        let right = sprite(settings.right, excluding: settings.left.spriteProvider)
        let needsYouCount = sessions.filter { $0.state.task == .waiting }.count
        // D1: when no ear shows a waiting creature (none at all, or only calm ones such as a provider-pinned slot whose own
        // agent is quiet) a waiting agent would leave no trace, so the left slot lends itself until it is answered.
        var leftIsTemporary = false
        if needsYouCount > 0, left?.state.task != .waiting, right?.state.task != .waiting, let waiting = sessions.first(where: { $0.state.task == .waiting }) {
            left = sprite(of: waiting)
            leftIsTemporary = left != nil
        }
        let leftWaits = left?.state.task == .waiting
        let rightWaits = right?.state.task == .waiting

        // One waiting agent is already the mascot's "!"; the count says something new only from two.
        let countSide: Side? = needsYouCount < 2 ? nil : (leftWaits ? .left : (rightWaits ? .right : nil))
        let rollCallSide: Side = right != nil ? .right : .left
        let lead = rollCallSide == .right ? right : left
        let others = sessions.filter { $0.id != lead?.sessionId }
        let moods = others.map { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) }
        // The small creatures say what the dots would.
        let showsOthers = settings.left == .others || settings.right == .others
        let showsRollCall = !isExpanded && readout == nil && lead != nil && !showsOthers

        let ringSession = left.flatMap { s in sessions.first { $0.id == s.sessionId } }
            ?? right.flatMap { s in sessions.first { $0.id == s.sessionId } }
            ?? picker.effective
        return EarModel(
            left: left, right: right,
            leftIsTemporary: leftIsTemporary,
            needsYouCount: needsYouCount,
            countSide: countSide,
            rollCallSide: rollCallSide,
            rollCallMoods: moods,
            rollCallUnseen: others.map(\.unseen),
            others: showsOthers ? SessionStore.needsYouFirst(others).prefix(4).compactMap(sprite(of:)) : [],
            rollCallShown: showsRollCall ? moods.count : 0,
            leakSide: leftWaits == rightWaits ? .both : (leftWaits ? .left : .right),
            showsSetupPlaceholder: isSetupShowing && sessions.isEmpty,
            ringSessionId: ringSession?.id,
            ringProvider: settings.chosenRingProvider ?? ringSession?.provider ?? settings.lastUsedProvider,
            defaults: Defaults(usageEnabled: settings.usageEnabled, showNowPlaying: settings.showNowPlaying, closedNotch: settings.closedNotch)
        )
    }

    /// `SessionStore`'s lead-session rules, over a plain ordered list.
    private struct Picker {
        let sessions: [SessionData]
        let selected: SessionData?
        let pinned: SessionData?

        init(sessions: [SessionData], selection: Selection?) {
            self.sessions = sessions
            let selected = selection.flatMap { s in sessions.first { $0.sessionKey == s.key } }
            self.selected = selected
            self.pinned = SessionStore.pinnedSession(
                selected: selected,
                selectedAt: selection?.at,
                otherSessionActivities: sessions.filter { $0 !== selected }.map(\.lastActivity)
            )
        }

        /// The selected session, else the only one, else the first in order.
        var effective: SessionData? {
            selected ?? sessions.first
        }

        func session(for content: NotchSlotContent, excluding excluded: AgentProvider?, readout: EarReadout?) -> SessionData? {
            switch content {
            case .claude: lead(for: .claude)
            case .codex: lead(for: .codex)
            case .devin: lead(for: .devin)
            case .latest: readoutSession(readout, excluding: excluded) ?? lead(excluding: excluded)
            case .nothing, .ring, .line, .agenda, .others: nil
            }
        }

        /// A session that needs you always wins over the latest.
        private func lead(for provider: AgentProvider) -> SessionData? {
            sessions.first { $0.provider == provider && $0.task == .waiting }
                ?? sessions.first { $0.provider == provider }
        }

        private func lead(excluding provider: AgentProvider?) -> SessionData? {
            sessions.first { $0.provider != provider && $0.task == .waiting } ?? latest(excluding: provider)
        }

        private func latest(excluding provider: AgentProvider?) -> SessionData? {
            if let pinned, pinned.provider != provider { return pinned }
            return sessions.first { $0.provider != provider }
        }

        /// While a readout shows, the creature beside it is the session it names, not whichever agent leads the fleet.
        private func readoutSession(_ readout: EarReadout?, excluding excluded: AgentProvider?) -> SessionData? {
            guard let readout,
                  let session = sessions.first(where: { $0.id == readout.sessionId }),
                  session.provider != excluded else { return nil }
            return session
        }
    }
}

/// The closed-notch ring, resolved once per pass from the usage services and the ring's session.
struct EarRingModel: Equatable {
    var content: NotchContentView.CollapsedRingContent?
    /// The percentage shown beside the ring; only an ear showing the ring or agenda reserves it, a text readout hides it,
    /// and the compact idle notch draws no ears, so it reserves nothing.
    var percent: Int?
    /// The text beside the ring: `percent` as "62%", or the minutes left when the pace runs out before reset (`CollapsedRingLabel`).
    var label: String?
    var windowTooltip: String?
    var paceFraction: Double?
    var isStale: Bool
    var isVisible: Bool
    /// D4: a done or failed readout is showing beside the ring, so the ring fades back and the word is the focus.
    var isDimmed = false

    static let dimmedOpacity = 0.4

    /// The pure shaping: `window` is the tightest fresh window, `fallback` the ring provider's own usage
    /// when no window qualifies, `providerIsStale` that provider's flag.
    static func make(
        left: NotchSlotContent,
        right: NotchSlotContent,
        window: UsageWindow?,
        fallback: NotchContentView.CollapsedRingContent?,
        providerIsStale: Bool,
        readoutShowsText: Bool,
        readoutStatus: EarReadout.Status? = nil,
        showsEars: Bool = true,
        override: NotchContentView.CollapsedRingContent? = nil,
        minutesLeftProjected: Int? = nil,
        minutesToReset: Int? = nil
    ) -> EarRingModel {
        let content: NotchContentView.CollapsedRingContent? = override ?? window.map { .percentage($0.percentage) } ?? fallback
        var percent: Int?
        var label: String?
        if showsEars, [left, right].contains(where: { $0 == .ring || $0 == .agenda }), case .percentage(let value)? = content {
            percent = EarLayout.visiblePercent(min(max(value, 0), 100), readoutShowing: readoutShowsText)
            label = percent.map { CollapsedRingLabel.text(percent: $0, minutesLeftProjected: minutesLeftProjected, minutesToReset: minutesToReset) }
        }
        let lineChosen = left == .line || right == .line
        let runsOut = CollapsedRingLabel.runOutMinutes(minutesLeftProjected: minutesLeftProjected, minutesToReset: minutesToReset)
        return EarRingModel(
            content: content,
            percent: percent,
            label: label,
            windowTooltip: window?.tooltip(runsOutInMinutes: runsOut),
            paceFraction: window.flatMap { UsageMetrics.paceFraction(for: $0) },
            isStale: window == nil && providerIsStale,
            isVisible: (left == .ring || right == .ring || lineChosen) && content != nil,
            isDimmed: readoutStatus == .done || readoutStatus == .failed
        )
    }

    /// Reads the usage services for the ring's session and shapes the result.
    @MainActor
    static func make(
        ears: EarModel,
        ringSession: SessionData?,
        left: NotchSlotContent,
        right: NotchSlotContent,
        readoutShowsText: Bool,
        readoutStatus: EarReadout.Status? = nil,
        showsEars: Bool = true,
        claude: ClaudeUsageService = .shared,
        codex: CodexUsageService = .shared,
        devin: DevinUsageService = .shared,
        claudeServices: ClaudeUsageServices = .shared,
        only: AgentProvider?
    ) -> EarRingModel {
        let debug = DebugEarHooks.ringContent
        // `ears` catches up one pass after the setting changes, so the choice is read here too.
        let provider = only ?? ears.ringProvider
        let window = UsageWindow.tightest(defaultClaude: claude, codex: codex, devin: devin, preferring: provider, only: only)
        let ringClaude = claudeServices.service(forSession: ringSession)
        let ringUsage = ProviderUsages.make(claude: ringClaude, codex: codex, devin: devin)[provider]
        let fallback = NotchContentView.collapsedRingContent(isUsageEnabled: ringUsage?.isEnabled ?? false, usage: ringUsage)
        // The session window is pinned at 100% while on extra usage, so the extra usage budget is the reading that still moves.
        if let extraPercent = extraUsagePercent(
            behind: window, claudeServices: claudeServices.enabledServices(replacingDefaultWith: claude)
        ) {
            return make(left: left, right: right, window: nil, fallback: .percentage(extraPercent), providerIsStale: false, readoutShowsText: readoutShowsText, readoutStatus: readoutStatus, showsEars: showsEars, override: debug)
        }
        let stale: Bool = switch provider {
        case .claude: ringClaude.isUsageStale
        case .codex: codex.isUsageStale
        case .devin: devin.isUsageStale
        case .cursor, .opencode, .gemini, .copilot, .antigravity: false
        }
        // The pace projection reads the samples `UsagePaceStore` already keeps for the ring's window; no timer of its own.
        let now = Date()
        var minutesLeftProjected: Int?
        var minutesToReset: Int?
        if let window, let key = paceKey(for: window, claudeServices: claudeServices.enabledServices(replacingDefaultWith: claude)) {
            let resetDate = window.period.resetDate
            minutesToReset = resetDate.map { Int((($0.timeIntervalSince(now)) / 60).rounded(.down)) }
            minutesLeftProjected = UsagePaceStore.shared.minutesLeft(key: key, now: now, resetsAt: resetDate).map { Int($0.rounded()) }
        }
        return make(left: left, right: right, window: window, fallback: fallback, providerIsStale: stale, readoutShowsText: readoutShowsText, readoutStatus: readoutStatus, showsEars: showsEars, override: debug, minutesLeftProjected: minutesLeftProjected, minutesToReset: minutesToReset)
    }

    /// The extra usage budget used, when `window` is a Claude session window whose account is on extra usage.
    /// Headers refreshes carry no extra usage amounts, so a held-over budget would read as fresh while spend continues.
    @MainActor
    static func extraUsagePercent(behind window: UsageWindow?, claudeServices: [ClaudeUsageService]) -> Int? {
        guard let window, window.source == .claude, !window.isWeekly,
              let service = claudeServices.first(where: { $0.windows.contains(window) }),
              service.isUsingExtraUsage, !service.isWeeklyUsageHeldOver,
              let display = UsageMetrics.extraUsageDisplay(service.currentExtraUsage) else { return nil }
        return display.percentUsed
    }

    /// The pace series a ring window is recorded under. Only session windows are recorded (`UsagePaceStore`), so a weekly one has none.
    @MainActor
    private static func paceKey(for window: UsageWindow, claudeServices: [ClaudeUsageService]) -> String? {
        guard !window.isWeekly else { return nil }
        switch window.source {
        case .claude: return claudeServices.first { $0.windows.contains(window) }.map(UsagePaceStore.claudeKey(for:))
        case .codex, .devin: return window.source.rawValue
        case .cursor, .opencode, .gemini, .copilot, .antigravity: return nil
        }
    }
}
