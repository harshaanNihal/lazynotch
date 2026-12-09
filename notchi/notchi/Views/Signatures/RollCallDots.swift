import SwiftUI

/// Roll call: resting the pointer on the closed notch slides the rest of the fleet out from behind the lead
/// creature as small dots in mood colour, needs-you first.
struct RollCallDots: View {
    let moods: [PetMood]
    let isShown: Bool
    /// +1 slides the dots right, -1 left: always toward the notch, away from the screen edge.
    let direction: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let dotSize: CGFloat = 6
    static let pitch: CGFloat = 10
    static let maxDots = 3

    /// Needs-you first, then the rest in their given order, capped to what fits beside the creature.
    static func ordered(_ moods: [PetMood]) -> [PetMood] {
        Array((moods.filter { $0 == .needsYou } + moods.filter { $0 != .needsYou }).prefix(maxDots))
    }

    var body: some View {
        let motion = ThemeStore.shared.resolved.motion
        let palette = ThemeStore.shared.resolved.palette
        // Reduce Motion fades in place; Still appears at once; otherwise the dots spring out one after another.
        let slides = !reduceMotion && motion != .still
        ZStack {
            ForEach(Array(Self.ordered(moods).enumerated()), id: \.offset) { index, mood in
            dot(mood, palette: palette)
                .frame(width: Self.dotSize, height: Self.dotSize)
                .offset(x: direction * Self.pitch * CGFloat(index + 1) * (slides && !isShown ? 0 : 1))
                .opacity(isShown ? 1 : 0)
                .animation(animation(slides: slides, index: index, motion: motion), value: isShown)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Mood by shape as well as colour, the Dot avatar's language: needs-you full and bold, working solid,
    /// resting a hollow ring, asleep small inside a slate ring that holds 3:1 on the band.
    @ViewBuilder
    private func dot(_ mood: PetMood, palette: ThemePalette) -> some View {
        let color = mood.bandColor(in: palette)
        switch mood {
        case .needsYou, .working:
            Circle().fill(color).scaleEffect(mood == .needsYou ? 1.25 : 1)
        case .idle:
            Circle().strokeBorder(color, lineWidth: 1.25)
        case .asleep:
            Circle().strokeBorder(palette.bandSlate, lineWidth: 1)
                .overlay { Circle().fill(color).scaleEffect(0.4) }
        }
    }

    private func animation(slides: Bool, index: Int, motion: MotionStyle) -> Animation? {
        if motion == .still { return nil }
        if !slides { return .easeInOut(duration: 0.15) }
        return Motion.pop(motion, reduceMotion: false)?.delay(0.04 * Double(index))
    }
}
