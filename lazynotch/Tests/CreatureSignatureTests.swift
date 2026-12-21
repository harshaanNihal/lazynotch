import SwiftUI
import XCTest
@testable import lazynotch

final class CreatureSignatureTests: XCTestCase {
    func testDriftGating() {
        XCTAssertEqual(CreatureDrift(style: .sunDisc, mood: .working, packId: "neo-mirai", size: 22), .horizon)
        XCTAssertNil(CreatureDrift(style: .sunDisc, mood: .working, packId: "neo-mirai", size: 15))
        XCTAssertNil(CreatureDrift(style: .sunDisc, mood: .needsYou, packId: "neo-mirai", size: 22))
        XCTAssertEqual(CreatureDrift(style: .monogram, mood: .working, packId: "lab", size: 15), .scanLine)
        XCTAssertNil(CreatureDrift(style: .monogram, mood: .idle, packId: "lab", size: 22))
        XCTAssertEqual(CreatureDrift(style: .orb, mood: .working, packId: "fern", size: 22), .leafLight)
        // Creature moments follow the avatar style, in any pack.
        XCTAssertEqual(CreatureDrift(style: .orb, mood: .working, packId: "daylight", size: 22), .leafLight)
        XCTAssertEqual(CreatureDrift(style: .sunDisc, mood: .working, packId: "night", size: 22), .horizon)
        XCTAssertNil(CreatureDrift(style: .orb, mood: .idle, packId: "fern", size: 22))
        XCTAssertNil(CreatureDrift(style: .glow, mood: .working, packId: "night", size: 22))
        // Slow drifts stay at or under 20fps.
        for drift in [CreatureDrift.horizon, .scanLine, .leafLight] {
            XCTAssertGreaterThanOrEqual(drift.frameInterval, 1.0 / 20)
        }
    }

    func testBeatsFireOnlyOnTheirTransition() {
        XCTAssertEqual(CreatureBeat(from: .needsYou, to: .working, style: .glow), .relit)
        XCTAssertNil(CreatureBeat(from: .idle, to: .working, style: .glow))
        XCTAssertNil(CreatureBeat(from: .needsYou, to: .working, style: .orb))
        XCTAssertEqual(CreatureBeat(from: .working, to: .needsYou, style: .monogram), .flip)
        XCTAssertEqual(CreatureBeat(from: .idle, to: .needsYou, style: .monogram), .flip)
        XCTAssertNil(CreatureBeat(from: .needsYou, to: .needsYou, style: .monogram))
        XCTAssertNil(CreatureBeat(from: .working, to: .needsYou, style: .dot))
    }

    func testRestingBeatFrameDrawsNothingExtra() {
        let rest = CreatureBeatFrame()
        XCTAssertEqual(rest.flare, 0)
        XCTAssertEqual(rest.amber, 0)
        XCTAssertEqual(rest.flip, 1)
        XCTAssertEqual(rest.badge, 1)
    }

    func testHorizonBandsSinkThroughTheLowerHalf() {
        for step in 0..<140 {
            let bands = CreatureSignature.horizonBands(at: Double(step) * 0.05)
            XCTAssertEqual(bands.count, 3)
            for band in bands {
                XCTAssertGreaterThanOrEqual(band.top + band.height / 2, 0.5 - 1e-9)
                XCTAssertLessThanOrEqual(band.top + band.height / 2, 1.04)
                XCTAssertGreaterThan(band.height, 0)
                XCTAssertTrue((0...1).contains(band.opacity))
            }
        }
        // Staggered a third of a period apart.
        let bands = CreatureSignature.horizonBands(at: 0)
        XCTAssertLessThan(bands[0].top, bands[1].top)
        XCTAssertLessThan(bands[1].top, bands[2].top)
        // Each band fades in at the top of its travel and widens as it sinks.
        let start = CreatureSignature.horizonBands(at: 0.01)[0]
        let late = CreatureSignature.horizonBands(at: 6)[0]
        XCTAssertLessThan(start.opacity, 0.1)
        XCTAssertEqual(late.opacity, 1)
        XCTAssertGreaterThan(late.height, start.height)
    }

