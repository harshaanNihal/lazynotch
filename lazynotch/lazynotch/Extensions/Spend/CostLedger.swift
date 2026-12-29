import Foundation

/// Persists completed daily cost totals so history survives transcript deletion.
nonisolated struct CostLedger: Codable, Equatable, Sendable {
    var buckets: DayModelBuckets
    /// Marks which counting rules produced `buckets`; nil on ledgers written before it existed.
    var revision: Int?
    /// Days loaded from an older revision, counted by older rules. Held in memory only: the first rescan
    /// replaces the ones it can rebuild, and the rest stay as they were.
    var staleDays: Set<String> = []

    private enum CodingKeys: String, CodingKey { case buckets, revision }

    /// Codex rev 1: re-sent `token_count` events no longer count, so older ledger days are inflated.
    static let codexRevision = 1
    /// Antigravity rev 1: counted from its transcripts; the statusline it was counted from missed background runs.
    static let antigravityRevision = 1

    init(buckets: DayModelBuckets = [:], revision: Int? = nil, staleDays: Set<String> = []) {
        self.buckets = buckets
        self.revision = revision
        self.staleDays = staleDays
    }

    static func requiredRevision(for provider: AgentProvider) -> Int? {
        switch provider {
        case .codex: codexRevision
        case .antigravity: antigravityRevision
        default: nil
        }
    }

    static func ledgerFileName(forCacheFile cacheFile: String) -> String {
        let stem = URL(fileURLWithPath: cacheFile).deletingPathExtension().lastPathComponent
        return "\(stem)-ledger.json"
    }

    static func ledgerURL(
        forCacheFile cacheFile: String,
        applicationSupportDirectory: URL? = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    ) -> URL {
        let fileName = ledgerFileName(forCacheFile: cacheFile)
        if let appSupport = applicationSupportDirectory {
            return appSupport.appendingPathComponent("NotchDeck/CostLedger/\(fileName)")
        }
        return URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".lazynotch/NotchDeck/CostLedger/\(fileName)")
    }

    static func legacyLedgerURL(forCacheURL cacheURL: URL) -> URL {
        let stem = cacheURL.deletingPathExtension().lastPathComponent
        return cacheURL.deletingLastPathComponent().appendingPathComponent("\(stem)-ledger.json")
    }

    /// Merges ledger history with a fresh scan; ledger wins when a partial rescan has fewer requests than the ledger.
    func merged(with scanned: DayModelBuckets) -> DayModelBuckets {
        var result = buckets
        for (dayKey, scannedModels) in scanned {
            if let ledgerModels = buckets[dayKey] {
                let ledgerRequests = ledgerModels.values.reduce(0) { $0 + $1.requestCount }
                let scannedRequests = scannedModels.values.reduce(0) { $0 + $1.requestCount }
                if ledgerRequests > scannedRequests, !staleDays.contains(dayKey) {
                    continue
                }
            }
            result[dayKey] = scannedModels
        }
        return result
    }

    /// Writes every completed day (strictly before `todayKey`) from `merged` into the ledger.
    mutating func recordCompletedDays(from merged: DayModelBuckets, todayKey: String) {
        for (dayKey, models) in merged where dayKey < todayKey {
            buckets[dayKey] = models
        }
    }

    mutating func mergeAndRecord(scanned: DayModelBuckets, todayKey: String) -> DayModelBuckets {
        let mergedBuckets = merged(with: scanned)
        recordCompletedDays(from: mergedBuckets, todayKey: todayKey)
        staleDays.removeAll()
        return mergedBuckets
    }
}

nonisolated enum CostLedgerStore {
    /// A `requiredRevision` newer than the file's marks every loaded day stale: the first rescan replaces the days it
    /// can rebuild, and days whose logs are gone keep their old, slightly inflated, totals.
    static func load(url: URL, legacyURL: URL? = nil, now: Date = Date(), requiredRevision: Int? = nil) -> CostLedger {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: url.path),
           let legacyURL,
           fileManager.fileExists(atPath: legacyURL.path) {
            try? fileManager.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fileManager.moveItem(at: legacyURL, to: url)
        }

        guard fileManager.fileExists(atPath: url.path) else {
            return CostLedger(revision: requiredRevision)
        }
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(CostLedger.self, from: data) {
            if let requiredRevision, (decoded.revision ?? 0) < requiredRevision {
                var upgraded = decoded
                upgraded.revision = requiredRevision
                upgraded.staleDays = Set(decoded.buckets.keys)
                return upgraded
            }
            return decoded
        }
        quarantineCorruptFile(at: url, now: now)
        return CostLedger(revision: requiredRevision)
    }

    private static func quarantineCorruptFile(at url: URL, now: Date) {
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        let timestamp = Int(now.timeIntervalSince1970)
        let dir = url.deletingLastPathComponent()
        let baseName = "\(stem).corrupt-\(timestamp)"
        var destination = dir.appendingPathComponent(ext.isEmpty ? baseName : "\(baseName).\(ext)")
        if FileManager.default.fileExists(atPath: destination.path) {
            let suffix = UUID().uuidString.prefix(8)
            let uniqueName = "\(baseName)-\(suffix)"
            destination = dir.appendingPathComponent(ext.isEmpty ? uniqueName : "\(uniqueName).\(ext)")
        }
        try? FileManager.default.moveItem(at: url, to: destination)
    }

    /// True when the ledger reached the file.
    @discardableResult
    static func save(_ ledger: CostLedger, to url: URL) -> Bool {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tmp = url.deletingLastPathComponent().appendingPathComponent(".tmp-\(UUID().uuidString)")
        guard let data = try? JSONEncoder().encode(ledger), (try? data.write(to: tmp, options: .atomic)) != nil
        else { return false }
        return (try? FileManager.default.replaceItemAt(url, withItemAt: tmp)) != nil
    }
}
