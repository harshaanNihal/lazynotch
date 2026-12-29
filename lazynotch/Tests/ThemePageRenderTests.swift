import SwiftUI
import XCTest
@testable import lazynotch

/// Draws the Theme and Extensions pages' pieces. With `NOTCHFLY_CARD_PREVIEWS` set it also writes them as pictures.
@MainActor
final class ThemePageRenderTests: XCTestCase {
    private func draw(_ view: some View, _ name: String, size: CGSize) throws {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height, alignment: .top)
            .background(ThemeStore.shared.resolved.palette.ground).environment(\.isAnimationPaused, true))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        XCTAssertGreaterThan(rep.pixelsWide, 0)
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_CARD_PREVIEWS"], !dir.isEmpty else { return }
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }

    func testTheStageDrawsEveryWindow() throws {
        for layout in PanelLayout.allCases {
            try draw(ThemeStage(theme: .resolve(pack: .night, overrides: ThemeOverrides(layout: layout))), "stage-\(layout.rawValue)", size: CGSize(width: 362, height: 160))
        }
        try draw(ThemeStage(theme: .resolve(pack: .daylight, overrides: ThemeOverrides(fontDesign: .monospaced, layout: .moment, backdrop: .dots))), "stage-mixed", size: CGSize(width: 362, height: 160))
    }

    func testThePagesDraw() throws {
        let page = CGSize(width: 362, height: 700)
        try draw(ThemesSettingsView(), "page-presets", size: page)
        for part in ThemeMixView.Part.allCases { try draw(ThemeMixView(part: part, onSave: {}), "page-mix-\(part)", size: page) }
        // The room a settings page really has in the standard panel. Never PanelSettingsView itself: it polls real accounts.
        let panel = CGSize(width: 362, height: 372)
        try draw(ThemeMixView(part: .mascots, onSave: {}), "panel-mix-mascots", size: panel)
        try draw(ThemeMixView(part: .window, onSave: {}), "panel-mix-window", size: panel)
        // Beside each other in the wider sizes, where the page takes the menu's place.
        let before = ThemeStore.shared.snapshot
        defer { ThemeStore.shared.restore(before) }
        ThemeStore.shared.apply(ThemeSelection(packId: "clawdius-light", overrides: ThemeOverrides()))
        ThemeStore.shared.size = .expanded
        XCTAssertTrue(PanelSettingsView.hasMenuBeside)
        for part in ThemeMixView.Part.allCases { try draw(ThemeMixView(part: part, onSave: {}), "wide-mix-\(part)", size: CGSize(width: 506, height: 272)) }
        for id: ExtensionID in [.day, .shelf, .agentTools, .localServices, .voice, .edgeGlow] {
            try draw(ExtensionPicture(id: id), "picture-\(id)", size: CGSize(width: 362, height: 160))
        }
        try draw(ExtensionsSettingsView(path: .constant([])), "page-extensions", size: page)
        try draw(HStack { ForEach([PetMood.working, .needsYou, .idle, .asleep], id: \.self) { GlowPet(mood: $0, size: 60, theme: .resolve(pack: .clawdius, overrides: ThemeOverrides())) } }.padding(30), "crab", size: CGSize(width: 362, height: 160))
    }
}
