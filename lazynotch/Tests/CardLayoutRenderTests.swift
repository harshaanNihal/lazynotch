import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

/// Pictures of the packs' own homes and the alert cards with sample agents. Runs only with
/// `TEST_RUNNER_NOTCHFLY_CARD_PREVIEWS=<absolute dir>`, like `ThemePreviewRenderTests`.
@MainActor
final class CardLayoutRenderTests: XCTestCase {
    private let store = SessionStore.shared

    override func setUp() async throws {
        try await super.setUp()
        store.setClaudeAccountObserverForTesting { _, _ in }
        store.setClaudeSessionNameBySessionIdResolverForTesting { _, _ in nil }
        store.setLastUsedProviderRecorderForTesting { _ in }
        clear()
    }

    override func tearDown() async throws {
        clear()
        store.resetTestingHooks()
        try await super.tearDown()
    }

    /// Where the sample agents' folders are.
    private var projects = "/tmp"

    private func clear() { Array(store.sessions.keys).forEach { store.dismissSession($0) } }

    @discardableResult
    private func agent(_ name: String, _ provider: AgentProvider = .claude, minutes: Double, edit: (inout SessionLifecycle) -> Void) -> SessionData {
        let session = store.process(hookObservation(
            provider: provider, rawSessionId: name, transcriptPath: nil, cwd: "\(projects)/\(name)", event: .userPromptSubmitted, userPrompt: "Tidy the sign-in page and its tests",
            interactive: true
        ))
        var lifecycle = session.lifecycle
        lifecycle.promptSubmitTime = Date().addingTimeInterval(-minutes * 60)
        edit(&lifecycle)
        session.apply(lifecycle)
        return session
    }

    private func event(_ tool: String, _ text: String, _ status: ToolStatus) -> SessionEvent {
        SessionEvent(timestamp: Date(), type: "tool", tool: tool, status: status, toolUseId: nil, description: text)
    }

    private func working(_ l: inout SessionLifecycle) {
        l.task = .working
        l.isProcessing = true
        l.recentEvents = [
            event("Read", "Reading SignInView.swift", .success), event("Edit", "Editing SignInView.swift", .success),
            event("Bash", "swift test --filter SignIn", .running),
        ]
    }

    private func finished(_ l: inout SessionLifecycle) {
        l.task = .idle
        l.isProcessing = false
        l.unseen = .finished
        l.lastTurnEndedAt = Date().addingTimeInterval(-180)
        l.recentAssistantMessages = [AssistantMessage(id: "m", text: "The sign-in page now has **one** form, and all 14 tests pass.", timestamp: Date())]
    }

    private func waiting(_ l: inout SessionLifecycle) {
        l.task = .waiting
        l.waitingSince = Date().addingTimeInterval(-130)
        l.pendingQuestions = [PendingQuestion(
            question: "Which form should stay?", header: "Sign-in", options: [("The new one", "Two fields and a link"), ("The old one", nil)]
        )]
    }

    private func fill(_ scene: String) {
        clear()
        switch scene {
        case "empty": break
        case "one": agent("web-app", minutes: 4, edit: working)
        case "finished":
            agent("web-app", minutes: 9, edit: finished)
            agent("api", .codex, minutes: 3, edit: working)
        case "request":
            agent("web-app", minutes: 9, edit: waiting)
            agent("api", .codex, minutes: 3, edit: working)
            agent("docs", minutes: 6, edit: finished)
        default:
            agent("web-app", minutes: 4, edit: working)
            for (i, name) in ["api", "docs", "billing", "search", "ios-app", "infra", "a-very-long-project-name"].enumerated() {
                agent(name, i.isMultiple(of: 2) ? .codex : .claude, minutes: Double(i * 7 + 2), edit: i % 3 == 0 ? working : { $0.task = .idle; $0.isProcessing = false })
            }
        }
    }

