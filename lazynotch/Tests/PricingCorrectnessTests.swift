import os
import XCTest
@testable import lazynotch

private func modelsDev(_ models: [String: String]) -> Data {
    let body = models.map { "\"\($0.key)\":{\"cost\":\($0.value)}" }.joined(separator: ",")
    return Data("{\"anthropic\":{\"models\":{\(body)}}}".utf8)
}

private let fullCost = #"{"input":3,"output":15,"cache_read":0.3,"cache_write":3.75}"#
private let anchors = ["claude-sonnet-4": fullCost, "claude-opus-4": fullCost]


private func usageTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("usage-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

final class PricingCorrectnessTests: XCTestCase {
    private func catalog(snapshotURL: URL? = nil) -> PricingCatalog {
        PricingCatalog(fallbackBundle: .main, snapshotURL: snapshotURL, fetchCatalog: { nil })
    }

    // usage 4
    func testSignatureForModelsIgnoresPriceChangesToOtherModels() {
        let used: Set<String> = ["claude-sonnet-4"]
        let before = catalog()
        before.processNetworkData(modelsDev(anchors.merging(["claude-never-used-1": fullCost]) { $1 }))
        let sigBefore = before.signature(forModels: used)
        before.processNetworkData(modelsDev(anchors.merging(["claude-never-used-1": #"{"input":9,"output":9,"cache_write":9}"#]) { $1 }))
        XCTAssertEqual(before.signature(forModels: used), sigBefore)
        XCTAssertNotEqual(before.signature(), catalog().signature())
    }

    func testSignatureForModelsChangesWhenAUsedModelIsRepricedOrBecomesPriced() {
        let c = catalog()
        let unpriced = c.signature(forModels: ["claude-brand-new-1"])
        c.processNetworkData(modelsDev(anchors))
        let sonnet = c.signature(forModels: ["claude-sonnet-4"])
        c.processNetworkData(modelsDev(anchors.merging(["claude-sonnet-4": #"{"input":4,"output":15,"cache_write":3.75}"#]) { $1 }))
        XCTAssertNotEqual(c.signature(forModels: ["claude-sonnet-4"]), sonnet)
        c.processNetworkData(modelsDev(anchors.merging(["claude-brand-new-1": fullCost]) { $1 }))
        XCTAssertNotEqual(c.signature(forModels: ["claude-brand-new-1"]), unpriced)
    }

    func testCacheReportsTheModelsItHolds() {
        let cache = CostUsageCache(version: CostUsageCache.currentVersion, files: [:], buckets: [
            "2026-06-24": ["a": .init(input: 1), "b": .init(input: 1)], "2026-06-25": ["a": .init(input: 1)],
        ])
        XCTAssertEqual(cache.modelNames, ["a", "b"])
    }

    // usage 9a
    func testSnapshotKeepsOnlyNetworkPricesSoANewerBundledFallbackIsNotShadowed() throws {
        let dir = try usageTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("snap.json")
        let bundled = try XCTUnwrap(catalog().pricing(model: "claude-sonnet-4-6"))
        let first = catalog(snapshotURL: url)
        first.processNetworkData(modelsDev(anchors.merging(["claude-net-only-1": fullCost]) { $1 }))

        let persisted = try JSONDecoder().decode([String: AnyCodable].self, from:
            try XCTUnwrap(JSONSerialization.data(withJSONObject: (JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any])["models"]!)))
        XCTAssertFalse(persisted.keys.contains("claude-sonnet-4-6"), "bundled prices must not be copied into the snapshot")
        XCTAssertTrue(persisted.keys.contains("claude-net-only-1"))
        XCTAssertEqual(catalog(snapshotURL: url).pricing(model: "claude-sonnet-4-6"), bundled)
    }

    func testVersionOneSnapshotsThatCopiedTheWholeTableAreIgnored() throws {
        let dir = try usageTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("snap.json")
        let stale = #"{"version":1,"models":{"claude-sonnet-4-6":{"inputPerToken":1,"outputPerToken":1,"cacheCreationPerToken":1,"cacheReadPerToken":1}}}"#
        try Data(stale.utf8).write(to: url)
        XCTAssertNotEqual(catalog(snapshotURL: url).pricing(model: "claude-sonnet-4-6")?.inputPerToken, 1)
    }

    func testClaudeModelWithoutCacheWritePriceIsLeftUnpriced() {
        let c = catalog()
        c.processNetworkData(modelsDev(anchors.merging(["claude-nowrite-1": #"{"input":3,"output":15}"#]) { $1 }))
        XCTAssertNil(c.pricing(model: "claude-nowrite-1"))
        XCTAssertNotNil(c.pricing(model: "claude-sonnet-4"))
    }
}

private struct AnyCodable: Decodable { init(from decoder: any Decoder) throws {} }

