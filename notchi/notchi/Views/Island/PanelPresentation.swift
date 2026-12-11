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

/// Size of the compact island player.
nonisolated enum IslandPlayerLayout {
    static let width: CGFloat = 360
    /// Height below the notch row; the whole island is the notch's height plus this.
    static let bodyHeight: CGFloat = 74

    static func size(notchHeight: CGFloat, scale: CGFloat) -> CGSize {
        CGSize(width: width * scale, height: notchHeight + bodyHeight * scale)
    }
}
