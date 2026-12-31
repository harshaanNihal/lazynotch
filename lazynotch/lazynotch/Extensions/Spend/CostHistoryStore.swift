import Foundation
import Observation
import os

@MainActor
@Observable
final class CostHistoryStore {
    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let defaultScanWindowDays = 366
    nonisolated static let defaultReportWindowDays = 30

    private(set) var report: DailyCostReport?
    private(set) var buckets: DayModelBuckets = [:]
    private(set) var isScanning = false
    private(set) var lastScan: Date?

    let windowDays: Int
    let calendar: Calendar
    private let provider: AgentProvider
    private let scanProvider: @Sendable (Date) async -> DayModelBuckets
    private var timer: Timer?
    private let refreshInterval: TimeInterval = 90
    // Lets macOS coalesce the wakeup with other timers; scans need no precise timing.
    private let refreshTolerance: TimeInterval = 15
    private let newlyUnpricedRetryInterval: TimeInterval = 60 * 60
    private let pricingRetryInterval: TimeInterval = 24 * 60 * 60
    private let pricingCatalog: PricingCatalog?
    private let pricingClock: PricingRefreshClock
    private let ledgerURL: URL?
    private var ledger: CostLedger
    private var savedLedger: CostLedger
    private var needsRescan = false
    /// Spend no log on this Mac records, such as Devin's cloud sessions. Added after the ledger merge and
    /// never written to it, so it stops showing when its source is cleared and can't be counted twice.
    private let additionalBuckets: (@Sendable () -> DayModelBuckets)?

    init(windowDays: Int = CostHistoryStore.defaultScanWindowDays,
         calendar: Calendar = .autoupdatingCurrent,
         provider: AgentProvider = .claude,
         ledgerURL: URL? = nil,
         legacyLedgerURL: URL? = nil,
         additionalBuckets: (@Sendable () -> DayModelBuckets)? = nil,
         scanProvider: @escaping @Sendable (Date) async -> DayModelBuckets) {
        self.additionalBuckets = additionalBuckets
        self.windowDays = windowDays
        self.calendar = calendar
        self.provider = provider
        self.scanProvider = scanProvider
        self.pricingCatalog = nil
        self.pricingClock = PricingRefreshClock()
        self.ledgerURL = ledgerURL
        let required = CostLedger.requiredRevision(for: provider)
        let loaded = ledgerURL.map { CostLedgerStore.load(url: $0, legacyURL: legacyLedgerURL, requiredRevision: required) }
            ?? CostLedger(revision: required)
        self.ledger = loaded
        self.savedLedger = loaded
    }

    convenience init(windowDays: Int = CostHistoryStore.defaultScanWindowDays,
                     calendar: Calendar = .autoupdatingCurrent,
                     provider: AgentProvider = .claude,
                     pricing: PricingCatalog,
                     pricingClock: PricingRefreshClock = PricingRefreshClock(),
                     projectsRoots: [URL],
                     cacheURL: URL,
                     ledgerURL: URL? = nil,
                     legacyLedgerURL: URL? = nil,
                     additionalBuckets: (@Sendable () -> DayModelBuckets)? = nil) {
        let scan = Self.makeScan(provider: provider, projectsRoots: projectsRoots,
                                 pricing: pricing, windowDays: windowDays, calendar: calendar)
        // Only this store uses its cache file, so after the first load it keeps the latest cache in memory,
        // along with the copy last written, to write the file only when the two differ.
        let caches = OSAllocatedUnfairLock<(latest: CostUsageCache, saved: CostUsageCache)?>(initialState: nil)
        let resolvedLedgerURL = ledgerURL ?? CostLedger.legacyLedgerURL(forCacheURL: cacheURL)
        self.init(windowDays: windowDays, calendar: calendar, provider: provider, pricingCatalog: pricing,
                  pricingClock: pricingClock, ledgerURL: resolvedLedgerURL, legacyLedgerURL: legacyLedgerURL,
                  additionalBuckets: additionalBuckets) { now in
            await Task.detached(priority: .utility) {
                // A first scan peaks at hundreds of MB; without this the allocator keeps the freed pages.
                defer { malloc_zone_pressure_relief(nil, 0) }
                let timeZoneID = calendar.timeZone.identifier
                let (latest, saved) = caches.withLock { $0 } ?? {
                    let loaded = CostUsageCacheStore.load(url: cacheURL)
                    return (loaded, loaded)
                }()
                // Only the models the cache holds are signed, so a price change to one nobody used keeps the cache.
                let reconciledSig = pricing.signature(forModels: latest.modelNames)
                var scanned = scan(latest.reconciled(withPricingSignature: reconciledSig, timeZoneIdentifier: timeZoneID), now)
                scanned.pricingSignature = pricing.signature(forModels: scanned.modelNames)
                scanned.timeZoneIdentifier = timeZoneID
                let updated = scanned
                let isSaved = updated == saved || CostUsageCacheStore.save(updated, to: cacheURL)
                caches.withLock { $0 = (updated, isSaved ? updated : saved) }
                return updated.buckets
            }.value
        }
    }

