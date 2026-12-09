import XCTest
@testable import notchi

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

    func testMonogramCollisionNumbers() {
        XCTAssertEqual(MonogramLabel.numbers(for: ["notchi", "api", "web"]), [nil, nil, nil])
        XCTAssertEqual(MonogramLabel.numbers(for: ["notchi #2", "notchi #1", "api"]), [2, 1, nil])
        XCTAssertEqual(MonogramLabel.numbers(for: ["web", "newsite", "notchi"]), [nil, 1, 2])
    }
}
