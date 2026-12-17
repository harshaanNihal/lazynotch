import AppKit
import SwiftUI
import XCTest
@testable import notchi

/// Offscreen visual check for theme packs. Runs only when `TEST_RUNNER_NOTCHFLY_THEME_PREVIEWS=<absolute dir>`
/// is set (xcodebuild forwards it as `NOTCHFLY_THEME_PREVIEWS`); use `scripts/theme-previews.sh`.
@MainActor
final class ThemePreviewRenderTests: XCTestCase {
    func testRenderThemePreviews() throws {
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_THEME_PREVIEWS"], !dir.isEmpty else { return }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        var expected: [String] = []
        let originalSelection = ThemeStore.shared.selection
        defer { ThemeStore.shared.apply(originalSelection) }

        for pack in ThemePack.allPacks {
            for ic in [false, true] {
                let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: ic)
                let name = pack.id + (ic ? "-ic" : "")
                // The shared store has no Increase Contrast setter, so the real notch is only drawn in the normal sheet.
                if !ic { ThemeStore.shared.apply(ThemeSelection(packId: pack.id, overrides: ThemeOverrides())) }
                try render(Sheet(pack: pack, theme: theme, showsNotch: !ic), to: out.appendingPathComponent(name + ".png"))
                expected.append(name + ".png")
            }
        }
        try render(AllCards(), to: out.appendingPathComponent("all-cards.png"))
        expected.append("all-cards.png")

        for file in expected {
            let url = out.appendingPathComponent(file)
            let rep = try XCTUnwrap(NSBitmapImageRep(data: try Data(contentsOf: url)), file)
            XCTAssertGreaterThan(rep.pixelsWide, 0, file)
            var first: [Int]?
            var distinct = false
            outer: for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
                for x in stride(from: 0, to: rep.pixelsWide, by: 3) {
                    var px = [Int](repeating: 0, count: 5)
                    rep.getPixel(&px, atX: x, y: y)
                    if let first, first != px { distinct = true; break outer }
                    first = px
                }
            }
            XCTAssertTrue(distinct, "\(file) is blank")
        }
    }

    private func render(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view.environment(\.isAnimationPaused, true))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.nsImage, url.lastPathComponent)
        let tiff = try XCTUnwrap(image.tiffRepresentation)
        let png = try XCTUnwrap(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: url)
    }

    private struct Sheet: View {
        let pack: ThemePack
        let theme: ResolvedTheme
        let showsNotch: Bool

        var body: some View {
            let p = theme.palette
            let inks: [(String, Color)] = [
                ("primary", p.inkPrimary), ("secondary", p.inkSecondary), ("dimText", p.inkDimText),
                ("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault),
            ]
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: pack.id).font(.system(size: 11, weight: .bold)).foregroundColor(p.inkPrimary)
                ThemePackCard(name: pack.displayName, moments: pack.momentsLabel, theme: theme, isSelected: true)
                    .frame(width: 168)
                if showsNotch {
                    ClosedNotchPreview().frame(width: 320).background(Color.black)
                }
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(inks, id: \.0) { label, ink in
                        Text(verbatim: "\(label) \(String(format: "%.1f", ThemePalette.contrastRatio(ink, p.ground)))")
                            .font(.system(size: 10)).foregroundColor(ink)
                    }
                }
            }
            .padding(14)
            .frame(width: 348, alignment: .leading)
            .background(p.ground)
        }
    }

    private struct AllCards: View {
        var body: some View {
            LazyVGrid(columns: [GridItem(.fixed(168), spacing: 8), GridItem(.fixed(168), spacing: 8)], spacing: 8) {
                ForEach(ThemePack.allPacks) { pack in
                    ThemePackCard(name: pack.displayName, moments: pack.momentsLabel, theme: .resolve(pack: pack, overrides: ThemeOverrides()), isSelected: false)
                }
            }
            .padding(12)
            .background(Color(white: 0.5))
        }
    }
}
