import AppKit
import SwiftUI

enum AvatarStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case glow
    case orb
    case monogram
    case dot
    case sunDisc
}

enum CornerStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case round
    case soft
    case square

    func radius(_ base: CGFloat) -> CGFloat {
        switch self {
        case .round: base
        case .soft: base * 0.75
        case .square: min(base, 2)
        }
    }
}

enum MotionStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case lively
    case calm
    case still
}

enum VoiceStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case friendly
    case plain
}

enum GlowStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case off
    case soft
    case bright

    /// How much of the mood glow shows.
    var strength: Double {
        switch self {
        case .off: 0
        case .soft: 1
        case .bright: 1.4
        }
    }
}

enum ThemeFontDesign: String, Codable, CaseIterable, Equatable, Sendable {
    case rounded
    case system
    case serif
    case monospaced

    var fontDesign: Font.Design {
        switch self {
        case .rounded: .rounded
        case .system: .default
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }
}

struct ThemeTypography: Equatable, Sendable {
    let design: Font.Design
    let customFamily: String?

    func font(size: CGFloat, weight: Font.Weight = .regular, design overrideDesign: Font.Design? = nil) -> Font {
        if overrideDesign == nil, let customFamily {
            return .custom(customFamily, size: size).weight(weight)
        }
        return .system(size: size, weight: weight, design: overrideDesign ?? design)
    }

    func nsFont(size: CGFloat, weight: NSFont.Weight = .regular, design overrideDesign: Font.Design? = nil) -> NSFont {
        if overrideDesign == nil, let customFamily, let custom = NSFont(name: customFamily, size: size) {
            if weight != .regular {
                let descriptor = custom.fontDescriptor.addingAttributes([.traits: [NSFontDescriptor.TraitKey.weight: weight]])
                if let weighted = NSFont(descriptor: descriptor, size: size) { return weighted }
            }
            return custom
        }
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let nsDesign: NSFontDescriptor.SystemDesign = switch overrideDesign ?? design {
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        default: .default
        }
        if let descriptor = base.fontDescriptor.withDesign(nsDesign),
           let designed = NSFont(descriptor: descriptor, size: size) {
            return designed
        }
        return base
    }
}

enum AccentChoice: String, Codable, CaseIterable, Equatable, Sendable {
    case lime
    case mint
    case glacier
    case lilac
    case orchid

    var fill: Color {
        switch self {
        case .lime: Color(red: 0.914, green: 0.969, blue: 0.631)    // #e9f7a1
        case .mint: Color(red: 157.0 / 255.0, green: 242.0 / 255.0, blue: 198.0 / 255.0)    // #9df2c6
        case .glacier: Color(red: 143.0 / 255.0, green: 230.0 / 255.0, blue: 245.0 / 255.0) // #8fe6f5
        case .lilac: Color(red: 216.0 / 255.0, green: 184.0 / 255.0, blue: 255.0 / 255.0)   // #d8b8ff
        case .orchid: Color(red: 245.0 / 255.0, green: 176.0 / 255.0, blue: 236.0 / 255.0)  // #f5b0ec
        }
    }

    func resolved(for colorScheme: ColorScheme?, on ground: Color) -> (fill: Color, ink: Color) {
        switch colorScheme {
        case .light:
            // Daylight keeps bright fills (contrasted via avatarRing) and darkens ink to >= 4.6:1.
            return (fill, ThemePalette.darkened(fill, against: ground, targetContrast: 4.6))
        case .dark, .none:
            return (fill, fill)
        @unknown default:
            return (fill, fill)
        }
    }
}

struct ThemeOverrides: Codable, Equatable, Sendable {
    var avatar: AvatarStyle?
    var accent: AccentChoice?
    var fontDesign: ThemeFontDesign?
    var corners: CornerStyle?
    var motion: MotionStyle?
    var voice: VoiceStyle?
    var glow: GlowStyle?
    /// Colour-role overrides: `ThemeColourRole.rawValue` to `#rrggbb`. nil (not empty) when none, so old stored data still decodes.
    var colours: [String: String]?

    var isEmpty: Bool {
        avatar == nil
            && accent == nil
            && fontDesign == nil
            && corners == nil
            && motion == nil
            && voice == nil
            && glow == nil
            && (colours?.isEmpty ?? true)
    }
}
