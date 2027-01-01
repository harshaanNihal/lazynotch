import SwiftUI

private let cornerRadiusInsets = (
    opened: NotchConstants.openedCornerRadii,
    closed: NotchConstants.closedCornerRadii
)

struct NotchContentView: View {
    struct HeaderSpriteContent: Equatable {
        let state: LazyNotchState
        let isProcessing: Bool
        var label: String? = nil
        var labelNumber: Int? = nil
        var sessionId: String? = nil
        var waitingSince: Date? = nil
        var provider: AgentProvider? = nil
        var emotion: MascotEmotion.Kind = .neutral
        /// A finished turn nobody has seen yet: the creature carries the small mark.
        var unseen: UnseenFinish? = nil

        init(
            state: LazyNotchState, isProcessing: Bool = false, label: String? = nil, labelNumber: Int? = nil,
            sessionId: String? = nil, waitingSince: Date? = nil,
            provider: AgentProvider? = nil, emotion: MascotEmotion.Kind = .neutral, unseen: UnseenFinish? = nil
        ) {
            self.state = state
            self.isProcessing = isProcessing
            self.label = label
            self.labelNumber = labelNumber
            self.sessionId = sessionId
            self.waitingSince = waitingSince
            self.provider = provider
            self.emotion = emotion
            self.unseen = unseen
        }
    }

    var stateMachine: LazyNotchStateMachine = .shared
    var panelManager: NotchPanelManager = .shared
    var usageService: ClaudeUsageService = .shared
    var codexUsageService: CodexUsageService = .shared
    var devinUsageService: DevinUsageService = .shared
    var haptics: HapticService = .shared
    var earReadouts: EarReadoutController = .shared
    var animationVisibility: AnimationVisibility = .shared
    var quiet: CallQuiet = .shared
    @Environment(\.accessibilityReduceMotion) var accessibilityReduceMotion
    @AppStorage(AppSettings.notchLeftContentKey) private var leftContentRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightContentRaw: String?
    @AppStorage(AppSettings.ringProviderKey) private var chosenRingProvider: AgentProvider?
    @AppStorage(AppSettings.showDaySectionKey) private var dayOn = false
    @AppStorage(AppSettings.showMusicSectionKey) private var musicOn = false
    @State private var nav = PanelNavigation()
    // Set only by EarModelFeed, which fires only when an ear value changed; seeded so launch fires no leak.
    @State private var ears = NotchContentView.initialEars()
    // The readout the last `ears` update was built for; a different one means that update belongs to the readout's animation.
    @State private var earsReadout = EarReadoutController.shared.current
    @State private var showsWakeGlow = false
    @State private var wakeGlowOpacity = 0.0
    @MainActor private static var hasPlayedWakeGlow = false
    @State private var leakOpacity = 0.0
    @State private var leakGeneration = 0
    @State private var leakSide = NotchEarSide.both
    // Sound pickers also write this key, so read it live rather than caching it at launch.
    @AppStorage(AppSettings.isMutedKey) private var isMuted = false
    @State private var hoveredSessionId: String?
    @State private var headerSettleGeneration = 0
    /// What the pages of cards measured, in screen points.
    @State private var pageHeights = CardPageHeights()
    // Set once the expanded panel has finished fading out the collapsed header sprites.
    @State private var hasExpandedPanelSettled = false

    private var sessionStore: SessionStore {
        stateMachine.sessionStore
    }

    private var notchSize: CGSize { panelManager.notchSize }
    private var isExpanded: Bool { panelManager.isExpanded }
    private var collapsedMode: NotchPanelManager.CollapsedMode { panelManager.collapsedMode }
    private var isIsland: Bool { panelManager.isIsland }
    private var isCard: Bool { panelManager.isCard }
    /// The island player or an alert card hangs under the band.
    private var hangs: Bool { isIsland || isCard }
    private var isCompactIdle: Bool { !isExpanded && !hangs && collapsedMode == .compactIdle }
    // While quiet the slots are a creature and nothing else: no ring, usage line or meeting.
    private var leftContent: NotchSlotContent {
        quiet.isQuiet ? .latest : NotchSlotContent(rawValue: leftContentRaw) ?? .latest
    }