    private static func makeScan(provider: AgentProvider, projectsRoots: [URL], pricing: PricingCatalog,
                                 windowDays: Int, calendar: Calendar) -> @Sendable (CostUsageCache, Date) -> CostUsageCache {
        switch provider {
        case .claude:
            let scanner = ClaudeCostScanner(projectsRoots: projectsRoots, pricing: pricing,
                                            windowDays: windowDays, calendar: calendar)
            return { scanner.scan(cache: $0, now: $1) }
        case .codex:
            let scanner = CodexCostScanner(projectsRoots: projectsRoots, pricing: pricing,
                                           windowDays: windowDays, calendar: calendar)
            return { scanner.scan(cache: $0, now: $1) }
        case .devin:
            let databaseURL = (projectsRoots.first ?? homeURL(".local/share/devin/cli"))
                .appendingPathComponent("sessions.db")
            let scanner = DevinCostScanner(databaseURL: databaseURL, pricing: pricing,
                                           windowDays: windowDays, calendar: calendar)
            return { scanner.scan(cache: $0, now: $1) }
        case .cursor, .opencode, .gemini, .copilot, .antigravity:
            // Cursor reports activity only. Antigravity's store has its own reader, `AntigravityTranscripts`.
            return { cache, _ in cache }
        }
    }

    init(windowDays: Int = CostHistoryStore.defaultScanWindowDays,
         calendar: Calendar, provider: AgentProvider, pricingCatalog: PricingCatalog,
         pricingClock: PricingRefreshClock = PricingRefreshClock(),
         ledgerURL: URL? = nil,
         legacyLedgerURL: URL? = nil,
         additionalBuckets: (@Sendable () -> DayModelBuckets)? = nil,
         scanProvider: @escaping @Sendable (Date) async -> DayModelBuckets) {
        self.additionalBuckets = additionalBuckets
        self.windowDays = windowDays
        self.calendar = calendar
        self.provider = provider
        self.scanProvider = scanProvider
        self.pricingCatalog = pricingCatalog
        self.pricingClock = pricingClock
        self.ledgerURL = ledgerURL
        let required = CostLedger.requiredRevision(for: provider)
        let loaded = ledgerURL.map { CostLedgerStore.load(url: $0, legacyURL: legacyLedgerURL, requiredRevision: required) }
            ?? CostLedger(revision: required)
        self.ledger = loaded
        self.savedLedger = loaded
    }

