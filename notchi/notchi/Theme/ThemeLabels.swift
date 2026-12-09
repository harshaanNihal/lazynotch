import SwiftUI

/// Display names for the theme choices.
extension AvatarStyle {
    var label: String {
        switch self {
        case .glow: String(localized: "Glow")
        case .orb: String(localized: "Orb")
        case .monogram: String(localized: "Monogram")
        case .dot: String(localized: "Dot")
        case .sunDisc: String(localized: "Sun disc")
        }
    }
}
extension ThemeFontDesign {
    var label: String {
        switch self {
        case .rounded: String(localized: "Rounded")
        case .system: String(localized: "System")
        case .serif: String(localized: "Serif")
        case .monospaced: String(localized: "Mono")
        }
    }
}
extension CornerStyle {
    var label: String {
        switch self {
        case .round: String(localized: "Round")
        case .soft: String(localized: "Soft")
        case .square: String(localized: "Square")
        }
    }
}
extension MotionStyle {
    var label: String {
        switch self {
        case .lively: String(localized: "Lively")
        case .calm: String(localized: "Calm")
        case .still: String(localized: "Still")
        }
    }
}
extension GlowStyle {
    var label: String {
        switch self {
        case .off: String(localized: "Off")
        case .soft: String(localized: "Soft")
        case .bright: String(localized: "Bright")
        }
    }
}
extension AccentChoice {
    var label: String {
        switch self {
        case .lime: String(localized: "Lime")
        case .mint: String(localized: "Mint")
        case .glacier: String(localized: "Glacier")
        case .lilac: String(localized: "Lilac")
        case .orchid: String(localized: "Orchid")
        }
    }
}

extension ThemePack {
    /// The font choice this pack's typography corresponds to, for the "Default (...)" hint.
    var fontLabel: String {
        if let family = typography.customFamily { return family }
        return ThemeFontDesign.allCases.first { $0.fontDesign == typography.design }?.label ?? String(localized: "System")
    }
}
