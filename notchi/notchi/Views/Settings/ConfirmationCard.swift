import SwiftUI

/// A confirmation message and its two text actions, set apart by space alone.
struct ConfirmationCard<Content: View>: View {
    let confirm: PanelTextAction<EmptyView>
    let cancel: PanelTextAction<EmptyView>
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
            HStack(spacing: 12) {
                confirm
                cancel
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
