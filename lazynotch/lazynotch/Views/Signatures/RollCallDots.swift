import SwiftUI

/// Roll call: the rest of the fleet sits just outside the lead creature as small dots in mood colour, needs-you first.
/// They slide out from behind it as sessions arrive, and follow it further out when the pointer rests on the notch.
struct RollCallDots: View {
    let moods: [PetMood]
    /// Parallel to `moods`; empty (the default) means none carries the mark.
    var unseen: [UnseenFinish?] = []
    let isShown: Bool
    /// +1 slides the dots right, -1 left: always outward, onto the black the ear grew, clear of the camera housing.
    let direction: CGFloat
    /// How far the creature's art spreads past its square (`MascotView.spread`), so the dots clear a wide mascot.
    var extraOffset: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let dotSize: CGFloat = 6
    static let pitch: CGFloat = 8
    /// The first dot's centre from the creature's: clear of its 7.5pt half-width with a dot's radius and 1.5pt to spare.
    static let firstOffset: CGFloat = 12
    static let maxDots = 3
    private static let overflowSize: CGFloat = 10

    /// Needs-you first, then the rest in their given order. More than `maxDots` show two dots and a "+N" for the rest.
    static func ordered(_ moods: [PetMood]) -> [PetMood] {
        orderedIndices(moods).map { moods[$0] }
    }

    /// The same order as indices into `moods`, so a parallel array (the unseen marks) can follow it.
    static func orderedIndices(_ moods: [PetMood]) -> [Int] {
        let all = moods.indices.filter { moods[$0] == .needsYou } + moods.indices.filter { moods[$0] != .needsYou }
        return Array(all.prefix(all.count > maxDots ? maxDots - 1 : maxDots))
    }

    /// Where the "+N" label's centre sits from the creature's, after the last dot.
    @MainActor
    private static func overflowCentre(count: Int) -> CGFloat {
        firstOffset + pitch * CGFloat(maxDots - 2) + dotSize / 2 + 2 + overflowWidth(count: count) / 2
    }

    @MainActor
    private static func overflowWidth(count: Int) -> CGFloat {
        EarLayout.labelWidth("+\(count)", size: overflowSize)
    }

    /// How far the roll call's outer end sits from the creature's centre, so its ear can grow to hold it. Zero for nobody.
    @MainActor
    static func reach(others: Int, extraOffset: CGFloat = 0) -> CGFloat {
        guard others > 0 else { return 0 }
        guard others > maxDots else { return extraOffset + firstOffset + pitch * CGFloat(others - 1) + dotSize / 2 }
        let hidden = others - (maxDots - 1)
        return extraOffset + overflowCentre(count: hidden) + overflowWidth(count: hidden) / 2
    }

    var body: some View {
        let motion = ThemeStore.shared.resolved.motion
        let palette = ThemeStore.shared.resolved.palette
        // Reduce Motion fades in place; Still appears at once; otherwise the dots spring out one after another.
        let slides = !reduceMotion && motion != .still
        ZStack {
            ForEach(Array(Self.orderedIndices(moods).enumerated()), id: \.offset) { index, source in
                let mood = moods[source]
                dot(mood, palette: palette)
                    .frame(width: Self.dotSize, height: Self.dotSize)
                    .overlay(alignment: .topTrailing) {
                        if unseen.indices.contains(source), let finish = unseen[source] {
                            UnseenMark(finish: finish, color: finish == .failed ? palette.bandFault : palette.bandInkSecondary, size: 4)
                                .offset(x: 3, y: -3)
                        }
                    }
                    .offset(x: slid(extraOffset + Self.firstOffset + Self.pitch * CGFloat(index), slides: slides))
                    .opacity(isShown ? 1 : 0)
                    .animation(animation(slides: slides, index: index, motion: motion), value: isShown)
            }
            if moods.count > Self.maxDots {
                let hidden = moods.count - (Self.maxDots - 1)
                Text(verbatim: "+\(hidden)")
                    .panelFont(size: Self.overflowSize, weight: .semibold) { $0.monospacedDigit() }
                    .foregroundStyle(palette.bandInkSecondary)
                    .fixedSize()
                    .offset(x: slid(extraOffset + Self.overflowCentre(count: hidden), slides: slides))
                    .opacity(isShown ? 1 : 0)
                    .animation(animation(slides: slides, index: Self.maxDots - 1, motion: motion), value: isShown)
            }
        }
        .accessibilityHidden(true)
    }

    private func slid(_ distance: CGFloat, slides: Bool) -> CGFloat {
        direction * distance * (slides && !isShown ? 0 : 1)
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
