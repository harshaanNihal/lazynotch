import SwiftUI

/// A one-click setup: every extension off (Minimal) or every extension on (Everything). It only flips
/// extension switches, never a setting such as lyrics, live quota or account display.
@MainActor
enum ExtensionPreset {
    case minimal, everything

    /// The switches are injected so a test never writes `UserDefaults.standard`.
    func apply(
        catalog: [FeatureExtension] = Extensions.all,
        themes: [ThemeExtension] = ThemeExtension.all,
        setFeature: (ExtensionID, Bool) -> Void = { Extensions.set($0, on: $1) },
        setTheme: (ThemeExtension, Bool) -> Void = { ThemeExtensions.setOn($0, $1) }
    ) {
        let on = self == .everything
        for feature in catalog {
            // Everything skips what this Mac can't run (Dispatch without Herdr or tmux); Minimal turns it off regardless.
            setFeature(feature.id, on && feature.isAvailable())
        }
        for ext in themes { setTheme(ext, on) }
    }
}

/// The two preset actions with their hint lines, for First-run Setup and Settings › Extensions.
struct ExtensionPresetBar: View {
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            HStack(spacing: 12 * panelScale) {
                PanelTextAction(title: "Minimal", role: .quiet, size: .small) { ExtensionPreset.minimal.apply() }
                PanelTextAction(title: "Everything", role: .quiet, size: .small) { ExtensionPreset.everything.apply() }
            }
            Text("Everything also turns on \(ThemeExtension.all.count) theme extensions. It may ask for Music and Desktop folder access.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
