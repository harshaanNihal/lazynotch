import SwiftUI

/// Ear readout type: tabular digits and a slightly heavier weight. Only the focal needs-you readout is bold and tracked;
/// the project name and every other status sit quieter. Tracking here must stay within `EarLayout`'s bold measure.
extension View {
    func earText(isStatus: Bool, isNeedsYou: Bool = false) -> some View {
        panelFont(size: EarLayout.readoutSize, weight: isNeedsYou ? .bold : isStatus ? .semibold : .medium) { $0.monospacedDigit() }
            .tracking(isStatus ? EarLayout.statusTracking : 0)
    }
}
