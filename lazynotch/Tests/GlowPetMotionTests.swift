import XCTest
@testable import lazynotch

final class GlowPetMotionTests: XCTestCase {
    func testBobFollowsMotionStyle() {
        XCTAssertEqual(GlowPet.bob(for: .lively).amplitude, 2.5)
        XCTAssertEqual(GlowPet.bob(for: .lively).period, 1.2)
        XCTAssertEqual(GlowPet.bob(for: .calm).amplitude, 1.8)
        XCTAssertEqual(GlowPet.bob(for: .calm).period, 1.8)
        XCTAssertEqual(GlowPet.bob(for: .still).amplitude, 0)
    }

    func testStillPathPredicate() {
        // Night's glow creature keeps breathing and blinking.
        XCTAssertTrue(GlowPet.animates(mood: .working, style: .glow, glow: .soft, motion: .lively))
        XCTAssertTrue(GlowPet.animates(mood: .idle, style: .glow, glow: .soft, motion: .lively))
        // Nothing moves: no glow, no live eyes, no drift, not needs-you.
        XCTAssertFalse(GlowPet.animates(mood: .idle, style: .monogram, glow: .off, motion: .calm))
        XCTAssertFalse(GlowPet.animates(mood: .working, style: .dot, glow: .off, motion: .calm))
        // Working monogram and sun disc run their slow drifts; the sun disc holds still at ear size.
        XCTAssertTrue(GlowPet.animates(mood: .working, style: .monogram, glow: .off, motion: .calm))
        XCTAssertTrue(GlowPet.animates(mood: .working, style: .sunDisc, glow: .off, motion: .calm))
        XCTAssertFalse(GlowPet.animates(mood: .working, style: .sunDisc, glow: .off, motion: .calm, size: 15))
        XCTAssertFalse(GlowPet.animates(mood: .working, style: .sunDisc, glow: .off, motion: .still))
        XCTAssertFalse(GlowPet.animates(mood: .idle, style: .orb, glow: .off, motion: .calm))
        XCTAssertFalse(GlowPet.animates(mood: .asleep, style: .glow, glow: .bright, motion: .lively))
        XCTAssertTrue(GlowPet.animates(mood: .working, style: .orb, glow: .off, motion: .calm))
        XCTAssertTrue(GlowPet.animates(mood: .needsYou, style: .dot, glow: .off, motion: .calm))
        // Still means still.
        XCTAssertFalse(GlowPet.animates(mood: .needsYou, style: .glow, glow: .bright, motion: .still))
    }

    func testMascotPredicateIgnoresAvatarOnlyMotion() {
        // A drawn mascot with glow off and no bob has nothing on the outer timeline to move.
        XCTAssertFalse(GlowPet.animates(mood: .working, style: .glow, glow: .off, motion: .lively, mascotOwnsAlert: false))
        // Glow on keeps the outer timeline ticking.
        XCTAssertTrue(GlowPet.animates(mood: .working, style: .glow, glow: .soft, motion: .lively, mascotOwnsAlert: false))
        // Needs-you bobs only when the mascot does not draw its own alert.
        XCTAssertTrue(GlowPet.animates(mood: .needsYou, style: .glow, glow: .off, motion: .calm, mascotOwnsAlert: false))
        XCTAssertFalse(GlowPet.animates(mood: .needsYou, style: .glow, glow: .off, motion: .calm, mascotOwnsAlert: true))
    }

    func testMonogramCollisionNumbers() {
        XCTAssertEqual(MonogramLabel.numbers(for: ["lazynotch", "api", "web"]), [nil, nil, nil])
        XCTAssertEqual(MonogramLabel.numbers(for: ["lazynotch #2", "lazynotch #1", "api"]), [2, 1, nil])
        XCTAssertEqual(MonogramLabel.numbers(for: ["web", "newsite", "lazynotch"]), [nil, 1, 2])
    }

    func testEarNeedsYouRunsAtFifteenFramesWhileThePanelKeepsThirty() {
        XCTAssertEqual(GlowPet.frameInterval(drift: nil, mood: .needsYou, onBand: true), 1.0 / 15, accuracy: 1e-9)
        XCTAssertEqual(GlowPet.frameInterval(drift: nil, mood: .needsYou, onBand: false), 1.0 / 30, accuracy: 1e-9)
        XCTAssertEqual(GlowPet.frameInterval(drift: nil, mood: .working, onBand: true), 1.0 / 12, accuracy: 1e-9)
        XCTAssertEqual(GlowPet.frameInterval(drift: 1.0 / 4, mood: .needsYou, onBand: true), 1.0 / 4, accuracy: 1e-9)
    }
}
