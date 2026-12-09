import SwiftUI

/// The well-coloured card that holds a confirmation message and its two buttons.
struct ConfirmationCard<Content: View>: View {
    let confirm: CapsuleButton
    let cancel: CapsuleButton
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
            HStack(spacing: 8) {
                confirm
                cancel
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
    }
}
