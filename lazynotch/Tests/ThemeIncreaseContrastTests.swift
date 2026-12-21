import SwiftUI
import XCTest
@testable import lazynotch

/// Increase Contrast lifts the well, so every ink tuned for the pack's own well is held again on the lifted one.
@MainActor
final class ThemeIncreaseContrastTests: XCTestCase {
    private typealias P = ThemePalette

    private func tones(_ p: ThemePalette) -> [(String, Color)] {
        [("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault), ("autoMode", p.autoMode),
         ("planMode", p.planMode), ("acceptEdits", p.acceptEdits), ("bypassPermissions", p.bypassPermissions),
         ("gitBranch", p.gitBranch), ("pullRequest", p.pullRequest), ("green", p.green), ("bubbleLink", p.bubbleLink),
         ("chipWarm", p.chipWarm), ("chipBlue", p.chipBlue), ("chipScript", p.chipScript),
         ("chipGreen", p.chipGreen), ("chipCyan", p.chipCyan)]
    }

    func testInksHoldOnTheLiftedWellAndKeepTheirHue() {
        for pack in ThemePack.allPacks {
            let base = pack.palette, ic = base.increasedContrast()
            for (name, c) in tones(ic) {
                XCTAssertGreaterThanOrEqual(P.contrastRatio(c, ic.well), 4.5, "\(pack.id) \(name) on the lifted well")
                XCTAssertGreaterThanOrEqual(P.contrastRatio(c, ic.ground), 4.5, "\(pack.id) \(name) on ground")
            }
            for (was, now) in zip(tones(base), tones(ic)).prefix(3) {
                if let d = P.hueDistance(was.1, now.1) { XCTAssertLessThan(d, 2, "\(pack.id) \(was.0) keeps its hue") }
            }
        }
    }

    func testFillsAndBandRolesAreUntouched() {
        for pack in ThemePack.allPacks {
            let base = pack.palette, ic = base.increasedContrast()
            XCTAssertEqual(ic.aliveFill, base.aliveFill, pack.id)
            XCTAssertEqual(ic.needsYouFill, base.needsYouFill, pack.id)
            XCTAssertEqual(ic.bandAlive, base.bandAlive, pack.id)
            XCTAssertEqual(ic.bandNeedsYou, base.bandNeedsYou, pack.id)
            XCTAssertEqual(ic.bandFault, base.bandFault, pack.id)
        }
    }

    /// These five already held; the fix must not move them.
    func testPacksThatAlreadyHeldKeepTheirStatusInks() throws {
        for id in ["velvet", "linen", "phosphor", "constellation", "sticker"] {
            let base = try XCTUnwrap(ThemePack.pack(id: id)).palette, ic = base.increasedContrast()
            XCTAssertEqual(ic.aliveInk, base.aliveInk, id)
            XCTAssertEqual(ic.needsYouInk, base.needsYouInk, id)
            XCTAssertEqual(ic.fault, base.fault, id)
        }
    }
}
