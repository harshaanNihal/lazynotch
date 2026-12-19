import SwiftUI

/// A confirmation message and its two text actions. Packs with `ThemeFraming.none` keep them set apart by space alone;
/// packs that declare a framing token render a crisp outline and optional flat offset shadow.
struct ConfirmationCard<Content: View>: View {
    let confirm: PanelTextAction<EmptyView>
    let cancel: PanelTextAction<EmptyView>
    @ViewBuilder let content: Content

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let hasFrame = theme.framing.strokeWidth > 0 || theme.framing.shadowOffset > 0
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(8), style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            content
            HStack(spacing: 12) {
                confirm
                cancel
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(hasFrame ? 10 : 0)
        .background {
            if hasFrame {
                shape.fill(theme.palette.well)
            }
        }
        .modifier(OptionalThemeCardFrame(enabled: hasFrame, theme: theme, shape: shape))
    }
}

private struct OptionalThemeCardFrame: ViewModifier {
    let enabled: Bool
    let theme: ResolvedTheme
    let shape: RoundedRectangle

    func body(content: Content) -> some View {
        if enabled {
            content.themeCardFrame(theme, shape: shape)
        } else {
            content
        }
    }
}
