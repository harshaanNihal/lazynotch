import SwiftUI
import XCTest
@testable import lazynotch

/// Guards the one-file-and-one-line contract for packs: every pack file is registered and named for its pack, ids
/// and aliases are unique and resolve, twins pair up, and pack files stay inside their lane. Reads the repo's own
/// sources through `#filePath`, as `LocalizationCoverageTests` does.
@MainActor
final class ThemePackRegistryTests: XCTestCase {
    private static let appDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("lazynotch")
    /// Night and Daylight are core; every other pack lives with its theme extension.
    private static let packsDirs = [appDir.appendingPathComponent("Theme/Packs"), appDir.appendingPathComponent("Extensions/Themes")]

    private func packFiles() throws -> [(name: String, text: String)] {
        try Self.packsDirs.flatMap { dir in
            try FileManager.default.contentsOfDirectory(atPath: dir.path)
                .filter { $0.hasPrefix("ThemePack+") && $0.hasSuffix(".swift") }
                .map { ($0, try String(contentsOf: dir.appendingPathComponent($0), encoding: .utf8)) }
        }.sorted { $0.0 < $1.0 }
    }

    private func matches(_ pattern: String, in text: String) -> [String] {
        let re = try! NSRegularExpression(pattern: pattern)
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
    }

    func testEveryPackFileIsRegisteredAndNamedForItsPack() throws {
        var ids: [String] = []
        let files = try packFiles()
        XCTAssertFalse(files.isEmpty)
        for (name, text) in files {
            let statics = matches(#"static let (\w+): ThemePack\b"#, in: text)
            let packIds = matches(#"ThemePack\(\s*id: "([^"]+)""#, in: text)
            XCTAssertEqual(statics.count, 1, "\(name) must define exactly one static pack")
            XCTAssertEqual(packIds.count, 1, "\(name) must build exactly one ThemePack(id:)")
            if let s = statics.first { XCTAssertEqual(name.lowercased(), "themepack+\(s.lowercased()).swift", "\(name) is named for its pack") }
            ids += packIds
        }
        XCTAssertEqual(ids.sorted(), ThemePack.allPacks.map(\.id).sorted(), "every pack file is in ThemePack.allPacks, and the other way round")
    }

    func testIdsAndAliasesAreUniqueLowercaseAndResolve() {
        XCTAssertEqual(ThemePack.allPacks.first?.id, "night")
        var claimed = Set<String>()
        for pack in ThemePack.allPacks {
            for key in [pack.id] + pack.aliases {
                XCTAssertEqual(key, key.lowercased(), "\(key) is lowercase")
                XCTAssertTrue(claimed.insert(key).inserted, "\(key) is claimed twice")
                XCTAssertEqual(ThemePack.pack(id: key)?.id, pack.id, key)
            }
        }
    }

    func testTwinsNameEachOtherWithOppositeLightness() {
        for pack in ThemePack.allPacks {
            guard let twinId = pack.twinId else { continue }
            guard let twin = ThemePack.pack(id: twinId) else { XCTFail("\(pack.id) names a missing twin \(twinId)"); continue }
            XCTAssertEqual(twin.twinId, pack.id, "\(pack.id) and \(twinId) name each other")
            XCTAssertNotEqual(ThemeTwins.isLight(pack), ThemeTwins.isLight(twin), "\(pack.id) and \(twinId) differ in lightness")
        }
    }

    func testLightPacksDeclareTheLightScheme() {
        for pack in ThemePack.allPacks {
            let black = Color(red: 0, green: 0, blue: 0), white = Color(red: 1, green: 1, blue: 1)
            let isLightGround = ThemePalette.contrastRatio(pack.palette.ground, black) > ThemePalette.contrastRatio(pack.palette.ground, white)
            XCTAssertEqual(pack.colorScheme == .light, isLightGround, pack.id)
        }
    }

    func testPackFilesKeepToTheirLane() throws {
        let banned = ["ThemeStore.", "NightPalette.", "TerminalColors.", "repeatForever", "Timer", ".blur(", ".shadow("]
        for (name, text) in try packFiles() {
            for word in banned { XCTAssertFalse(text.contains(word), "\(name) uses \(word)") }
            for line in text.split(separator: "\n") where line.contains("TimelineView(") {
                XCTAssertTrue(line.contains("paused:"), "\(name): a TimelineView must pass paused: !ctx.animates")
            }
        }
    }

    func testPackStringsAreInTheCatalog() throws {
        let url = Self.appDir.appendingPathComponent("Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let keys = Set(try XCTUnwrap(json?["strings"] as? [String: Any]).keys)
        for (name, text) in try packFiles() {
            for key in matches(#"String\(localized: "([^"]+)"\)"#, in: text) {
                XCTAssertTrue(keys.contains(key), "\(name): \"\(key)\" is not in Localizable.xcstrings")
            }
        }
    }
}
