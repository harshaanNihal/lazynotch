import AppKit

@MainActor
@Observable
final class NotchPanelManager {
    enum CollapsedMode: Equatable {
        case normalCollapsed
        case compactIdle
    }

    static let shared = NotchPanelManager()
    // Reference hover growth reads wider than taller, so keep the hover expansion biased horizontally.
    static let collapsedHoverHorizontalInset: CGFloat = 7.5
    static let collapsedHoverBottomInset: CGFloat = 5

    private static let compactNotchPaddingTotal: CGFloat = 16
    private static func makeCompactNotchRect(notchSize: CGSize, notchRect: CGRect) -> CGRect {
        CGRect(
            x: notchRect.midX - ((notchSize.width + compactNotchPaddingTotal) / 2),
            y: notchRect.minY,
            width: notchSize.width + compactNotchPaddingTotal,
            height: notchRect.height
        )
    }
    private static func makeCollapsedHoverRect(baseRect: CGRect) -> CGRect {
        CGRect(
            x: baseRect.minX - collapsedHoverHorizontalInset,
            y: baseRect.minY - collapsedHoverBottomInset,
            width: baseRect.width + (collapsedHoverHorizontalInset * 2),
            height: baseRect.height + collapsedHoverBottomInset
        )
    }

    private let notificationCenter: NotificationCenter
    private let workspaceNotificationCenter: NotificationCenter
    private let userDefaults: UserDefaults
    private let hoverExitDelay: Duration
    private let hoverExpandDelay: Duration
    private let hoverCollapseDelay: Duration
    private let isTextEditingActive: @MainActor () -> Bool
    private let isMouseButtonDown: @MainActor () -> Bool
    private let activeSessionCountProvider: @MainActor () -> Int
    private let collapsedRingVisibleProvider: @MainActor () -> Bool
    private let frontmostIsSelfProvider: @MainActor () -> Bool
    private let fullscreenWindowDetector: @MainActor (NSScreen?) -> Bool
    private let fullscreenVideoDetector: @MainActor (NSScreen?) -> Bool
    private let mouseLocationProvider: @MainActor () -> CGPoint
    private let collapsedHoverEnterFeedback: @MainActor () -> Void
    private let pinToggleFeedback: @MainActor () -> Void
    private let screenFramesProvider: @MainActor () -> [CGRect]

    private var observerTokens: [NSObjectProtocol] = []
    private var workspaceObserverTokens: [NSObjectProtocol] = []
    private var currentScreen: NSScreen?
    private var observedShowSpriteWhenIdle = false
    private var pendingHoverExitTask: Task<Void, Never>?
    private var pendingHoverExpandTask: Task<Void, Never>?
    private var pendingHoverCollapseTask: Task<Void, Never>?
    private var hasCursorEnteredExpandedPanel = false
    private var mouseDownMonitor: EventMonitor?

    private(set) var presentation = PanelPresentation.closed
    /// The full panel is open. The island player is not "expanded".
    var isExpanded: Bool { presentation == .full }
    var isIsland: Bool { presentation == .island }
    var isCard: Bool { presentation == .card }
    private var isOpen: Bool { presentation != .closed }
    /// What the closed ears show, reported by the notch view; a click reads it to pick the island or the full panel.
    private(set) var closedMode = ClosedNotchMode.slots
    private let islandExitDelay: Duration
    private var islandWatchTask: Task<Void, Never>?
    private(set) var isPinned = false
    /// The pinned full panel is detached from the notch and sits where the user put it (`panelRect`). Only ever true while
    /// pinned and open; `collapse()` ends it. The window is then only as big as the panel (`floatingWindowFrame`).
    private(set) var isFloating = false
    static let floatingOriginKey = "floatingPanelOrigin"
    /// Room above a floating panel for its 6 pt shadow; the docked window's top inset is `pillTopOffset` instead.
    static let floatingShadowInset: CGFloat = 8
    /// How far below the notch a panel floats the first time.
    private static let floatingFirstGap: CGFloat = 24
    /// The floating panel's top-left corner as the user left it (screen coordinates, y up); nil until it has been moved.
    private var floatingTopLeft: CGPoint?
    private(set) var isCollapsedHovered = false
    /// The Shelf's places are open under a file being dragged; hover must not open the panel behind them.
    var fileDragBandShowing = false
    private var isPointerInHoverExpandZone = false
    /// Set when the panel closes under the pointer: hover may not reopen it until the pointer has left the band,
    /// or a click that closed the island would see it pop straight back.
    private var hoverReopenBlocked = false
    private(set) var collapsedMode: CollapsedMode = .normalCollapsed
    private(set) var notchSize: CGSize = .zero
    private(set) var screenHasNotch = false
    private(set) var isPillMode = false
    private(set) var pillTopOffset: CGFloat = 0
    private(set) var hasFullscreenWindowOnScreen = false
    private(set) var frontmostAppIsSelf = false
    private(set) var hideInFullscreenEnabled = false
    private(set) var hideDuringFullscreenVideoEnabled = false
    private(set) var isFullscreenVideoPlaying = false
    /// No notification says a video started or paused, so it is asked while a fullscreen window is up.
    private var videoPollTask: Task<Void, Never>?
    private let observesExternalState: Bool
    private(set) var notchRect: CGRect = .zero
    private(set) var compactNotchRect: CGRect = .zero
    nonisolated static let earExtraWidth: CGFloat = 16
    /// Extra width on each side of the closed notch. A readout's lines and an ear's labels stack outward on their own side
    /// (the percentage steps aside while a readout shows, so only a count or the roll call share a side with one); the
    /// agenda label and the island stand alone.
    /// An ear with nothing to show gives its width back, so the growth is negative (`emptyEarShrink`).
    var earGrowthLeft: CGFloat { sideGrowth(readout: readoutGrowth, label: labelGrowthLeft, empty: emptyEarLeft && !emptyEarRight) }
    var earGrowthRight: CGFloat { sideGrowth(readout: readoutNameOnly ? 0 : readoutGrowth, label: labelGrowthRight, empty: emptyEarRight && !emptyEarLeft) }
    var earGrowth: CGFloat { max(earGrowthLeft, earGrowthRight) }

