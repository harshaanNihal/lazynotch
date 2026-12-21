import os
import XCTest
@testable import lazynotch

final class AntigravityStaleQuotaTests: XCTestCase {
    // usage 8
    func testWindowsThatAlreadyResetAreDroppedFromTheShownQuota() throws {
        let payload = #"{"plan_tier":"Pro","quota":{"gemini-5h":{"remaining_fraction":0.5,"reset_time":"2026-01-01T00:00:00Z"},"gemini-weekly":{"remaining_fraction":0.2,"reset_time":"2026-01-05T00:00:00Z"}}}"#
        let status = try XCTUnwrap(AntigravityStatus(payload: Data(payload.utf8)))
        let now = ISO8601DateFormatter().date(from: "2026-01-02T00:00:00Z")!

        let shown = try XCTUnwrap(status.droppingExpiredWindows(now: now))
        XCTAssertEqual(shown.quotas.map(\.name), ["gemini-weekly"])
        XCTAssertEqual(shown.planTier, "Pro")
    }

    func testAStatusWithNothingLeftAndNoPlanIsNotShown() throws {
        let payload = #"{"quota":{"gemini-5h":{"remaining_fraction":0.5,"reset_time":"2026-01-01T00:00:00Z"}}}"#
        let status = try XCTUnwrap(AntigravityStatus(payload: Data(payload.utf8)))
        XCTAssertNil(status.droppingExpiredWindows(now: Date(timeIntervalSince1970: 2_000_000_000)))
    }
}