    private var rightContent: NotchSlotContent {
        quiet.isQuiet ? .nothing : NotchSlotContent.right(rightContentRaw)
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

    /// Signed: negative when an empty ear gave its width back (see `earShrinkLeft`).
    private var signedGrowthLeft: CGFloat { isExpanded || hangs ? 0 : panelManager.earGrowthLeft }
    private var signedGrowthRight: CGFloat { isExpanded || hangs ? 0 : panelManager.earGrowthRight }
    private var earGrowthLeft: CGFloat { max(0, signedGrowthLeft) }
    private var earGrowthRight: CGFloat { max(0, signedGrowthRight) }
    /// How much narrower the row draws an empty ear's slot.
    private var earShrinkLeft: CGFloat { max(0, -signedGrowthLeft) }
    private var earShrinkRight: CGFloat { max(0, -signedGrowthRight) }

    /// Unequal growth would slide the notch off the camera by half the difference; this slides it back.
    private var earCentering: CGFloat { (signedGrowthRight - signedGrowthLeft) / 2 }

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
        return hangs ? Motion.pop(motion, reduceMotion: accessibilityReduceMotion) : Motion.select(motion, reduceMotion: accessibilityReduceMotion)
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

    static func headerSpriteFitScale(notchHeight: CGFloat, screenHasNotch: Bool) -> CGFloat {
        guard !screenHasNotch else { return 1 }
        let referenceNotchHeight: CGFloat = 38
        let minimumScale: CGFloat = 0.8
        return min(1, max(minimumScale, notchHeight / referenceNotchHeight))
    }

    // The faded-out header sprite stays in the tree so collapsing fades it back in unchanged,
    // but its timelines would keep ticking at full rate, so pause them.
    private var isCollapsedHeaderSpriteAnimationPaused: Bool {
        animationVisibility.isPaused || (isExpanded && hasExpandedPanelSettled)
    }

    private var sideWidth: CGFloat {
        NotchConstants.sideWidth(notchHeight: notchSize.height)
    }

    private var ringSession: SessionData? {
        ears.ringSessionId.flatMap(ProviderSessionKey.init(stableId:)).flatMap(sessionStore.session(for:))
    }

    /// The ring, shaped once per root pass.
    private var ring: EarRingModel {
        EarRingModel.make(
            ears: ears, ringSession: ringSession, left: leftContent, right: rightContent,
            readoutShowsText: earReadouts.current.map { !earReadouts.drawsAsLabels($0) } ?? false,
            readoutStatus: earReadouts.current?.status,
            showsEars: !isCompactIdle,
            only: chosenRingProvider
        )
    }

    /// The fullest fresh window, read at click time to pick the usage page's provider.
    private var tightestWindow: UsageWindow? {
        UsageWindow.tightest(
            defaultClaude: usageService,
            codex: codexUsageService,
            devin: devinUsageService,
            preferring: ears.ringProvider,
            only: chosenRingProvider
        )
    }

    /// On a notched screen the lines sit outside the band (the cutout hides its inside); elsewhere they stay inside it.
    private var linesOutside: Bool { panelManager.screenHasNotch && !panelManager.isPillMode }

    private var isUsageLineChosen: Bool { leftContent == .line || rightContent == .line }

    /// Hidden under the wake glow and the needs-you leak, which light the same edge.
    private var showsUsageLine: Bool {
        isUsageLineChosen && !isExpanded && !showsWakeGlow && leakOpacity == 0 && shownIsland == nil
    }

    private var compactContentWidth: CGFloat {
        max(0, panelManager.compactNotchRect.width - (cornerRadiusInsets.closed.bottom * 2))
    }

    private var topCornerRadius: CGFloat {
        isExpanded || hangs ? cornerRadiusInsets.opened.top : cornerRadiusInsets.closed.top
    }

    private var bottomCornerRadius: CGFloat {
        isExpanded || hangs ? cornerRadiusInsets.opened.bottom : cornerRadiusInsets.closed.bottom
    }

    /// Uses the system notch curve in collapsed mode when available.
    private var notchClipShape: AnyShape {
        if isExpanded && panelManager.isFloating {
            return AnyShape(FloatingPanelShape(inset: cornerRadiusInsets.opened.top, radius: cornerRadiusInsets.opened.bottom))
        }
        if !isExpanded && !hangs {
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
        nav.route.showsBackButton(sessionCount: sessionStore.activeSessionCount, hasHome: hasHome)
    }

    /// Space above (and below) the header buttons: they sit centred in the 36 pt black band.
    static let expandedHeaderTopPadding: CGFloat = 2
    /// Extra air above a floating panel's header, which no longer hangs from the screen edge; the page below gives it up.
    static let floatingHeadroom: CGFloat = 6
    private var headroom: CGFloat { panelManager.isFloating ? Self.floatingHeadroom : 0 }

    static var expandedHeaderRowHeight: CGFloat {
        PanelHeaderButton.baseSize + 2 * expandedHeaderTopPadding
    }

    static func expandedPanelHeight(notchHeight: CGFloat, box: PanelBox = .standard) -> CGFloat {
        NotchConstants.expandedContentHeight(notchHeight: notchHeight, box: box)
    }

    private var panelScale: CGFloat { panelManager.panelScale }

    private var expandedPanelHeight: CGFloat {
        Self.expandedPanelHeight(notchHeight: notchSize.height, box: panelManager.panelBox)
    }

    /// Where the header buttons end at `scale`; the black band must reach at least that far or flat packs show them hanging off it.
    static func headerButtonsBottom(scale: CGFloat) -> CGFloat {
        let buttonScale: CGFloat = scale > 1 ? 17 / 16 : 1
        return (PanelHeaderButton.baseSize * buttonScale + 2 * expandedHeaderTopPadding) * scale
    }

    private var expandedBandHeight: CGFloat {
        let docked = panelManager.screenHasNotch
            ? max(ThemePalette.defaultBandHeight, Self.headerButtonsBottom(scale: panelScale))
            : min(ThemePalette.defaultBandHeight, notchSize.height * panelScale)
        return docked + headroom * panelScale
    }

    enum CollapseAnswer { case goBack, close, stay }

    /// Cmd-W always closes. Esc steps out of a Settings sub-screen or usage detail first, then closes, but never a floating panel.
    nonisolated static func collapseAnswer(isClose: Bool, stepsBack: Bool, isFloating: Bool) -> CollapseAnswer {
        if isClose { return .close }
        if stepsBack { return .goBack }
        return isFloating ? .stay : .close
    }

    /// Once per launch: the notch wakes with a short lime glow. Skipped with Reduce Motion.
    private func playWakeGlow() async {
        let resolved = ThemeStore.shared.resolved
        guard !Self.hasPlayedWakeGlow, ears.needsYouCount == 0, !accessibilityReduceMotion, resolved.glow != .off, resolved.motion != .still else { return }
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
            needsYou: ears.needsYouCount > 0 || earReadouts.current?.status == .needsYou,
            readoutShowing: earReadouts.current != nil,
            focusPhase: dayOn ? FocusTimer.shared.phase : .idle,
            nowPlaying: musicOn ? NowPlayingService.shared.current : nil,
            settings: .current(isQuiet: quiet.isQuiet)
        )
    }

    private var shownIsland: ClosedNotchMode? {
        let mode = islandMode
        return !isExpanded && !hangs && mode.isIsland ? mode : nil
    }

    /// Now Playing only runs while the closed notch could still show music: nothing above it in the priority order is showing.
    private var wantsNowPlaying: Bool {
        musicOn && (isIsland || (!isExpanded && AppSettings.showNowPlayingInNotch(in: .standard) && [.music, .slots].contains(islandMode)))
    }

    private var earOverlays: some View {
        ZStack(alignment: .top) {
            earReadoutOverlay
            islandEarsOverlay
        }
    }

    @ViewBuilder
    private var islandEarsOverlay: some View {
        if let mode = shownIsland {
            // The tap lives here, not in IslandEars: Settings' closed-notch preview reuses that view.
            IslandEars(mode: mode, growth: islandGrowth, height: notchSize.height)
                .opensNotchOnTap(hint: mode == .music ? String(localized: "Opens the player") : String(localized: "Opens lazyNotch"))
        }
    }

    @ViewBuilder
    private var islandLineOverlay: some View {
        // Outside the band's edge on a notched screen: the band is exactly the notch's depth and the cutout hides the rest.
        if let mode = shownIsland { IslandProgressLine(mode: mode, shape: notchClipShape, outside: linesOutside) }
    }

    private var islandGrowth: CGFloat {
        shownIsland.map { IslandLayout.growth(for: $0, timeWidth: IslandLayout.focusTimeWidth) } ?? 0
    }

    /// What one ear gains for the labels it carries: the count, the percentage beside its ring and the roll call.
    private func earLabelGrowth(side: EarModel.Side, ring: EarRingModel) -> CGFloat {
        guard !isExpanded, !quiet.isQuiet else { return 0 }
        // A borrowed left slot draws the waiting creature, not the ring, so it reserves no percentage width.
        let slot = side == .left ? (ears.leftIsTemporary ? NotchSlotContent.latest : leftContent) : rightContent
        return EarLayout.labelGrowth(
            count: side == ears.countSide ? ears.needsYouCount : nil,
            percentText: slot == .ring || slot == .agenda ? ring.label : nil,
            dotsReach: side == ears.rollCallSide
                ? RollCallDots.reach(others: ears.rollCallShown, extraOffset: MascotSettings.shared.earSpread(provider: (side == .left ? ears.left : ears.right)?.provider, size: 15))
                : 0,
            showsOthers: slot == .others,
            sideWidth: sideWidth, closedTop: cornerRadiusInsets.closed.top, closedBottom: cornerRadiusInsets.closed.bottom,
            spriteOffset: 15, ringOffset: sideWidth / 4 + cornerRadiusInsets.closed.top,
            ringHalf: ring.content.map { UsageRingView.outerRadius(for: $0, percentLabelOutside: true) } ?? 9
        )
    }

    /// The status word's pull toward the right ear's ring (`EarLayout.statusPull`); nothing when that ear shows no ring.
    private func statusPull(ring: EarRingModel) -> CGFloat {
        guard rightContent == .ring, let content = ring.content else { return 0 }
        let closed = cornerRadiusInsets.closed
        return EarLayout.statusPull(room: EarLayout.outerRoom(
            sideWidth: sideWidth, closedTop: closed.top, closedBottom: closed.bottom,
            iconOffset: sideWidth / 4 + closed.top, iconHalf: UsageRingView.outerRadius(for: content, percentLabelOutside: true)
        ))
    }

    /// True when a side's slot draws nothing at all (no creature, no ring, no label), so it can give its width back.
    private func earIsEmpty(side: EarModel.Side, ring: EarRingModel) -> Bool {
        guard !isExpanded, !hangs, shownIsland == nil else { return false }
        // The right slot holds only the count while quiet.
        if quiet.isQuiet { return side == .right && ears.needsYouCount == 0 }
        if side == .left && (ears.leftIsTemporary || ears.showsSetupPlaceholder) { return false }
        return EarLayout.slotIsEmpty(
            side == .left ? leftContent : rightContent,
            hasCreature: (side == .left ? ears.left : ears.right) != nil, hasRing: ring.content != nil
        )
    }

    /// The labels' growth per side, as one value so a change on either side reports once.
    private func earLabelGrowths(_ ring: EarRingModel) -> [CGFloat] { [earLabelGrowth(side: .left, ring: ring), earLabelGrowth(side: .right, ring: ring)] }

    /// Once per new needs-you. Reduce Motion and Still hold the same beat as one still frame, then clear; no edge lingers.
    private func leakNeedsYouChanged(from old: Int, to new: Int) {
        // Lime means "all good": a new needs-you ends a wake glow rather than sharing the edge with the amber.
        if new > old { wakeGlowOpacity = 0; showsWakeGlow = false }
        let theme = ThemeStore.shared.resolved
        guard NotchNeedsYouLeak.isEnabled(theme) else { return }
        guard NotchNeedsYouLeak.shouldFire(previous: old, current: new, expanded: isExpanded) else { return }
        let animates = NotchNeedsYouLeak.animates(theme, reduceMotion: accessibilityReduceMotion)
        leakSide = ears.leakSide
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

    private func chrome(ring: EarRingModel, growths: [CGFloat]) -> some View {
        VStack(spacing: 0) {
            notchLayout(ring: ring)
        }
        .background {
            // Never inside the expanded, island or compact branches: ear values feed the leak and island mode in every state.
            EarModelFeed(
                sessionStore: sessionStore, earReadouts: earReadouts, left: leftContent, right: rightContent,
                chosenRingProvider: chosenRingProvider, isExpanded: isExpanded, onChange: earsChanged
            )
        }
        .modifier(IslandHooks(growth: islandGrowth, wantsNowPlaying: wantsNowPlaying, mode: islandMode, isIsland: isIsland, onIslandOpen: { updateKeyboardFocus(for: true) }))
        .padding(
            .leading,
            isExpanded || hangs
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.bottom + collapsedHoverHorizontalInset + earGrowthLeft
        )
        .padding(
            .trailing,
            isExpanded || hangs
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.bottom + collapsedHoverHorizontalInset + earGrowthRight
        )
        .padding(.bottom, isExpanded ? 12 : (hangs ? 0 : collapsedHoverBottomInset))
        .background {
            ZStack(alignment: .top) {
                ThemeStore.shared.resolved.palette.bandBlack
                if isExpanded {
                    PanelGround(theme: ThemeStore.shared.resolved, bandHeight: expandedBandHeight)
                }
            }
        }
        .overlay(alignment: .top) { earOverlays }
        .preferredColorScheme(ThemeStore.shared.resolved.colorScheme)
        .clipShape(notchClipShape)
        .overlay { islandLineOverlay }
        .overlay {
            if showsUsageLine, let content = ring.content {
                UsageLineView(
                    content: content, shape: notchClipShape, isStale: ring.isStale, windowLabel: ring.windowTooltip,
                    outside: linesOutside
                )
            }
        }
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
            color: isExpanded || hangs
                ? .black.opacity(0.7)
                : (panelManager.isCollapsedHovered ? .black.opacity(0.3) : .clear),
            radius: 6
        )
        .padding(.top, panelManager.windowTopInset)
        .offset(x: earCentering)
        .opacity(isHiddenForFullscreen ? 0 : 1)
        .allowsHitTesting(!isHiddenForFullscreen)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(panelAnimation, value: isExpanded)
        // A floating window takes the page's new size at once, so the page must not lag inside it.
        .animation(panelManager.isFloating ? nil : panelAnimation, value: panelManager.panelBox)
        .animation(islandAnimation, value: panelManager.presentation)
        .animation(motionOff ? nil : .easeInOut(duration: 0.18), value: collapsedMode)
        .animation(collapsedHoverAnimation, value: panelManager.isCollapsedHovered)
        .animation(earAnimation, value: panelManager.earGrowthLeft)
        .animation(earAnimation, value: panelManager.earGrowthRight)
        .onChange(of: growths, initial: true) { _, growth in panelManager.setLabelGrowth(left: growth[0], right: growth[1]) }
        .animation(earTextAnimation, value: earReadouts.current)
        .animation(earTextAnimation, value: earReadouts.showsAsk)
        .animation(motionOff ? nil : .easeInOut(duration: 0.2), value: isHiddenForFullscreen)
    }

    var body: some View {
        let ring = ring
        let growths = earLabelGrowths(ring)
        let emptyEars = [earIsEmpty(side: .left, ring: ring), earIsEmpty(side: .right, ring: ring)]
        let ringIsVisible = ring.isVisible
        chrome(ring: ring, growths: growths)
        .onChange(of: emptyEars, initial: true) { _, empty in panelManager.setEmptyEars(left: empty[0], right: empty[1]) }
        .onChange(of: wantedBox, initial: true) { panelManager.setPanelBox(wantedBox) }
        .task { await playWakeGlow() }
        .task { settleLeakIfNeeded() }
        .onChange(of: ears.needsYouCount) { old, new in leakNeedsYouChanged(from: old, to: new) }
        .onChange(of: isExpanded) { _, _ in settleLeakIfNeeded() }
        .onChange(of: quiet.isQuiet, initial: true) { _, isQuiet in
            guard isQuiet else { return }
            earReadouts.cancel()
            if panelManager.isIsland { panelManager.collapse() }
            AlertCardController.shared.dismiss()
        }
        .onChange(of: panelManager.isCollapsedHovered) { _, hovered in
            // Reaching for a readout shouldn't erase it: hold it while the pointer is on the notch, clear it on the way out.
            if hovered { earReadouts.freeze() } else if earReadouts.isFrozen { earReadouts.cancel() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lazyNotchShouldCollapse)) { note in
            // A pending request is denied by its own control or Cmd-Delete, never here.
            switch Self.collapseAnswer(
                isClose: note.object as? String == NotchPanel.closeRequest,
                stepsBack: nav.route.escapeStepsBack(menuBeside: PanelSettingsView.hasMenuBeside), isFloating: panelManager.isFloating
            ) {
            case .goBack: goBack()
            case .close: panelManager.collapse()
            case .stay: break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lazyNotchOpenAsk)) { _ in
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
            // Selecting marks a finish as seen, so nothing is selected under the cover.
            guard !quiet.isHidden, nav.route.canMoveSelection,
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
            sessionStore.selectSession(sessions[nextIndex].sessionKey)
            nav.showSession()
            haptics.playSessionSelection()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckOpenPage)) { note in
            let route = note.object as? String ?? ""
            switch route {
            case "rewrite": showAskPage()
            case "day", "media":
                showAskPage()
                if let page = Self.auxPage(forRoute: route) { nav.openAux(page) }
            case "dispatch": AskStore.shared.isAgentMode = true; showAskPage()
            case "settings": nav.openSettings(keepingSession: false)
            case "back": goBack()
            case "checkSetup":
                nav.openSettings(keepingSession: false)
                nav.setSettingsPath([.providers, .checkSetup])
            default:
                #if DEBUG
                if openDebugRoute(route) { break }
                #endif
                nav.dropOverlay()
            }
        }
        .onChange(of: isExpanded) { _, expanded in
            #if DEBUG
            CaptureMode.recordPresentation(expanded: expanded, route: nav.route)
            #endif
            updateHeaderSpriteSettledState(for: expanded)
            updateKeyboardFocus(for: expanded)
            if expanded { earReadouts.cancel() }
            if !expanded {
                quiet.revealed = false
                nav.collapse()
                hoveredSessionId = nil
            }
        }
        .onChange(of: nav.route) { _, route in
            #if DEBUG
            CaptureMode.recordPresentation(expanded: isExpanded, route: route)
            #endif
        }
        .onChange(of: sessionStore.activeSessionCount) { _, count in
            // A pack's own home is still there to return to, so an open conversation stays.
            if count < 2, !hasHome || sessionStore.selectedSession == nil {
                nav.sessionsBelowTwo()
            }
        }
        .onChange(of: ringIsVisible) { _, _ in
            panelManager.refreshIdleMode()
        }
        .environment(\.isAnimationPaused, animationVisibility.isPaused || isHiddenForFullscreen)
    }