    private func sideGrowth(readout: CGFloat, label: CGFloat, empty: Bool) -> CGFloat {
        let growth = islandGrowth > 0 ? islandGrowth : max(agendaGrowth, readout + label)
        return growth == 0 && empty && collapsedMode == .normalCollapsed ? -emptyEarShrink : growth
    }

    /// What an empty ear gives back: the slot's width past the camera's edge, leaving the black ending where the glass does.
    var emptyEarShrink: CGFloat { (NotchConstants.sideWidth(notchHeight: notchSize.height) + Self.earExtraWidth) / 2 }
    /// Set by the notch view: that ear draws nothing. Both empty keeps the notch as it is (a bare band reads as the notch).
    private var emptyEarLeft = false
    private var emptyEarRight = false

    func setEmptyEars(left: Bool, right: Bool) {
        guard emptyEarLeft != left || emptyEarRight != right else { return }
        trackingGrowthChange {
            emptyEarLeft = left
            emptyEarRight = right
        }
    }

    private var readoutGrowth: CGFloat = 0
    /// A real needs-you draws its count and ring, so its readout is the name line alone, on the left.
    private(set) var readoutNameOnly = false
    /// Extra width the focus and meeting label needs to stay inside the black; the readout lines are independent of it.
    private var agendaGrowth: CGFloat = 0
    /// Extra width the needs-you count, the ring's percentage and the roll call need beside their icons (`EarLayout.labelGrowth`), per side.
    private(set) var labelGrowthLeft: CGFloat = 0
    private(set) var labelGrowthRight: CGFloat = 0
    /// Extra width the music or Focus island ears need; while it is above zero it replaces the other growth and keeps the notch out of `compactIdle`.
    private(set) var islandGrowth: CGFloat = 0
    /// The panel's rect in screen coordinates, the single truth for hit testing, outside clicks, tracking and the edge glow:
    /// hanging from the notch while docked, wherever the user put it while floating.
    private(set) var panelRect: CGRect = .zero
    /// Where the panel hangs from the notch, kept while it floats so docking returns there.
    private(set) var dockedPanelRect: CGRect = .zero
    private(set) var panelScale: CGFloat = 1
    /// The box of the page the open panel shows, before scaling (`setPanelBox`).
    private(set) var panelBox = PanelBox.standard
    private(set) var visibleScreenHeight: CGFloat = 0
    /// The exact notch shape from the system bezel path, or nil if unavailable
    private(set) var systemNotchPath: CGPath?

    var isHiddenForFullscreen: Bool {
        _ = hideInFullscreenEnabled
        _ = hideDuringFullscreenVideoEnabled
        return (AppSettings.hideInFullscreen(in: userDefaults)
            || AppSettings.hideDuringFullscreenVideo(in: userDefaults) && isFullscreenVideoPlaying)
            && hasFullscreenWindowOnScreen
            && !frontmostAppIsSelf
    }

    private var collapsedBaseRect: CGRect {
        collapsedMode == .compactIdle ? compactNotchRect : notchRect
    }

    /// The island player's rect: the panel's top centre, sized by `IslandPlayerLayout`.
    var islandRect: CGRect {
        let size = IslandPlayerLayout.size(notchHeight: notchSize.height, scale: panelScale)
        return CGRect(x: panelRect.midX - size.width / 2, y: panelRect.maxY - size.height, width: size.width, height: size.height)
    }

    /// The alert card's rect, hung like the island.
    var cardRect: CGRect {
        let size = AlertCardLayout.size(notchHeight: notchSize.height, scale: panelScale)
        return CGRect(x: dockedPanelRect.midX - size.width / 2, y: dockedPanelRect.maxY - size.height, width: size.width, height: size.height)
    }

    var isPointerOnCard: Bool { isCard && cardRect.contains(mouseLocationProvider()) }

    /// What a click can land on right now. Closed, that includes the width the ears grew: it is drawn black, so it takes the click.
    var interactiveRect: CGRect {
        switch presentation {
        case .full: panelRect
        case .island: islandRect
        case .card: cardRect
        case .closed: visibleCollapsedRect
        }
    }

