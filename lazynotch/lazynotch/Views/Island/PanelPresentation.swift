import Foundation

/// What the panel window shows: the closed notch, an alert card, the compact island player, or the full panel.
nonisolated enum PanelPresentation: Equatable {
    case closed, card, island, full

    /// What a direct click, or resting the pointer with Expand on hover on, opens: the island player while music shows,
    /// the full panel otherwise (Focus, needs-you and the slots keep today's behaviour). The shortcut and automatic opens never come here.
    static func forClick(mode: ClosedNotchMode) -> PanelPresentation {
        mode == .music ? .island : .full
    }

    /// An agent that needs you collapses the island so the needs-you ears show; the full panel is left alone.
    func afterNeedsYou(_ needsYou: Bool) -> PanelPresentation {
        self == .island && needsYou ? .closed : self
    }
}

/// Size of the compact island player.
nonisolated enum IslandPlayerLayout {
    static let width: CGFloat = 360
    /// Height below the notch row; the whole island is the notch's height plus this.
    static let bodyHeight: CGFloat = 96
    static let artSize: CGFloat = 48
    /// How far the art rises into the notch row. The title starts 2 pt below the notch whatever its height.
    static let artReach: CGFloat = 14

    static func size(notchHeight: CGFloat, scale: CGFloat) -> CGSize {
        CGSize(width: width * scale, height: notchHeight + bodyHeight * scale)
    }
}

/// Size of the alert card that drops under the closed notch.
nonisolated enum AlertCardLayout {
    static let width: CGFloat = 440
    /// Height below the notch row.
    static let bodyHeight: CGFloat = 86

    static func size(notchHeight: CGFloat, scale: CGFloat) -> CGSize {
        CGSize(width: width * scale, height: notchHeight + bodyHeight * scale)
    }
}
