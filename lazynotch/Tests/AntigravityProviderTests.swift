import Foundation
import XCTest
@testable import lazynotch

/// Antigravity is a provider for usage and cost, never for hooks. These pin the persisted keys it must not disturb.
@MainActor
final class AntigravityProviderTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-agy-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testHookedExcludesAntigravityAndKeepsTheOldOrder() {
        XCTAssertEqual(AgentProvider.hooked, [.claude, .codex, .devin, .cursor, .opencode, .gemini, .copilot])
        XCTAssertEqual(AgentProvider.allCases, [.claude, .codex, .devin, .cursor, .opencode, .gemini, .copilot, .antigravity])
        XCTAssertFalse(AgentProvider.antigravity.capabilities.hooks)
        XCTAssertTrue(AgentProvider.hooked.allSatisfy(\.capabilities.hooks))
    }

    func testHerdrHookedKindsAreUnchanged() {
        XCTAssertEqual(HerdrService.hookedKinds, ["claude", "codex", "devin"])
    }

    func testRawValuesAreTheOnesTheOldCostProviderWrote() {
        XCTAssertEqual(AgentProvider.allCases.map(\.rawValue), ["claude", "codex", "devin", "cursor", "opencode", "gemini", "copilot", "antigravity"])
        XCTAssertEqual(try JSONDecoder().decode([AgentProvider].self, from: Data(#"["devin","antigravity"]"#.utf8)), [.devin, .antigravity])
        XCTAssertTrue(AgentProvider.antigravity.isTokenBased)
        XCTAssertFalse(AgentProvider.claude.isTokenBased)
    }

    // A cache and a ledger as the encoder wrote them before Antigravity joined AgentProvider.
    func testCostCacheAndLedgerWrittenBeforeTheChangeStillDecode() throws {
        let totals = #"{"input":10,"cacheRead":0,"cacheCreation":0,"cacheCreation1h":0,"output":5,"costNanos":1000000000,"requestCount":1,"pricedCount":1}"#
        let cacheURL = directory.appendingPathComponent("claude.json")
        try Data(#"{"version":\#(CostUsageCache.currentVersion),"files":{"/p/a.jsonl":{"size":10,"mtime":1.5,"offset":10}},"buckets":{"2026-06-01":{"claude-opus":\#(totals)}},"pricingSignature":"sig","timeZoneIdentifier":"UTC"}"#.utf8).write(to: cacheURL)
        let cache = CostUsageCacheStore.load(url: cacheURL)
        XCTAssertEqual(cache.buckets["2026-06-01"]?["claude-opus"]?.input, 10)
        XCTAssertEqual(cache.files["/p/a.jsonl"]?.offset, 10)

        let ledgerURL = directory.appendingPathComponent("antigravity-ledger.json")
        try Data(#"{"buckets":{"2026-06-01":{"gemini":\#(totals)}},"revision":1}"#.utf8).write(to: ledgerURL)
        let ledger = CostLedgerStore.load(url: ledgerURL)
        XCTAssertEqual(ledger.buckets["2026-06-01"]?["gemini"]?.output, 5)
        XCTAssertEqual(ledger.revision, 1)
    }

    func testSessionsFileWithAClaudeRecordStillDecodes() throws {
        let url = directory.appendingPathComponent("sessions.json")
        try Data(#"""
        {"version":1,"savedAt":"2026-12-12T09:41:00Z","sessions":[
          {"provider":"claude","sessionId":"abc","cwd":"/tmp/proj","startedAt":"2026-12-12T09:30:00Z",
           "lastActivity":"2026-12-12T09:40:00Z","interactive":true}]}
        """#.utf8).write(to: url)
        let loaded = SessionPersistence.load(
            from: url, now: ISO8601DateFormatter().date(from: "2026-12-12T09:41:00Z")!,
            isAlive: { _, _ in true }, maxIdleAge: 5 * 3600, excludedAccountKeys: [])
        XCTAssertEqual(loaded.map(\.provider), [.claude])
        XCTAssertEqual(loaded.first?.sessionId, "abc")
    }

    func testStableIdsKeepDecodingAndAntigravityDecodesHarmlessly() {
        XCTAssertEqual(ProviderSessionKey(stableId: "claude:s1"), ProviderSessionKey(provider: .claude, rawSessionId: "s1"))
        XCTAssertEqual(ProviderSessionKey(stableId: "antigravity:s1")?.provider, .antigravity)
        XCTAssertNil(ProviderSessionKey(stableId: "aider:s1"))
    }

    func testAnAntigravityEnvelopeFindsNoNormaliserAndHooksNeverTouchIt() {
        let envelope = AgentHookEnvelope(provider: .antigravity, sessionId: "s", transcriptPath: nil, cwd: "/tmp", event: "SessionStart")
        XCTAssertNil(AgentProvider.antigravity.integration.normalize(envelope))

        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            hooksEnabledPreference: { _ in true }, setHooksEnabledPreference: { _, _ in })
        XCTAssertEqual(coordinator.installHooksIfNeededStatus(for: .antigravity), .providerUnavailable)
        XCTAssertFalse(coordinator.isInstalled(for: .antigravity))
        XCTAssertNil(coordinator.hookScriptURL(for: .antigravity))
    }
}
