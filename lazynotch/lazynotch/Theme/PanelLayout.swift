import Foundation

/// How the open panel is arranged. Classic is one column without cards; the other two put every page on cards and differ in
/// their Fleet page. A theme brings one, and Theme › Mix your own can swap it. How wide it is is `PanelSize`.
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
        case .focusCard: String(localized: "Focus card", comment: "A panel window with one agent on a card.")
        case .moment: String(localized: "Moments", comment: "A panel window with one moment at a time beside the limits.")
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
        case .standard: String(localized: "One column, no cards")
        case .focusCard: String(localized: "One agent on a card")
        case .moment: String(localized: "The latest moment and your limits")
        }
    }

    var usesCards: Bool { self != .standard }

    /// The size the layout has until the user picks one.
    var ownSize: PanelSize {
        switch self {
        case .standard: .normal
        case .focusCard: .expanded
        case .moment: .large
        }
    }
}

/// How wide the open panel is. One choice for every theme; none is the layout's own.
nonisolated enum PanelSize: String, Codable, CaseIterable, Equatable, Sendable {
    case normal, expanded, large

    var label: String {
        switch self {
        case .normal: String(localized: "Normal", comment: "A panel size: the narrowest.")
        case .expanded: String(localized: "panelSize.expanded", defaultValue: "Expanded", comment: "A panel size: wide enough for two cards side by side.")
        case .large: String(localized: "Large", comment: "A panel size: the widest.")
        }
    }

    /// The content's width before scaling.
    var width: CGFloat {
        switch self {
        case .normal: PanelBox.standard.width
        case .expanded: 580
        case .large: 780
        }
    }

    /// The narrow second card or column; nil where cards stack.
    var sideWidth: CGFloat? {
        switch self {
        case .normal: nil
        case .expanded: 172
        case .large: 220
        }
    }

    /// The next size down or up, nil at the ends.
    func stepped(_ by: Int) -> PanelSize? {
        let all = Self.allCases
        let index = all.firstIndex(of: self)! + by
        return all.indices.contains(index) ? all[index] : nil
    }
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

    /// The classic layout's box, and the tallest any page may be: the docked window is cut to it.
    static let standard = PanelBox(
        width: 450 - 48, // expandedPanelSize less its content inset
        height: 450 - 24 // and less its vertical inset
    )

    /// A page of cards as tall as its content, up to the standard box.
    static func home(width: CGFloat, notchHeight: CGFloat, contentHeight: CGFloat) -> PanelBox {
        PanelBox(width: width, height: min(standard.height, notchHeight + contentHeight))
    }
}