    func testScanLineSweepsOnceEveryFourSecondsUnder22Percent() {
        XCTAssertNil(CreatureSignature.scanLine(at: 2))
        XCTAssertNil(CreatureSignature.scanLine(at: 3.9))
        for step in 0..<160 {
            if let line = CreatureSignature.scanLine(at: Double(step) * 0.025) {
                XCTAssertLessThanOrEqual(line.opacity, 0.22 + 1e-9)
                XCTAssertTrue((0...1).contains(line.y))
            }
        }
        XCTAssertEqual(CreatureSignature.scanLine(at: 0.8)?.opacity ?? 0, 0.22, accuracy: 1e-9)
        XCTAssertEqual(CreatureSignature.scanLine(at: 0.8)?.y ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(CreatureSignature.scanLine(at: 4.8)?.y ?? 0, 0.5, accuracy: 1e-9)
    }

    func testLeafLightStaysInItsRange() {
        for step in 0..<200 {
            let c = CreatureSignature.leafLight(at: Double(step) * 0.1)
            XCTAssertTrue((0.30 - 1e-9...0.42 + 1e-9).contains(c.x))
            XCTAssertTrue((0.26 - 1e-9...0.34 + 1e-9).contains(c.y))
        }
        XCTAssertEqual(CreatureSignature.leafLight(at: 0).x, 0.30, accuracy: 1e-9)
        XCTAssertEqual(CreatureSignature.leafLight(at: 3.5).x, 0.42, accuracy: 1e-9)
        XCTAssertEqual(CreatureSignature.leafLight(at: 4.6).y, 0.34, accuracy: 1e-9)
    }

    func testFlapAnglesFoldTopThenLandBottom() {
        XCTAssertEqual(CreatureSignature.flapAngles(progress: 0).top, 0)
        XCTAssertEqual(CreatureSignature.flapAngles(progress: 0).bottom, -90)
        XCTAssertEqual(CreatureSignature.flapAngles(progress: 0.5).top, 90)
        XCTAssertEqual(CreatureSignature.flapAngles(progress: 0.5).bottom, -90)
        XCTAssertEqual(CreatureSignature.flapAngles(progress: 1).bottom, 0)
        // No overshoot anywhere.
        for step in 0...100 {
            let a = CreatureSignature.flapAngles(progress: Double(step) / 100)
            XCTAssertTrue((0...90).contains(a.top))
            XCTAssertTrue((-90...0).contains(a.bottom))
        }
    }

    func testSunriseGateAndBandCompression() {
        XCTAssertEqual(CreatureBeat(from: .working, to: .needsYou, style: .sunDisc, packId: "neo-mirai"), .sunrise)
        XCTAssertEqual(CreatureBeat(from: .working, to: .needsYou, style: .sunDisc), .sunrise)
        XCTAssertNil(CreatureBeat(from: .needsYou, to: .working, style: .sunDisc, packId: "neo-mirai"))
        XCTAssertEqual(CreatureSignature.compressed(SunBand.resting, rise: 1), SunBand.resting)
        let stretched = CreatureSignature.compressed(SunBand.resting, rise: 0)
        XCTAssertEqual(stretched[0].height, SunBand.resting[0].height * 1.8, accuracy: 1e-9)
        XCTAssertGreaterThan(stretched[2].top, SunBand.resting[2].top)
    }

    func testRevealRanksStagger() {
        let starts = (0...5).map { rank in
            (0..<1000).first { CreatureSignature.revealStrength(progress: Double($0) / 1000, rank: rank) > 0 } ?? 1000
        }
        XCTAssertEqual(zip(starts, starts.dropFirst()).prefix(3).map { $1 - $0 }.allSatisfy { (55...65).contains($0) }, true)
        XCTAssertEqual(starts[5], starts[4])
        // The last glow is fully up before the reveal ends, so the final jump to 1 is invisible.
        XCTAssertEqual(CreatureSignature.revealStrength(progress: 0.995, rank: 4), 1)
    }

    func testRakeFiresOnlyOnEntryForFern() {
        XCTAssertTrue(FlockMoment.rakes(from: .working, to: .needsYou, moments: ThemePack.fern.moments))
        XCTAssertFalse(FlockMoment.rakes(from: .needsYou, to: .needsYou, moments: ThemePack.fern.moments))
        XCTAssertFalse(FlockMoment.rakes(from: .working, to: .needsYou, moments: ThemePack.night.moments))
    }

    func testGlowRevealGateAndOrder() {
        XCTAssertTrue(CreatureSignature.revealsGlow(.resolve(pack: .night, overrides: ThemeOverrides(motion: .lively, glow: .soft))))
        XCTAssertFalse(CreatureSignature.revealsGlow(.resolve(pack: .night, overrides: ThemeOverrides(motion: .lively, glow: .off))))
        XCTAssertFalse(CreatureSignature.revealsGlow(.resolve(pack: .night, overrides: ThemeOverrides(motion: .still, glow: .soft))))
        XCTAssertFalse(CreatureSignature.revealsGlow(.resolve(pack: .daylight, overrides: ThemeOverrides(motion: .calm, glow: .soft))))
        XCTAssertTrue(CreatureSignature.revealsGlow(.resolve(pack: .velvet, overrides: ThemeOverrides(motion: .calm, glow: .bright))))
        XCTAssertFalse(CreatureSignature.revealsGlow(.resolve(pack: .velvet, overrides: ThemeOverrides(motion: .calm, glow: .off))))
        XCTAssertFalse(CreatureSignature.revealsGlow(.resolve(pack: .velvet, overrides: ThemeOverrides(motion: .still, glow: .bright))))

        XCTAssertEqual(CreatureSignature.revealStrength(progress: 0, rank: 0), 0)
        XCTAssertEqual(CreatureSignature.revealStrength(progress: 1, rank: 1), 1)
        XCTAssertEqual(CreatureSignature.revealStrength(progress: 1, rank: 0), 1)
        // Needs-you comes up first.
        let mid = 0.5
        XCTAssertGreaterThan(
            CreatureSignature.revealStrength(progress: mid, rank: 0),
            CreatureSignature.revealStrength(progress: mid, rank: 1)
        )
        // Monotonic, so the glow never dips while uncovering.
        var last = 0.0
        for step in 0...100 {
            let s = CreatureSignature.revealStrength(progress: Double(step) / 100, rank: 1)
            XCTAssertGreaterThanOrEqual(s, last)
            last = s
        }
    }

    func testMorphDotHoleClampsAndStaysEvenOdd() {
        let rect = CGRect(x: 0, y: 0, width: 10, height: 10)
        XCTAssertTrue(MorphDotShape(hole: 0).path(in: rect).contains(CGPoint(x: 5, y: 5), eoFill: true))
        XCTAssertFalse(MorphDotShape(hole: 0.7).path(in: rect).contains(CGPoint(x: 5, y: 5), eoFill: true))
        XCTAssertTrue(MorphDotShape(hole: 0.7).path(in: rect).contains(CGPoint(x: 5, y: 0.5), eoFill: true))
        // A lively spring may overshoot either way; the shape never inverts.
        XCTAssertTrue(MorphDotShape(hole: -0.2).path(in: rect).contains(CGPoint(x: 5, y: 5), eoFill: true))
        XCTAssertTrue(MorphDotShape(hole: 1.3).path(in: rect).contains(CGPoint(x: 5, y: 0.1), eoFill: true))
    }
}