    var activeCollapsedRect: CGRect {
        guard !isHiddenForFullscreen else { return .zero }
        return isCollapsedHovered ? Self.makeCollapsedHoverRect(baseRect: collapsedBaseRect) : collapsedBaseRect
    }

    /// What the closed notch draws: the base rect plus the width each ear gained for a readout, a label or the roll call.
    var visibleCollapsedRect: CGRect {
        let rect = activeCollapsedRect
        guard rect != .zero else { return rect }
        return CGRect(x: rect.minX - earGrowthLeft, y: rect.minY, width: rect.width + earGrowthLeft + earGrowthRight, height: rect.height)
    }

    /// Set by the hit-test view so its hover tracking area follows the grown width.
    var onTrackingRectInvalidated: (() -> Void)?

    /// Runs a growth change and tells the tracking area when either side's width moved.
    private func trackingGrowthChange(_ change: () -> Void) {
        let before = (earGrowthLeft, earGrowthRight)
        change()
        if before != (earGrowthLeft, earGrowthRight) {
            onTrackingRectInvalidated?()
            // A shrinking zone can leave a still pointer outside it with no mouse event to say so.
            resyncCollapsedHoverIfNeeded()
        }
    }

    func setEarGrowth(_ growth: CGFloat, nameOnly: Bool = false) {
        guard readoutGrowth != growth || readoutNameOnly != nameOnly else { return }
        trackingGrowthChange {
            readoutGrowth = growth
            readoutNameOnly = nameOnly
        }
    }

    func setLabelGrowth(left: CGFloat, right: CGFloat) {
        guard labelGrowthLeft != left || labelGrowthRight != right else { return }
        trackingGrowthChange {
            labelGrowthLeft = left
            labelGrowthRight = right
        }
    }

    func setAgendaGrowth(_ growth: CGFloat) {
        guard agendaGrowth != growth else { return }
        trackingGrowthChange { agendaGrowth = growth }
    }

    func setIslandGrowth(_ growth: CGFloat) {
        let clamped = min(max(growth, 0), EarLayout.maxGrowth)
        guard islandGrowth != clamped else { return }
        trackingGrowthChange { islandGrowth = clamped }
        refreshIdleMode()
    }

    var collapsedTrackingRect: CGRect {
        // Not zeroed while hidden for fullscreen: the tracking area must survive a rebuild during fullscreen,
        // and `handleMouseLocationChanged` already ignores hover then.
        let rect = Self.makeCollapsedHoverRect(baseRect: notchRect)
        return CGRect(x: rect.minX - earGrowthLeft, y: rect.minY, width: rect.width + earGrowthLeft + earGrowthRight, height: rect.height)
    }

    init(
        notificationCenter: NotificationCenter = .default,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        userDefaults: UserDefaults = .standard,
        hoverExitDelay: Duration = .zero,
        hoverExpandDelay: Duration = .milliseconds(300),
        hoverCollapseDelay: Duration = .milliseconds(500),
        islandExitDelay: Duration = .seconds(1),
        activeSessionCountProvider: @escaping @MainActor () -> Int = { SessionStore.shared.activeSessionCount },
        collapsedRingVisibleProvider: @escaping @MainActor () -> Bool = {
            guard [AppSettings.notchLeftContent, AppSettings.notchRightContent].contains(where: { $0 == .ring || $0 == .line }) else {
                return false
            }
            return CollapsedRing.content(for: nil, only: AppSettings.ringProvider) != nil
        },
        frontmostIsSelfProvider: @escaping @MainActor () -> Bool = {
            NSWorkspace.shared.frontmostApplication?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        },
        fullscreenWindowDetector: @escaping @MainActor (NSScreen?) -> Bool = { screen in
            guard let screen else { return false }
            if let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
               DisplayPolicy.showsFullscreenSpace(on: id) { return true }
            return DisplayPolicy.hasFullscreenWindow(
                onScreenBounds: NotchPanelManager.cgBounds(for: screen),
                frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                selfPID: ProcessInfo.processInfo.processIdentifier
            )
        },
        fullscreenVideoDetector: @escaping @MainActor (NSScreen?) -> Bool = { screen in
            screen.map { DisplayPolicy.playsVideo(onScreenBounds: NotchPanelManager.cgBounds(for: $0)) } ?? false
        },
        mouseLocationProvider: @escaping @MainActor () -> CGPoint = { NSEvent.mouseLocation },
        isTextEditingActive: @escaping @MainActor () -> Bool = {
            (NSApp.keyWindow as? NotchPanel)?.firstResponder is NSTextView
        },
        isMouseButtonDown: @escaping @MainActor () -> Bool = {
            NSEvent.pressedMouseButtons & 1 != 0
        },
        collapsedHoverEnterFeedback: @escaping @MainActor () -> Void = { HapticService.shared.playHoverClick() },
        pinToggleFeedback: @escaping @MainActor () -> Void = { HapticService.shared.playToggle() },
        screenFramesProvider: @escaping @MainActor () -> [CGRect] = { NSScreen.screens.map(\.visibleFrame) },
        startEventMonitors: Bool = true,
        observeExternalState: Bool = true
    ) {
        self.notificationCenter = notificationCenter
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.userDefaults = userDefaults
        self.hoverExitDelay = hoverExitDelay
        self.hoverExpandDelay = hoverExpandDelay
        self.hoverCollapseDelay = hoverCollapseDelay
        self.islandExitDelay = islandExitDelay
        self.isTextEditingActive = isTextEditingActive
        self.isMouseButtonDown = isMouseButtonDown
        self.activeSessionCountProvider = activeSessionCountProvider
        self.collapsedRingVisibleProvider = collapsedRingVisibleProvider
        self.frontmostIsSelfProvider = frontmostIsSelfProvider
        self.fullscreenWindowDetector = fullscreenWindowDetector
        self.fullscreenVideoDetector = fullscreenVideoDetector
        self.observesExternalState = observeExternalState
        self.mouseLocationProvider = mouseLocationProvider
        self.collapsedHoverEnterFeedback = collapsedHoverEnterFeedback
        self.pinToggleFeedback = pinToggleFeedback
        self.screenFramesProvider = screenFramesProvider
        self.observedShowSpriteWhenIdle = AppSettings.showSpriteWhenIdle(in: userDefaults)
        self.hideInFullscreenEnabled = AppSettings.hideInFullscreen(in: userDefaults)
        self.hideDuringFullscreenVideoEnabled = AppSettings.hideDuringFullscreenVideo(in: userDefaults)

        if startEventMonitors {
            setupEventMonitors()
        }
        if observeExternalState {
            setupObservers()
        }

        refreshFullscreenState()
        refreshIdleMode()
    }