    @ViewBuilder
    private func notchLayout(ring: EarRingModel) -> some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .center, spacing: 0) {
                CollapsedEarsRow(ears: ears, ring: ring, layout: earRowLayout, onOpenSprite: openFromSprite, onOpenUsage: openUsageFromRing)
                    .frame(height: notchSize.height)
                    // The collapsed ears fade out while the panel is open; their buttons are not there to reach.
                    .accessibilityHidden(isExpanded)

                if isIsland && !quiet.isQuiet {
                    IslandPlayerView(scale: panelScale)
                        .environment(\.panelScale, panelScale)
                        .frame(
                            width: IslandPlayerLayout.width * panelScale - cornerRadiusInsets.opened.top * 2,
                            height: IslandPlayerLayout.bodyHeight * panelScale
                        )
                        .transition(expandedChromeTransition)
                }

                if isCard && !quiet.isQuiet, let card = AlertCardController.shared.current {
                    AlertCardView(card: card, sessionStore: sessionStore, onOpen: openFromCard)
                        .environment(\.panelScale, panelScale)
                        .frame(
                            width: AlertCardLayout.width * panelScale - cornerRadiusInsets.opened.top * 2,
                            height: AlertCardLayout.bodyHeight * panelScale
                        )
                        .transition(expandedChromeTransition)
                }

                if isExpanded {
                    Spacer()
                        .frame(height: notchSize.height * (panelScale - 1) + headroom * panelScale)

                    QuietGate(
                        quiet: quiet, route: nav.route,
                        sessions: sessionStore.needsYouFirstSessions, needsYouCount: ears.needsYouCount,
                        settingsPath: Binding(get: { nav.route.settingsPath }, set: { nav.setSettingsPath($0) })
                    ) {
                        ExpandedPanelView(
                            sessionStore: sessionStore,
                            usageService: usageService,
                            codexUsageService: CodexUsageService.shared,
                            devinUsageService: DevinUsageService.shared,
                            nav: $nav,
                            hoveredSessionId: $hoveredSessionId,
                            layout: ThemeStore.shared.resolved.layout,
                            maxHeight: (PanelBox.standard.height - notchSize.height - headroom) * panelScale,
                            heights: pageHeights,
                            onMeasured: { panelManager.setPanelBox(wantedBox) }
                        )
                    }
                    .environment(\.panelScale, panelScale)
                    .frame(
                        width: panelManager.panelBox.width * panelScale,
                        height: (expandedPanelHeight - headroom) * panelScale
                    )
                    .transition(expandedChromeTransition)
                }
            }

            if isExpanded {
                PanelHeaderBar(
                    // Back on the cover would move a route nobody can see.
                    showsBack: shouldShowBackButton && (!quiet.isHidden || nav.route.isSettings),
                    showsGear: !nav.route.isSettings,
                    isMuted: isMuted,
                    isPinned: panelManager.isPinned,
                    isFloating: panelManager.isFloating,
                    panelScale: panelScale,
                    width: panelManager.panelBox.width,
                    housingWidth: panelManager.screenHasNotch && !panelManager.isFloating ? panelManager.notchSize.width : 0,
                    onBack: goBack,
                    onMute: toggleMute,
                    onPin: { panelManager.togglePin() },
                    onFloat: {
                        panelManager.float()
                        AccessibilityNotification.Announcement(String(localized: "Panel is floating")).post()
                    },
                    onDock: {
                        panelManager.dock()
                        AccessibilityNotification.Announcement(String(localized: "Panel is docked")).post()
                    },
                    onGear: {
                        haptics.playNavigationTap()
                        nav.openSettings(keepingSession: true)
                    },
                    onClose: { panelManager.collapse() }
                )
                .padding(.top, headroom * panelScale)
                .transition(expandedHeaderTransition)
                // The bar is the last sibling, so VoiceOver would reach it after the whole panel body; it leads instead.
                .accessibilitySortPriority(1)
            }
        }
    }

    @ViewBuilder
    private var earReadoutOverlay: some View {
        if !isExpanded, !quiet.isQuiet, shownIsland == nil, let readout = earReadouts.current, max(earGrowthLeft, earGrowthRight) > 0 {
            EarReadoutOverlay(
                readout: readout, showsAsk: earReadouts.showsAsk, nameOnly: earReadouts.drawsAsLabels(readout),
                growthLeft: earGrowthLeft, growthRight: earGrowthRight,
                reserveLeft: panelManager.labelGrowthLeft, reserveRight: panelManager.labelGrowthRight,
                statusPull: statusPull(ring: ring),
                height: notchSize.height, onOpen: openFromReadout
            )
        }
    }

    /// On cards, Fleet is always there to return to, even with one session.
    private var hasHome: Bool { ThemeStore.shared.resolved.layout.usesCards }

    /// On cards the panel follows the page's own height. The quiet cover and first-run setup keep the standard box.
    private var wantedBox: PanelBox {
        let theme = ThemeStore.shared.resolved
        if !nav.route.isSettings, quiet.isHidden || SetupState.shared.isSetupShowing { return .standard }
        guard theme.layout.usesCards else { return PanelBox(width: theme.size.width, height: PanelBox.standard.height) }
        guard let height = pageHeights.total(for: nav.route.pageId) else { return PanelBox(width: theme.size.width, height: panelManager.panelBox.height) }
        return .home(width: theme.size.width, notchHeight: notchSize.height, contentHeight: height / panelScale + headroom)
    }

    /// The card's own click: that agent's page, whichever agent a pack's home would lead with. Its terminal is left alone.
    private func openFromCard(_ sessionId: String) {
        AlertCardController.shared.dismiss()
        nav.leaveAuxAndUsage()
        sessionStore.selectSession(matchingStableId: sessionId)
        nav.showSession()
        panelManager.expand()
    }

    private func openFromReadout(_ sessionId: String) {
        earReadouts.cancel()
        guard !Extensions.isToolReadout(sessionId) else {
            nav.openAux(.tools)
            return panelManager.expand()
        }
        // The question is on Fleet, which is where the panel goes back to.
        guard !Extensions.isScriptReadout(sessionId) else {
            _ = nav.jumpToPage(nil)
            return panelManager.expand()
        }
        openSession(sessionId)
    }

    private var earRowLayout: EarRowLayout {
        EarRowLayout(
            notchSize: notchSize, screenHasNotch: panelManager.screenHasNotch, panelScale: panelScale,
            left: leftContent, right: rightContent,
            isExpanded: isExpanded, isCollapsedHovered: panelManager.isCollapsedHovered,
            isStill: isStill, motionOff: motionOff,
            hungWidth: isIsland ? IslandPlayerLayout.width : isCard ? AlertCardLayout.width : nil, isCompactIdle: isCompactIdle, showsIslandEars: shownIsland != nil, isQuiet: quiet.isQuiet,
            compactContentWidth: compactContentWidth, leftShrink: earShrinkLeft, rightShrink: earShrinkRight, headerSpritesPaused: isCollapsedHeaderSpriteAnimationPaused
        )
    }

    private func openFromSprite(side: EarModel.Side) {
        guard !isExpanded else { return }
        guard let sessionId = (side == .left ? ears.left : ears.right)?.sessionId else { return }
        if !quiet.isHidden {
            sessionStore.selectSession(matchingStableId: sessionId)
            nav.showSession()
        }
        panelManager.expand()
    }

    #if DEBUG
    /// Screenshots only: the usage dashboard and settings have no tab of their own. False when `route` is not one of them.
    private func openDebugRoute(_ route: String) -> Bool {
        switch route {
        case "usage":
            nav.openUsage(.init(provider: .claude))
        case "settings":
            nav.openSettings(keepingSession: true)
        case "settings-general", "settings-extensions", "settings-appearance", "settings-alerts", "settings-services", "settings-approvals", "settings-privacy", "settings-ring":
            nav.openSettings(keepingSession: true)
            nav.setSettingsPath([Self.debugSettingsScreen(route)])
        case "settings-themes-browse", "settings-themes-mix":
            ThemesSettingsView.start(atMix: route.hasSuffix("mix"))
            nav.openSettings(keepingSession: true)
            nav.setSettingsPath([.appearance, .themes])
        case "settings-themes", "settings-themes-core":
            nav.openSettings(keepingSession: true)
            nav.setSettingsPath([.appearance, .themes])
        case _ where route.hasPrefix("settings-ext-"):
            guard let id = ExtensionID(rawValue: String(route.dropFirst("settings-ext-".count))) else { return false }
            nav.openSettings(keepingSession: true)
            nav.setSettingsPath([.extensions, .extension(id)])
        case "session":
            // With NOTCHDECK_DEMO_SELECT: the selected session's feed, where its request card lives.
            nav.showSession()
        case "clips": showAskPage(); nav.openAux(ShelfSection.opening(.clips) ?? .clips)
        case "shelf": showAskPage(); nav.openAux(.shelf)
        case "tools": showAskPage(); nav.openAux(.tools)
        case "day-today", "day-focus", "day-notes":
            UserDefaults.standard.set(String(route.dropFirst(4)), forKey: PlannerSection.storageKey)
            showAskPage(); nav.openAux(.planner)
        default: return false
        }
        return true
    }

    private static func debugSettingsScreen(_ route: String) -> SettingsScreen {
        switch route {
        case "settings-extensions": .extensions
        case "settings-appearance": .appearance
        case "settings-alerts": .alerts
        case "settings-services": .localServices
        case "settings-approvals": .approvals
        case "settings-privacy": .privacy
        case "settings-ring": .usageRing
        default: .general
        }
    }
    #endif

    private func goBack() {
        if nav.back(menuBeside: PanelSettingsView.hasMenuBeside) { sessionStore.clearSelectedSession() }
    }

    static func auxPage(forRoute route: String) -> AuxPage? {
        switch route {
        case "rewrite", "dispatch": .ask
        case "day", "day-today", "day-focus", "day-notes": .planner
        case "media": .media
        case "clips": .clips
        case "shelf": .shelf
        case "tools": .tools
        default: nil
        }
    }

    private func showAskPage() {
        nav.openAux(.ask)
        // The panel may already be open, in which case isExpanded doesn't change to make it key.
        updateKeyboardFocus(for: true)
    }

    /// The hatched creature's click: Fleet with that session selected even when it is the only one, no terminal jump.
    private func showInFleet(_ sessionId: String) {
        guard !quiet.isHidden else { return }
        DispatchStore.shared.flightActive = true
        haptics.playSessionSelection()
        sessionStore.selectSession(matchingStableId: sessionId)
        nav.showSession()
        AccessibilityNotification.Announcement(String(localized: "Showing the new agent in Fleet")).post()
        Task {
            try? await Task.sleep(for: .seconds(1))
            DispatchStore.shared.flightActive = false
        }
    }

    private func openSession(_ sessionId: String) {
        // The next-waiting hotkey lands here: no jump to a terminal the quiet panel has not shown.
        guard !quiet.isHidden else { return }
        guard sessionStore.activeSessionCount >= 2 else {
            nav.leaveAuxAndUsage()
            if let sessionKey = ProviderSessionKey(stableId: sessionId),
               let session = sessionStore.session(for: sessionKey) {
                TerminalJumpService.shared.jump(to: session)
            }
            return
        }

        let shouldPlayHaptic = sessionStore.selectedSessionId != sessionId || !nav.route.showsSessionActivity
        if shouldPlayHaptic {
            haptics.playSessionSelection()
        }

        if let session = sessionStore.selectSession(matchingStableId: sessionId) {
            TerminalJumpService.shared.jump(to: session)
        }
        nav.showSession()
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

    private func openUsageFromRing() {
        guard !isExpanded else { return }
        var request = PanelRoute.UsageRequest()
        if let window = tightestWindow, window.source != .antigravity {
            request.provider = window.source
        } else if tightestWindow?.source == .antigravity {
            request.provider = ears.ringProvider
            request.tab = .antigravity
        } else {
            request.provider = ears.ringProvider
        }
        request.claudeAccountId = ClaudeUsageServices.shared.account(forSession: ringSession)?.id
        nav.openUsage(request)
        panelManager.expand()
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

    /// The feed reports one update after the readout changed, outside `.animation(earTextAnimation, value: earReadouts.current)`.
    /// Apply that update under the same animation so the sprite, count and roll call ease with the readout as they did when the
    /// root computed them in the readout's own pass; any other change lands plain, as before.
    private func earsChanged(_ model: EarModel) {
        let readout = earReadouts.current
        if readout != earsReadout {
            earsReadout = readout
            withAnimation(earTextAnimation) { ears = model }
        } else {
            ears = model
        }
    }

    private static func initialEars() -> EarModel {
        func slot(_ key: String, _ fallback: NotchSlotContent) -> NotchSlotContent {
            UserDefaults.standard.string(forKey: key).flatMap(NotchSlotContent.init(rawValue:)) ?? fallback
        }
        let store = LazyNotchStateMachine.shared.sessionStore
        return EarModel.current(
            sessions: store.fleetSessions, store: store, readout: EarReadoutController.shared.current,
            left: slot(AppSettings.notchLeftContentKey, .latest), right: AppSettings.notchRightContent,
            chosenRingProvider: AppSettings.ringProvider,
            isExpanded: NotchPanelManager.shared.isExpanded
        )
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