    func start() {
        guard timer == nil else { return }
        Task { await refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        timer?.tolerance = refreshTolerance
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() async {
        let now = Date()
        guard let buckets = await scanAndPublish(),
              let catalog = pricingCatalog, catalog.canRefreshFromNetwork else { return }
        let unpricedModels = Self.unpricedModels(in: buckets)
        guard shouldRefreshPricing(unpricedModels: unpricedModels, now: now) else { return }
        // The fetch runs outside isScanning so a slow models.dev never blocks timer scans.
        pricingClock.lastRefresh = now
        if await catalog.refreshFromNetwork() {
            pricingClock.fetchedUnpricedModels.formUnion(unpricedModels)
        }
        await scanAndPublish(rescanIfBusy: true)
    }

    /// Overlapping timer ticks are dropped. The post-fetch call instead makes a running scan
    /// go once more, so a scan that began before new pricing arrived is never the last one published.
    @discardableResult
    private func scanAndPublish(rescanIfBusy: Bool = false) async -> DayModelBuckets? {
        if isScanning {
            if rescanIfBusy { needsRescan = true }
            return nil
        }
        isScanning = true
        defer { isScanning = false }
        var scanned: DayModelBuckets
        repeat {
            needsRescan = false
            let now = Date()
            scanned = await scanProvider(now)
            let todayKey = DailyCostReport.dayKey(now, calendar: calendar)
            let merged = ledger.mergeAndRecord(scanned: scanned, todayKey: todayKey)
            let additional = additionalBuckets?() ?? [:]
            publish(additional.isEmpty ? merged : DailyCostReport.merged([merged, additional]), now: now)
            await persistLedgerIfNeeded()
        } while needsRescan
        return scanned
    }

    func report(for range: CostRange, now: Date? = nil) -> DailyCostReport? {
        guard lastScan != nil || report != nil else { return nil }
        if range == .last30, now == nil, let report, windowDays >= Self.defaultReportWindowDays {
            return report
        }
        return DailyCostReport.make(
            provider: provider, buckets: buckets,
            range: range, now: now ?? lastScan ?? Date(), calendar: calendar)
    }

    private func publish(_ buckets: DayModelBuckets, now: Date) {
        let reportDays = min(windowDays, Self.defaultReportWindowDays)
        let windowStart = calendar.date(byAdding: .day, value: -(reportDays - 1),
                                        to: calendar.startOfDay(for: now))!
        self.buckets = buckets
        report = DailyCostReport.make(
            provider: provider, buckets: buckets,
            windowStart: windowStart, today: now, calendar: calendar)
        lastScan = now
    }

    private func persistLedgerIfNeeded() async {
        guard let ledgerURL, ledger != savedLedger else { return }
        let snapshot = ledger
        let saved = await Task.detached(priority: .utility) {
            CostLedgerStore.save(snapshot, to: ledgerURL)
        }.value
        if saved {
            savedLedger = snapshot
        }
    }

    /// Fetches once at launch. After that, a model unpriced since the last successful fetch, such as one
    /// released since, is retried hourly; models still unpriced after one, like ones behind a proxy, daily.
    private func shouldRefreshPricing(unpricedModels: Set<String>, now: Date) -> Bool {
        guard let lastPricingRefresh = pricingClock.lastRefresh else { return true }
        guard !unpricedModels.isEmpty else { return false }
        let hasNewlyUnpriced = !unpricedModels.isSubset(of: pricingClock.fetchedUnpricedModels)
        return now.timeIntervalSince(lastPricingRefresh)
            >= (hasNewlyUnpriced ? newlyUnpricedRetryInterval : pricingRetryInterval)
    }

    private static func unpricedModels(in buckets: DayModelBuckets) -> Set<String> {
        Set(buckets.values.flatMap { models in
            models.filter { $0.value.pricedCount < $0.value.requestCount }.keys
        })
    }
}

// MARK: - Shared singletons

extension CostHistoryStore {
    /// One price list for every Claude account's store.
    static let claudePricing = pricingCatalog(for: .claude)
    private static let claudePricingClock = PricingRefreshClock()

    static let shared = makeStore(
        provider: .claude, pricing: claudePricing, pricingClock: claudePricingClock,
        projectsRoots: [homeURL(".claude/projects")], cacheFile: "claude.json")

    /// The folder the shared Claude store reads, so the account store can reuse it for that account.
    static let sharedClaudeDirectory = homeURL(".claude")

    /// Another Claude account's spend, read from its own config folder.
    static func claudeAccountStore(projectsRoot: URL, cacheFile: String) -> CostHistoryStore {
        makeStore(provider: .claude, pricing: claudePricing, pricingClock: claudePricingClock,
                  projectsRoots: [projectsRoot], cacheFile: cacheFile)
    }

    static let sharedCodex = makeStore(
        provider: .codex, pricing: pricingCatalog(for: .codex),
        projectsRoots: [homeURL(".codex/sessions"), homeURL(".codex/archived_sessions")],
        cacheFile: "codex.json")

    static let sharedDevin = makeStore(
        provider: .devin, pricing: pricingCatalog(for: .devin),
        projectsRoots: [homeURL(".local/share/devin/cli")],
        cacheFile: "devin.json",
        additionalBuckets: { DevinCloudSpendStore.shared.buckets })

    private static func homeURL(_ sub: String) -> URL {
        URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(sub, isDirectory: true)
    }

    nonisolated static func cacheURL(_ file: String) -> URL {
        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            return cachesDir.appendingPathComponent("CostUsage/\(file)")
        }
        return URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".lazynotch/CostUsage/\(file)")
    }

    private static func pricingCatalog(for config: ProviderConfig) -> PricingCatalog {
        PricingCatalog(config: config, fallbackBundle: .main, snapshotURL: PricingCatalog.defaultSnapshotURL(for: config))
    }

    private static func makeStore(provider: AgentProvider, pricing: PricingCatalog,
                                  pricingClock: PricingRefreshClock = PricingRefreshClock(),
                                  projectsRoots: [URL], cacheFile: String,
                                  additionalBuckets: (@Sendable () -> DayModelBuckets)? = nil) -> CostHistoryStore {
        // Capture mode reads no transcripts and keeps no cache or ledger: a sample history, smaller for a second Claude account.
        if CaptureMode.isOn {
            let scale = cacheFile == "claude.json" || provider != .claude ? 1.0 : 0.45
            return CostHistoryStore(provider: provider) { now in
                CaptureUsageSample.buckets(provider: provider, scale: scale, now: now)
            }
        }
        let resolvedCacheURL = cacheURL(cacheFile)
        return CostHistoryStore(
            provider: provider, pricing: pricing, pricingClock: pricingClock,
            projectsRoots: projectsRoots, cacheURL: resolvedCacheURL,
            ledgerURL: CostLedger.ledgerURL(forCacheFile: cacheFile),
            legacyLedgerURL: CostLedger.legacyLedgerURL(forCacheURL: resolvedCacheURL),
            additionalBuckets: additionalBuckets)
    }
}

/// When a price list was last fetched. Stores sharing a price list share one, so it downloads once.
@MainActor
final class PricingRefreshClock {
    var lastRefresh: Date?
    /// Models that were unpriced when a fetch succeeded, so finding them unpriced again waits a day.
    var fetchedUnpricedModels: Set<String> = []

    // Default arguments are evaluated outside the main actor.
    nonisolated init() {}

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}
}
