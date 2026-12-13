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

        @MainActor
        static func current(left: NotchSlotContent, right: NotchSlotContent) -> Settings {
            Settings(
                left: left, right: right,
                usageEnabled: AppSettings.isUsageEnabled,
                showNowPlaying: AppSettings.showNowPlayingInNotch(in: .standard),
                closedNotch: .current(),
                lastUsedProvider: AppSettings.lastUsedAgentProvider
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
    /// The agent behind a current done or failed readout: the music and Focus islands show its creature in place of their art
    /// until the readout's dwell ends. A needs-you readout never sets it; that case steps the island aside instead.
    var islandAgent: Sprite?
    var needsYouCount: Int
    /// The ear whose creature carries the count; nil below two waiting agents or when no ear shows a waiting creature.
    var countSide: Side?
    var rollCallSide: Side
    /// Every session but the roll call's lead creature.
    var rollCallMoods: [PetMood]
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
                provider: session.provider, emotion: session.mascotEmotion
            )
        }

        var left = sprite(settings.left, excluding: settings.right.spriteProvider)
        let right = sprite(settings.right, excluding: settings.left.spriteProvider)
        let needsYouCount = sessions.filter { $0.state.task == .waiting }.count
        // D1: with no creature in either slot a waiting agent would leave no trace, so the left slot lends itself until it is answered.
        var leftIsTemporary = false
        // D2: agent attention leads the island. Done and failed swap the art for the creature; needs-you steps the island aside.
        let islandAgent = readout.flatMap { r in
            r.status == .needsYou ? nil : sessions.first(where: { $0.id == r.sessionId }).flatMap(sprite(of:))
        }
        if needsYouCount > 0, left == nil, right == nil, let waiting = sessions.first(where: { $0.state.task == .waiting }) {
            left = sprite(of: waiting)
            leftIsTemporary = left != nil
        }
        let leftWaits = left?.state.task == .waiting
        let rightWaits = right?.state.task == .waiting

        // One waiting agent is already the mascot's "!"; the count says something new only from two.
        let countSide: Side? = needsYouCount < 2 ? nil : (leftWaits ? .left : (rightWaits ? .right : nil))
        let rollCallSide: Side = right != nil ? .right : .left
        let lead = rollCallSide == .right ? right : left
        let moods = sessions
            .filter { $0.id != lead?.sessionId }
            .map { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) }
        let showsRollCall = !isExpanded && readout == nil && lead != nil

        let ringSession = left.flatMap { s in sessions.first { $0.id == s.sessionId } }
            ?? right.flatMap { s in sessions.first { $0.id == s.sessionId } }
            ?? picker.effective
        return EarModel(
            left: left, right: right,
            leftIsTemporary: leftIsTemporary,
            islandAgent: islandAgent,
            needsYouCount: needsYouCount,
            countSide: countSide,
            rollCallSide: rollCallSide,
            rollCallMoods: moods,
            rollCallShown: showsRollCall ? moods.count : 0,
            leakSide: leftWaits == rightWaits ? .both : (leftWaits ? .left : .right),
            showsSetupPlaceholder: isSetupShowing && sessions.isEmpty,
            ringSessionId: ringSession?.id,
            ringProvider: ringSession?.provider ?? settings.lastUsedProvider,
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
            case .nothing, .ring, .line, .agenda: nil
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
    /// The percentage shown beside the ring; only an ear showing the ring or agenda reserves it, and a text readout hides it.
    var percent: Int?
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
        override: NotchContentView.CollapsedRingContent? = nil
    ) -> EarRingModel {
        let content: NotchContentView.CollapsedRingContent? = override ?? window.map { .percentage($0.percentage) } ?? fallback
        var percent: Int?
        if [left, right].contains(where: { $0 == .ring || $0 == .agenda }), case .percentage(let value)? = content {
            percent = EarLayout.visiblePercent(min(max(value, 0), 100), readoutShowing: readoutShowsText)
        }
        let lineChosen = left == .line || right == .line
        return EarRingModel(
            content: content,
            percent: percent,
            windowTooltip: window?.tooltip(),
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
        claude: ClaudeUsageService = .shared,
        codex: CodexUsageService = .shared,
        devin: DevinUsageService = .shared,
        claudeServices: ClaudeUsageServices = .shared
    ) -> EarRingModel {
        let debug = DebugEarHooks.ringContent
        guard AppSettings.isUsageEnabled else {
            return make(left: left, right: right, window: nil, fallback: nil, providerIsStale: false, readoutShowsText: readoutShowsText, readoutStatus: readoutStatus, override: debug)
        }
        let provider = ears.ringProvider
        let window = UsageWindow.tightest(defaultClaude: claude, codex: codex, devin: devin, preferring: provider)
        let ringClaude = claudeServices.service(forSession: ringSession)
        let fallback = NotchContentView.collapsedRingContent(
            isUsageEnabled: true,
            usage: ProviderUsages.make(claude: ringClaude, codex: codex, devin: devin)[provider]
        )
        let stale: Bool = switch provider {
        case .claude: ringClaude.isUsageStale
        case .codex: codex.isUsageStale
        case .devin: devin.isUsageStale
        case .antigravity: false
        }
        return make(left: left, right: right, window: window, fallback: fallback, providerIsStale: stale, readoutShowsText: readoutShowsText, readoutStatus: readoutStatus, override: debug)
    }
}
