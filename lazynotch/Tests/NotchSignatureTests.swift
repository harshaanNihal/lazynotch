import Testing
import Foundation
import CoreGraphics
@testable import lazynotch

struct NotchSignatureTests {
    @Test func leakFiresOnlyOnRiseWhileClosed() {
        #expect(NotchNeedsYouLeak.shouldFire(previous: 0, current: 1, expanded: false))
        #expect(NotchNeedsYouLeak.shouldFire(previous: 1, current: 2, expanded: false))
        #expect(!NotchNeedsYouLeak.shouldFire(previous: 2, current: 1, expanded: false))
        #expect(!NotchNeedsYouLeak.shouldFire(previous: 1, current: 1, expanded: false))
        #expect(!NotchNeedsYouLeak.shouldFire(previous: 0, current: 1, expanded: true))
    }

    @Test func steadyEdgeFollowsNeedsYou() {
        #expect(NotchNeedsYouLeak.steadyOpacity(count: 1, expanded: false) > 0)
        #expect(NotchNeedsYouLeak.steadyOpacity(count: 0, expanded: false) == 0)
        #expect(NotchNeedsYouLeak.steadyOpacity(count: 1, expanded: true) == 0)
    }

    @Test func grainTileIsDeterministicAndFaint() throws {
        let a = try #require(FernPaperGrain.makeTile(size: 128, seed: 1))
        let b = try #require(FernPaperGrain.makeTile(size: 128, seed: 1))
        #expect(a.width == 128 && a.height == 128)
        let da = a.dataProvider?.data as Data?, db = b.dataProvider?.data as Data?
        #expect(da == db)
        #expect(da?.contains { $0 != 0 } == true)
        // Alpha never exceeds 3%.
        let bytes = [UInt8](da ?? Data())
        #expect(stride(from: 3, to: bytes.count, by: 4).allSatisfy { bytes[$0] <= 8 })
    }
}
