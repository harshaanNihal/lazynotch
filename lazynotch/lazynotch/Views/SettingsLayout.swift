import SwiftUI

// Shared layout tokens keep the settings panel spacing consistent across rows and pickers.
@MainActor
enum SettingsLayout {
    static var scale: CGFloat = 1

    /// Settings pages start at the shared content inset, like Fleet, Music and the tab labels.
    static var panelHorizontalPadding: CGFloat { PanelMetrics.contentInset(panelScale: scale) }
    static var topPadding: CGFloat { 4 * scale }
    static var sectionSpacing: CGFloat { 8 * scale }
    static var rowVerticalPadding: CGFloat { 5 * scale }
    static var fieldHorizontalPadding: CGFloat { 8 * scale }
    static var fieldVerticalPadding: CGFloat { 6 * scale }
    static var quitButtonVerticalPadding: CGFloat { 8 * scale }
    static var quitButtonHorizontalPadding: CGFloat { 4 * scale }
    static var pickerInset: CGFloat { 6 * scale }
    static var pickerOptionHorizontalPadding: CGFloat { 10 * scale }
    static var pickerOptionVerticalPadding: CGFloat { 6 * scale }
    static var pickerRowSpacing: CGFloat { basePickerRowSpacing * scale }

    static let basePickerRowHeight: CGFloat = 28
    static let basePickerRowSpacing: CGFloat = 4
    static let pickerMaxVisibleRows = 9

    static func pickerViewportHeight(rowCount: Int, scale: CGFloat) -> CGFloat? {
        guard rowCount > pickerMaxVisibleRows else { return nil }
        return (CGFloat(pickerMaxVisibleRows) * basePickerRowHeight
            + CGFloat(pickerMaxVisibleRows - 1) * basePickerRowSpacing) * scale
    }

    static func pickerViewportHeight(rowCount: Int) -> CGFloat? {
        pickerViewportHeight(rowCount: rowCount, scale: scale)
    }
}

/// A settings page's headline, with an optional count or tabs on its line. Pinned: only what is below it scrolls.
struct SettingsPageHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    init(_ title: String, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12 * panelScale) {
            PanelHeadline(title).lineLimit(1)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.top, cardPage == nil ? 16 * panelScale : 0)
    }
}
