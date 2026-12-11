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
    private let anyNeedsYouProvider: @MainActor () -> Bool
    private let frontmostIsSelfProvider: @MainActor () -> Bool
    private let fullscreenWindowDetector: @MainActor (NSScreen?) -> Bool
    private let mouseLocationProvider: @MainActor () -> CGPoint
    private let collapsedHoverEnterFeedback: @MainActor () -> Void
    private let pinToggleFeedback: @MainActor () -> Void

    private var observerTokens: [NSObjectProtocol] = []
    private var workspaceObserverTokens: [NSObjectProtocol] = []
    private var currentScreen: NSScreen?
    private var observedShowSpriteWhenIdle = false
    private var pendingHoverExitTask: Task<Void, Never>?
    private var pendingHoverExpandTask: Task<Void, Never>?
    private var pendingHoverCollapseTask: Task<Void, Never>?
    private var hasCursorEnteredExpandedPanel = false
    private var mouseDownMonitor: EventMonitor?

    private(set) var isExpanded = false
    private(set) var isPinned = false
    private(set) var isCollapsedHovered = false
    private var isPointerInHoverExpandZone = false
    private(set) var collapsedMode: CollapsedMode = .normalCollapsed
    private(set) var notchSize: CGSize = .zero
    private(set) var screenHasNotch = false
    private(set) var isPillMode = false
    private(set) var pillTopOffset: CGFloat = 0
    private(set) var hasFullscreenWindowOnScreen = false
    private(set) var frontmostAppIsSelf = false
    private(set) var hideInFullscreenEnabled = false
    private(set) var notchRect: CGRect = .zero
    private(set) var compactNotchRect: CGRect = .zero
    nonisolated static let earExtraWidth: CGFloat = 16
    /// Extra width on each side of the closed notch while an ear readout is showing.
    var earGrowth: CGFloat { islandGrowth > 0 ? islandGrowth : max(readoutGrowth, agendaGrowth, labelGrowth) }
    private var readoutGrowth: CGFloat = 0
    /// Extra width the focus and meeting label needs to stay inside the black; the readout lines are independent of it.
    private var agendaGrowth: CGFloat = 0
    /// Extra width the needs-you count and the ring's percentage need beside their icons (`EarLayout.labelGrowth`).
    private var labelGrowth: CGFloat = 0
    /// Extra width the music or Focus island ears need; while it is above zero it replaces the other growth and keeps the notch out of `compactIdle`.
    private(set) var islandGrowth: CGFloat = 0
    private(set) var panelRect: CGRect = .zero
    private(set) var panelScale: CGFloat = 1
    private(set) var visibleScreenHeight: CGFloat = 0
    /// The exact notch shape from the system bezel path, or nil if unavailable
    private(set) var systemNotchPath: CGPath?

    var isHiddenForFullscreen: Bool {
        _ = hideInFullscreenEnabled
        return DisplayPolicy.shouldHideForFullscreen(
            hasFullscreenWindow: hasFullscreenWindowOnScreen,
            frontmostIsSelf: frontmostAppIsSelf,
            anyNeedsYou: anyNeedsYouProvider(),
            enabled: AppSettings.hideInFullscreen(in: userDefaults)
        )
    }

    private var collapsedBaseRect: CGRect {
        collapsedMode == .compactIdle ? compactNotchRect : notchRect
    }

    var activeCollapsedRect: CGRect {
        guard !isHiddenForFullscreen else { return .zero }
        return isCollapsedHovered ? Self.makeCollapsedHoverRect(baseRect: collapsedBaseRect) : collapsedBaseRect
    }

    /// What the closed notch draws: the clickable rect plus the width an ear readout or a long label gains.
    /// The grown part sits over other apps' menu-bar items, so it is not hit-tested.
    var visibleCollapsedRect: CGRect {
        let rect = activeCollapsedRect
        return rect == .zero ? rect : rect.insetBy(dx: -earGrowth, dy: 0)
    }

    func setEarGrowth(_ growth: CGFloat) {
        guard readoutGrowth != growth else { return }
        readoutGrowth = growth
    }

    func setLabelGrowth(_ growth: CGFloat) {
        guard labelGrowth != growth else { return }
        labelGrowth = growth
    }

    func setAgendaGrowth(_ growth: CGFloat) {
        guard agendaGrowth != growth else { return }
        agendaGrowth = growth
    }

    func setIslandGrowth(_ growth: CGFloat) {
        let clamped = min(max(growth, 0), EarLayout.maxGrowth)
        guard islandGrowth != clamped else { return }
        islandGrowth = clamped
        refreshIdleMode()
    }

    var collapsedTrackingRect: CGRect {
        guard !isHiddenForFullscreen else { return .zero }
        return Self.makeCollapsedHoverRect(baseRect: notchRect)
    }

    init(
        notificationCenter: NotificationCenter = .default,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        userDefaults: UserDefaults = .standard,
        hoverExitDelay: Duration = .zero,
        hoverExpandDelay: Duration = .milliseconds(300),
        hoverCollapseDelay: Duration = .milliseconds(500),
        activeSessionCountProvider: @escaping @MainActor () -> Int = { SessionStore.shared.activeSessionCount },
        collapsedRingVisibleProvider: @escaping @MainActor () -> Bool = {
            guard AppSettings.isUsageEnabled,
                  [AppSettings.notchLeftContent, AppSettings.notchRightContent].contains(where: { $0 == .ring || $0 == .line }) else {
                return false
            }
            return CollapsedRing.content(for: nil) != nil
        },
        anyNeedsYouProvider: @escaping @MainActor () -> Bool = {
            SessionStore.shared.sortedSessions.contains { $0.state.task == .waiting }
        },
        frontmostIsSelfProvider: @escaping @MainActor () -> Bool = {
            NSWorkspace.shared.frontmostApplication?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        },
        fullscreenWindowDetector: @escaping @MainActor (NSScreen?) -> Bool = { screen in
            guard let screen else { return false }
            return DisplayPolicy.hasFullscreenWindow(
                onScreenBounds: NotchPanelManager.cgBounds(for: screen),
                frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                selfPID: ProcessInfo.processInfo.processIdentifier
            )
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
        startEventMonitors: Bool = true,
        observeExternalState: Bool = true
    ) {
        self.notificationCenter = notificationCenter
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.userDefaults = userDefaults
        self.hoverExitDelay = hoverExitDelay
        self.hoverExpandDelay = hoverExpandDelay
        self.hoverCollapseDelay = hoverCollapseDelay
        self.isTextEditingActive = isTextEditingActive
        self.isMouseButtonDown = isMouseButtonDown
        self.activeSessionCountProvider = activeSessionCountProvider
        self.collapsedRingVisibleProvider = collapsedRingVisibleProvider
        self.anyNeedsYouProvider = anyNeedsYouProvider
        self.frontmostIsSelfProvider = frontmostIsSelfProvider
        self.fullscreenWindowDetector = fullscreenWindowDetector
        self.mouseLocationProvider = mouseLocationProvider
        self.collapsedHoverEnterFeedback = collapsedHoverEnterFeedback
        self.pinToggleFeedback = pinToggleFeedback
        self.observedShowSpriteWhenIdle = AppSettings.showSpriteWhenIdle(in: userDefaults)
        self.hideInFullscreenEnabled = AppSettings.hideInFullscreen(in: userDefaults)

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

        let panelSize = NotchConstants.panelSize(scale: panelScale)
        panelRect = CGRect(
            x: notchCenterX - panelSize.width / 2,
            y: screenFrame.maxY - topOffset - panelSize.height,
            width: panelSize.width,
            height: panelSize.height
        )

        refreshFullscreenState()
        refreshIdleMode()
    }

#if DEBUG
    func setGeometryForTesting(
        notchSize: CGSize,
        notchRect: CGRect,
        panelRect: CGRect = .zero,
        systemNotchPath: CGPath? = nil,
        isPillMode: Bool = false,
        pillTopOffset: CGFloat = 0
    ) {
        self.notchSize = notchSize
        self.notchRect = notchRect
        self.panelRect = panelRect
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

    /// A deliberate open of an already-open panel (shortcut, click) upgrades how it was opened.
    func expand(reason: PanelOpenReason = .user) {
        guard !isExpanded else {
            if reason == .user { openReason = .user }
            return
        }
        openReason = reason
        cancelPendingHoverExitTask()
        cancelPendingHoverExpandTask()
        cancelPendingHoverCollapseTask()
        hasCursorEnteredExpandedPanel = false
        setCollapsedHovered(false)
        setEarGrowth(0)
        isExpanded = true
        refreshIdleMode()
        notificationCenter.post(name: .notchiPanelExpansionDidChange, object: self)
    }

    func collapse() {
        guard isExpanded else { return }
        cancelPendingHoverExitTask()
        cancelPendingHoverExpandTask()
        cancelPendingHoverCollapseTask()
        hasCursorEnteredExpandedPanel = false
        openReason = .user
        isExpanded = false
        isPinned = false
        setCollapsedHovered(false)
        refreshIdleMode()
        notificationCenter.post(name: .notchiPanelExpansionDidChange, object: self)
    }

    func toggle() {
        if isExpanded {
            collapse()
        } else {
            expand()
        }
    }

    func togglePin() {
        isPinned.toggle()
        pinToggleFeedback()
        if isPinned {
            cancelPendingHoverCollapseTask()
        }
    }

    private func handleCollapsedHoverEntered() {
        cancelPendingHoverExitTask()
        guard !isExpanded else { return }
        setCollapsedHovered(true)
    }

    func handleCollapsedHoverExited() {
        guard !isExpanded, isCollapsedHovered else { return }
        scheduleHoverExit()
    }

    func handleMouseLocationChanged(_ location: CGPoint) {
        guard !isExpanded else { return }
        guard !isHiddenForFullscreen else {
            setCollapsedHovered(false)
            return
        }

        let trackingRect = isCollapsedHovered ? activeCollapsedRect : collapsedBaseRect
        if trackingRect.contains(location) {
            handleCollapsedHoverEntered()
            updateHoverExpandZone(location)
        } else {
            handleCollapsedHoverExited()
        }
    }

    func refreshIdleMode() {
        let shouldUseCompactIdle = activeSessionCountProvider() == 0
            && islandGrowth == 0
            && (!AppSettings.showSpriteWhenIdle(in: userDefaults) || !collapsedRingVisibleProvider())

        if !shouldUseCompactIdle || isExpanded {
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

    func refreshFullscreenState() {
        frontmostAppIsSelf = frontmostIsSelfProvider()
        hasFullscreenWindowOnScreen = fullscreenWindowDetector(currentScreen)
        if isHiddenForFullscreen && isCollapsedHovered {
            setCollapsedHovered(false)
        }
    }

    private func refreshHideInFullscreenIfPreferenceChanged() {
        let current = AppSettings.hideInFullscreen(in: userDefaults)
        guard current != hideInFullscreenEnabled else { return }
        hideInFullscreenEnabled = current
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
        if isExpanded {
            if panelRect.contains(location) { openReason = .user }
            if !isPinned && !panelRect.contains(location) && !Self.systemPanelIsOpen() {
                collapse()
            }
        } else {
            guard !isHiddenForFullscreen else { return }
            if activeCollapsedRect.contains(location) {
                expand()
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
                guard !self.isExpanded else { return }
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
        guard isExpandOnHoverEnabled, !isExpanded else { return }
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
        guard isExpandOnHoverEnabled, !isExpanded, !isHiddenForFullscreen, isCollapsedHovered else { return }
        let location = mouseLocationProvider()
        guard activeCollapsedRect.contains(location), isInHoverExpandZone(location) else { return }
        expand(reason: .hover)
    }

    /// Only the middle of the notch opens on hover. The ears (usage ring, creature) are buttons:
    /// hovering them does nothing, so they can be clicked without the panel opening first.
    nonisolated static func isInHoverExpandZone(_ location: CGPoint, notchMidX: CGFloat, notchWidth: CGFloat) -> Bool {
        abs(location.x - notchMidX) <= notchWidth / 2
    }

    private func isInHoverExpandZone(_ location: CGPoint) -> Bool {
        Self.isInHoverExpandZone(location, notchMidX: collapsedBaseRect.midX, notchWidth: notchSize.width)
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
        guard isCollapsedHovered, !isExpanded else { return }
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
    static let notchiPanelExpansionDidChange = Notification.Name("notchiPanelExpansionDidChange")
}
