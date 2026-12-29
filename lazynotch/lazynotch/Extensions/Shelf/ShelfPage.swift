import SwiftUI

/// The Shelf tab. With Screens on too, a switch over the cards goes between kept files and screenshots.
struct ShelfPage: View {
    @AppStorage(ShelfSection.key) private var section = ShelfSection.files
    @AppStorage(ExtensionID.screens.key) private var showScreens = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        if showScreens {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                QuietTabs(
                    items: ShelfSection.allCases.map { QuietTabItem(id: $0, title: $0.title, showsDot: $0 == .screens && Extensions.hasNewScreens) },
                    selection: $section, size: .compact
                )
                .padding(.leading, 2 * panelScale)
                switch section {
                case .files: ShelfView()
                case .screens: Extensions.screensPage
                }
            }
        } else {
            ShelfView()
        }
    }
}
