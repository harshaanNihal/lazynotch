import Foundation

/// What the panel window shows: the closed notch, the compact island player, or the full panel.
nonisolated enum PanelPresentation: Equatable {
    case closed, island, full

    /// What a direct click on the closed notch opens: the island player while music shows, the full panel otherwise
    /// (Focus, needs-you and the slots keep today's behaviour). Hover, the shortcut and automatic opens never come here.
    static func forClick(mode: ClosedNotchMode) -> PanelPresentation {
        mode == .music ? .island : .full
    }

    /// An agent that needs you collapses the island so the needs-you ears show; the full panel is left alone.
    func afterNeedsYou(_ needsYou: Bool) -> PanelPresentation {
        self == .island && needsYou ? .closed : self
    }
}

/// Size and time text for the compact island player.
nonisolated enum IslandPlayerLayout {
    static let width: CGFloat = 360
    /// Height below the notch row; the whole island is the notch's height plus this.
    static let bodyHeight: CGFloat = 74

    static func size(notchHeight: CGFloat, scale: CGFloat) -> CGSize {
        CGSize(width: width * scale, height: notchHeight + bodyHeight * scale)
    }

    /// "1:05", or "1:02:03" past an hour; "--:--" when unknown.
    static func clock(_ seconds: TimeInterval?) -> String {
        guard let seconds, seconds.isFinite else { return "--:--" }
        let total = Int(max(0, seconds))
        let (h, m, s) = (total / 3600, total % 3600 / 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// "-2:30" left in the track; "--:--" when the length is unknown.
    static func remaining(elapsed: TimeInterval?, duration: TimeInterval?) -> String {
        guard let elapsed, let duration, duration > 0 else { return "--:--" }
        return "-" + clock(max(0, duration - elapsed))
    }
}
