import SwiftUI

/// A small, inert copy of the panel's tab row above the section switches, so turning a section on or off
/// shows its pill dealt in or out of the deck.
struct SectionDeckPreview: View {
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusic = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(ExtensionID.shelf.key) private var showShelf = false
    @AppStorage(Extensions.pluginsOnKey) private var pluginsOn = ""
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let scale: CGFloat = 0.7

    private var deck: [Bool] { [showDay, showMusic, showClips, showRewrite, showDispatch, showShelf, !pluginsOn.isEmpty] }

    private var tabNames: [String] {
        PanelPageTabs.visibleTabs(
            showDay: showDay, showMusic: showMusic, showClips: showClips, showRewrite: showRewrite,
            showDispatch: showDispatch, canDispatch: DispatchBackend.current != nil, showShelf: showShelf, showTools: !pluginsOn.isEmpty
        ).map(\.title)
    }

    var body: some View {
        let motion = ThemeStore.shared.resolved.motion
        let slides = Motion.select(motion, reduceMotion: reduceMotion)
        ZStack(alignment: .leading) {
            PanelPageTabs(selection: nil, onSelect: { _ in })
                .scaleEffect(Self.scale, anchor: .leading)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                // Reduce Motion: the whole row crossfades instead of the pills sliding.
                .id(slides == nil ? deck.description : "")
                .transition(.opacity)
        }
        .frame(height: PanelPageTabs.height * Self.scale, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Panel tabs: \(tabNames.joined(separator: ", "))"))
        .animation(slides ?? (reduceMotion && motion != .still ? .easeInOut(duration: 0.2) : nil), value: deck)
    }
}
