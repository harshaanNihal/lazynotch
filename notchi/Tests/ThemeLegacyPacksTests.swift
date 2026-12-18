import CryptoKit
import SwiftUI
import XCTest
@testable import notchi

extension ThemePalette {
    /// Every stored role by field name, colours at 8-bit hex.
    var rolesByName: [String: String] {
        var out: [String: String] = [:]
        for child in Mirror(reflecting: self).children {
            guard let name = child.label else { continue }
            if let c = child.value as? Color { out[name] = c.hexString }
            else if let cs = child.value as? [Color] { out[name] = cs.map(\.hexString).joined(separator: " ") }
            else { out[name] = String(describing: child.value) }
        }
        return out
    }
}

/// Freezes the eight packs that shipped before the plug-and-play refactor: style, every palette role, labels,
/// aliases, twins and the signature moments each one owns. Looks packs up by id, so a new pack never touches it.
@MainActor
final class ThemeLegacyPacksTests: XCTestCase {
    private struct Row {
        let id: String
        let aliases: [String]
        let accent: String
        let moments: String
        let twin: String?
        let glowReveal: Bool
        let leak: Bool
        let rakes: Bool
        let lift: Bool
        let rail: Bool
        let grain: Bool
        let digest: String
    }

    private static let rows: [Row] = [
        Row(id: "night", aliases: [], accent: "Lime", moments: "Relit · light under the door", twin: "daylight",
            glowReveal: true, leak: true, rakes: false, lift: false, rail: false, grain: false, digest: "6d231196402724df19a95019061b50b8f56d4fef81ac6b7247ab6e46b8b03365"),
        Row(id: "daylight", aliases: [], accent: "Lime", moments: "Lift and shadow", twin: "night",
            glowReveal: false, leak: false, rakes: false, lift: true, rail: false, grain: false, digest: "1fdfe2e3b73aeb8d0f71683a3db65bd104152376b869945e5a36323050256974"),
        Row(id: "minimal-mono", aliases: ["minimalmono", "mono"], accent: "Lime", moments: "No signature moments", twin: nil,
            glowReveal: false, leak: false, rakes: false, lift: false, rail: false, grain: false, digest: "8e2d234a0b3bfeb2ff9bf67feaa960f967245c5e854ae7d75782cc3e7ae5d818"),
        Row(id: "neo-mirai", aliases: ["neomirai"], accent: "Gold", moments: "Horizon · sunrise · agenda rail", twin: nil,
            glowReveal: false, leak: false, rakes: false, lift: false, rail: true, grain: false, digest: "f03946802ca722423529fd76ea8c1363272217e4a4466dfe6ccd031379d0f72c"),
        Row(id: "lab", aliases: ["research-lab"], accent: "Sky", moments: "Split-flap · scan line", twin: nil,
            glowReveal: false, leak: false, rakes: false, lift: false, rail: false, grain: false, digest: "ed77355d703e8531711f964e8fb653b1cf80ec7fcb8957ada4ea1a3154ddb0c2"),
        Row(id: "fern", aliases: ["garden", "paperman"], accent: "Sage", moments: "Leaf light · raked arcs", twin: nil,
            glowReveal: false, leak: false, rakes: true, lift: false, rail: false, grain: true, digest: "1b32129298cd17afacca4ee5721d8dbe32a8ef5cf07ea6ca59add31156dea704"),
        Row(id: "velvet", aliases: [], accent: "Orchid", moments: "Relit · slow reveal", twin: "linen",
            glowReveal: true, leak: false, rakes: false, lift: false, rail: false, grain: false, digest: "bb73e32853227a45f032fe3783d5b8a2b4b3e504ce70190229725ccb1c39c9a9"),
        Row(id: "linen", aliases: [], accent: "Orchid", moments: "Leaf light · linen grain", twin: "velvet",
            glowReveal: false, leak: false, rakes: false, lift: false, rail: false, grain: true, digest: "4afbf6555b12621e93619c6f884fd93adda9e4f5a0178cc5f89010d1a0eb0115"),
    ]

    private func pack(_ id: String) throws -> ThemePack { try XCTUnwrap(ThemePack.pack(id: id), id) }

    func testLegacySignatureTable() throws {
        for row in Self.rows {
            let pack = try pack(row.id)
            XCTAssertEqual(pack.id, row.id)
            for alias in row.aliases { XCTAssertEqual(ThemePack.pack(id: alias)?.id, row.id, alias) }
            XCTAssertEqual(pack.accentLabel, row.accent, row.id)
            XCTAssertEqual(pack.momentsLabel, row.moments, row.id)
            XCTAssertEqual(ThemeTwins.twin(of: pack)?.id, row.twin, row.id)
            let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides())
            XCTAssertEqual(pack.moments.contains(.glowReveal), row.glowReveal, row.id)
            XCTAssertEqual(pack.moments.contains(.needsYouLeak), row.leak, row.id)
            XCTAssertEqual(pack.moments.contains(.rakedArcs), row.rakes, row.id)
            XCTAssertEqual(pack.moments.contains(.liftShadow), row.lift, row.id)
            XCTAssertEqual(pack.moments.contains(.feedRail), row.rail, row.id)
            XCTAssertEqual(pack.backdrop?.id == "paper-grain", row.grain, row.id)
            XCTAssertNil(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: true).backdrop, row.id)
            XCTAssertEqual(theme.backdrop?.id == "paper-grain", row.grain, row.id)
        }
    }

    /// A named signature belongs to its pack alone, so a new pack cannot borrow one.
    func testNamedSignaturesStayWithTheirPack() {
        let exclusive: [(ThemeMoments, String)] = [
            (.needsYouLeak, "night"), (.rakedArcs, "fern"), (.liftShadow, "daylight"), (.feedRail, "neo-mirai"),
        ]
        for (moment, owner) in exclusive {
            XCTAssertEqual(ThemePack.allPacks.filter { $0.moments.contains(moment) }.map(\.id), [owner])
        }
    }

    func testLegacyPalettesAndStylesAreFrozen() throws {
        for row in Self.rows {
            let d = Self.digest(try pack(row.id))
            XCTAssertEqual(d, row.digest, row.id)
        }
    }

    /// A pack's style and palette as one SHA-256, so a changed digit anywhere fails.
    private static func digest(_ pack: ThemePack) -> String {
        let t = pack.typography
        let style = "\(pack.displayName) \(pack.avatar) \(pack.corners) \(pack.motion) \(pack.glow) \(String(describing: pack.colorScheme)) "
            + "\(String(describing: t.design)) \(t.customFamily ?? "-") \(t.dataFamily ?? "-") \(t.headlineFollowsPack)"
        let roles = pack.palette.rolesByName.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")
        return SHA256.hash(data: Data((style + "\n" + roles).utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
