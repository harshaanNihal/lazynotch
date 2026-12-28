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

    /// One breath of the mood glow, `wave` in -1...1 between `lo` and `hi`. Bright lifts both ends but caps the top
    /// at 1, so it keeps breathing where a plain 1.4x multiplier would clip flat for half of every cycle.
    func opacity(lo: Double, hi: Double, wave: Double) -> Double {
        let low = min(1, lo * strength)
        let high = min(1, hi * strength)
        return low + (high - low) * (wave + 1) / 2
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

struct ThemeFraming: Equatable, Sendable {
    /// Card and framed-well stroke width (0 keeps the default borderless chrome).
    var strokeWidth: CGFloat = 0
    /// Opacity applied to `inkDim` (or `inkPrimary` when `usesPrimaryStroke` is true) when unselected.
    var strokeOpacity: Double = 0
    var usesPrimaryStroke: Bool = false
    /// Hard flat offset shadow drawn in `inkPrimary` with zero blur (0 disables the shadow).
    var shadowOffset: CGFloat = 0

    static let none = ThemeFraming()
}

struct ThemeTypography: Equatable, Sendable {
    let design: Font.Design
    let customFamily: String?
    /// A face with tabular figures for times, counts and costs, when `customFamily` has none (Chakra Petch).
    var dataFamily: String? = nil
    /// Lab and Neo Mirai set page headlines in the pack's own face; every other pack keeps New York.
    var headlineFollowsPack = false

    func font(size: CGFloat, weight: Font.Weight = .regular, design overrideDesign: Font.Design? = nil, tabular: Bool = false) -> Font {
        if overrideDesign == nil, let customFamily {
            if tabular, let dataFamily { return .custom(dataFamily, size: size).weight(weight).monospacedDigit() }
            return .custom(customFamily, size: size).weight(weight)
        }
        return .system(size: size, weight: weight, design: overrideDesign ?? design)
    }

    /// `text` split into runs by face: tokens with a digit are data (the pack's data face, when it has one),
    /// words stay in the pack's face. Without a data face the whole text is one word run.
    func textRuns(_ text: String) -> [(text: String, isData: Bool)] {
        guard dataFamily != nil else { return [(text, false)] }
        var runs: [(text: String, isData: Bool)] = []
        let tokens = text.split(separator: " ", omittingEmptySubsequences: false)
        for (i, token) in tokens.enumerated() {
            let piece = String(token) + (i < tokens.count - 1 ? " " : "")
            let isData = token.contains { $0.isNumber }
            if let last = runs.last, last.isData == isData {
                runs[runs.count - 1].text += piece
            } else {
                runs.append((piece, isData))
            }
        }
        return runs
    }

    /// The width `text` takes drawn through `PanelDataText`, run by run in the face each is drawn in.
    func measuredWidth(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> CGFloat {
        textRuns(text).reduce(0) { total, run in
            let font = nsFont(size: size, weight: weight, family: run.isData ? dataFamily : nil)
            return total + (run.text as NSString).size(withAttributes: [.font: font]).width
        }
    }

    func nsFont(size: CGFloat, weight: NSFont.Weight = .regular, design overrideDesign: Font.Design? = nil, family: String? = nil) -> NSFont {
        if let family, let custom = NSFont(name: family, size: size) {
            if weight != .regular {
                let descriptor = custom.fontDescriptor.addingAttributes([.traits: [NSFontDescriptor.TraitKey.weight: weight]])
                if let weighted = NSFont(descriptor: descriptor, size: size) { return weighted }
            }
            return custom
        }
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
        case .glacier: Color(red: 143.0 / 255.0, green: 190.0 / 255.0, blue: 255.0 / 255.0) // #8fbeff, 26° clear of Antigravity teal
        case .lilac: Color(red: 216.0 / 255.0, green: 184.0 / 255.0, blue: 255.0 / 255.0)   // #d8b8ff
        case .orchid: Color(red: 245.0 / 255.0, green: 176.0 / 255.0, blue: 236.0 / 255.0)  // #f5b0ec
        }
    }

    func resolved(for colorScheme: ColorScheme?, on grounds: [Color]) -> (fill: Color, ink: Color) {
        switch colorScheme {
        case .light:
            // Daylight keeps bright fills (contrasted via avatarRing) and darkens ink to >= 4.6:1 on the ground and the well.
            return (fill, ThemePalette.darkened(fill, againstAll: grounds, targetContrast: 4.6))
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
    var glow: GlowStyle?
    /// Only the moment layout has looks; nil is Soft.
    var look: PanelLook?
    var layout: PanelLayout?
    var material: CardMaterial?
    var backdrop: ThemeBackdrop?
    /// Colour-role overrides: `ThemeColourRole.rawValue` to `#rrggbb`. nil (not empty) when none, so old stored data still decodes.
    var colours: [String: String]?

    /// The Accent as a settable slot. Accent and an Alive colour pick write the same palette slot, so choosing one drops the other.
    var accentPick: AccentChoice? {
        get { accent }
        set {
            accent = newValue
            setColour(.alive, nil)
        }
    }

    /// Writes or clears one colour pick; a new Alive pick drops the Accent.
    mutating func setColour(_ role: ThemeColourRole, _ hex: String?) {
        var picks = colours ?? [:]
        picks[role.rawValue] = hex
        colours = picks.isEmpty ? nil : picks
        if role == .alive, hex != nil { accent = nil }
    }

    /// True while an Alive colour pick, not the Accent, owns the alive slot.
    var hasCustomAlive: Bool { colours?[ThemeColourRole.alive.rawValue] != nil }

    /// Drops every value that equals what the pack already does, so "Default" and the pack's own option are one state.
    func normalized(for pack: ThemePack) -> ThemeOverrides {
        var o = self
        if pack.creatureLabel == nil, o.avatar == pack.avatar { o.avatar = nil }
        if o.accent == pack.accentChoice { o.accent = nil }
        if o.corners == pack.corners { o.corners = nil }
        if o.motion == pack.motion { o.motion = nil }
        if o.glow == pack.glow { o.glow = nil }
        if o.layout == pack.layout { o.layout = nil }
        if o.material == pack.material { o.material = nil }
        if o.backdrop == .own(pack) { o.backdrop = nil }
        if o.look == .soft || (o.layout ?? pack.layout) != .moment { o.look = nil }
        if let design = o.fontDesign, pack.typography.customFamily == nil, design.fontDesign == pack.typography.design { o.fontDesign = nil }
        return o
    }

    var isEmpty: Bool {
        avatar == nil
            && accent == nil
            && fontDesign == nil
            && corners == nil
            && motion == nil
            && glow == nil
            && look == nil
            && layout == nil
            && material == nil
            && backdrop == nil
            && (colours?.isEmpty ?? true)
    }
}

/// Built-in signature moments a pack turns on. Shared views read these; nothing switches on a pack id.
struct ThemeMoments: OptionSet, Sendable {
    let rawValue: Int
    /// The panel opens dark and uncovers the glows, needs-you first. Any pack may use it.
    static let glowReveal = ThemeMoments(rawValue: 1 << 0)
    /// Closed notch: a new needs-you leaks amber under the band (Night only).
    static let needsYouLeak = ThemeMoments(rawValue: 1 << 1)
    /// Flock strip: amber arcs spread once under a new needs-you (Fern only).
    static let rakedArcs = ThemeMoments(rawValue: 1 << 2)
    /// Flock strip: a needs-you creature leaves a soft shadow on the baseline (Daylight only).
    static let liftShadow = ThemeMoments(rawValue: 1 << 3)
    /// Feed rows hang on one spine with ring markers (Neo Mirai only).
    static let feedRail = ThemeMoments(rawValue: 1 << 4)
}
