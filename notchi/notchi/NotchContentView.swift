import SwiftUI

private let cornerRadiusInsets = (
    opened: (top: CGFloat(19), bottom: CGFloat(24)),
    closed: NotchConstants.closedCornerRadii
)

/// Where a 15pt mascot stands in the closed-notch band so its taller art stays whole.
struct EarArtFit: ViewModifier {
    let shift: CGFloat
    let scale: CGFloat

    static let size: CGFloat = 15
    static let margin: CGFloat = 2

    /// The feet sit about 6pt under the band's middle; the art may rise to `margin` from the top and the feet drop to `margin` from the bottom.
    static func make(overhang: CGFloat, bandHeight: CGFloat) -> EarArtFit {
        guard overhang > 0 else { return EarArtFit(shift: 0, scale: 1) }
        let art = size + overhang
        let feet = bandHeight / 2 + 6
        let room = bandHeight - 2 * margin
        let scale = min(1, room / art)
        let top = feet - art * scale
        let shift = max(0, min(margin - top, bandHeight - margin - feet))
        return EarArtFit(shift: shift, scale: scale)
    }

    func body(content: Content) -> some View {
        content.scaleEffect(scale, anchor: .bottom).offset(y: shift)
    }
}

private enum HeaderSpriteFadeTiming {
    // Must outlast the header sprite fade-out (0.05s delay + 0.14s duration) before pausing timelines.
    static let expandSettleDelay: Duration = .milliseconds(220)
    static let headerSpriteFadeOutDelay = 0.05
    static let headerSpriteFadeOutDuration = 0.14
    static let headerSpriteFadeInDuration = 0.16
}

struct NotchContentView: View {
    private enum NotchSide {
        case left, right
    }

    struct HeaderSpriteContent: Equatable {
        let state: NotchiState
        let isProcessing: Bool
        var label: String? = nil
        var labelNumber: Int? = nil
        var sessionId: String? = nil
        var waitingSince: Date? = nil
        var provider: AgentProvider? = nil
        var emotion: MascotEmotion.Kind = .neutral

        init(
            state: NotchiState, isProcessing: Bool = false, label: String? = nil, labelNumber: Int? = nil,
            sessionId: String? = nil, waitingSince: Date? = nil,
            provider: AgentProvider? = nil, emotion: MascotEmotion.Kind = .neutral
        ) {
            self.state = state
            self.isProcessing = isProcessing
            self.label = label
            self.labelNumber = labelNumber
            self.sessionId = sessionId
            self.waitingSince = waitingSince
            self.provider = provider
            self.emotion = emotion
        }
    }

    var stateMachine: NotchiStateMachine = .shared
    var panelManager: NotchPanelManager = .shared
    var usageService: ClaudeUsageService = .shared
    var codexUsageService: CodexUsageService = .shared
    var devinUsageService: DevinUsageService = .shared
    var haptics: HapticService = .shared
    var earReadouts: EarReadoutController = .shared
    var animationVisibility: AnimationVisibility = .shared
    @Environment(\.accessibilityReduceMotion) var accessibilityReduceMotion
    @AppStorage(AppSettings.notchLeftContentKey) private var leftContentRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightContentRaw = NotchSlotContent.ring.rawValue
    @State private var showingPanelSettings = false
    @State private var showsWakeGlow = false
    @State private var wakeGlowOpacity = 0.0
    @MainActor private static var hasPlayedWakeGlow = false
    @State private var leakOpacity = 0.0
    @State private var leakGeneration = 0
    @State private var leakSide = NotchEarSide.both
    @State private var settingsPath: [SettingsScreen] = []
    @State private var showingUsageDetail = false
    @State private var usageDetailProvider: AgentProvider?
    @State private var usageDetailClaudeAccountId: String?
    @State private var usageDetailTab: UsageDetailView.UsageTab?
    @State private var showingSessionActivity = false
    @State private var auxPage: AuxPage?
    // Sound pickers also write this key, so read it live rather than caching it at launch.
    @AppStorage(AppSettings.isMutedKey) private var isMuted = false
    @State private var hoveredSessionId: String?
    @State private var selectedHooklessMemberId: String?
    @State private var headerSettleGeneration = 0
    // Set once the expanded panel has finished fading out the collapsed header sprites.
    @State private var hasExpandedPanelSettled = false

    private var sessionStore: SessionStore {
        stateMachine.sessionStore
    }

    private var activeSession: SessionData? {
        sessionStore.effectiveSession
    }

    private var notchSize: CGSize { panelManager.notchSize }
    private var isExpanded: Bool { panelManager.isExpanded }
    private var collapsedMode: NotchPanelManager.CollapsedMode { panelManager.collapsedMode }
    private var isIsland: Bool { panelManager.isIsland }
    private var isCompactIdle: Bool { !isExpanded && !isIsland && collapsedMode == .compactIdle }
    private var leftContent: NotchSlotContent {
        NotchSlotContent(rawValue: leftContentRaw) ?? .latest
    }

    private var rightContent: NotchSlotContent {
        NotchSlotContent(rawValue: rightContentRaw) ?? .ring
    }

    private func spriteContent(for content: NotchSlotContent, side: NotchSide) -> HeaderSpriteContent? {
        let excluded = (side == .left ? rightContent : leftContent).spriteProvider
        if let session = sessionForSprite(content, excluding: excluded) {
            let sessions = sessionStore.sortedSessions
            let number = sessions.firstIndex { $0 === session }
                .flatMap { MonogramLabel.numbers(for: sessions.map { sessionStore.shortLabel(for: $0) })[$0] }
            return HeaderSpriteContent(
                state: session.state, isProcessing: session.isProcessing,
                label: sessionStore.shortLabel(for: session), labelNumber: number,
                sessionId: session.id, waitingSince: session.waitingSince,
                provider: session.provider, emotion: session.mascotEmotion
            )
        }
        return nil
    }

    private func sessionForSprite(_ content: NotchSlotContent, excluding excluded: AgentProvider?) -> SessionData? {
        switch content {
        case .claude: sessionStore.leadSession(for: .claude)
        case .codex: sessionStore.leadSession(for: .codex)
        case .devin: sessionStore.leadSession(for: .devin)
        case .latest: readoutSession(excluding: excluded) ?? sessionStore.leadSession(excluding: excluded)
        case .nothing, .ring, .line, .agenda: nil
        }
    }

    /// While a readout shows, the creature beside it is the session it names, not whichever agent leads the fleet.
    private func readoutSession(excluding excluded: AgentProvider?) -> SessionData? {
        guard let readout = earReadouts.current,
              let session = sessionStore.sortedSessions.first(where: { $0.id == readout.sessionId }),
              session.provider != excluded else { return nil }
        return session
    }

