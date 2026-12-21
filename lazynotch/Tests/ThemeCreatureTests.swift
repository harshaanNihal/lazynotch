import SwiftUI
import XCTest
@testable import lazynotch

/// The pack-creature slot: the host clips it, resolves its colours and lets the user's Avatar pick win. Loops every
/// registered pack that has a creature, plus a fixture so the checks bite before any pack ships one.
@MainActor
final class ThemeCreatureTests: XCTestCase {
    /// Filled square working, hollow idle, small asleep: moods differ by shape, all in the one colour the host passes.
    private static let fixture = ThemeCreature(id: "fixture", label: "Fixture") { ctx in
        let s = ctx.size
        switch ctx.mood {
        case .working, .needsYou: Rectangle().fill(ctx.color).frame(width: s, height: s)
        case .idle: Rectangle().stroke(ctx.color, lineWidth: max(1, s * 0.15)).frame(width: s, height: s)
        case .asleep: Rectangle().fill(ctx.color).frame(width: s * 0.5, height: s * 0.5)
        }
    }

    private static func creaturePacks() -> [ThemePack] {
        var night = ThemePack.night
        night.creature = fixture
        return [night] + ThemePack.allPacks.filter { $0.creature != nil }
    }

    private func bitmap(_ view: some View, side: CGFloat) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: side, height: side).background(Color.black).environment(\.isAnimationPaused, true))
        renderer.scale = 1
        let tiff = try XCTUnwrap(renderer.nsImage?.tiffRepresentation)
        return try XCTUnwrap(NSBitmapImageRep(data: tiff))
    }

    private func bytes(_ rep: NSBitmapImageRep) -> [UInt8] {
        var out: [UInt8] = []
        for y in 0..<rep.pixelsHigh { for x in 0..<rep.pixelsWide {
            let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)
            out += [c, c, c].enumerated().map { UInt8(clamping: Int((([c?.redComponent, c?.greenComponent, c?.blueComponent][$0.offset] ?? 0) * 255).rounded())) }
        } }
        return out
    }

    func testHostClipsTheCreatureAndLeavesTheBandBlack() throws {
        for pack in Self.creaturePacks() {
            let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(glow: .off))
            for size in [14.0, 15.0] {
                for mood in [PetMood.working, .idle, .asleep] {
                    let side: CGFloat = 40
                    let rep = try bitmap(GlowPet(mood: mood, size: size, onBand: true, theme: theme, label: "claude"), side: side)
                    let lo = Int(((side - size) / 2).rounded(.down)), hi = Int(((side + size) / 2).rounded(.up))
                    for y in 0..<rep.pixelsHigh { for x in 0..<rep.pixelsWide where x < lo || x >= hi || y < lo || y >= hi {
                        let c = try XCTUnwrap(rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                        XCTAssertLessThan(c.redComponent + c.greenComponent + c.blueComponent, 0.02, "\(pack.id) \(mood) paints outside its frame at \(x),\(y)")
                    } }
                }
            }
        }
    }

    func testMoodsReadByShapeNotOnlyColour() throws {
        for pack in Self.creaturePacks() {
            let creature = try XCTUnwrap(pack.creature)
            let shots = try [PetMood.working, .idle, .asleep].map { mood -> [UInt8] in
                let ctx = ThemeCreatureContext(mood: mood, size: 20, color: .white, ink: .black, outline: nil, surface: .black, label: "c", phase: 0)
                return bytes(try bitmap(creature.body(ctx), side: 24))
            }
            XCTAssertNotEqual(shots[0], shots[1], "\(pack.id) working vs idle")
            XCTAssertNotEqual(shots[1], shots[2], "\(pack.id) idle vs asleep")
            XCTAssertNotEqual(shots[0], shots[2], "\(pack.id) working vs asleep")
        }
    }

    func testTwoRendersMatchWhileHeldStill() throws {
        for pack in Self.creaturePacks() {
            let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides())
            for mood in [PetMood.working, .idle, .asleep, .needsYou] {
                let a = try bitmap(GlowPet(mood: mood, size: 22, theme: theme, label: "claude"), side: 48)
                let b = try bitmap(GlowPet(mood: mood, size: 22, theme: theme, label: "claude"), side: 48)
                XCTAssertEqual(bytes(a), bytes(b), "\(pack.id) \(mood)")
            }
        }
    }

    func testTheUsersAvatarPickWinsOverThePackCreature() {
        var pack = ThemePack.night
        pack.creature = Self.fixture
        XCTAssertEqual(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides()).creature?.id, "fixture")
        XCTAssertNil(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(avatar: .orb)).creature)
        XCTAssertNil(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides()).withAvatar(.glow).creature)
        // With a creature, the pack's own avatar style is a real pick, so it is not folded into "Default".
        XCTAssertEqual(ThemeOverrides(avatar: pack.avatar).normalized(for: pack).avatar, pack.avatar)
        XCTAssertNil(ThemeOverrides(avatar: pack.avatar).normalized(for: .night).avatar)
    }

    /// Every other style brings a beat, a drift or live eyes that GlowPet would draw around the creature.
    func testCreaturePacksNameTheDotAvatar() {
        for pack in ThemePack.allPacks where pack.creature != nil { XCTAssertEqual(pack.avatar, .dot, pack.id) }
    }
}
