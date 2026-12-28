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

    private func clear() { Array(store.sessions.keys).forEach { store.dismissSession($0) } }

    @discardableResult
    private func agent(_ name: String, _ provider: AgentProvider = .claude, minutes: Double, edit: (inout SessionLifecycle) -> Void) -> SessionData {
        let session = store.process(hookObservation(
            provider: provider, rawSessionId: name, transcriptPath: nil, cwd: "/tmp/\(name)", event: .userPromptSubmitted, userPrompt: "Tidy the sign-in page and its tests",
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
        for pack in ThemePack.allPacks where pack.layout != .standard {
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
                    .frame(width: pack.layout.homeWidth(look)!)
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

    private func render(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view.environment(\.isAnimationPaused, true))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.nsImage)
        let rep = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation)))
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url)
    }
}