    func testRenderCardLayouts() throws {
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_CARD_PREVIEWS"], !dir.isEmpty else {
            throw XCTSkip("NOTCHFLY_CARD_PREVIEWS is not set")
        }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let original = ThemeStore.shared.selection
        defer { ThemeStore.shared.apply(original) }
        let resets = ISO8601DateFormatter().string(from: Date().addingTimeInterval(7000))
        let windows = [
            UsageWindow(source: .claude, title: "Session", isWeekly: false, period: QuotaPeriod(utilization: 38, resetsAt: resets), isStale: false),
            UsageWindow(source: .claude, title: "Weekly", isWeekly: true, period: QuotaPeriod(utilization: 91, resetsAt: resets), isStale: false),
        ]
        for pack in ThemePack.allPacks where pack.dropsAlertCards {
            for look in pack.layout == .moment ? PanelLook.allCases : [.soft] {
                var overrides = ThemeOverrides()
                overrides.look = look == .soft ? nil : look
                ThemeStore.shared.apply(ThemeSelection(packId: pack.id, overrides: overrides))
                let theme = ThemeStore.shared.resolved
                XCTAssertEqual(theme.look, look)
                for scene in ["one", "eight", "request", "finished", "empty"] {
                    fill(scene)
                    let roster = FlockRoster(sessionStore: store, showHooklessAgents: false, readHooklessAgentActivity: false)
                    // No slot: this Mac's own Mascots settings stay out of the pictures.
                    let members = roster.makeFlockMembers(collisions: []).map { member in
                        var member = member
                        member.mascotSlot = nil
                        return member
                    }
                    let home = PanelHome(
                        layout: pack.layout, members: members, sessionStore: store,
                        windows: scene == "finished" ? [] : windows, readHooklessAgentActivity: false,
                        actions: HomeActions(openConversation: { _ in }, openPage: { _ in }, openUsage: { _ in }, openProviders: {})
                    )
                    .padding(14)
                    .frame(width: theme.size.width)
                    .background(theme.palette.ground)
                    try render(home, to: out.appendingPathComponent("\(pack.id)-\(look.rawValue)-\(scene).png"))
                }
            }
            fill("request")
            for (session, status) in [("web-app", EarReadout.Status.needsYou), ("docs", .done), ("api", .failed)] {
                let id = store.sortedSessions.first { $0.rawSessionId == session }!.id
                let card = EarReadout(sessionId: id, name: session, status: status, ask: "Which form should stay?", now: Date())
                try render(
                    AlertCardView(card: card, sessionStore: store, onOpen: { _ in })
                        .frame(width: AlertCardLayout.width, height: AlertCardLayout.bodyHeight).background(Color.black),
                    to: out.appendingPathComponent("\(pack.id)-card-\(session).png")
                )
            }
        }
    }

    /// The app's own root view, open and closed, in a window that is never on screen: the wiring, not only the cards.
    func testTheRealPanelTakesTheHomesSizeAndGivesItBack() async throws {
        let manager = NotchPanelManager.shared
        let original = ThemeStore.shared.selection
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        let sizes = (manager.notchSize, manager.notchRect, manager.dockedPanelRect)
        defer {
            UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
            ThemeStore.shared.apply(original)
            manager.collapse()
            manager.setPanelBox(.standard)
            manager.setGeometryForTesting(notchSize: sizes.0, notchRect: sizes.1, panelRect: sizes.2)
        }
        // A MacBook's notch; the test host may have no screen with one.
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 185, height: 32), notchRect: CGRect(x: 400, y: 900, width: 185, height: 32),
            panelRect: CGRect(x: 250, y: 482, width: 488, height: 450)
        )
        fill("request")
        let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 1100, height: 620), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: NotchContentView().frame(width: 1100, height: 620, alignment: .top).background(Color.gray))
        window.orderBack(nil)
        defer { window.close() }
        for (pack, width) in [(ThemePack.night, CGFloat(580)), (.omarchy, 580), (.clawdius, 780), (.clawdiusLight, 780)] {
            ThemeStore.shared.apply(ThemeSelection(packId: pack.id, overrides: ThemeOverrides()))
            // The theme's own ear, whatever this Mac has stored.
            UserDefaults.standard.setVolatileDomain(
                arguments.merging([AppSettings.notchRightContentKey: NotchSlotContent.right(nil, showsOthers: pack.showsOthersInEar).rawValue]) { $1 },
                forName: UserDefaults.argumentDomain
            )
            manager.expand()
            // Pinned, so this Mac's pointer cannot close it.
            if !manager.isPinned { manager.togglePin() }
            try await Task.sleep(for: .seconds(1.5))
            XCTAssertTrue(manager.isExpanded, pack.id)
            try picture(window, "root-\(pack.id)-open")
            guard !SetupState.shared.isSetupShowing else { throw XCTSkip("the setup page is showing on this Mac") }
            XCTAssertEqual(manager.panelBox.width, width, pack.id)
            XCTAssertLessThanOrEqual(manager.panelBox.height, PanelBox.standard.height, pack.id)
            if pack.layout != .standard { XCTAssertLessThan(manager.panelBox.height, PanelBox.standard.height, pack.id) }
            manager.collapse()
            try await Task.sleep(for: .seconds(0.8))
            try picture(window, "root-\(pack.id)-closed")
            let docs = try XCTUnwrap(store.sortedSessions.first { $0.rawSessionId == "docs" })
            AlertCardController.shared.offer(EarReadout(sessionId: docs.id, name: "docs", status: .done, dwell: 7, now: Date()))
            try await Task.sleep(for: .seconds(0.8))
            try picture(window, "root-\(pack.id)-card")
            AlertCardController.shared.dismiss()
            XCTAssertEqual(manager.presentation, .closed)
        }
    }

    /// A row wider than its window pushes the cards under it sideways, so with every tab on it still has to fit.
    func testTheMenuFitsTheNormalWindowWithEveryTabOn() throws {
        let before = ThemeStore.shared.snapshot
        let original = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        defer {
            UserDefaults.standard.setVolatileDomain(original, forName: UserDefaults.argumentDomain)
            ThemeStore.shared.restore(before)
        }
        UserDefaults.standard.setVolatileDomain(
            original.merging(ExtensionID.allCases.map { ($0.key, true) } + [(Extensions.pluginsOnKey, "sample")]) { $1 }, forName: UserDefaults.argumentDomain
        )
        fill("request")
        let members = FlockRoster(sessionStore: store, showHooklessAgents: false, readHooklessAgentActivity: false).makeFlockMembers(collisions: [])
        XCTAssertTrue(members.contains { $0.mood == .needsYou })
        let width = PanelSize.normal.width - 44
        let tabs = CardTabRow.tabs().map(\.tab)
        XCTAssertGreaterThanOrEqual(tabs.count, 7)
        for theme in ThemePack.builtIn.map(\.id) {
            ThemeStore.shared.apply(ThemeSelection(packId: theme, overrides: ThemeOverrides()))
            ThemeStore.shared.size = .normal
            for tab in tabs {
                let row = CardTabRow(selection: tab, isHome: false, members: members, openMember: nil, openConversation: { _ in }, open: { _ in })
                let size = NSHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: 60))
                XCTAssertLessThanOrEqual(size.width, width, "\(theme), \(tab)")
            }
        }
    }

    /// Every page through the app's own root view, with the sample data the docs pictures use. Runs only with
    /// `TEST_RUNNER_NOTCHDECK_CAPTURE=1`, which keeps the accounts, calendar and files of this Mac out of it.
    /// `NOTCHFLY_TOUR_THEMES`, `_SIZES` and `_PAGES` narrow it, comma separated. `NOTCHFLY_TOUR_DOCS=1` draws them as the
    /// docs show them (`scripts/docs-pictures.sh`): the tabs of an ordinary setup, cut to the panel.
    func testPageTour() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard CaptureMode.isOn, environment["NOTCHFLY_CARD_PREVIEWS"]?.isEmpty == false else { throw XCTSkip("NOTCHDECK_CAPTURE is not set") }
        func list(_ key: String, _ all: [String]) -> [String] {
            environment["NOTCHFLY_TOUR_" + key].map { $0.split(separator: ",").map(String.init) } ?? all
        }
        let themes = list("THEMES", ["night"])
        let zoom = environment["NOTCHFLY_TOUR_ZOOM"].flatMap(Double.init) ?? 1
        let floats = environment["NOTCHFLY_TOUR_FLOAT"] == "1"
        let isDocs = environment["NOTCHFLY_TOUR_DOCS"] == "1"
        let sizes = list("SIZES", PanelSize.allCases.map(\.rawValue)).compactMap(PanelSize.init(rawValue:))
        let pages = list("PAGES", [
            "fleet", "session", "day-today", "day-focus", "day-notes", "media", "clips", "shelf", "rewrite", "dispatch", "usage", "settings",
            "settings-general", "settings-appearance", "settings-themes", "settings-extensions", "settings-ext-day", "settings-alerts", "settings-services", "settings-approvals", "settings-privacy", "settings-ring",
        ])
        let manager = NotchPanelManager.shared
        let before = ThemeStore.shared.snapshot
        let original = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        // Every extension on, as launch arguments: the stored settings are the installed app's.
        let arguments = original.merging(ExtensionID.allCases.map { ($0.key, true) } + [(Extensions.pluginsOnKey, "sample")]) { $1 }
        UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
        let geometry = (manager.notchSize, manager.notchRect, manager.dockedPanelRect)
        defer {
            UserDefaults.standard.setVolatileDomain(original, forName: UserDefaults.argumentDomain)
            ThemeStore.shared.restore(before)
            manager.dock()
            manager.collapse()
            manager.setPanelBox(.standard)
            manager.setGeometryForTesting(notchSize: geometry.0, notchRect: geometry.1, panelRect: geometry.2)
        }
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 185, height: 32), notchRect: CGRect(x: 400, y: 900, width: 185, height: 32),
            panelRect: CGRect(x: 250, y: 482, width: 488, height: 450), panelScale: zoom
        )
        ClipStore.shared.start()
        // `NOTCHFLY_TOUR_PLUGINS` names a folder of plugins for the Tools page.
        if let folder = environment["NOTCHFLY_TOUR_PLUGINS"] {
            for id in try FileManager.default.contentsOfDirectory(atPath: folder).sorted() {
                try PluginStore.shared.add(PluginLibrary.files(in: URL(fileURLWithPath: folder).appendingPathComponent(id)))
            }
            while PluginStore.shared.memories.values.contains(where: { $0.ranAt == nil }) { try await Task.sleep(for: .milliseconds(50)) }
            for (id, value) in [("weather", "London"), ("sums", "15% of 80"), ("sums", "5 km")] { await PluginStore.shared.runNow(id, .init(kind: "enter", value: value)) }
        }
        if isDocs {
            // A git folder, so that Dispatch offers a worktree.
            projects = FileManager.default.temporaryDirectory.appendingPathComponent("docs-pictures").path
            for name in ["web-app", "api", "docs"] { try FileManager.default.createDirectory(atPath: "\(projects)/\(name)/.git", withIntermediateDirectories: true) }
            ClaudeUsageService.shared.applyCaptureSample()
            CodexUsageService.shared.applyCaptureSample()
            ClaudeAccountStore.shared.refresh()
        }
        defer { if isDocs { try? FileManager.default.removeItem(atPath: projects) } }
        fill("request")
        let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 860 * zoom, height: 470 * zoom), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: NotchContentView().frame(width: 860 * zoom, height: 470 * zoom, alignment: .top).background(isDocs ? .clear : Color.gray))
        window.isOpaque = !isDocs
        if isDocs { window.backgroundColor = .clear }
        window.orderBack(nil)
        defer { window.close() }
        manager.expand()
        if !manager.isPinned { manager.togglePin() }
        if floats { manager.float() }
        try await Task.sleep(for: .seconds(1.5))
        for theme in themes {
            ThemeStore.shared.apply(ThemeSelection(packId: theme, overrides: ThemeOverrides()))
            for size in sizes {
                ThemeStore.shared.size = size
                for page in pages {
                    var route = page
                    if isDocs {
                        let on = Set([.day, .music, .dispatch, .spend, .mascots] + (Self.docsExtensions[page] ?? []))
                        let shown = original.merging(ExtensionID.allCases.map { ($0.key, on.contains($0)) }) { $1 }
                        UserDefaults.standard.setVolatileDomain(shown.merging([PlannerSection.storageKey: "today"]) { $1 }, forName: UserDefaults.argumentDomain)
                        if page.hasPrefix("day-") { route = "day" }
                        if page == "rewrite" { AskStore.shared.isAgentMode = false }
                        if page.hasPrefix("voice-") {
                            var silent = VoiceStore.Environment.live
                            silent.present = { _ in }
                            let voice = VoiceStore(silent)
                            voice.showSample(String(page.dropFirst(6)))
                            let url = URL(fileURLWithPath: try XCTUnwrap(environment["NOTCHFLY_CARD_PREVIEWS"])).appendingPathComponent(page + ".png")
                            try render(VoiceBandView(store: voice, bandWidth: 320, notchHeight: 32).frame(width: 360, height: page == "voice-typing" ? 72 : 100, alignment: .top), to: url)
                            continue
                        }
                        if page == "permission" {
                            clear()
                            store.seedDemoPermissionRequests()
                            store.selectDemoSession("db-tools")
                            route = "session"
                        }
                    } else if page.hasPrefix("day-") {
                        // The section comes from the launch arguments, so the stored one is left alone.
                        UserDefaults.standard.setVolatileDomain(arguments.merging([PlannerSection.storageKey: String(page.dropFirst(4))]) { $1 }, forName: UserDefaults.argumentDomain)
                        route = "day"
                    }
                    if page.hasPrefix("rewrite-") {
                        AskStore.shared.clearSource()
                        AskStore.shared.setFolder(page == "rewrite-folder" ? URL(fileURLWithPath: "/tmp/web-app", isDirectory: true) : nil)
                        route = "rewrite"
                    }
                    if page == "session", let first = store.sortedSessions.first { store.selectSession(first.sessionKey) }
                    NotificationCenter.default.post(name: .notchDeckOpenPage, object: route)
                    try await Task.sleep(for: .milliseconds(isDocs && page == "usage" ? 3000 : 700))
                    try picture(window, "\(theme)-\(size.rawValue)-\(page)", trims: isDocs)
                    if page == "permission" { fill("request") }
                    XCTAssertEqual(manager.panelBox.width, size.width, "\(theme) \(page)")
                    XCTAssertLessThanOrEqual(manager.panelBox.height, PanelBox.standard.height, "\(theme) \(page)")
                }
            }
        }
    }

    /// The tab or card a docs picture is about, beside the ones every docs picture has on.
    private static let docsExtensions: [String: [ExtensionID]] = [
        "rewrite": [.rewrite], "clips": [.screens], "shelf": [.shelf], "settings-ext-voice": [.voice], "settings-ext-phone": [.phone],
        "tools": [.search, .controls, .timers, .clipboard, .system, .quickTools],
    ]

    /// `trims` cuts the clear margin around the panel away.
    private func picture(_ window: NSWindow, _ name: String, trims: Bool = false) throws {
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_CARD_PREVIEWS"], !dir.isEmpty else { return }
        let view = try XCTUnwrap(window.contentView)
        var rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        if trims {
            func isPanel(_ x: Int, _ y: Int) -> Bool { (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.9 }
            let (width, height) = (rep.pixelsWide, rep.pixelsHigh)
            let bottom = try XCTUnwrap((0..<height).last { isPanel(width / 2, $0) })
            let left = try XCTUnwrap((0..<width).first { isPanel($0, bottom / 2) })
            let cut = CGRect(x: left, y: 0, width: width - 2 * left, height: bottom + 1)
            rep = NSBitmapImageRep(cgImage: try XCTUnwrap(rep.cgImage?.cropping(to: cut)))
        }
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }

    private func render(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view.environment(\.isAnimationPaused, true))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.nsImage)
        let rep = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation)))
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url)
    }
}
