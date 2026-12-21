import os
import XCTest
@testable import lazynotch

final class CostLedgerTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func totals(input: Int = 10, costNanos: Int = 1_000_000_000, requestCount: Int = 1, pricedCount: Int = 1) -> ModelTokenTotals {
        ModelTokenTotals(input: input, output: 5, costNanos: costNanos, requestCount: requestCount, pricedCount: pricedCount)
    }

    func testOldRevisionLedgerKeepsDaysButRescanReplacesRebuildableOnes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("codex-ledger.json")
        let inflatedA = ModelTokenTotals(input: 200, requestCount: 4)
        let keptB = ModelTokenTotals(input: 50, requestCount: 2)
        let old: DayModelBuckets = ["2026-06-01": ["gpt-5": inflatedA], "2026-06-02": ["gpt-5": keptB]]
        XCTAssertTrue(CostLedgerStore.save(CostLedger(buckets: old), to: url))

        var ledger = CostLedgerStore.load(url: url, requiredRevision: CostLedger.codexRevision)
        XCTAssertEqual(ledger.buckets, old, "old days survive the load")
        XCTAssertEqual(ledger.revision, CostLedger.codexRevision)

        let rescannedA = ModelTokenTotals(input: 100, requestCount: 2)
        let merged = ledger.mergeAndRecord(scanned: ["2026-06-01": ["gpt-5": rescannedA]], todayKey: "2026-06-10")
        XCTAssertEqual(merged["2026-06-01"]?["gpt-5"], rescannedA, "rebuildable day takes the rescan even with fewer requests")
        XCTAssertEqual(merged["2026-06-02"]?["gpt-5"], keptB, "day whose logs are gone is kept")

        XCTAssertTrue(CostLedgerStore.save(ledger, to: url))
        var reloaded = CostLedgerStore.load(url: url, requiredRevision: CostLedger.codexRevision)
        XCTAssertTrue(reloaded.staleDays.isEmpty)
        let again = reloaded.mergeAndRecord(scanned: ["2026-06-01": ["gpt-5": ModelTokenTotals(input: 1, requestCount: 1)]],
                                            todayKey: "2026-06-10")
        XCTAssertEqual(again["2026-06-01"]?["gpt-5"], rescannedA, "once current, the ledger wins over a smaller partial rescan again")
        XCTAssertEqual(CostLedgerStore.load(url: url).buckets.count, 2, "providers without a required revision keep their days")
        XCTAssertNil(CostLedger.requiredRevision(for: .claude))
    }

    func testLedgerURLUsesApplicationSupportNotchDeckCostLedgerAndLegacyUsesCacheStem() {
        let appSupport = URL(fileURLWithPath: "/tmp/AppSupport", isDirectory: true)
        XCTAssertEqual(
            CostLedger.ledgerURL(forCacheFile: "claude.json", applicationSupportDirectory: appSupport),
            appSupport.appendingPathComponent("NotchDeck/CostLedger/claude-ledger.json")
        )
        XCTAssertEqual(
            CostLedger.ledgerURL(forCacheFile: "claude-work123.json", applicationSupportDirectory: appSupport),
            appSupport.appendingPathComponent("NotchDeck/CostLedger/claude-work123-ledger.json")
        )
        XCTAssertEqual(
            CostLedger.ledgerURL(forCacheFile: "codex.json", applicationSupportDirectory: appSupport),
            appSupport.appendingPathComponent("NotchDeck/CostLedger/codex-ledger.json")
        )

        let cachesDir = URL(fileURLWithPath: "/tmp/CostUsage", isDirectory: true)
        XCTAssertEqual(
            CostLedger.legacyLedgerURL(forCacheURL: cachesDir.appendingPathComponent("claude.json")),
            cachesDir.appendingPathComponent("claude-ledger.json")
        )
    }

    func testMissingLoadsEmptyAndCorruptFileIsRenamedBeforeStartingEmpty() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let missing = dir.appendingPathComponent("missing-ledger.json")
        XCTAssertEqual(CostLedgerStore.load(url: missing), CostLedger())

        let corrupt = dir.appendingPathComponent("claude-ledger.json")
        let corruptContents = Data("{not valid json".utf8)
        try corruptContents.write(to: corrupt)

        let fixedNow = Date(timeIntervalSince1970: 1_796_370_000)
        let loaded = CostLedgerStore.load(url: corrupt, now: fixedNow)
        XCTAssertEqual(loaded, CostLedger())
        XCTAssertFalse(FileManager.default.fileExists(atPath: corrupt.path))

        let expectedBackup = dir.appendingPathComponent("claude-ledger.corrupt-1796370000.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedBackup.path))
        XCTAssertEqual(try Data(contentsOf: expectedBackup), corruptContents)

        // Writing a fresh ledger must leave the quarantined corrupt file untouched.
        XCTAssertTrue(CostLedgerStore.save(CostLedger(buckets: ["2026-12-01": ["claude-opus-4": totals()]]), to: corrupt))
        XCTAssertEqual(try Data(contentsOf: expectedBackup), corruptContents)
    }

    func testMigratesExistingLedgerFromCachesToApplicationSupportOnFirstLoad() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let legacyURL = dir.appendingPathComponent("Caches/CostUsage/claude-ledger.json")
        let appSupportURL = dir.appendingPathComponent("ApplicationSupport/NotchDeck/CostLedger/claude-ledger.json")
        let expected = CostLedger(buckets: ["2026-10-09": ["claude-opus-4": totals(input: 77)]])
        XCTAssertTrue(CostLedgerStore.save(expected, to: legacyURL))

        let loaded = CostLedgerStore.load(url: appSupportURL, legacyURL: legacyURL)
        XCTAssertEqual(loaded, expected)
        XCTAssertTrue(FileManager.default.fileExists(atPath: appSupportURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyURL.path))
    }

    func testMergeKeepsLedgerOnlyDaysAndPartialRescanDoesNotShrinkLedgerDays() {
        let ledgerOnlyDay = "2026-06-01"
        let partialRescanDay = "2026-06-19"
        let equalCountDay = "2026-06-20"
        let todayKey = "2026-06-24"

        var ledger = CostLedger(buckets: [
            ledgerOnlyDay: ["claude-opus-4": totals(input: 50, costNanos: 2_000_000_000, requestCount: 2)],
            partialRescanDay: ["claude-opus-4": totals(input: 200, costNanos: 4_000_000_000, requestCount: 5)],
            equalCountDay: ["claude-sonnet-4": totals(input: 10, costNanos: 1_000_000_000, requestCount: 3, pricedCount: 0)],
        ])
        let scanned: DayModelBuckets = [
            partialRescanDay: ["claude-opus-4": totals(input: 40, costNanos: 1_000_000_000, requestCount: 1)],
            equalCountDay: ["claude-sonnet-4": totals(input: 99, costNanos: 5_000_000_000, requestCount: 3, pricedCount: 3)],
            todayKey: ["claude-opus-4": totals(input: 20, costNanos: 3_000_000_000, requestCount: 1)],
        ]

        let merged = ledger.mergeAndRecord(scanned: scanned, todayKey: todayKey)

        XCTAssertEqual(merged[ledgerOnlyDay]?["claude-opus-4"]?.input, 50)
        XCTAssertEqual(merged[partialRescanDay]?["claude-opus-4"]?.input, 200,
                       "ledger day with higher requestCount must survive partial rescan")
        XCTAssertEqual(merged[equalCountDay]?["claude-sonnet-4"]?.input, 99,
                       "scanned day must win when requestCount is >= ledger's")
        XCTAssertEqual(merged[todayKey]?["claude-opus-4"]?.input, 20)

        XCTAssertEqual(ledger.buckets[ledgerOnlyDay]?["claude-opus-4"]?.input, 50)
        XCTAssertEqual(ledger.buckets[partialRescanDay]?["claude-opus-4"]?.input, 200)
        XCTAssertEqual(ledger.buckets[equalCountDay]?["claude-sonnet-4"]?.input, 99)
        XCTAssertNil(ledger.buckets[todayKey], "today must not be written to the ledger")
    }

    @MainActor
    func testLedgerOnlyUnpricedModelsDoNotTriggerPricingRefetches() async throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let ledgerURL = dir.appendingPathComponent("claude-ledger.json")
        let oldLedger = CostLedger(buckets: [
            "2025-01-01": ["deleted-unpriced-model": totals(input: 50, costNanos: 0, requestCount: 1, pricedCount: 0)]
        ])
        XCTAssertTrue(CostLedgerStore.save(oldLedger, to: ledgerURL))

        let fetchCount = OSAllocatedUnfairLock(initialState: 0)
        let catalog = PricingCatalog(config: .claude, fallbackBundle: .main, snapshotURL: nil, fetchCatalog: {
            fetchCount.withLock { $0 += 1 }
            return nil
        })
        let clock = PricingRefreshClock()
        let todayKey = DailyCostReport.dayKey(Date(), calendar: .current)
        let todayTotals = totals(input: 10, costNanos: 1_000_000, requestCount: 1, pricedCount: 1)
        let store = CostHistoryStore(
            calendar: .current,
            provider: .claude,
            pricingCatalog: catalog,
            pricingClock: clock,
            ledgerURL: ledgerURL
        ) { _ in
            [todayKey: ["claude-sonnet-4-6": todayTotals]]
        }

        await store.refresh()
        XCTAssertEqual(fetchCount.withLock { $0 }, 1, "launch refresh fetches once")

        // Past the 24h retry interval: only ledger-only models are unpriced, so scanned unpriced set is empty.
        clock.lastRefresh = Date().addingTimeInterval(-(25 * 60 * 60))
        await store.refresh()
        XCTAssertEqual(fetchCount.withLock { $0 }, 1, "ledger-only unpriced models must not trigger pricing refetches")
    }

    @MainActor
    func testStorePersistsCompletedDaysAndSurvivesDeletedTranscripts() async throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let cal = Calendar.current
        let now = Date()
        let yesterday = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: now))!
        let yesterdayKey = DailyCostReport.dayKey(yesterday, calendar: cal)
        let todayKey = DailyCostReport.dayKey(now, calendar: cal)

        let projectsRoot = dir.appendingPathComponent("projects/p", isDirectory: true)
        try FileManager.default.createDirectory(at: projectsRoot, withIntermediateDirectories: true)
        let cacheURL = dir.appendingPathComponent("claude.json")
        let ledgerURL = CostLedger.legacyLedgerURL(forCacheURL: cacheURL)
        let catalog = PricingCatalog(fallbackBundle: .main, fetchCatalog: { nil })

        let iso = ISO8601DateFormatter()
        let yesterdayLog = projectsRoot.appendingPathComponent("old.jsonl")
        let yesterdayLine = """
        {"type":"assistant","timestamp":"\(iso.string(from: yesterday.addingTimeInterval(3600)))","requestId":"r-y",\
        "message":{"id":"m-y","model":"claude-sonnet-4-6",\
        "usage":{"input_tokens":120,"output_tokens":30,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}

        """
        try Data(yesterdayLine.utf8).write(to: yesterdayLog)

        let todayLog = projectsRoot.appendingPathComponent("today.jsonl")
        let todayLine = """
        {"type":"assistant","timestamp":"\(iso.string(from: now))","requestId":"r-t",\
        "message":{"id":"m-t","model":"claude-sonnet-4-6",\
        "usage":{"input_tokens":45,"output_tokens":15,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}

        """
        try Data(todayLine.utf8).write(to: todayLog)

        let firstStore = CostHistoryStore(
            calendar: cal,
            pricing: catalog,
            projectsRoots: [dir.appendingPathComponent("projects")],
            cacheURL: cacheURL
        )
        await firstStore.refresh()

        let savedLedger = CostLedgerStore.load(url: ledgerURL)
        XCTAssertEqual(savedLedger.buckets[yesterdayKey]?["claude-sonnet-4-6"]?.input, 120)
        XCTAssertNil(savedLedger.buckets[todayKey], "today must not be persisted into the ledger")

        // Simulate transcript cleanup deleting yesterday's log and clearing the scan cache.
        try FileManager.default.removeItem(at: yesterdayLog)
        try? FileManager.default.removeItem(at: cacheURL)

        let relaunchedStore = CostHistoryStore(
            calendar: cal,
            pricing: catalog,
            projectsRoots: [dir.appendingPathComponent("projects")],
            cacheURL: cacheURL
        )
        await relaunchedStore.refresh()

        XCTAssertEqual(relaunchedStore.buckets[yesterdayKey]?["claude-sonnet-4-6"]?.input, 120)
        XCTAssertEqual(relaunchedStore.buckets[todayKey]?["claude-sonnet-4-6"]?.input, 45)
        XCTAssertEqual(relaunchedStore.report?.windowTokens, 120 + 30 + 45 + 15)
    }
}