    deinit {
        MainActor.assumeIsolated {
            observerTokens.forEach { notificationCenter.removeObserver($0) }
            workspaceObserverTokens.forEach { workspaceNotificationCenter.removeObserver($0) }
            videoPollTask?.cancel()
            pendingHoverExitTask?.cancel()
            pendingHoverExpandTask?.cancel()
            pendingHoverCollapseTask?.cancel()
        }
    }

    static func cgBounds(for screen: NSScreen) -> CGRect {
        if let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
            return CGDisplayBounds(screenNumber)
        }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        return CGRect(
            x: screen.frame.origin.x,
            y: primaryHeight - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )
    }

    func updateGeometry(for screen: NSScreen) {
        currentScreen = screen
        let newNotchSize = screen.notchSize
        let screenFrame = screen.frame

        notchSize = newNotchSize
        screenHasNotch = screen.hasNotch
        systemNotchPath = screen.notchPath

        let usePill = DisplayPolicy.usesPill(
            hasNotch: screen.hasNotch,
            setting: AppSettings.usePillOnNotchlessScreens(in: userDefaults)
        )
        isPillMode = usePill
        let topOffset = usePill
            ? DisplayPolicy.pillTopOffset(screenFrame: screenFrame, visibleFrame: screen.visibleFrame)
            : 0
        pillTopOffset = topOffset

        let notchCenterX = screenFrame.origin.x + screenFrame.width / 2
        let sideWidth = NotchConstants.sideWidth(notchHeight: newNotchSize.height)
        // 8pt more per ear than the bare minimum, so a focus timer ("⏸ 24:51") fits in the black instead of being cut off.
        let notchTotalWidth = newNotchSize.width + sideWidth + Self.earExtraWidth

        if usePill {
            notchRect = DisplayPolicy.pillFrame(
                screenFrame: screenFrame,
                visibleFrame: screen.visibleFrame,
                size: CGSize(width: notchTotalWidth, height: newNotchSize.height)
            )
        } else {
            notchRect = CGRect(
                x: notchCenterX - notchTotalWidth / 2,
                y: screenFrame.maxY - newNotchSize.height,
                width: notchTotalWidth,
                height: newNotchSize.height
            )
        }

        compactNotchRect = Self.makeCompactNotchRect(notchSize: newNotchSize, notchRect: notchRect)

        visibleScreenHeight = screen.visibleFrame.height
        panelScale = AppSettings.expandedPanelScale(in: userDefaults)
            .resolved(visibleScreenHeight: visibleScreenHeight)
            .multiplier
        SettingsLayout.scale = panelScale

        let panelSize = NotchConstants.panelSize(scale: panelScale, box: panelBox)
        setDockedPanelRect(CGRect(
            x: notchCenterX - panelSize.width / 2,
            y: screenFrame.maxY - topOffset - panelSize.height,
            width: panelSize.width,
            height: panelSize.height
        ))

        refreshFullscreenState()
        refreshIdleMode()
    }

    /// A new notch geometry (screen, scale or pill change) moves where the panel hangs; a floating panel stays put, clamped
    /// to whatever screens exist now.
    private func setDockedPanelRect(_ rect: CGRect) {
        dockedPanelRect = rect
        panelRect = isFloating ? floatingRect(size: rect.size) : rect
    }

    /// The page on screen wants another box. The panel keeps its top centre at the notch, or its top-left corner while floating.
    func setPanelBox(_ box: PanelBox) {
        guard panelBox != box else { return }
        panelBox = box
        let size = NotchConstants.panelSize(scale: panelScale, box: box)
        setDockedPanelRect(CGRect(
            x: dockedPanelRect.midX - size.width / 2, y: dockedPanelRect.maxY - size.height, width: size.width, height: size.height
        ))
        onTrackingRectInvalidated?()
        if isFloating { notificationCenter.post(name: .lazyNotchPanelBoxDidChange, object: self) }
    }

    private func floatingRect(size: CGSize) -> CGRect {
        let topLeft = floatingTopLeft ?? savedFloatingTopLeft() ?? CGPoint(
            x: notchRect.midX - size.width / 2,
            y: notchRect.minY - Self.floatingFirstGap
        )
        let rect = CGRect(x: topLeft.x, y: topLeft.y - size.height, width: size.width, height: size.height)
        return DisplayPolicy.clampedFloatingRect(rect, screens: screenFramesProvider())
    }

    private func savedFloatingTopLeft() -> CGPoint? {
        guard let values = userDefaults.array(forKey: Self.floatingOriginKey) as? [Double], values.count == 2 else { return nil }
        return CGPoint(x: values[0], y: values[1])
    }

    /// The window's top inset: room for the shadow while floating, the pill's gap below the menu bar while docked.
    var windowTopInset: CGFloat { isFloating ? Self.floatingShadowInset : pillTopOffset }

    /// The window around a panel rect: as wide as the panel (its hit slack holds the shadow) and `topInset` taller.
    nonisolated static func windowFrame(around panel: CGRect, topInset: CGFloat) -> CGRect {
        CGRect(x: panel.minX, y: panel.minY, width: panel.width, height: panel.height + topInset)
    }

    nonisolated static func panelRect(inWindow window: CGRect, topInset: CGFloat) -> CGRect {
        CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - topInset)
    }

    /// Detaches the pinned, open panel from the notch. The remembered spot is used (clamped), else just below the notch.
    func float() {
        guard isExpanded, isPinned, !isFloating else { return }
        isFloating = true
        panelRect = floatingRect(size: dockedPanelRect.size)
        notificationCenter.post(name: .lazyNotchPanelExpansionDidChange, object: self)
    }

    /// Back to the notch, still pinned and open.
    func dock() {
        guard isFloating else { return }
        isFloating = false
        panelRect = dockedPanelRect
        notificationCenter.post(name: .lazyNotchPanelExpansionDidChange, object: self)
    }

    /// The window was dragged: take its new place, clamped, remember it. Returns the window frame it should have.
    @discardableResult
    func floatingWindowDidMove(to window: CGRect) -> CGRect {
        guard isFloating else { return window }
        let moved = Self.panelRect(inWindow: window, topInset: windowTopInset)
        let rect = DisplayPolicy.clampedFloatingRect(moved, screens: screenFramesProvider())
        floatingTopLeft = CGPoint(x: rect.minX, y: rect.maxY)
        userDefaults.set([Double(rect.minX), Double(rect.maxY)], forKey: Self.floatingOriginKey)
        panelRect = rect
        return Self.windowFrame(around: rect, topInset: windowTopInset)
    }

