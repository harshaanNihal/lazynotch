import SwiftUI

/// The small "new" mark on a creature whose turn finished while you were elsewhere: the feed's own tick, or its cross for a
/// failed turn, at 4pt. Static (no pulse), so Reduce Motion needs nothing. Colours come from the caller: the roll call
/// and ears pass the band's Mist Ink and fault red, the flock the feed's own tick and failure ink.
struct UnseenMark: View {
    let finish: UnseenFinish
    let color: Color
    var size: CGFloat = 4

    var body: some View {
        Group {
            switch finish {
            case .finished: TickShape().stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            case .failed: CrossShape().stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Spoken after the creature's mood: "finished, not seen" is what the mark says.
    static func accessibilityLabel(_ finish: UnseenFinish) -> String {
        switch finish {
        case .finished: String(localized: "finished, not seen yet")
        case .failed: String(localized: "failed, not seen yet")
        }
    }
}