    private var collapsedHoverHorizontalInset: CGFloat {
        !isExpanded && panelManager.isCollapsedHovered
            ? NotchPanelManager.collapsedHoverHorizontalInset
            : 0
    }

    private var collapsedHoverBottomInset: CGFloat {
        !isExpanded && panelManager.isCollapsedHovered
            ? NotchPanelManager.collapsedHoverBottomInset
            : 0
    }

    private var earGrowthLeft: CGFloat {
        isExpanded || isIsland ? 0 : panelManager.earGrowthLeft
    }

    private var earGrowthRight: CGFloat {
        isExpanded || isIsland ? 0 : panelManager.earGrowthRight
    }

    /// Unequal growth would slide the notch off the camera by half the difference; this slides it back.
    private var earCentering: CGFloat { (earGrowthRight - earGrowthLeft) / 2 }

    private var earSnapshots: [EarSessionSnapshot] {
        sessionStore.sortedSessions.map(EarSessionSnapshot.init(session:))
    }

    private var earAnimation: Animation? {
        Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: accessibilityReduceMotion)
    }

    private var isStill: Bool { ThemeStore.shared.resolved.motion == .still }

    /// Reduce Motion and the Still style both change things instantly.
    private var motionOff: Bool { accessibilityReduceMotion || isStill }

    private var earTextAnimation: Animation? {
        if isStill { return nil }
        return accessibilityReduceMotion ? .easeInOut(duration: 0.15) : earAnimation
    }

    private var panelAnimation: Animation? {
        if isStill { return nil }
        if accessibilityReduceMotion { return .easeInOut(duration: 0.15) }
        let damping = Motion.damping(ThemeStore.shared.resolved.motion, reduceMotion: false) ?? 1
        return .spring(response: isExpanded ? 0.5 : 0.36, dampingFraction: damping)
    }

    /// The island grows with the pop spring and shrinks with the select spring; Reduce Motion and Still show it instantly.
    private var islandAnimation: Animation? {
        let motion = ThemeStore.shared.resolved.motion
        return isIsland ? Motion.pop(motion, reduceMotion: accessibilityReduceMotion) : Motion.select(motion, reduceMotion: accessibilityReduceMotion)
    }

    private var collapsedHoverAnimation: Animation? {
        Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: accessibilityReduceMotion)
    }

    private var expandedChromeTransition: AnyTransition {
        if isStill { return .identity }
        return .asymmetric(
            insertion: .offset(y: accessibilityReduceMotion ? 0 : -12)
                .combined(with: .opacity)
                .animation(.easeOut(duration: 0.22).delay(0.08)),
            removal: .offset(y: accessibilityReduceMotion ? 0 : -6)
                .combined(with: .opacity)
                .animation(.easeIn(duration: 0.12))
        )
    }

    private var expandedHeaderTransition: AnyTransition {
        if isStill { return .identity }
        return .asymmetric(
            insertion: .offset(y: accessibilityReduceMotion ? 0 : -8)
                .combined(with: .opacity)
                .animation(.easeOut(duration: 0.2).delay(0.12)),
            removal: .offset(y: accessibilityReduceMotion ? 0 : -4)
                .combined(with: .opacity)
                .animation(.easeIn(duration: 0.1))
        )
    }

    private var collapsedHeaderSpriteVisibilityAnimation: Animation? {
        if isStill { return nil }
        return isExpanded
            ? .easeOut(duration: HeaderSpriteFadeTiming.headerSpriteFadeOutDuration).delay(HeaderSpriteFadeTiming.headerSpriteFadeOutDelay)
            : .easeOut(duration: HeaderSpriteFadeTiming.headerSpriteFadeInDuration)
    }

    private var collapsedHeaderSpriteScale: CGFloat {
        let hoverScale: CGFloat = !motionOff && !isExpanded && panelManager.isCollapsedHovered ? 1.08 : 1
        return hoverScale * Self.headerSpriteFitScale(
            notchHeight: notchSize.height,
            screenHasNotch: panelManager.screenHasNotch
        )
    }

    static func headerSpriteFitScale(notchHeight: CGFloat, screenHasNotch: Bool) -> CGFloat {
        guard !screenHasNotch else { return 1 }
        let referenceNotchHeight: CGFloat = 38
        let minimumScale: CGFloat = 0.8
        return min(1, max(minimumScale, notchHeight / referenceNotchHeight))
    }

    private var collapsedHeaderSpriteOffsetX: CGFloat {
        let baseOffset: CGFloat = 15
        guard !motionOff, !isExpanded && panelManager.isCollapsedHovered else { return baseOffset }
        return baseOffset + 6
    }

    private func ringOffsetX(side: NotchSide) -> CGFloat {
        var magnitude = NotchConstants.earIconOffset(sideWidth: sideWidth)
        if !motionOff, !isExpanded && panelManager.isCollapsedHovered {
            magnitude += 6
        }
        return side == .left ? -magnitude : magnitude
    }

    private func spriteOffsetX(side: NotchSide) -> CGFloat {
        side == .left ? -collapsedHeaderSpriteOffsetX : collapsedHeaderSpriteOffsetX
    }

    /// The widest focus or meeting label that stays inside the black: the label is centred on the slot and shifted out by 17pt,
    /// so its outer half has the shape's side inset plus the slot's outer half, less that shift and a 7pt margin (measured against the drawn shape).
    private var agendaFitWidth: CGFloat {
        2 * max(0, cornerRadiusInsets.closed.bottom + sideWidth / 2 - collapsedHeaderSpriteOffsetX - 2 - 7)
    }

    // The faded-out header sprite stays in the tree so collapsing fades it back in unchanged,
    // but its timelines would keep ticking at full rate, so pause them.
    private var isCollapsedHeaderSpriteAnimationPaused: Bool {
        animationVisibility.isPaused || (isExpanded && hasExpandedPanelSettled)
    }

    private var sideWidth: CGFloat {
        NotchConstants.sideWidth(notchHeight: notchSize.height)
    }

    private var collapsedSpriteSession: SessionData? {
        sessionForSprite(leftContent, excluding: rightContent.spriteProvider)
            ?? sessionForSprite(rightContent, excluding: leftContent.spriteProvider)
    }

    private var ringProvider: AgentProvider {
        Self.collapsedRingProvider(
            spriteSession: collapsedSpriteSession,
            effectiveSession: activeSession,
            lastUsedProvider: AppSettings.lastUsedAgentProvider
        )
    }

    private var ringClaudeUsageService: ClaudeUsageService {
        ClaudeUsageServices.shared.service(forSession: collapsedSpriteSession ?? activeSession)
    }

    private var ringIsStale: Bool {
        switch ringProvider {
        case .claude: ringClaudeUsageService.isUsageStale
        case .codex: codexUsageService.isUsageStale
        case .devin: devinUsageService.isUsageStale
        }
    }

    /// The fullest fresh window across all providers and Claude accounts, as the Usage limits strip lists them.
    private var tightestWindow: UsageWindow? {
        guard AppSettings.isUsageEnabled else { return nil }
        return UsageWindow.tightest(
            defaultClaude: usageService,
            codex: codexUsageService,
            devin: devinUsageService,
            preferring: ringProvider
        )
    }

    private var collapsedRingContent: CollapsedRingContent? {
        DebugEarHooks.ringContent ?? CollapsedRing.content(for: collapsedSpriteSession ?? activeSession, claude: usageService, codex: codexUsageService, devin: devinUsageService)
    }

    private var isCollapsedRingVisible: Bool {
        (leftContent == .ring || rightContent == .ring || isUsageLineChosen) && collapsedRingContent != nil
    }

    private var isUsageLineChosen: Bool { leftContent == .line || rightContent == .line }

    /// Hidden under the wake glow and the needs-you leak, which light the same edge.
    private var showsUsageLine: Bool {
        isUsageLineChosen && !isExpanded && !showsWakeGlow && leakOpacity == 0 && shownIsland == nil
    }

    private var compactContentWidth: CGFloat {
        max(0, panelManager.compactNotchRect.width - (cornerRadiusInsets.closed.bottom * 2))
    }

    private var topCornerRadius: CGFloat {
        isExpanded || isIsland ? cornerRadiusInsets.opened.top : cornerRadiusInsets.closed.top
    }

    private var bottomCornerRadius: CGFloat {
        isExpanded || isIsland ? cornerRadiusInsets.opened.bottom : cornerRadiusInsets.closed.bottom
    }

    /// Uses the system notch curve in collapsed mode when available.
    private var notchClipShape: AnyShape {
        if !isExpanded && !isIsland {
            if panelManager.isPillMode {
                return AnyShape(Capsule(style: .continuous))
            }
            if let systemPath = panelManager.systemNotchPath {
                return AnyShape(SystemNotchShape(cgPath: systemPath))
            }
        }
        return AnyShape(NotchShape(
            topCornerRadius: topCornerRadius,
            bottomCornerRadius: bottomCornerRadius
        ))
    }

    private var isHiddenForFullscreen: Bool {
        !isExpanded && panelManager.isHiddenForFullscreen
    }

    private var shouldShowBackButton: Bool {
        showingPanelSettings ||
        showingUsageDetail ||
        selectedHooklessMemberId != nil ||
        (sessionStore.activeSessionCount >= 2 && showingSessionActivity)
    }

    static let expandedHeaderTopPadding: CGFloat = 4

    static var expandedHeaderRowHeight: CGFloat {
        PanelHeaderButton.baseSize + expandedHeaderTopPadding
    }

    static func expandedPanelHeight(notchHeight: CGFloat) -> CGFloat {
        NotchConstants.expandedContentHeight(notchHeight: notchHeight)
    }

    private var panelScale: CGFloat { panelManager.panelScale }

    private var expandedPanelHeight: CGFloat {
        Self.expandedPanelHeight(notchHeight: notchSize.height)
    }

    /// Where the header buttons end at `scale`; the black band must reach at least that far or flat packs show them hanging off it.
    static func headerButtonsBottom(scale: CGFloat) -> CGFloat {
        let buttonScale: CGFloat = scale > 1 ? 17 / 16 : 1
        return (PanelHeaderButton.baseSize * buttonScale + expandedHeaderTopPadding) * scale
    }

    private var expandedBandHeight: CGFloat {
        panelManager.screenHasNotch
            ? max(ThemePalette.defaultBandHeight, Self.headerButtonsBottom(scale: panelScale))
            : min(ThemePalette.defaultBandHeight, notchSize.height * panelScale)
    }

    /// Once per launch: the notch wakes with a short lime glow. Skipped with Reduce Motion.
    private func playWakeGlow() async {
        let resolved = ThemeStore.shared.resolved
        guard !Self.hasPlayedWakeGlow, !accessibilityReduceMotion, resolved.glow != .off, resolved.motion != .still else { return }
        Self.hasPlayedWakeGlow = true
        showsWakeGlow = true
        try? await Task.sleep(for: .milliseconds(200))
        withAnimation(.easeOut(duration: 0.6)) { wakeGlowOpacity = 1 }
        try? await Task.sleep(for: .seconds(1.2))
        withAnimation(.easeInOut(duration: 1.2)) { wakeGlowOpacity = 0 }
        try? await Task.sleep(for: .seconds(1.2))
        showsWakeGlow = false
    }

    /// The closed notch's priority choice: needs-you, then Focus, then music, then the slots.
    private var islandMode: ClosedNotchMode {
        ClosedNotchMode.resolve(
            needsYou: needsYouCount > 0 || earReadouts.current?.status == .needsYou,
            focusPhase: FocusTimer.shared.phase,
            nowPlaying: NowPlayingService.shared.current,
            settings: .current()
        )
    }

    private var shownIsland: ClosedNotchMode? {
        let mode = islandMode
        return !isExpanded && !isIsland && mode.isIsland ? mode : nil
    }

    /// Now Playing only runs while the closed notch could still show music: nothing above it in the priority order is showing.
    private var wantsNowPlaying: Bool {
        isIsland || (!isExpanded && AppSettings.showNowPlayingInNotch(in: .standard) && [.music, .slots].contains(islandMode))
    }

    private var earOverlays: some View {
        ZStack(alignment: .top) {
            earReadoutOverlay
            islandEarsOverlay
            islandLineOverlay.frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var islandEarsOverlay: some View {
        if let mode = shownIsland {
            IslandEars(mode: mode, growth: islandGrowth, height: notchSize.height)
        }
    }

    @ViewBuilder
    private var islandLineOverlay: some View {
        if let mode = shownIsland { IslandProgressLine(mode: mode, shape: notchClipShape) }
    }

    private var islandGrowth: CGFloat {
        shownIsland.map { IslandLayout.growth(for: $0, timeWidth: IslandLayout.focusTimeWidth) } ?? 0
    }

    private var needsYouCount: Int {
        sessionStore.sortedSessions.filter { $0.state.task == .waiting }.count
    }

    /// The ear whose creature carries the needs-you count, or nil below two waiting agents or when no ear shows a waiting creature.
    private var countSide: NotchSide? {
        // One waiting agent is already the mascot's "!"; the count says something new only from two.
        guard needsYouCount >= 2 else { return nil }
        if earShowsNeedsYou(leftContent, side: .left) { return .left }
        return earShowsNeedsYou(rightContent, side: .right) ? .right : nil
    }

    /// The ring's percentage, shown beside the ring whenever an ear shows it. The agenda ear falls back to the ring,
    /// so it reserves the room too; a focus timer or meeting in it just leaves that room spare.
    private var ringPercent: Int? {
        guard [leftContent, rightContent].contains(where: { $0 == .ring || $0 == .agenda }), case .percentage(let value)? = collapsedRingContent else { return nil }
        let readoutShowing = earReadouts.current.map { !earReadouts.drawsAsLabels($0) } ?? false
        return EarLayout.visiblePercent(min(max(value, 0), 100), readoutShowing: readoutShowing)
    }

    /// What one ear gains for the labels it carries: the count, the percentage beside its ring and the roll call.
    private func earLabelGrowth(side: NotchSide) -> CGFloat {
        guard !isExpanded else { return 0 }
        let slot = side == .left ? leftContent : rightContent
        return EarLayout.labelGrowth(
            count: side == countSide ? needsYouCount : nil,
            percent: slot == .ring || slot == .agenda ? ringPercent : nil,
            dotsReach: side == rollCallSide ? RollCallDots.reach(others: rollCallShown) : 0,
            sideWidth: sideWidth, closedTop: cornerRadiusInsets.closed.top, closedBottom: cornerRadiusInsets.closed.bottom,
            spriteOffset: 15, ringOffset: sideWidth / 4 + cornerRadiusInsets.closed.top,
            ringHalf: collapsedRingContent.map { UsageRingView.outerRadius(for: $0, percentLabelOutside: true) } ?? 9
        )
    }

    /// The labels' growth per side, as one value so a change on either side reports once.
    private var earLabelGrowths: [CGFloat] { [earLabelGrowth(side: .left), earLabelGrowth(side: .right)] }

    private func earShowsNeedsYou(_ content: NotchSlotContent, side: NotchSide) -> Bool {
        spriteContent(for: content, side: side)?.state.task == .waiting
    }

    /// Once per new needs-you. Reduce Motion and Still hold the same beat as one still frame, then clear; no edge lingers.
    private func leakNeedsYouChanged(from old: Int, to new: Int) {
        let theme = ThemeStore.shared.resolved
        guard NotchNeedsYouLeak.isEnabled(theme) else { return }
        guard NotchNeedsYouLeak.shouldFire(previous: old, current: new, expanded: isExpanded) else { return }
        let animates = NotchNeedsYouLeak.animates(theme, reduceMotion: accessibilityReduceMotion)
        let left = earShowsNeedsYou(leftContent, side: .left), right = earShowsNeedsYou(rightContent, side: .right)
        leakSide = left == right ? .both : (left ? .left : .right)
        leakGeneration += 1
        let generation = leakGeneration
        Task {
            withAnimation(animates ? .easeOut(duration: 0.6) : nil) {
                leakOpacity = animates ? 1 : NotchNeedsYouLeak.steadyOpacity(count: new, expanded: false)
            }
            try? await Task.sleep(for: .seconds(0.6 + NotchNeedsYouLeak.hold))
            guard generation == leakGeneration else { return }
            withAnimation(animates ? .easeInOut(duration: 1.2) : nil) { leakOpacity = 0 }
        }
    }

    /// Opening the panel cancels a running swell or still frame.
    private func settleLeakIfNeeded() {
        guard NotchNeedsYouLeak.isEnabled(ThemeStore.shared.resolved) else { return }
        leakGeneration += 1
        leakOpacity = 0
    }

    var body: some View {
        VStack(spacing: 0) {
            notchLayout
        }
        .modifier(IslandHooks(growth: islandGrowth, wantsNowPlaying: wantsNowPlaying, mode: islandMode, isIsland: isIsland, onIslandOpen: { updateKeyboardFocus(for: true) }))
        .padding(
            .leading,
            isExpanded || isIsland
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.bottom + collapsedHoverHorizontalInset + earGrowthLeft
        )
        .padding(
            .trailing,
            isExpanded || isIsland
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.bottom + collapsedHoverHorizontalInset + earGrowthRight
        )
        .padding(.bottom, isExpanded ? 12 : (isIsland ? 0 : collapsedHoverBottomInset))
        .background {
            ZStack(alignment: .top) {
                ThemeStore.shared.resolved.palette.bandBlack
                if isExpanded {
                    GeometryReader { proxy in
                        NightPalette.panelBackground(
                            bandHeight: expandedBandHeight,
                            panelHeight: proxy.size.height
                        )
                    }
                    if FernPaperGrain.isEnabled(ThemeStore.shared.resolved) {
                        FernPaperGrainView(bandHeight: expandedBandHeight)
                    }
                }
            }
        }
        .overlay(alignment: .top) { earOverlays }
        .overlay {
            if showsUsageLine, let content = collapsedRingContent {
                let window = tightestWindow
                UsageLineView(content: content, shape: notchClipShape, isStale: window == nil && ringIsStale, windowLabel: window?.tooltip())
            }
        }
        .preferredColorScheme(ThemeStore.shared.resolved.colorScheme)
        .clipShape(notchClipShape)
        .overlay {
            if showsWakeGlow && !isExpanded {
                NotchWakeGlow(shape: notchClipShape, opacity: wakeGlowOpacity)
            }
        }
        .overlay {
            if !isExpanded, NotchNeedsYouLeak.isEnabled(ThemeStore.shared.resolved), leakOpacity > 0 {
                NotchNeedsYouLeakView(shape: notchClipShape, opacity: leakOpacity, side: leakSide)
            }
        }
        .shadow(
            color: isExpanded || isIsland
                ? .black.opacity(0.7)
                : (panelManager.isCollapsedHovered ? .black.opacity(0.3) : .clear),
            radius: 6
        )
        .padding(.top, panelManager.pillTopOffset)
        .offset(x: earCentering)
        .opacity(isHiddenForFullscreen ? 0 : 1)
        .allowsHitTesting(!isHiddenForFullscreen)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(panelAnimation, value: isExpanded)
        .animation(islandAnimation, value: panelManager.presentation)
        .animation(motionOff ? nil : .easeInOut(duration: 0.18), value: collapsedMode)
        .animation(collapsedHoverAnimation, value: panelManager.isCollapsedHovered)
        .animation(earAnimation, value: panelManager.earGrowthLeft)
        .animation(earAnimation, value: panelManager.earGrowthRight)
        .onChange(of: earLabelGrowths, initial: true) { _, growth in panelManager.setLabelGrowth(left: growth[0], right: growth[1]) }
        .animation(earTextAnimation, value: earReadouts.current)
        .animation(earTextAnimation, value: earReadouts.showsAsk)
        .animation(motionOff ? nil : .easeInOut(duration: 0.2), value: isHiddenForFullscreen)
        .task { await playWakeGlow() }
        .task { settleLeakIfNeeded() }
        .onChange(of: needsYouCount) { old, new in leakNeedsYouChanged(from: old, to: new) }
        .onChange(of: isExpanded) { _, _ in settleLeakIfNeeded() }
        .task { earReadouts.ingest(earSnapshots) }
        .onChange(of: earSnapshots) { _, snapshots in earReadouts.ingest(snapshots) }
        .onChange(of: panelManager.isCollapsedHovered) { _, hovered in
            // Reaching for a readout shouldn't erase it: hold it while the pointer is on the notch, clear it on the way out.
            if hovered { earReadouts.freeze() } else if earReadouts.isFrozen { earReadouts.cancel() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchiShouldCollapse)) { _ in
            // Esc steps out of a Settings sub-screen or usage detail first; otherwise it closes only.
            // A pending request is denied by its own control or Cmd-Delete.
            if (showingPanelSettings && !settingsPath.isEmpty) || showingUsageDetail {
                goBack()
            } else {
                panelManager.collapse()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchiOpenAsk)) { _ in
            showAskPage()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckOpenSession)) { note in
            guard let sessionId = note.object as? String else { return }
            openSession(sessionId)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckShowHatched)) { note in
            guard let sessionId = note.object as? String else { return }
            showInFleet(sessionId)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckMoveSelection)) { note in
            guard let direction = note.object as? Int else { return }
            // Up/Down only switch sessions from Fleet, not under Settings, usage detail or an aux page.
            guard !showingPanelSettings, auxPage == nil, !showingUsageDetail,
                  !SetupState.shared.isSetupShowing else { return }
            let sessions = sessionStore.needsYouFirstSessions
            guard !sessions.isEmpty else { return }
            let currentIndex = sessions.firstIndex { $0.id == sessionStore.selectedSessionId }
            let nextIndex: Int
            if let currentIndex {
                nextIndex = (currentIndex + direction + sessions.count) % sessions.count
            } else {
                nextIndex = direction >= 0 ? 0 : sessions.count - 1
            }
            auxPage = nil
            showingUsageDetail = false
            usageDetailProvider = nil
            sessionStore.selectSession(sessions[nextIndex].sessionKey)
            showingSessionActivity = true
            haptics.playSessionSelection()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckOpenPage)) { note in
            let route = note.object as? String ?? ""
            switch route {
            case "rewrite": showAskPage()
            case "day": showAskPage(); auxPage = Self.auxPage(forRoute: route)
            case "media": showAskPage(); auxPage = Self.auxPage(forRoute: route)
            case "dispatch": AskStore.shared.isAgentMode = true; showAskPage()
            case "settings":
                auxPage = nil
                showingUsageDetail = false
                showingSessionActivity = false
                settingsPath = []
                showingPanelSettings = true
            case "back": goBack()
            default:
                #if DEBUG
                if openDebugRoute(route) { break }
                #endif
                auxPage = nil
                showingUsageDetail = false
                showingPanelSettings = false
            }
        }
        .onChange(of: isExpanded) { _, expanded in
            updateHeaderSpriteSettledState(for: expanded)
            updateKeyboardFocus(for: expanded)
            if expanded { earReadouts.cancel() }
            if !expanded {
                showingPanelSettings = false
                settingsPath = []
                showingSessionActivity = false
                showingUsageDetail = false
                auxPage = nil
                usageDetailProvider = nil
                hoveredSessionId = nil
                selectedHooklessMemberId = nil
            }
        }
        // However usage closes (Back, Settings, collapsing), the ring's account only applies to the next ring click.
        .onChange(of: showingUsageDetail) { _, showing in
            if !showing {
                usageDetailClaudeAccountId = nil
                usageDetailTab = nil
            }
        }
        .onChange(of: sessionStore.activeSessionCount) { _, count in
            if count < 2 {
                showingSessionActivity = false
            }
        }
        .onChange(of: isCollapsedRingVisible) { _, _ in
            panelManager.refreshIdleMode()
        }
        .environment(\.isAnimationPaused, animationVisibility.isPaused)
    }

    /// The two ear lines sit in the width the shape gains, clear of the creature and ring. While an agent really waits
    /// the count and ring already speak for the right ear, so only the name line shows, on the left.
    @ViewBuilder
    private var earReadoutOverlay: some View {
        if !isExpanded, shownIsland == nil, let readout = earReadouts.current, max(earGrowthLeft, earGrowthRight) > 0 {
            let palette = ThemeStore.shared.resolved.palette
            let nameOnly = earReadouts.drawsAsLabels(readout)
            let status = EarLayout.statusLine(readout, showingAsk: earReadouts.showsAsk)
            HStack(spacing: 0) {
                earLine(readout.name, color: palette.bandInkSecondary, width: earGrowthLeft, reserve: panelManager.labelGrowthLeft, isStatus: false, readout: readout)
                Spacer(minLength: 0)
                if !nameOnly {
                    earLine(status, color: earStatusColor(readout.status), width: earGrowthRight, reserve: panelManager.labelGrowthRight, isStatus: true, isNeedsYou: readout.status == .needsYou, readout: readout)
                }
            }
            .frame(height: notchSize.height)
            .transition(.opacity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(nameOnly ? "\(readout.name), \(EarLayout.statusWord(readout.status))" : "\(readout.name), \(status)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openFromReadout(readout) }
        }
    }

    private func openFromReadout(_ readout: EarReadout) {
        earReadouts.cancel()
        openSession(readout.sessionId)
    }

    /// The name hugs the creature's side and the status the ring's, 8pt off each, so the words stay next to their icons;
    /// `reserve` is what a count or the roll call already holds on that side.
    private func earLine(_ text: String, color: Color, width: CGFloat, reserve: CGFloat, isStatus: Bool, isNeedsYou: Bool = false, readout: EarReadout) -> some View {
        Text(verbatim: text)
            .earText(isStatus: isStatus, isNeedsYou: isNeedsYou)
            .foregroundColor(color)
            .contentTransition(.opacity)
            .lineLimit(1)
            // A project name survives losing its middle; the status line or the ask reads from its start.
            .truncationMode(isStatus ? .tail : .middle)
            .padding(.leading, isStatus ? EarLayout.innerInset + reserve : EarLayout.outerInset)
            .padding(.trailing, isStatus ? EarLayout.outerInset : EarLayout.innerInset + reserve)
            .frame(width: width, alignment: isStatus ? .leading : .trailing)
            .contentShape(Rectangle())
            .onTapGesture { openFromReadout(readout) }
    }

    private func earStatusColor(_ status: EarReadout.Status) -> Color {
        let palette = ThemeStore.shared.resolved.palette
        switch status {
        case .needsYou: return palette.bandNeedsYou
        case .done: return palette.bandInkSecondary
        case .failed: return palette.bandFault
        }
    }

    @ViewBuilder
    private var notchLayout: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .center, spacing: 0) {
                headerRow
                    .frame(height: notchSize.height)
                    // The collapsed ears fade out while the panel is open; their buttons are not there to reach.
                    .accessibilityHidden(isExpanded)

                if isIsland {
                    IslandPlayerView(notchHeight: notchSize.height, scale: panelScale)
                        .environment(\.panelScale, panelScale)
                        .frame(
                            width: IslandPlayerLayout.width * panelScale - cornerRadiusInsets.opened.top * 2,
                            height: IslandPlayerLayout.bodyHeight * panelScale
                        )
                        .transition(expandedChromeTransition)
                }

                if isExpanded {
                    Spacer()
                        .frame(height: notchSize.height * (panelScale - 1))

                    ExpandedPanelView(
                        sessionStore: sessionStore,
                        usageService: usageService,
                        codexUsageService: CodexUsageService.shared,
                        devinUsageService: DevinUsageService.shared,
                        usageDetailProvider: usageDetailProvider,
                        usageDetailClaudeAccountId: usageDetailClaudeAccountId,
                        usageDetailTab: usageDetailTab,
                        showingSettings: $showingPanelSettings,
                        settingsPath: $settingsPath,
                        showingSessionActivity: $showingSessionActivity,
                        showingUsageDetail: $showingUsageDetail,
                        auxPage: $auxPage,
                        hoveredSessionId: $hoveredSessionId,
                        selectedHooklessMemberId: $selectedHooklessMemberId
                    )
                    .environment(\.panelScale, panelScale)
                    .frame(
                        width: NotchConstants.expandedPanelContentWidth * panelScale,
                        height: expandedPanelHeight * panelScale
                    )
                    .transition(expandedChromeTransition)
                }
            }

            if isExpanded {
                HStack {
                    HStack(spacing: 8 * panelScale) {
                        if shouldShowBackButton {
                            PanelHeaderButton(sfSymbol: "chevron.left", label: String(localized: "Back"), action: goBack)
                                .padding(.leading, 12 * panelScale)
                        } else {
                            PanelHeaderButton(
                                sfSymbol: isMuted ? "bell.slash" : "bell",
                                label: isMuted ? String(localized: "Unmute") : String(localized: "Mute"),
                                action: toggleMute
                            )
                            .padding(.leading, 12 * panelScale)
                        }
                        // Pin keeps one slot, right of the bell or back button, on every screen.
                        PanelHeaderButton(
                            sfSymbol: panelManager.isPinned ? "pin.fill" : "pin",
                            label: pinButtonLabel,
                            action: { panelManager.togglePin() }
                        )
                    }
                    Spacer()
                    headerButtons
                }
                .padding(.top, Self.expandedHeaderTopPadding * panelScale)
                .padding(.horizontal, 8 * panelScale)
                .environment(\.panelScale, panelScale)
                .environment(\.onBand, true)
                .frame(
                    width: NotchConstants.expandedPanelContentWidth * panelScale,
                    height: Self.expandedHeaderRowHeight * panelScale,
                    alignment: .top
                )
                .transition(expandedHeaderTransition)
                // The bar is the last sibling, so VoiceOver would reach it after the whole panel body; it leads instead.
                .accessibilitySortPriority(1)
            }
        }
    }

    #if DEBUG
    /// Screenshots only: the usage dashboard and settings have no tab of their own. False when `route` is not one of them.
    private func openDebugRoute(_ route: String) -> Bool {
        switch route {
        case "usage":
            auxPage = nil
            usageDetailProvider = .claude
            showingUsageDetail = true
        case "settings":
            auxPage = nil
            showingPanelSettings = true
        case "settings-general", "settings-appearance", "settings-alerts", "settings-services", "settings-approvals", "settings-privacy":
            auxPage = nil
            showingPanelSettings = true
            settingsPath = [Self.debugSettingsScreen(route)]
        case "settings-themes":
            auxPage = nil
            showingPanelSettings = true
            settingsPath = [.appearance, .themes]
        case "session":
            // With NOTCHDECK_DEMO_SELECT: the selected session's feed, where its request card lives.
            auxPage = nil
            showingSessionActivity = true
        case "clips": showAskPage(); auxPage = .clips
        case "day-today", "day-focus", "day-notes":
            UserDefaults.standard.set(String(route.dropFirst(4)), forKey: PlannerSection.storageKey)
            showAskPage(); auxPage = .planner
        default: return false
        }
        return true
    }

    private static func debugSettingsScreen(_ route: String) -> SettingsScreen {
        switch route {
        case "settings-appearance": .appearance
        case "settings-alerts": .alerts
        case "settings-services": .localServices
        case "settings-approvals": .approvals
        case "settings-privacy": .privacy
        default: .general
        }
    }
    #endif

    private var pinButtonLabel: String {
        panelManager.isPinned ? String(localized: "Unpin panel") : String(localized: "Pin panel")
    }

    private var headerButtons: some View {
        HStack(spacing: 8 * panelScale) {
            if !showingPanelSettings {
                PanelHeaderButton(
                    sfSymbol: "gearshape",
                    label: String(localized: "Settings"),
                    action: {
                        haptics.playNavigationTap()
                        settingsPath = []
                        auxPage = nil
                        showingPanelSettings = true
                    }
                )
            } else {
                // The gear's slot stays reserved so Close doesn't move.
                Color.clear.frame(width: PanelHeaderButton.baseSize * panelScale, height: PanelHeaderButton.baseSize * panelScale)
            }
            PanelHeaderButton(sfSymbol: "xmark", label: String(localized: "Close"), action: { panelManager.collapse() })
        }
        .padding(.trailing, 8)
    }

    private func goBack() {
        if showingPanelSettings {
            switch SettingsScreen.backAction(for: settingsPath) {
            case .popScreen:
                settingsPath.removeLast()
            case .exitSettings:
                showingPanelSettings = false
            }
        } else if showingUsageDetail {
            showingUsageDetail = false
            usageDetailProvider = nil
        } else if selectedHooklessMemberId != nil {
            selectedHooklessMemberId = nil
        } else if showingSessionActivity {
            showingSessionActivity = false
            sessionStore.clearSelectedSession()
        }
    }

    static func auxPage(forRoute route: String) -> AuxPage? {
        switch route {
        case "rewrite", "dispatch": .ask
        case "day", "day-today", "day-focus", "day-notes": .planner
        case "media": .media
        case "clips": .clips
        default: nil
        }
    }

    private func showAskPage() {
        showingPanelSettings = false
        showingUsageDetail = false
        usageDetailProvider = nil
        showingSessionActivity = false
        auxPage = .ask
        // The panel may already be open, in which case isExpanded doesn't change to make it key.
        updateKeyboardFocus(for: true)
    }

    /// The hatched creature's click: Fleet with that session selected even when it is the only one, no terminal jump.
    private func showInFleet(_ sessionId: String) {
        DispatchStore.shared.flightActive = true
        auxPage = nil
        showingUsageDetail = false
        usageDetailProvider = nil
        haptics.playSessionSelection()
        sessionStore.selectSession(matchingStableId: sessionId)
        showingSessionActivity = true
        AccessibilityNotification.Announcement(String(localized: "Showing the new agent in Fleet")).post()
        Task {
            try? await Task.sleep(for: .seconds(1))
            DispatchStore.shared.flightActive = false
        }
    }

    private func openSession(_ sessionId: String) {
        auxPage = nil
        showingUsageDetail = false
        usageDetailProvider = nil
        guard sessionStore.activeSessionCount >= 2 else {
            if let sessionKey = ProviderSessionKey(stableId: sessionId),
               let session = sessionStore.session(for: sessionKey) {
                TerminalJumpService.shared.jump(to: session)
            }
            return
        }

        let shouldPlayHaptic = sessionStore.selectedSessionId != sessionId || !showingSessionActivity
        if shouldPlayHaptic {
            haptics.playSessionSelection()
        }

        if let session = sessionStore.selectSession(matchingStableId: sessionId) {
            TerminalJumpService.shared.jump(to: session)
        }
        showingSessionActivity = true
    }

    @ViewBuilder
    private var headerRow: some View {
        if isIsland {
            Color.clear.frame(width: IslandPlayerLayout.width * panelScale - cornerRadiusInsets.opened.top * 2)
        } else if isCompactIdle {
            Color.clear
                .frame(width: compactContentWidth)
        } else if shownIsland != nil {
            // The island ears are drawn over the whole band; the slots step aside.
            Color.clear.frame(width: notchSize.width - cornerRadiusInsets.closed.top + sideWidth)
        } else {
            HStack(spacing: 0) {
                slotView(leftContent, side: .left)

                Color.clear
                    .frame(width: notchSize.width - cornerRadiusInsets.closed.top - sideWidth)

                slotView(rightContent, side: .right)
            }
        }
    }

    @ViewBuilder
    private func slotView(_ content: NotchSlotContent, side: NotchSide) -> some View {
        if side == .left && SetupState.shared.isSetupShowing && sessionStore.sortedSessions.isEmpty {
            // Before setup finishes there are no agents yet: show a resting creature so the notch isn't empty.
            spriteSlot(content: HeaderSpriteContent(state: .idle), side: side)
        } else {
            slotContentView(content, side: side)
        }
    }

    @ViewBuilder
    private func slotContentView(_ content: NotchSlotContent, side: NotchSide) -> some View {
        switch content {
        case .nothing, .line:
            Color.clear.frame(width: sideWidth)
        case .ring:
            ringSlot(side: side)
        case .agenda:
            // Two points further out than the creature: the visible ear is centred there, so the label sits wholly in the black.
            AgendaEar(
                fallback: ringSlot(side: side),
                labelOffset: spriteOffsetX(side: side) + (side == .left ? -2 : 2),
                fitWidth: agendaFitWidth
            )
                .frame(width: sideWidth)
        case .latest, .claude, .codex, .devin:
            spriteSlot(content: spriteContent(for: content, side: side), side: side)
                .simultaneousGesture(collapsedSpriteGesture(for: content, side: side))
                .quietDip()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spriteAccessibilityLabel(for: content, side: side))
                .accessibilityHint(String(localized: "Opens Notchfly"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { openFromSprite(content, side: side) }
        }
    }

    /// "3 other agents: 1 busy, 2 resting", or nil with nobody else. The roll call is hidden from VoiceOver, so the creature says it.
    static func fleetSummary(_ others: [PetMood]) -> String? {
        guard !others.isEmpty else { return nil }
        let counts = [PetMood.needsYou, .working, .idle, .asleep].compactMap { mood -> String? in
            let count = others.filter { $0 == mood }.count
            return count == 0 ? nil : "\(count) \(mood.label)"
        }
        let head = others.count == 1 ? String(localized: "1 other agent") : String(localized: "\(others.count) other agents")
        return "\(head): \(counts.joined(separator: ", "))"
    }

    /// The first ear that holds a creature carries the broken-hook signal, wherever the creature sits.
    private var brokenHookSide: NotchSide { leftContent.isSprite ? .left : .right }

    private func spriteAccessibilityLabel(for content: NotchSlotContent, side: NotchSide) -> String {
        guard let sprite = spriteContent(for: content, side: side) else { return String(localized: "Notchfly") }
        let mood = PetMood(task: sprite.state.task, isProcessing: sprite.isProcessing)
        var parts = [[sprite.label, mood.label].compactMap { $0 }.joined(separator: ", ")]
        if needsYouCount > 1 {
            parts.append(String(localized: "\(needsYouCount) agents need you"))
        }
        if side == rollCallSide, let others = Self.fleetSummary(rollCallMoods(excluding: sprite.sessionId)) {
            parts.append(others)
        }
        if side == brokenHookSide, needsYouCount == 0, HookHealthService.shared.hasBrokenProvider {
            parts.append(String(localized: "a hook needs repair"))
        }
        return parts.joined(separator: ", ")
    }

    private func collapsedSpriteGesture(for content: NotchSlotContent, side: NotchSide) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onEnded { if $0.isClick { openFromSprite(content, side: side) } }
    }

    private func openFromSprite(_ content: NotchSlotContent, side: NotchSide) {
        guard !isExpanded else { return }
        let excluded = (side == .left ? rightContent : leftContent).spriteProvider
        guard let session = sessionForSprite(content, excluding: excluded) else { return }
        sessionStore.selectSession(matchingStableId: session.id)
        showingSessionActivity = true
        panelManager.expand()
    }

    private func openUsageFromRing() {
        guard !isExpanded else { return }
        usageDetailTab = nil
        if let window = tightestWindow, case .provider(let provider) = window.source {
            usageDetailProvider = provider
        } else if tightestWindow?.source == .antigravity {
            usageDetailProvider = ringProvider
            usageDetailTab = .antigravity
        } else {
            usageDetailProvider = ringProvider
        }
        usageDetailClaudeAccountId = ClaudeUsageServices.shared.account(forSession: collapsedSpriteSession ?? activeSession)?.id
        showingUsageDetail = true
        panelManager.expand()
    }

    @ViewBuilder
    private func ringSlot(side: NotchSide) -> some View {
        if let collapsedRingContent {
            let window = tightestWindow
            UsageRingView(content: collapsedRingContent, isStale: window == nil && ringIsStale, windowLabel: window?.tooltip(), paceFraction: window.flatMap { UsageMetrics.paceFraction(for: $0) }, percentLabelOutside: true)
                .overlay { ringPercentLabel(side: side) }
                .opacity(isExpanded ? 0 : 1)
                .animation(collapsedHeaderSpriteVisibilityAnimation, value: isExpanded)
                .frame(width: sideWidth)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onEnded { if $0.isClick { openUsageFromRing() } }
                )
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(String(localized: "Opens usage"))
                .accessibilityAction { openUsageFromRing() }
                .scaleEffect(collapsedHeaderSpriteScale, anchor: .bottom)
                .offset(x: ringOffsetX(side: side))
        } else {
            Color.clear.frame(width: sideWidth)
        }
    }

    /// The percentage sits just outside the ring, where `EarLayout.labelGrowth` reserved room for it.
    @ViewBuilder
    private func ringPercentLabel(side: NotchSide) -> some View {
        if let percent = ringPercent, let content = collapsedRingContent {
            let distance = UsageRingView.outerRadius(for: content, percentLabelOutside: true) + EarLayout.labelGap + EarLayout.labelWidth(EarLayout.percentText(percent), size: EarLayout.percentSize) / 2
            // The label sits on grown black outside the ring's own hit area, so it takes the click itself.
            EarPercentLabel(percentage: percent)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onTapGesture { openUsageFromRing() }
                .offset(x: side == .left ? -distance : distance)
        }
    }

    @ViewBuilder
    private func spriteSlot(content: HeaderSpriteContent?, side: NotchSide) -> some View {
        if let content {
            let showBrokenHookDot = side == brokenHookSide && needsYouCount == 0 && HookHealthService.shared.hasBrokenProvider
            GlowPet(
                mood: PetMood(task: content.state.task, isProcessing: content.isProcessing),
                size: 15,
                needsYouCount: side == countSide ? 1 : needsYouCount,
                glowSpread: 0.22,
                onBand: true,
                label: content.label,
                labelNumber: content.labelNumber,
                waitingSince: content.waitingSince,
                mascotSlot: content.provider.map(MascotSlot.init),
                emotion: content.emotion,
                compacting: content.state.task == .compacting
            )
            .background {
                if side == rollCallSide {
                    RollCallDots(
                        moods: rollCallMoods(excluding: content.sessionId),
                        isShown: rollCallShown > 0,
                        direction: side == .right ? 1 : -1
                    )
                }
            }
            .overlay(alignment: .topLeading) {
                if showBrokenHookDot {
                    Circle()
                        .fill(ThemeStore.shared.resolved.palette.bandFault)
                        .frame(width: 5, height: 5)
                        .accessibilityHidden(true)
                }
            }
            .modifier(earArtFit(for: content))
            .overlay { countLabel(side: side) }
            .offset(x: spriteOffsetX(side: side) + countShift(side: side))
            .frame(width: sideWidth)
            .opacity(isExpanded ? 0 : 1)
            .animation(collapsedHeaderSpriteVisibilityAnimation, value: isExpanded)
            .environment(\.isAnimationPaused, isCollapsedHeaderSpriteAnimationPaused)
        } else {
            Color.clear.frame(width: sideWidth)
        }
    }

    /// With a count beside it, the mascot steps outward and the count takes the spot it left.
    private func countShift(side: NotchSide) -> CGFloat {
        guard side == countSide else { return 0 }
        let shift = EarLayout.countShift(needsYouCount)
        return side == .left ? -shift : shift
    }

    @ViewBuilder
    private func countLabel(side: NotchSide) -> some View {
        if side == countSide {
            let distance = 7.5 + EarLayout.labelGap + EarLayout.labelWidth(String(needsYouCount), size: EarLayout.countSize) / 2
            EarCountLabel(count: needsYouCount).offset(x: side == .left ? distance : -distance)
        }
    }

    /// Keeps a mascot's bubble ("...", "!", "z") inside the band: the art rises above its 15pt square, so the creature
    /// stands lower in the ear, and shrinks only when the band is too short to hold all of it.
    private func earArtFit(for content: HeaderSpriteContent) -> EarArtFit {
        let mood = PetMood(task: content.state.task, isProcessing: content.isProcessing)
        guard case .mascot(let kind) = MascotSettings.shared.choice(for: content.provider.map(MascotSlot.init), inNotch: true) else {
            return EarArtFit(shift: 0, scale: 1)
        }
        let over = MascotView.overhang(kind: kind, mood: mood, size: 15, emotion: content.emotion, compacting: content.state.task == .compacting)
        return EarArtFit.make(overhang: over, bandHeight: notchSize.height)
    }

    /// The roll call hangs off the right ear's creature, or the left's when the right shows none.
    private var rollCallSide: NotchSide {
        spriteContent(for: rightContent, side: .right) != nil ? .right : .left
    }

    /// Others in the fleet beside the lead creature, shown at rest; a readout takes the same outer black, so the dots wait for it.
    private var rollCallShown: Int {
        guard !isExpanded, earReadouts.current == nil,
              let lead = spriteContent(for: rollCallSide == .right ? rightContent : leftContent, side: rollCallSide) else { return 0 }
        return rollCallMoods(excluding: lead.sessionId).count
    }

    private func rollCallMoods(excluding leadId: String?) -> [PetMood] {
        sessionStore.sortedSessions
            .filter { $0.id != leadId }
            .map { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) }
    }

    private func updateHeaderSpriteSettledState(for expanded: Bool) {
        headerSettleGeneration += 1
        let generation = headerSettleGeneration
        hasExpandedPanelSettled = false
        guard expanded else { return }

        Task { @MainActor in
            try? await Task.sleep(for: HeaderSpriteFadeTiming.expandSettleDelay)
            guard generation == headerSettleGeneration else { return }
            hasExpandedPanelSettled = true
        }
    }

    private func updateKeyboardFocus(for expanded: Bool) {
        guard expanded,
              shouldTakeKeyboardFocus(reason: panelManager.openReason, setting: AppSettings.keyboardFocus()),
              let panel = NSApp.windows.first(where: { $0 is NotchPanel }) else { return }
        panel.makeKey()
    }

    private func toggleMute() {
        haptics.playToggle()
        AppSettings.toggleMute()
    }
}

#Preview {
    NotchContentView()
        .frame(width: 400, height: 200)
}