#if DEBUG
    func setGeometryForTesting(
        notchSize: CGSize,
        notchRect: CGRect,
        panelRect: CGRect = .zero,
        systemNotchPath: CGPath? = nil,
        isPillMode: Bool = false,
        pillTopOffset: CGFloat = 0,
        panelScale: CGFloat = 1
    ) {
        self.panelScale = panelScale
        self.notchSize = notchSize
        self.notchRect = notchRect
        setDockedPanelRect(panelRect)
        self.systemNotchPath = systemNotchPath
        self.isPillMode = isPillMode
        self.pillTopOffset = pillTopOffset

        compactNotchRect = Self.makeCompactNotchRect(notchSize: notchSize, notchRect: notchRect)

        refreshFullscreenState()
        refreshIdleMode()
    }
#endif

    /// True while the panel is open only because the pointer rested on the notch. It stays out of the keyboard's way
    /// (no key focus, no bare-digit answers) until a click or shortcut makes the user's intent clear.
    private(set) var openReason = PanelOpenReason.user
    var openedByHover: Bool { openReason == .hover }

    func setClosedMode(_ mode: ClosedNotchMode) { closedMode = mode }

    /// A deliberate open of an already-open panel (shortcut, click) upgrades how it was opened.
    func expand(reason: PanelOpenReason = .user) {
        guard presentation != .full else {
            if reason == .user { openReason = .user }
            return
        }
        openReason = reason
        open(.full)
    }

    /// Opens the compact player under the closed notch. A user click takes keyboard focus like the full panel does.
    func showIsland(reason: PanelOpenReason = .user) {
        guard presentation == .closed || isCard else { return }
        openReason = reason
        open(.island)
        scheduleIslandExitIfOutside()
    }

    /// Drops the alert card. Never over an open panel, player or hovered notch, and never while the notch is hidden. False when refused.
    func showCard() -> Bool {
        guard presentation == .closed, !isCollapsedHovered, !isHiddenForFullscreen else { return isCard }
        // Not the user's doing, so nothing takes the keyboard.
        openReason = .hover
        open(.card)
        return true
    }

    func hideCard() {
        if isCard { collapse() }
    }

    /// Starts the grace timer that closes the island once the pointer has been away from it. The tracking area's enter and
    /// exit events (and pin changes) call this instead of polling the mouse; the timer re-checks the pointer when it fires.
    func scheduleIslandExitIfOutside() {
        islandWatchTask?.cancel()
        islandWatchTask = nil
        guard isIsland, !isPinned, !islandRect.contains(mouseLocationProvider()) else { return }
        islandWatchTask = Task { [weak self, islandExitDelay] in
            try? await Task.sleep(for: islandExitDelay)
            guard !Task.isCancelled, let self, self.isIsland, !self.isPinned,
                  !self.islandRect.contains(self.mouseLocationProvider()) else { return }
            self.collapse()
        }
    }

    func handleIslandHoverEntered() {
        guard isIsland else { return }
        islandWatchTask?.cancel()
        islandWatchTask = nil
    }

    private func open(_ target: PanelPresentation) {
        cancelPendingHoverExitTask()
        cancelPendingHoverExpandTask()
        cancelPendingHoverCollapseTask()
        islandWatchTask?.cancel()
        hasCursorEnteredExpandedPanel = false
        setCollapsedHovered(false)
        setEarGrowth(0)
        presentation = target
        refreshIdleMode()
        notificationCenter.post(name: .lazyNotchPanelExpansionDidChange, object: self)
    }

    /// What a direct click on the closed notch opens.
    func openFromClick() {
        switch PanelPresentation.forClick(mode: closedMode) {
        case .island: showIsland()
        default: expand()
        }
    }

    /// A click that landed on a grown ear's own view. Does nothing if the mouse-down already opened the panel.
    func openFromEarClick() {
        guard presentation == .closed else { return }
        openFromClick()
    }

    /// An agent that needs you takes the island's place with the needs-you ears.
    func applyNeedsYou(_ needsYou: Bool) {
        if presentation.afterNeedsYou(needsYou) == .closed { collapse() }
    }

    func collapse() {
        guard isOpen else { return }
        cancelPendingHoverExitTask()
        cancelPendingHoverExpandTask()
        cancelPendingHoverCollapseTask()
        islandWatchTask?.cancel()
        hasCursorEnteredExpandedPanel = false
        openReason = .user
        presentation = .closed
        isPinned = false
        if isFloating {
            isFloating = false
            panelRect = dockedPanelRect
        }
        setCollapsedHovered(false)
        hoverReopenBlocked = visibleCollapsedRect.contains(mouseLocationProvider())
        refreshIdleMode()
        notificationCenter.post(name: .lazyNotchPanelExpansionDidChange, object: self)
    }

    func toggle() {
        if isOpen, !isCard {
            collapse()
        } else {
            expand()
        }
    }

    func togglePin() {
        // A floating panel stays pinned; its header offers Dock instead.
        guard !isFloating else { return }
        isPinned.toggle()
        pinToggleFeedback()
        if isPinned {
            cancelPendingHoverCollapseTask()
        }
        if isIsland { scheduleIslandExitIfOutside() }
    }

    private func handleCollapsedHoverEntered() {
        cancelPendingHoverExitTask()
        guard !isOpen else { return }
        setCollapsedHovered(true)
    }

    func handleCollapsedHoverExited() {
        guard !isOpen, isCollapsedHovered else { return }
        scheduleHoverExit()
    }

    func handleMouseLocationChanged(_ location: CGPoint) {
        guard !isOpen else { return }
        guard !isHiddenForFullscreen else {
            setCollapsedHovered(false)
            return
        }

        // Once hovered, the zone follows the grown ears so reaching for a readout doesn't end the hover.
        let trackingRect = isCollapsedHovered ? visibleCollapsedRect : collapsedBaseRect
        if trackingRect.contains(location) {
            handleCollapsedHoverEntered()
            updateHoverExpandZone(location)
        } else {
            hoverReopenBlocked = false
            // Coming back re-arms the dwell, even if the hover's exit grace has not run out yet.
            isPointerInHoverExpandZone = false
            cancelPendingHoverExpandTask()
            handleCollapsedHoverExited()
        }
    }

    func refreshIdleMode() {
        let shouldUseCompactIdle = activeSessionCountProvider() == 0
            && islandGrowth == 0
            && (!AppSettings.showSpriteWhenIdle(in: userDefaults) || !collapsedRingVisibleProvider())

        if !shouldUseCompactIdle || isOpen {
            cancelPendingHoverExitTask()
        }
        setCollapsedMode(shouldUseCompactIdle ? .compactIdle : .normalCollapsed)
        resyncCollapsedHoverIfNeeded()
    }

    func refreshIdleModeIfShowSpritePreferenceChanged() {
        let current = AppSettings.showSpriteWhenIdle(in: userDefaults)
        guard current != observedShowSpriteWhenIdle else { return }
        observedShowSpriteWhenIdle = current
        refreshIdleMode()
    }

    /// Called when the notch shows again (`AttentionDelivery` replays held finishes).
    var onFullscreenCleared: (() -> Void)?

    func refreshFullscreenState() {
        let wasHidden = isHiddenForFullscreen
        frontmostAppIsSelf = frontmostIsSelfProvider()
        hasFullscreenWindowOnScreen = fullscreenWindowDetector(currentScreen)
        let watchesVideo = hasFullscreenWindowOnScreen && hideDuringFullscreenVideoEnabled && !hideInFullscreenEnabled
        isFullscreenVideoPlaying = watchesVideo && fullscreenVideoDetector(currentScreen)
        pollVideo(watchesVideo)
        if isHiddenForFullscreen {
            if isCollapsedHovered { setCollapsedHovered(false) }
            // A card nobody can see is over; it must not come back when fullscreen ends.
            hideCard()
        }
        if wasHidden && !isHiddenForFullscreen { onFullscreenCleared?() }
    }

    private func pollVideo(_ on: Bool) {
        guard on, observesExternalState else {
            videoPollTask?.cancel()
            videoPollTask = nil
            return
        }
        guard videoPollTask == nil else { return }
        videoPollTask = Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                if fullscreenVideoDetector(currentScreen) != isFullscreenVideoPlaying { refreshFullscreenState() }
            }
        }
    }

    func refreshHideInFullscreenIfPreferenceChanged() {
        let current = AppSettings.hideInFullscreen(in: userDefaults)
        let duringVideo = AppSettings.hideDuringFullscreenVideo(in: userDefaults)
        guard current != hideInFullscreenEnabled || duringVideo != hideDuringFullscreenVideoEnabled else { return }
        hideInFullscreenEnabled = current
        hideDuringFullscreenVideoEnabled = duringVideo
        refreshFullscreenState()
    }

    private func setupObservers() {
        observerTokens.append(
            notificationCenter.addObserver(
                forName: .sessionStoreActiveSessionCountDidChange,
                object: SessionStore.shared,
                queue: nil
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshIdleMode()
                }
            }
        )

        observerTokens.append(
            notificationCenter.addObserver(
                forName: UserDefaults.didChangeNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshIdleModeIfShowSpritePreferenceChanged()
                    self?.refreshHideInFullscreenIfPreferenceChanged()
                }
            }
        )

        workspaceObserverTokens.append(
            workspaceNotificationCenter.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshFullscreenState()
                }
            }
        )

        workspaceObserverTokens.append(
            workspaceNotificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshFullscreenState()
                }
            }
        )
    }

    private func setupEventMonitors() {
        mouseDownMonitor = EventMonitor(mask: .leftMouseDown) { [weak self] event in
            let location = Self.screenLocation(from: event)
            Task { @MainActor in
                self?.handleMouseDown(at: location)
            }
        }
        mouseDownMonitor?.start()
    }

    private static func screenLocation(from event: NSEvent) -> CGPoint {
        if let window = event.window {
            return window.convertPoint(toScreen: event.locationInWindow)
        }
        if let cgEvent = event.cgEvent {
            return cgEvent.unflippedLocation
        }
        return NSEvent.mouseLocation
    }

    /// True when a system panel the app opened (colour panel, open or save panel, alert) is up. A click in it is outside
    /// the notch panel but must not close Settings under it.
    static func blocksOutsideCollapse(colorPanelVisible: Bool, hasModalWindow: Bool, hasFilePanelOrSheet: Bool) -> Bool {
        colorPanelVisible || hasModalWindow || hasFilePanelOrSheet
    }

    static func systemPanelIsOpen() -> Bool {
        blocksOutsideCollapse(
            colorPanelVisible: NSColorPanel.shared.isVisible,
            hasModalWindow: NSApp.modalWindow != nil,
            hasFilePanelOrSheet: NSApp.windows.contains { $0.isVisible && ($0 is NSSavePanel || $0.isSheet) }
        )
    }

    private func handleMouseDown(at location: CGPoint) {
        switch presentation {
        case .full:
            if panelRect.contains(location) { openReason = .user }
            if !isPinned && !panelRect.contains(location) && !Self.systemPanelIsOpen() {
                collapse()
            }
        case .island:
            // A click on a player the pointer opened keeps it and makes it the user's; the notch again closes one they clicked open.
            if islandRect.contains(location) {
                let wasHover = openedByHover
                openReason = .user
                if wasHover { return }
            }
            // The notch again, or anywhere outside the island, closes it.
            if !isPinned && (activeCollapsedRect.contains(location) || !islandRect.contains(location)) && !Self.systemPanelIsOpen() {
                collapse()
            }
        case .card:
            // The card answers its own clicks and leaves by itself; the notch above it still opens the panel.
            if activeCollapsedRect.contains(location) { openFromClick() }
        case .closed:
            guard !isHiddenForFullscreen else { return }
            if activeCollapsedRect.contains(location) {
                openFromClick()
            }
        }
    }

