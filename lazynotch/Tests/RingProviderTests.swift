import SwiftUI
import XCTest
@testable import lazynotch

/// Settings > Appearance > Usage ring: Automatic, or one provider and no other. Every case passes the choice in,
/// because tests run inside the app and `UserDefaults.standard` holds the user's own.
@MainActor
final class RingProviderTests: XCTestCase {
    private func codex(percent: Double? = nil, unlimited: Bool = false) -> CodexUsageService {
        let codex = CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { .signedOut }, fetchAPIUsage: { _ in nil }, now: { Date() }
        ))
        codex.currentUsage = percent.map { QuotaPeriod(utilization: $0, resetDate: nil) }
        codex.hasUnlimitedCredits = unlimited
        return codex
    }

    private func devin(percent: Double? = nil) -> DevinUsageService {
        let devin = DevinUsageService(readUsage: { _ in nil }, now: { Date() }, isDesktopRunning: { false })
        devin.currentUsage = percent.map { QuotaPeriod(utilization: $0, resetDate: nil) }
        return devin
    }

    private func window(codex: CodexUsageService, devin: DevinUsageService, only: AgentProvider?) -> UsageWindow? {
        UsageWindow.tightest(defaultClaude: ClaudeUsageService(), codex: codex, devin: devin, preferring: only ?? .claude, only: only)
    }

    private func content(codex: CodexUsageService, devin: DevinUsageService, only: AgentProvider) -> NotchContentView.CollapsedRingContent? {
        CollapsedRing.content(for: nil, claude: ClaudeUsageService(), codex: codex, devin: devin, only: only)
    }

    private func ears(chosen: AgentProvider?, last: AgentProvider = .claude, sessions: [SessionData] = []) -> EarModel {
        EarModel.make(
            sessions: sessions, selection: nil, label: { $0.projectName }, readout: nil,
            settings: EarModel.Settings(
                left: .latest, right: .ring, usageEnabled: true, showNowPlaying: true, closedNotch: .init(),
                lastUsedProvider: last, chosenRingProvider: chosen
            ),
            isExpanded: false, isSetupShowing: false
        )
    }

    private func ringModel(ears: EarModel, codex: CodexUsageService, devin: DevinUsageService, only: AgentProvider?) -> EarRingModel {
        EarRingModel.make(
            ears: ears, ringSession: nil, left: .latest, right: .ring, readoutShowsText: false,
            claude: ClaudeUsageService(), codex: codex, devin: devin, only: only
        )
    }

    // MARK: The rule

    func testAutomaticTakesTheFullestOfEveryProvider() {
        let picked = window(codex: codex(percent: 90), devin: devin(percent: 20), only: nil)
        XCTAssertEqual(picked?.source, .codex)
        XCTAssertEqual(picked?.percentage, 90)
    }

    func testAChosenProviderWinsOverAFullerOne() {
        let picked = window(codex: codex(percent: 90), devin: devin(percent: 20), only: .devin)
        XCTAssertEqual(picked?.source, .devin)
        XCTAssertEqual(picked?.percentage, 20)
        XCTAssertEqual(content(codex: codex(percent: 90), devin: devin(percent: 20), only: .devin), .percentage(20))
    }

    func testAChosenProviderWithNoWindowsShowsNoOtherProvidersNumber() {
        XCTAssertNil(window(codex: codex(percent: 90), devin: devin(), only: .devin))
        XCTAssertNil(content(codex: codex(percent: 90), devin: devin(), only: .devin))
        // This Mac's own Claude accounts may have been read by now; they are Claude's number, not another's.
        XCTAssertTrue([nil, .claude].contains(window(codex: codex(percent: 90), devin: devin(), only: .claude)?.source))
    }

    func testAChosenProviderWithNoCapReadsUnlimited() {
        XCTAssertEqual(content(codex: codex(unlimited: true), devin: devin(percent: 90), only: .codex), .unlimited)
    }

    // MARK: The closed notch

    func testEarModelRingProviderFollowsTheChoice() {
        let claude = SessionData(sessionId: "c1", provider: .claude, cwd: "/tmp/app")
        XCTAssertEqual(ears(chosen: nil, sessions: [claude]).ringProvider, .claude)
        XCTAssertEqual(ears(chosen: .devin, sessions: [claude]).ringProvider, .devin)
        XCTAssertEqual(ears(chosen: nil, last: .codex).ringProvider, .codex)
        XCTAssertEqual(ears(chosen: .antigravity, last: .codex).ringProvider, .antigravity)
    }

    func testTheRingTakesItsFallbackFromTheChoiceBeforeTheEarsCatchUp() {
        let stale = ears(chosen: nil, last: .codex)
        XCTAssertNil(ringModel(ears: stale, codex: codex(percent: 90), devin: devin(), only: .devin).content)
        XCTAssertEqual(ringModel(ears: stale, codex: codex(unlimited: true), devin: devin(percent: 90), only: .codex).content, .unlimited)
        XCTAssertEqual(ringModel(ears: stale, codex: codex(percent: 90), devin: devin(percent: 20), only: .devin).percent, 20)
    }

    // MARK: The line on the settings page

    func testTheLineUnderThePreviewSaysWhatTheRingShows() {
        let weekly = UsageWindow(source: .claude, title: "Weekly", isWeekly: true, period: QuotaPeriod(utilization: 62, resetDate: nil), isStale: false)
        let spent = UsageWindow(source: .claude, title: "Session", isWeekly: false, period: QuotaPeriod(utilization: 100, resetDate: nil), isStale: false)
        func reading(
            _ content: NotchContentView.CollapsedRingContent?, window: UsageWindow? = nil, choice: AgentProvider? = nil,
            slots: [NotchSlotContent] = [.latest, .ring]
        ) -> String {
            RingSettingsView.reading(content: content, window: window, provider: choice ?? .claude, choice: choice, slots: slots)
        }
        XCTAssertEqual(reading(.percentage(62), window: weekly), "Claude weekly, 62%")
        XCTAssertEqual(reading(.percentage(62)), "Claude, 62% (out of date)")
        XCTAssertEqual(reading(.unlimited), "Claude has no limit")
        XCTAssertEqual(reading(.percentage(35), window: spent), "Claude extra usage, 35%")
        XCTAssertEqual(reading(nil), "Nothing to show right now, so the ring is hidden.")
        XCTAssertEqual(reading(nil, choice: .devin), "Nothing to show for Devin right now, so the ring is hidden.")
        XCTAssertEqual(
            reading(.percentage(62), window: weekly, slots: [.latest, .nothing]),
            "The ring is off. Turn it on with Notch left or Notch right."
        )
        XCTAssertEqual(reading(.percentage(62), window: weekly, slots: [.line, .latest]), "Claude weekly, 62%")
    }

    // MARK: The preview

    func testTheCreatureStaysPutWhenTheRingIsHidden() throws {
        let suite = "RingProviderTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: AppSettings.showNowPlayingInNotchKey)
        defaults.set(false, forKey: AppSettings.showFocusInNotchKey)
        // The test host's Antigravity store is always empty, so this choice hides the ring.
        AppSettings.setRingProvider(.antigravity, in: defaults)

        func drawn(right: NotchSlotContent) throws -> Data {
            defaults.set(right.rawValue, forKey: AppSettings.notchRightContentKey)
            let preview = ClosedNotchPreview(previewNotchSize: CGSize(width: 185, height: 32), showsRealRing: true)
            let renderer = ImageRenderer(
                content: preview.frame(width: 400).environment(\.isAnimationPaused, true).defaultAppStorage(defaults)
            )
            return try XCTUnwrap(renderer.nsImage?.tiffRepresentation)
        }
        XCTAssertEqual(try drawn(right: .nothing), try drawn(right: .nothing), "the drawing itself must be steady")
        XCTAssertNotEqual(try drawn(right: .claude), try drawn(right: .nothing), "a creature must show in the drawing")
        XCTAssertEqual(try drawn(right: .ring), try drawn(right: .nothing))
    }

    // MARK: The setting

    func testTheSettingSurvivesARoundTripAndAnUnknownValueMeansAutomatic() throws {
        let suite = "RingProviderTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertNil(AppSettings.ringProvider(in: defaults))
        for provider in AgentProvider.allCases {
            AppSettings.setRingProvider(provider, in: defaults)
            XCTAssertEqual(AppSettings.ringProvider(in: defaults), provider)
        }
        AppSettings.setRingProvider(nil, in: defaults)
        XCTAssertNil(defaults.object(forKey: AppSettings.ringProviderKey))
        defaults.set("zed", forKey: AppSettings.ringProviderKey)
        XCTAssertNil(AppSettings.ringProvider(in: defaults))
    }
}
