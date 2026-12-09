import SwiftUI

/// A small, inert copy of the panel's tab row above the section switches, so turning a section on or off
/// shows its pill dealt in or out of the deck.
struct SectionDeckPreview: View {
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let scale: CGFloat = 0.7

    private var deck: [Bool] { [showDay, showClips, showRewrite, showDispatch] }

    private var tabNames: [String] {
        var names = [String(localized: "Fleet")]
        if showDay { names.append(String(localized: "Day")) }
        if showClips { names.append(String(localized: "Clips")) }
        if showRewrite { names.append(String(localized: "Rewrite")) }
        if showDispatch, HerdrService.isAvailable || TmuxService.shared.isAvailable { names.append(String(localized: "Dispatch")) }
        return names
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
