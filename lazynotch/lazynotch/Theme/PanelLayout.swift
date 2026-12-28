import Foundation

/// How a pack lays out the open panel's Fleet home. Every other page keeps the standard box, in the pack's colours.
/// A theme brings one, and Theme › Mix your own can swap it.
nonisolated enum PanelLayout: String, Codable, CaseIterable, Equatable, Sendable {
    /// Headline, flock strip and session list (`ExpandedPanelView`).
    case standard
    /// One agent in focus on a card, the others as chips beside it (`FocusCardHome`).
    case focusCard
    /// One moment at a time beside a limits card (`MomentHome`).
    case moment

    var label: String {
        switch self {
        case .standard: String(localized: "Classic", comment: "The panel's usual window.")
        case .focusCard: String(localized: "Focus card", comment: "A wider panel window with one agent on a card.")
        case .moment: String(localized: "Moments", comment: "The widest panel window: one moment at a time beside the limits.")
        }
    }

    /// The line under a preset's name.
    var windowName: String {
        switch self {
        case .standard: String(localized: "Classic window")
        case .focusCard: String(localized: "Focus card window")
        case .moment: String(localized: "Moments window")
        }
    }

    var hint: String {
        switch self {
        case .standard: String(localized: "Every agent in a list")
        case .focusCard: String(localized: "Wider, one agent on a card")
        case .moment: String(localized: "Widest, with your limits")
        }
    }

    /// The home's content width before scaling; nil keeps the standard box.
    func homeWidth(_ look: PanelLook) -> CGFloat? {
        switch self {
        case .standard: nil
        case .focusCard: 580
        case .moment: look == .dense ? 700 : 780
        }
    }

    /// Packs with their own layout drop alert cards unless the user switched them off.
    var dropsAlertCards: Bool { self != .standard }
}

/// How tightly the moment layout is cut: the Customize "Look" row.
nonisolated enum PanelLook: String, Codable, CaseIterable, Equatable, Sendable {
    case soft, compact, dense

    var label: String {
        switch self {
        case .soft: String(localized: "Soft", comment: "A look of the Clawdius theme: large round corners.")
        case .compact: String(localized: "Compact", comment: "A look of the Clawdius theme: smaller corners.")
        case .dense: String(localized: "Dense", comment: "A look of the Clawdius theme: small corners and tight spacing.")
        }
    }

    /// Compact and Dense cut the large corners down; small ones stay.
    func radius(_ base: CGFloat) -> CGFloat {
        guard self != .soft else { return base }
        return base >= 16 ? 12 : base >= 10 ? 9 : base
    }

    /// Dense takes padding and gaps down to 70%, never text or icons.
    func space(_ base: CGFloat) -> CGFloat { self == .dense ? max(1, (base * 0.7).rounded()) : base }
}

/// The open panel's box before scaling: the content's width, and the height from the notch's top edge to the last row.
nonisolated struct PanelBox: Equatable, Sendable {
    var width: CGFloat
    var height: CGFloat

    /// The box every page but a pack's own home uses, and the tallest any page may be: the docked window is cut to it.
    static let standard = PanelBox(
        width: 450 - 48, // expandedPanelSize less its content inset
        height: 450 - 24 // and less its vertical inset
    )

    /// A home as tall as its content, up to the standard box.
    static func home(width: CGFloat, notchHeight: CGFloat, contentHeight: CGFloat) -> PanelBox {
        PanelBox(width: width, height: min(standard.height, notchHeight + contentHeight))
    }
}
