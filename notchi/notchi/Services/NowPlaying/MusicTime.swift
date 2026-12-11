import Foundation

/// The one time format for every Now Playing surface (Music tab, Fleet strip, island), so a remaining time never differs by a second.
/// Both positions are floored to whole seconds before subtracting.
nonisolated enum MusicTime {
    static let unknown = "--:--"

    /// "1:05", or "1:02:03" past an hour; "--:--" when unknown.
    static func clock(_ seconds: TimeInterval?) -> String {
        guard let seconds, seconds.isFinite else { return unknown }
        return format(Int(max(0, seconds.rounded(.down))))
    }

    /// "-2:30" left in the track; "--:--" when the length or position is unknown.
    static func remaining(elapsed: TimeInterval?, duration: TimeInterval?) -> String {
        guard let elapsed, let duration, elapsed.isFinite, duration.isFinite, duration > 0 else { return unknown }
        let total = Int(duration.rounded(.down))
        let position = min(total, max(0, Int(elapsed.rounded(.down))))
        return "-" + format(total - position)
    }

    /// "1:11 of 3:42" (localised), or just the position when the length is unknown.
    static func accessibilityValue(elapsed: TimeInterval?, duration: TimeInterval?) -> String {
        let elapsedText = clock(elapsed)
        guard let duration, duration > 0 else { return elapsedText }
        return String(localized: "\(elapsedText) of \(clock(duration))")
    }

    private static func format(_ total: Int) -> String {
        let (h, m, s) = (total / 3600, total % 3600 / 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
