import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemeExportTests: XCTestCase {
    func testExport() throws {
        let kept: Set<String> = ["night", "daylight", "omarchy", "clawdius", "clawdius-light", "minimal-mono"]
        var out: [String: String] = [:]
        for pack in ThemePack.builtIn where !kept.contains(pack.id) {
            let p = pack.palette, light = pack.colorScheme == .light
            var file = ThemeFile(id: pack.id, name: pack.displayName, version: "1.0.0", author: "lazyNotch", licence: "MIT", scheme: light ? .light : .dark, colours: [
                "ground": p.ground.hexString, "well": p.well.hexString, "ink": p.inkPrimary.hexString, "inkSecondary": p.inkSecondary.hexString,
                "inkDim": p.inkDim.hexString, "inkDimText": p.inkDimText.hexString, "slate": p.slateDeep.hexString, "alive": p.aliveFill.hexString, "fault": p.fault.hexString,
            ])
            if light { file.colours["aliveInk"] = p.aliveInk.hexString; file.colours["needsYouInk"] = p.needsYouInk.hexString }
            else if p.aliveInk.hexString != p.aliveFill.hexString { file.colours["aliveInk"] = p.aliveInk.hexString }
            file.about = pack.momentsLabel; file.accentName = pack.accentLabel
            file.aliases = pack.aliases.isEmpty ? nil : pack.aliases; file.twin = pack.twinId
            let t = pack.typography
            file.font = .init(design: ThemeFontDesign.allCases.first { $0.fontDesign == t.design }, family: t.customFamily, data: t.dataFamily, titles: t.headlineFollowsPack ? true : nil)
            file.creature = pack.creature.flatMap { c in ThemeFile.creatures.first { $0.value == c }?.key }
            file.avatar = pack.creature == nil ? pack.avatar : nil
            file.corners = pack.corners; file.motion = pack.motion; file.glow = pack.glow
            let m = ThemeFile.momentNames.filter { pack.moments.contains($0.value) }.map(\.key).sorted(); file.moments = m.isEmpty ? nil : m
            let own = ThemeBackdrop.own(pack); file.background = own == .plain ? nil : own
            if pack.framing != .none { let f = pack.framing; file.frame = .init(stroke: f.strokeWidth, opacity: f.strokeOpacity, usesInk: f.usesPrimaryStroke ? true : nil, shadow: f.shadowOffset > 0 ? f.shadowOffset : nil) }
            file.cards = pack.material
            let base = try file.palette()
            if base.avatarRing?.hexString != p.avatarRing?.hexString { file.colours["avatarRing"] = try XCTUnwrap(p.avatarRing).hexString }
            for (key, path) in ThemeFile.fineRoles where base[keyPath: path].hexString != p[keyPath: path].hexString { file.colours[key] = p[keyPath: path].hexString }

            let made = try ThemeFile.decode(file.encoded).pack()
            for material in [nil] + CardMaterial.allCases.map(Optional.some) { for contrast in [false, true] { for layout in PanelLayout.allCases {
                let o = ThemeOverrides(layout: layout, material: material)
                let a = ResolvedTheme.resolve(pack: pack, overrides: o, increaseContrast: contrast), b = ResolvedTheme.resolve(pack: made, overrides: o, increaseContrast: contrast)
                let x = a.palette.rolesByName, y = b.palette.rolesByName
                XCTAssertEqual(x.filter { y[$0.key] != $0.value }, [:], "\(pack.id) \(String(describing: material))")
                XCTAssertEqual([a.typography] , [b.typography], pack.id); XCTAssertEqual(a.backdrop, b.backdrop, pack.id); XCTAssertEqual(a.creature, b.creature, pack.id)
                XCTAssertEqual(a.framing, b.framing, pack.id); XCTAssertEqual(a.material, b.material); XCTAssertEqual(a.avatar, b.avatar); XCTAssertEqual(a.moments, b.moments, pack.id)
                XCTAssertEqual([a.corners == b.corners, a.motion == b.motion, a.glow == b.glow, a.colorScheme == b.colorScheme, a.layout == b.layout], Array(repeating: true, count: 5))
            } } }
            XCTAssertEqual(pack.accentLabel, made.accentLabel); XCTAssertEqual(pack.momentsLabel, made.momentsLabel); XCTAssertEqual(pack.aliases, made.aliases); XCTAssertEqual(pack.twinId, made.twinId)
            out[pack.id] = String(decoding: file.encoded, as: UTF8.self)
        }
        XCTAssertEqual(out.count, 14)
        let dir = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["THEME_EXPORT"]))
        for (id, text) in out {
            try FileManager.default.createDirectory(at: dir.appendingPathComponent(id), withIntermediateDirectories: true)
            try text.write(to: dir.appendingPathComponent(id).appendingPathComponent("theme.json"), atomically: true, encoding: .utf8)
        }
    }
}