#if DEBUG
    func handleMouseDownForTesting(at location: CGPoint) {
        handleMouseDown(at: location)
    }
#endif

    private func scheduleHoverExit() {
        cancelPendingHoverExitTask()
        if hoverExitDelay == .zero {
            setCollapsedHovered(false)
            return
        }

        pendingHoverExitTask = Task { [weak self, hoverExitDelay] in
            try? await Task.sleep(for: hoverExitDelay)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard let self else { return }
                guard !self.isOpen else { return }
                self.setCollapsedHovered(false)
            }
        }
    }

    private func cancelPendingHoverExitTask() {
        pendingHoverExitTask?.cancel()
        pendingHoverExitTask = nil
    }

    private var isExpandOnHoverEnabled: Bool {
        userDefaults.bool(forKey: AppSettings.expandOnHoverKey)
    }

    private func scheduleHoverExpand() {
        guard isExpandOnHoverEnabled, !isOpen else { return }
        cancelPendingHoverExpandTask()
        if hoverExpandDelay == .zero {
            expandFromHoverIfStillEligible()
            return
        }

        pendingHoverExpandTask = Task { [weak self, hoverExpandDelay] in
            try? await Task.sleep(for: hoverExpandDelay)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                self?.expandFromHoverIfStillEligible()
            }
        }
    }

    private func expandFromHoverIfStillEligible() {
        guard isExpandOnHoverEnabled, !isOpen, !isHiddenForFullscreen, isCollapsedHovered, !hoverReopenBlocked, !fileDragBandShowing else { return }
        let location = mouseLocationProvider()
        guard activeCollapsedRect.contains(location) || closedMode == .music, isInHoverExpandZone(location) else { return }
        // Resting on the music shows the compact player, like a click does; everything else opens the full panel.
        if PanelPresentation.forClick(mode: closedMode) == .island {
            showIsland(reason: .hover)
        } else {
            expand(reason: .hover)
        }
    }

    /// Only the middle of the notch opens on hover. The ears (usage ring, creature) are buttons:
    /// hovering them does nothing, so they can be clicked without the panel opening first.
    nonisolated static func isInHoverExpandZone(_ location: CGPoint, notchMidX: CGFloat, notchWidth: CGFloat) -> Bool {
        abs(location.x - notchMidX) <= notchWidth / 2
    }

    private func isInHoverExpandZone(_ location: CGPoint) -> Bool {
        // The music ears hold the art and bars, not buttons, so the whole band opens the player.
        if closedMode == .music { return visibleCollapsedRect.contains(location) }
        return Self.isInHoverExpandZone(location, notchMidX: collapsedBaseRect.midX, notchWidth: notchSize.width)
    }

    private func updateHoverExpandZone(_ location: CGPoint) {
        let inZone = isInHoverExpandZone(location)
        guard inZone != isPointerInHoverExpandZone else { return }
        isPointerInHoverExpandZone = inZone
        if inZone {
            scheduleHoverExpand()
        } else {
            cancelPendingHoverExpandTask()
        }
    }

    private func cancelPendingHoverExpandTask() {
        pendingHoverExpandTask?.cancel()
        pendingHoverExpandTask = nil
    }

    func handleExpandedPanelHoverEntered() {
        guard isExpanded else { return }
        hasCursorEnteredExpandedPanel = true
        cancelPendingHoverCollapseTask()
    }

    func handleExpandedPanelHoverExited() {
        guard isExpanded, isExpandOnHoverEnabled, hasCursorEnteredExpandedPanel, !isPinned else { return }
        scheduleHoverCollapse()
    }

    private func scheduleHoverCollapse() {
        cancelPendingHoverCollapseTask()
        if hoverCollapseDelay == .zero {
            collapseFromHoverIfStillEligible()
            return
        }

        pendingHoverCollapseTask = Task { [weak self, hoverCollapseDelay] in
            try? await Task.sleep(for: hoverCollapseDelay)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                self?.collapseFromHoverIfStillEligible()
            }
        }
    }

    private func collapseFromHoverIfStillEligible() {
        guard isExpandOnHoverEnabled, isExpanded, !isPinned, !Self.systemPanelIsOpen() else { return }
        if isTextEditingActive() || isMouseButtonDown() {
            guard hoverCollapseDelay != .zero else { return }
            scheduleHoverCollapse()
            return
        }
        collapse()
    }

    private func cancelPendingHoverCollapseTask() {
        pendingHoverCollapseTask?.cancel()
        pendingHoverCollapseTask = nil
    }

    private func resyncCollapsedHoverIfNeeded() {
        guard isCollapsedHovered, !isOpen else { return }
        handleMouseLocationChanged(mouseLocationProvider())
    }

    private func setCollapsedMode(_ newMode: CollapsedMode) {
        guard collapsedMode != newMode else { return }
        collapsedMode = newMode
    }

    private func setCollapsedHovered(_ newValue: Bool) {
        guard isCollapsedHovered != newValue else { return }
        isCollapsedHovered = newValue

        isPointerInHoverExpandZone = false
        if newValue {
            collapsedHoverEnterFeedback()
            updateHoverExpandZone(mouseLocationProvider())
        } else {
            cancelPendingHoverExpandTask()
        }
    }
}

extension Notification.Name {
    static let lazyNotchPanelExpansionDidChange = Notification.Name("lazyNotchPanelExpansionDidChange")
    /// A floating panel changed size with its page, so its window must follow.
    static let lazyNotchPanelBoxDidChange = Notification.Name("lazyNotchPanelBoxDidChange")
}
