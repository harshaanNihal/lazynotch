import Combine
import SwiftUI

struct ProcessingSpinner: View {
    let color: Color
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    private let symbols = ["·", "✢", "✳", "∗", "✻", "✽"]
    private let timer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()

    init(color: Color = NightPalette.glowInk) {
        self.color = color
    }

    var body: some View {
        Text(symbols[phase % symbols.count])
            .panelFont(size: 12, weight: .bold)
            .foregroundColor(color)
            .frame(width: 12, alignment: .center)
            .onReceive(timer) { _ in
                guard !systemReduceMotion, ThemeStore.shared.resolved.motion != .still, !isAnimationPaused else { return }
                phase = (phase + 1) % symbols.count
            }
    }
}
