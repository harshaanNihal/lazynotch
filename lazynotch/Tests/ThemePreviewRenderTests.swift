import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

/// Offscreen visual check for theme packs. Runs only when `TEST_RUNNER_NOTCHFLY_THEME_PREVIEWS=<absolute dir>`
/// is set (xcodebuild forwards it as `NOTCHFLY_THEME_PREVIEWS`); use `scripts/theme-previews.sh`. Skipped otherwise.
@MainActor
final class ThemePreviewRenderTests: XCTestCase {
    func testRenderThemePreviews() throws {
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_THEME_PREVIEWS"], !dir.isEmpty else {
            print("ThemePreviewRenderTests: skipped, set NOTCHFLY_THEME_PREVIEWS (scripts/theme-previews.sh does)")
            throw XCTSkip("NOTCHFLY_THEME_PREVIEWS is not set")
        }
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
                try render(Sheet(pack: pack, theme: theme), to: out.appendingPathComponent(name + ".png"))
                expected.append(name + ".png")
                if !ic {
                    // The strip draws the live store, so it gets its own file and never muddies the sheet.
                    try render(
                        ClosedNotchPreview(previewNotchSize: ClosedNotchPreview.defaultPreviewNotchSize)
                            .frame(width: 320).background(Color.black),
                        to: out.appendingPathComponent(name + "-notch.png")
                    )
                    expected.append(name + "-notch.png")
                    try render(Ground(theme: theme), to: out.appendingPathComponent(pack.id + "-ground.png"))
                    expected.append(pack.id + "-ground.png")
                }
            }
        }
        try render(AllCards(), to: out.appendingPathComponent("all-cards.png"))
        expected.append("all-cards.png")
        // Mood sheets come last: rendering them between the other files shifts later text by one level.
        for pack in ThemePack.allPacks {
            for ic in [false, true] {
                let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: ic)
                let name = pack.id + (ic ? "-ic" : "")
                try render(Moods(theme: theme), to: out.appendingPathComponent(name + "-moods.png"))
                expected.append(name + "-moods.png")
            }
        }

        // The Customize rows (Avatar's Default swatch) for a legacy pack and the packs with their own creature.
        for pack in [ThemePack.night, .phosphor, .constellation, .sticker] {
            ThemeStore.shared.apply(ThemeSelection(packId: pack.id, overrides: ThemeOverrides()))
            try render(
                ThemeCustomizeSection(path: .constant([]), pending: .constant(nil)).frame(width: 340).padding(8).background(Color.black),
                to: out.appendingPathComponent(pack.id + "-customize.png")
            )
        }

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

    /// The closed-notch strip reads @AppStorage; a fresh suite keeps this Mac's preferences out of the renders.
    private static let pinnedDefaults: UserDefaults = {
        let suite = "notchdeck-tests-theme-previews"
        let d = UserDefaults(suiteName: suite)!
        d.removePersistentDomain(forName: suite)
        d.set(false, forKey: AppSettings.showNowPlayingInNotchKey)
        d.set(false, forKey: AppSettings.showFocusInNotchKey)
        return d
    }()

    private func render(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view.environment(\.isAnimationPaused, true).defaultAppStorage(Self.pinnedDefaults))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.nsImage, url.lastPathComponent)
        let tiff = try XCTUnwrap(image.tiffRepresentation)
        let png = try XCTUnwrap(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: url)
    }

    private struct Sheet: View {
        let pack: ThemePack
        let theme: ResolvedTheme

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
                // Wells carry the inks that sit on selected rows and chips; the band is always black.
                HStack(spacing: 6) {
                    ForEach(inks.prefix(5), id: \.0) { label, ink in
                        Text(verbatim: String(label.prefix(2))).font(.system(size: 10, weight: .medium)).foregroundColor(ink)
                            .padding(.horizontal, 6).padding(.vertical, 3).background(p.well)
                    }
                    Text(verbatim: "bubble").font(.system(size: 10)).foregroundColor(p.promptBubbleInk)
                        .padding(.horizontal, 6).padding(.vertical, 3).background(p.promptBubbleFill)
                }
                HStack(spacing: 10) {
                    ForEach([42, 95], id: \.self) { pct in
                        Text(verbatim: "\(pct)%").font(.system(size: 10, weight: .semibold)).foregroundColor(p.usageColor(forPercentUsed: pct))
                    }
                    Text(verbatim: "chip").font(.system(size: 10)).foregroundColor(p.aliveInk)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(p.aliveInk.opacity(0.15)).clipShape(Capsule())
                }
                HStack(spacing: 8) {
                    ForEach([("alive", p.bandAlive), ("slate", p.bandSlate), ("deep", p.bandSlateDeep), ("fault", p.bandFault)], id: \.0) { label, c in
                        Text(verbatim: label).font(.system(size: 10)).foregroundColor(c)
                    }
                }
                .padding(.horizontal, 6).padding(.vertical, 3).background(Color.black)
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

    /// The expanded panel's ground, composed as NotchContentView does.
    private struct Ground: View {
        let theme: ResolvedTheme
        var body: some View {
            ZStack(alignment: .top) {
                theme.palette.bandBlack
                PanelGround(theme: theme, bandHeight: 36)
            }
            .frame(width: 320, height: 200)
        }
    }

    /// Every mood at ear size on the band and at flock size on the ground.
    private struct Moods: View {
        let theme: ResolvedTheme
        private let moods: [PetMood] = [.working, .needsYou, .idle, .asleep]
        var body: some View {
            VStack(spacing: 0) {
                HStack(spacing: 10) { ForEach(moods, id: \.self) { GlowPet(mood: $0, size: 15, glowSpread: 0.22, onBand: true, theme: theme, label: "A") } }
                    .padding(8).frame(maxWidth: .infinity).background(Color.black)
                HStack(spacing: 10) { ForEach(moods, id: \.self) { GlowPet(mood: $0, size: 22, theme: theme, label: "A") } }
                    .padding(8).frame(maxWidth: .infinity).background(theme.palette.ground)
            }
            .frame(width: 320)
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
