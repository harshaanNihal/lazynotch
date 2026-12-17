import SwiftUI

/// The closed notch's two ear labels: the needs-you count (semibold amber) and the usage percentage (Moon Ink).
/// Both are tabular so the ears do not jitter as numbers change, and both are hidden from VoiceOver because the
/// mascot and the ring already say the same thing.
struct EarCountLabel: View {
    let count: Int

    var body: some View {
        Text(verbatim: String(count))
            .panelFont(size: EarLayout.countSize, weight: .semibold) { $0.monospacedDigit() }
            .foregroundStyle(ThemeStore.shared.resolved.palette.bandNeedsYou)
            .fixedSize()
            .contentTransition(.numericText())
            .accessibilityHidden(true)
    }
}

struct EarPercentLabel: View {
    /// The percentage, or the minutes left when the ring shows a run-out (`CollapsedRingLabel`).
    let text: String

    var body: some View {
        Text(verbatim: text)
            .panelFont(size: EarLayout.percentSize, weight: .semibold) { $0.monospacedDigit() }
            .foregroundStyle(ThemeStore.shared.resolved.palette.bandInk)
            .fixedSize()
            .contentTransition(.numericText())
            .accessibilityHidden(true)
    }
}
