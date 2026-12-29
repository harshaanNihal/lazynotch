import AppKit
import CoreText
import os.log
import SwiftUI

private let logger = Logger(subsystem: "com.lazynotch.app", category: "AppDelegate")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notchPanel: NotchPanel?
    private let windowHeightSlack: CGFloat = 50
    private var observedPanelScale = AppSettings.expandedPanelScale
    private var observedUsePill = AppSettings.usePillOnNotchlessScreens
    private var observedExpandOnHover = AppSettings.expandOnHover
    private let integrationCoordinator = IntegrationCoordinator.shared
    private let globalShortcutService = GlobalShortcutService.shared
    private var minimizeShortcutMonitor: Any?
    private var defaultsObserverToken: NSObjectProtocol?
    /// Whether the window is currently laid out for a floating panel; `applyFloatingState` moves it when the manager disagrees.
    private var windowIsFloating = false
    /// Counts float and dock slides, so one overtaken by a newer slide never places the window.
    private var floatingSlide = 0
    private var isSliding = false

    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.registerBundledFonts()
        // Capture mode (DEBUG) starts from default preferences and skips the first-run detection, which would write them
        // and open onboarding over every shot; `NOTCHDECK_SETUP=1` still shows it.
        let shouldShowSetup = isRunningTests || CaptureMode.isOn ? false : SetupState.configureInitialState()
        // Tests share the installed app's preferences.
        if CaptureMode.isOn, !isRunningTests { ExtensionMigration.applyCaptureOverride() }
        AppSettings.registerDefaults()
        guard !isRunningTests else { return }
        SetupState.shared.isSetupShowing = shouldShowSetup
        #if DEBUG
        // `NOTCHDECK_SETUP=1` shows first-run setup without touching defaults, for captures.
        if ProcessInfo.processInfo.environment["NOTCHDECK_SETUP"] == "1" { SetupState.shared.isSetupShowing = true }
        // `NOTCHDECK_FOCUS_SAMPLE=running|paused|idle` seeds Focus state and 3 finished sessions in memory, for captures.
        if let focusSample = ProcessInfo.processInfo.environment["NOTCHDECK_FOCUS_SAMPLE"] {
            FocusTimer.shared.applyDebugSample(focusSample)
        }
        #endif
        LegacyCleanup.run()
        if !CaptureMode.isOn { ThemeCommand.listen() }

        NSApplication.shared.setActivationPolicy(.accessory)
        setupNotchWindow()
        globalShortcutService.start()
        MenuBarController.shared.sync()
        installMinimizeShortcutGuard()
        observeScreenChanges()
        observePanelExpansionChanges()
        observeWakeNotifications()
        // Before the hook listener starts, so a hook for a restored session finds it. Saving starts only after the restore.
        // Capture mode (DEBUG) starts empty, never restores or saves the owner's sessions, and never scans for their agents.
        if !CaptureMode.isOn {
            LazyNotchStateMachine.shared.restoreSessions()
            SessionStore.shared.startPersisting()
        }
        CallQuiet.shared.startWatching()
        startProviderServices()
        if !CaptureMode.isOn { VersionCheck.shared.sync() }
        if !CaptureMode.isOn { HerdrService.shared.startPolling() }
        SectionServices.startEnabled()
        Extensions.activateEnabled()
        Extensions.startPlugins()
        if shouldShowSetup {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                NotchPanelManager.shared.expand(reason: .automatic)
            }
        }
        openPageFromLaunchEnvironment()
        #if DEBUG
        openIslandFromLaunchEnvironment()
        openFloatingFromLaunchEnvironment()
        #endif
        previewGlowFromLaunchEnvironment()
        DebugEarHooks.holdEarFromLaunchEnvironment()
    }

    /// Opening the app again from Finder, Spotlight or the Dock opens the panel; there is no window to bring forward.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !isRunningTests else { return false }
        NotchPanelManager.shared.expand(reason: .user)
        return false
    }

    private func previewGlowFromLaunchEnvironment() {
        #if DEBUG
        // `NOTCHDECK_GLOW=needsYou|done|failed` replays that glow from 3 s after launch, every 3 s for ~20 s, so a capture can catch it.
        let statuses: [String: EarReadout.Status] = ["needsYou": .needsYou, "done": .done, "failed": .failed]
        guard let raw = ProcessInfo.processInfo.environment["NOTCHDECK_GLOW"], let status = statuses[raw] else { return }
        for step in 0..<7 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3 + Double(step) * 3) {
                EdgeGlowController.shared.preview(status)
            }
        }
        #endif
    }

    private static func registerBundledFonts() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    #if DEBUG
    /// `NOTCHDECK_ISLAND=1` with `NOTCHDECK_MEDIA_SAMPLE=1` opens and pins the island player, for screenshots.
    private func openIslandFromLaunchEnvironment() {
        let env = ProcessInfo.processInfo.environment
        guard env["NOTCHDECK_ISLAND"] == "1", env["NOTCHDECK_MEDIA_SAMPLE"] == "1" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            NotchPanelManager.shared.showIsland(reason: .automatic)
            if !NotchPanelManager.shared.isPinned { NotchPanelManager.shared.togglePin() }
        }
    }

    /// `NOTCHDECK_FLOAT=1` opens the panel pinned and floating, for screenshots.
    private func openFloatingFromLaunchEnvironment() {
        guard ProcessInfo.processInfo.environment["NOTCHDECK_FLOAT"] == "1" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            let manager = NotchPanelManager.shared
            manager.expand(reason: .automatic)
            if !manager.isPinned { manager.togglePin() }
            manager.float()
        }
    }
    #endif

    /// `NOTCHDECK_OPEN=fleet|day|media|rewrite` opens and pins the panel on that tab, for screenshots.
    private func openPageFromLaunchEnvironment() {
        guard let page = ProcessInfo.processInfo.environment["NOTCHDECK_OPEN"] else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            NotchPanelManager.shared.expand(reason: .automatic)
            if !NotchPanelManager.shared.isPinned { NotchPanelManager.shared.togglePin() }
            NotificationCenter.default.post(name: .notchDeckOpenPage, object: page)
        }
        #if DEBUG
        // `NOTCHDECK_DEMO=permissions` seeds fake sessions with pending permission requests (see `seedDemoPermissionRequests`).
        if ProcessInfo.processInfo.environment["NOTCHDECK_DEMO"] == "permissions" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { SessionStore.shared.seedDemoPermissionRequests() }
            // `NOTCHDECK_DEMO_SELECT=db-tools` opens that demo session's feed once the panel is up.
            if let name = ProcessInfo.processInfo.environment["NOTCHDECK_DEMO_SELECT"] {
                // Re-selected for a few seconds: a real session's activity would otherwise override it.
                for step in 0..<20 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4 + Double(step) * 0.5) { SessionStore.shared.selectDemoSession(name) }
                }
            }
        }
        // `NOTCHDECK_SCROLL_END=1` scrolls every scroll view to its end, so a screenshot proves the bottom is reachable.
        if ProcessInfo.processInfo.environment["NOTCHDECK_SCROLL_END"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                func scrollViews(in view: NSView) -> [NSScrollView] {
                    ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollViews)
                }
                for scrollView in NSApp.windows.compactMap(\.contentView).flatMap(scrollViews) {
                    guard let doc = scrollView.documentView else { continue }
                    let overflow = doc.bounds.height - scrollView.contentView.bounds.height
                    guard overflow > 0 else { continue }
                    scrollView.contentView.scroll(to: NSPoint(x: scrollView.contentView.bounds.minX, y: doc.isFlipped ? overflow : 0))
                    scrollView.reflectScrolledClipView(scrollView.contentView)
                }
            }
        }
        #endif
    }

    // WHY: launch preparation and hook installation can run shell probes with
    // multi-second timeouts, so they must stay off the main thread to keep the
    // launch animation responsive. Usage polling starts afterwards so its CLI
    // probes reuse the cached config resolution.
    private func startProviderServices() {
        Task.detached(priority: .utility) { [integrationCoordinator] in
            integrationCoordinator.prepareForLaunch()
            if SetupState.shouldInstallHooksAtLaunch(), !CaptureMode.isOn {
                integrationCoordinator.installHooksIfNeeded()
            }
            await MainActor.run {
                NotificationCenter.default.post(name: .lazyNotchLaunchHookInstallDidFinish, object: nil)
            }
            integrationCoordinator.start { observation in
                HookHealthService.shared.noteEvent(from: observation.sessionKey.provider, rawSessionId: observation.sessionKey.rawSessionId)
                LazyNotchStateMachine.shared.handleEvent(observation)
            }
            if CaptureMode.isOn {
                // Sample limits and sample cost history: nothing reads transcripts, usage files or the network.
                await MainActor.run {
                    ClaudeUsageService.shared.applyCaptureSample()
                    CodexUsageService.shared.applyCaptureSample()
                }
                await ClaudeAccountStore.shared.refreshInBackground()
                await MainActor.run { HookHealthService.shared.start() }
                return
            }
            await ClaudeUsageService.shared.startPolling()
            // Builds the account list after the hooks install, which also starts each other account's usage.
            await ClaudeAccountStore.shared.refreshInBackground()
            await CodexUsageService.shared.startPolling()
            await DevinUsageService.shared.startPolling()
            // Sends nothing until the user connects a Devin API key.
            await MainActor.run { DevinCloudService.shared.startPolling() }
            await AntigravityUsageStore.shared.start()
            await MainActor.run {
                HookHealthService.shared.start()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeMinimizeShortcutGuard()
        SessionStore.shared.flushPersistence()
        globalShortcutService.stop()
        integrationCoordinator.stop()
        ClaudeUsageServices.shared.stopPolling()
        CodexUsageService.shared.stopPolling()
        DevinUsageService.shared.stopPolling()
        DevinCloudService.shared.stopPolling()
    }

    @MainActor private func setupNotchWindow() {
        ScreenSelector.shared.refreshScreens()
        guard let screen = ScreenSelector.shared.selectedScreen else { return }
        NotchPanelManager.shared.updateGeometry(for: screen)

        let panel = NotchPanel(frame: windowFrame(for: screen))

        let contentView = NotchContentView()
        let hostingView = NSHostingView(rootView: contentView)
        // The window frame is set by hand, so re-measuring intrinsic size only adds a constraint pass to every animation frame.
        hostingView.sizingOptions = []

        let hitTestView = NotchHitTestView()
        hitTestView.panelManager = NotchPanelManager.shared
        hitTestView.addSubview(hostingView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: hitTestView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: hitTestView.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: hitTestView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: hitTestView.trailingAnchor),
        ])

        panel.contentView = hitTestView
        panel.orderFrontRegardless()
        AnimationVisibility.shared.start(observing: panel)

        self.notchPanel = panel
    }

    private func installMinimizeShortcutGuard() {
        guard minimizeShortcutMonitor == nil else { return }
        minimizeShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                  NSApp.activationPolicy() == .accessory,
                  notchPanel?.isVisible == true,
                  NotchPanel.isMiniaturizeShortcut(event) else {
                return event
            }

            return nil
        }
    }

    private func removeMinimizeShortcutGuard() {
        if let minimizeShortcutMonitor {
            NSEvent.removeMonitor(minimizeShortcutMonitor)
            self.minimizeShortcutMonitor = nil
        }
    }

    private func observeScreenChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(repositionWindow),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    private func observePanelExpansionChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshPanelTrackingAreas),
            name: .lazyNotchPanelExpansionDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyFloatingState),
            name: .lazyNotchPanelExpansionDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(resizeFloatingWindow),
            name: .lazyNotchPanelBoxDidChange,
            object: nil
        )
        defaultsObserverToken = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.repositionWindowIfPanelScaleChanged()
                self?.repositionWindowIfUsePillChanged()
                self?.refreshPanelTrackingAreasIfExpandOnHoverChanged()
            }
        }
    }

    private func repositionWindowIfPanelScaleChanged() {
        let scale = AppSettings.expandedPanelScale
        guard scale != observedPanelScale else { return }
        observedPanelScale = scale
        repositionWindow()
    }

    private func repositionWindowIfUsePillChanged() {
        let usePill = AppSettings.usePillOnNotchlessScreens
        guard usePill != observedUsePill else { return }
        observedUsePill = usePill
        repositionWindow()
    }

    // Every defaults write in the process lands here, and rebuilding the tracking areas
    // can re-fire hover enter and exit, so only react to the one setting they read.
    private func refreshPanelTrackingAreasIfExpandOnHoverChanged() {
        let expandOnHover = AppSettings.expandOnHover
        guard expandOnHover != observedExpandOnHover else { return }
        observedExpandOnHover = expandOnHover
        refreshPanelTrackingAreas()
    }

    @objc private func refreshPanelTrackingAreas() {
        MainActor.assumeIsolated {
            notchPanel?.contentView?.updateTrackingAreas()
        }
    }

    private func observeWakeNotifications() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func repositionWindow() {
        MainActor.assumeIsolated {
            // A panel that had no screen at launch is created once one connects.
            guard let panel = notchPanel else { setupNotchWindow(); return }
            ScreenSelector.shared.refreshScreens()
            guard let screen = ScreenSelector.shared.selectedScreen else { return }

            NotchPanelManager.shared.updateGeometry(for: screen)
            panel.setFrame(windowFrame(for: screen), display: true)
            panel.contentView?.updateTrackingAreas()
        }
    }

    @objc private func handleSystemWake() {
        MainActor.assumeIsolated {
            ClaudeUsageService.shared.startPolling(afterSystemWake: true)
            ClaudeUsageServices.shared.startPolling(afterSystemWake: true)
            Task { await CodexUsageService.shared.refreshFromAPI() }
            Task { await DevinUsageService.shared.refresh() }
        }
    }

    /// Follows the manager into or out of floating. Floating shrinks the screen-wide strip to the panel where it hangs, then
    /// slides it to its spot; docking slides it back before the strip returns. Reduce Motion and Still switch instantly,
    /// and so does closing, which has the notch to draw at once.
    @objc private func applyFloatingState() {
        MainActor.assumeIsolated {
            let manager = NotchPanelManager.shared
            // Closing during a slide needs the strip at once, for the notch to draw in.
            let closedMidSlide = isSliding && !manager.isExpanded
            guard let panel = notchPanel, manager.isFloating != windowIsFloating || closedMidSlide,
                  let screen = ScreenSelector.shared.selectedScreen else { return }
            windowIsFloating = manager.isFloating
            panel.setFloating(manager.isFloating)
            let isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || ThemeStore.shared.resolved.motion == .still
            guard !isStill, manager.isExpanded else { return settleWindow() }

            floatingSlide += 1
            let slide = floatingSlide
            isSliding = true
            let hanging = { NotchPanelManager.windowFrame(around: manager.dockedPanelRect, topInset: manager.windowTopInset) }
            if manager.isFloating { panel.setFrame(hanging(), display: true) }
            let target = manager.isFloating ? windowFrame(for: screen) : hanging()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.3
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(target, display: true)
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    // A newer float or dock has its own slide to finish.
                    guard let self, self.floatingSlide == slide else { return }
                    self.isSliding = false
                    self.settleWindow()
                }
            }
        }
    }

    @objc private func resizeFloatingWindow() {
        MainActor.assumeIsolated {
            // A slide still running settles on the new size by itself.
            if !isSliding { settleWindow() }
        }
    }

    /// Puts the window where the manager says it belongs now. Through the animator, so it also replaces a slide still running.
    private func settleWindow() {
        guard let panel = notchPanel, let screen = ScreenSelector.shared.selectedScreen else { return }
        let frame = windowFrame(for: screen)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().setFrame(frame, display: true)
        }
        panel.setFrame(frame, display: true)
        panel.contentView?.updateTrackingAreas()
    }

    private func windowFrame(for screen: NSScreen) -> NSRect {
        let manager = NotchPanelManager.shared
        if manager.isFloating {
            return NotchPanelManager.windowFrame(around: manager.panelRect, topInset: manager.windowTopInset)
        }
        let screenFrame = screen.frame
        // The tallest page, not the one on screen, so changing pages never moves the window.
        let windowHeight = NotchConstants.panelSize(scale: manager.panelScale).height
            + NotchPanelManager.shared.windowTopInset
            + windowHeightSlack
        return NSRect(
            x: screenFrame.origin.x,
            y: screenFrame.maxY - windowHeight,
            width: screenFrame.width,
            height: windowHeight
        )
    }
}

extension Notification.Name {
    static let lazyNotchLaunchHookInstallDidFinish = Notification.Name("lazyNotchLaunchHookInstallDidFinish")
}
