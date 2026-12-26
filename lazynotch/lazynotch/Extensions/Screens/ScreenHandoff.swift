import SwiftUI

/// Makes a flock creature a drop target for a screenshot. Its name well lights while a drop would land,
/// and the creature hops once when it takes one; Reduce Motion and Still keep the well and drop the hop.
struct ScreenDropTarget: ViewModifier {
    let member: FlockMember
    @Binding var targetId: String?
    @State private var isHopping = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Shelf files are dragged onto creatures too, so either extension opens them.
    static func takesDrops(in defaults: UserDefaults = .standard) -> Bool {
        ExtensionID.screens.isOn(in: defaults) || ExtensionID.shelf.isOn(in: defaults)
    }

    func body(content: Content) -> some View {
        content
            .offset(y: isHopping ? -7 * panelScale : 0)
            .dropDestination(for: URL.self) { urls, _ in
                guard Self.takesDrops(), let url = urls.first, url.isFileURL, ScreenHandoff.target(for: member) != nil else { return false }
                targetId = nil
                // The creature only hops once the terminal has taken the path.
                Task { @MainActor in
                    if await ScreenHandoff.give(url, to: member) { hop() }
                }
                return true
            } isTargeted: { isOver in
                if isOver, Self.takesDrops(), ScreenHandoff.target(for: member) != nil {
                    targetId = member.id
                } else if targetId == member.id {
                    targetId = nil
                }
            }
    }

    private func hop() {
        guard let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) else { return }
        withAnimation(pop) { isHopping = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(pop) { isHopping = false }
        }
    }
}
