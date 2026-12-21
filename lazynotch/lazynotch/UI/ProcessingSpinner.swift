import SwiftUI

struct ProcessingSpinner: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    private let symbols = ["·", "✢", "✳", "∗", "✻", "✽"]

    init(color: Color = NightPalette.glowInk) {
        self.color = color
    }

    var body: some View {
        // Reduce Motion, Still and a paused panel hold the first frame and stop the clock altogether.
        let isHeld = Motion.holds(ThemeStore.shared.resolved.motion, reduceMotion: systemReduceMotion, isAnimationPaused: isAnimationPaused)
        TimelineView(.animation(minimumInterval: 0.15, paused: isHeld)) { context in
            let phase = isHeld ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.15) % symbols.count
            Text(symbols[phase])
                .panelFont(size: 12, weight: .bold)
                .foregroundColor(color)
                .frame(width: 12, alignment: .center)
        }
    }
}
