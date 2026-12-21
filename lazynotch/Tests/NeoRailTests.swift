import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class NeoRailTests: XCTestCase {
    private var originalPackId: String?

    override func setUp() {
        super.setUp()
        originalPackId = ThemeStore.shared.packId
    }

    override func tearDown() {
        if let originalPackId {
            ThemeStore.shared.packId = originalPackId
        }
        super.tearDown()
    }

    func testGatingOnlyEnablesForNeoMiraiPack() {
        for pack in ThemePack.allPacks {
            ThemeStore.shared.packId = pack.id
            XCTAssertEqual(NeoRail.isEnabled, pack.moments.contains(.feedRail), "Pack \(pack.id)")
        }
    }

    func testAnimatesPredicateHonorsStillReduceMotionAndPause() {
        XCTAssertTrue(NeoRail.animates(motion: .calm, reduceMotion: false, isAnimationPaused: false))
        XCTAssertTrue(NeoRail.animates(motion: .lively, reduceMotion: false, isAnimationPaused: false))

        XCTAssertFalse(NeoRail.animates(motion: .still, reduceMotion: false, isAnimationPaused: false))
        XCTAssertFalse(NeoRail.animates(motion: .calm, reduceMotion: true, isAnimationPaused: false))
        XCTAssertFalse(NeoRail.animates(motion: .calm, reduceMotion: false, isAnimationPaused: true))
    }

    func testAnimationsReturnNilWhenReducedOrStillOrPaused() {
        XCTAssertNotNil(NeoRail.ringCloseAnimation(motion: .calm, reduceMotion: false, isAnimationPaused: false))
        XCTAssertNotNil(NeoRail.spineAnimation(motion: .calm, reduceMotion: false, isAnimationPaused: false))
        XCTAssertNotNil(NeoRail.crossAnimation(motion: .calm, reduceMotion: false, isAnimationPaused: false))

        for (motion, reduce, paused) in [
            (MotionStyle.still, false, false),
            (MotionStyle.calm, true, false),
            (MotionStyle.calm, false, true),
        ] {
            XCTAssertNil(NeoRail.ringCloseAnimation(motion: motion, reduceMotion: reduce, isAnimationPaused: paused))
            XCTAssertNil(NeoRail.spineAnimation(motion: motion, reduceMotion: reduce, isAnimationPaused: paused))
            XCTAssertNil(NeoRail.crossAnimation(motion: motion, reduceMotion: reduce, isAnimationPaused: paused))
        }

        XCTAssertEqual(
            NeoRail.spineAnimation(motion: .calm, reduceMotion: false, isAnimationPaused: false),
            Motion.select(.calm, reduceMotion: false)
        )
        XCTAssertEqual(
            NeoRail.crossAnimation(motion: .calm, reduceMotion: false, isAnimationPaused: false),
            ToolStatusMark.drawInAnimation(reduceMotion: false)
        )
    }

    func testRingTrimEndInterpolatesFromOpenGapToClosedAndClamps() {
        XCTAssertEqual(NeoRail.ringTrimEnd(closureProgress: 0), 0.75, accuracy: 0.0001)
        XCTAssertEqual(NeoRail.ringTrimEnd(closureProgress: 0.5), 0.875, accuracy: 0.0001)
        XCTAssertEqual(NeoRail.ringTrimEnd(closureProgress: 1), 1.0, accuracy: 0.0001)
        XCTAssertEqual(NeoRail.ringTrimEnd(closureProgress: -1), 0.75, accuracy: 0.0001)
        XCTAssertEqual(NeoRail.ringTrimEnd(closureProgress: 2), 1.0, accuracy: 0.0001)
    }

    func testFeedPositionHandlesSingleFirstMiddleLastAndSorting() {
        let base = Date(timeIntervalSince1970: 1_000)
        let first = NeoRailFeedEntry(id: "tool-1", timestamp: base, isFinished: true)
        let middle = NeoRailFeedEntry(id: "assistant-a", timestamp: base.addingTimeInterval(5), isFinished: true)
        let running = NeoRailFeedEntry(id: "tool-2", timestamp: base.addingTimeInterval(10), isFinished: false)
        let trailing = NeoRailFeedEntry(id: "tool-3", timestamp: base.addingTimeInterval(15), isFinished: false)

        XCTAssertEqual(
            NeoRail.position(for: "tool-1", in: [first]),
            NeoRailPosition(hasPrevious: false, hasNext: false, isPreviousFinished: false)
        )

        // Intentionally unsorted input to confirm timestamp ordering matches ExpandedPanelView.
        let entries = [trailing, middle, first, running]

        let firstPos = NeoRail.position(for: "tool-1", in: entries)
        XCTAssertEqual(firstPos, NeoRailPosition(hasPrevious: false, hasNext: true, isPreviousFinished: false))
        XCTAssertFalse(NeoRail.shouldShowUpperSegment(position: firstPos!))
        XCTAssertTrue(NeoRail.shouldShowLowerSegment(position: firstPos!, isFinished: true))

        let middlePos = NeoRail.position(for: "assistant-a", in: entries)
        XCTAssertEqual(middlePos, NeoRailPosition(hasPrevious: true, hasNext: true, isPreviousFinished: true))
        XCTAssertTrue(NeoRail.shouldShowUpperSegment(position: middlePos!))
        XCTAssertTrue(NeoRail.shouldShowLowerSegment(position: middlePos!, isFinished: true))

        let runningPos = NeoRail.position(for: "tool-2", in: entries)
        XCTAssertEqual(runningPos, NeoRailPosition(hasPrevious: true, hasNext: true, isPreviousFinished: true))
        XCTAssertFalse(NeoRail.shouldShowLowerSegment(position: runningPos!, isFinished: false))

        let trailingPos = NeoRail.position(for: "tool-3", in: entries)
        XCTAssertEqual(trailingPos, NeoRailPosition(hasPrevious: true, hasNext: false, isPreviousFinished: false))
        XCTAssertFalse(NeoRail.shouldShowUpperSegment(position: trailingPos!))
        XCTAssertFalse(NeoRail.shouldShowLowerSegment(position: trailingPos!, isFinished: false))

        XCTAssertNil(NeoRail.position(for: "missing", in: entries))
    }

    func testPositionsMapsEveryEntryAndMatchesSingleLookup() {
        let base = Date(timeIntervalSince1970: 1_000)
        let entries = [
            NeoRailFeedEntry(id: "b", timestamp: base.addingTimeInterval(5), isFinished: false),
            NeoRailFeedEntry(id: "a", timestamp: base, isFinished: true),
        ]
        let positions = NeoRail.positions(in: entries)
        XCTAssertEqual(positions.count, 2)
        XCTAssertEqual(positions["a"], NeoRailPosition(hasPrevious: false, hasNext: true, isPreviousFinished: false))
        XCTAssertEqual(positions["b"], NeoRailPosition(hasPrevious: true, hasNext: false, isPreviousFinished: true))
        XCTAssertEqual(positions["b"], NeoRail.position(for: "b", in: entries))
    }

    func testAlignmentAndGeometryConstants() {
        XCTAssertEqual(NeoRail.spineWidth, 0.75)
        XCTAssertEqual(NeoRail.gutterWidth + NeoRail.spacing, 13)
        XCTAssertEqual(NeoRail.ringCloseDuration, 0.22)
    }
}
