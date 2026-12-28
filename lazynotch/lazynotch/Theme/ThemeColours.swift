import AppKit
import SwiftUI

/// The palette roles a user can recolour. The black band (`bandBlack`) is deliberately not one of them.
enum ThemeColourRole: String, CaseIterable, Sendable {
    case alive, needsYou, resting, asleep, failed
    case ground, well
    case textPrimary, textSecondary, textDim
    case promptBubble

    var title: String {
        switch self {
        case .alive: String(localized: "Alive (working)")
        case .needsYou: String(localized: "Needs you")
        case .resting: String(localized: "Resting")
        case .asleep: String(localized: "Asleep")
        case .failed: String(localized: "Failed or error")
        case .ground: String(localized: "Background")
        case .well: String(localized: "Well and selection")
        case .textPrimary: String(localized: "Primary text")
        case .textSecondary: String(localized: "Secondary text")
        case .textDim: String(localized: "Dim text")
        case .promptBubble: String(localized: "Prompt bubble")
        }
    }

    /// The roles Customize offers. Needs you is amber in every pack, so it has no row and a stored pick is ignored.
    /// Prompt bubble has no row either: the user's messages take each pack's own contrast-checked bubble.
    static let editable: [ThemeColourRole] = allCases.filter { $0 != .needsYou && $0 != .promptBubble }

    /// How a clash message names the role, so "Alive (working)" reads as "Busy" beside "Failed".
    var shortName: String {
        switch self {
        case .alive: String(localized: "Busy")
        case .failed: String(localized: "Failed")
        case .needsYou: String(localized: "Needs you")
        case .resting: String(localized: "Resting")
        case .asleep: String(localized: "Asleep")
        default: title
        }
    }

    var isText: Bool { self == .textPrimary || self == .textSecondary || self == .textDim }
    /// Roles drawn on the black band, so they must stay readable on #000000.
    var isOnBand: Bool { [.alive, .needsYou, .resting, .asleep, .failed, .textPrimary, .textSecondary].contains(self) }
    /// Roles with a hue that carries meaning.
    var isStatus: Bool { [.alive, .needsYou, .resting, .asleep, .failed].contains(self) }

    func color(in palette: ThemePalette) -> Color {
        switch self {
        case .alive: palette.aliveFill
        case .needsYou: palette.needsYouFill
        case .resting: palette.inkDim
        case .asleep: palette.slateDeep
        case .failed: palette.fault
        case .ground: palette.ground
        case .well: palette.well
        case .textPrimary: palette.inkPrimary
        case .textSecondary: palette.inkSecondary
        case .textDim: palette.inkDimText
        case .promptBubble: palette.promptBubbleFill
        }
    }
}

enum ThemeColourWarning: Equatable {
    case lowContrast
    case hueClash(ThemeColourRole)
    case bandHidden
    /// A status pick within `hueClashDegrees` of amber. It is refused rather than warned about.
    case reservedForNeedsYou
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    var hexString: String {
        let c = ThemePalette.sRGBComponents(of: self)
        func byte(_ x: Double) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(c.r), byte(c.g), byte(c.b))
    }
}

extension ThemePalette {
    /// Ground and well picks, plus the scheme the picked ground calls for: a light ground on a dark pack (or the
    /// reverse) flips light-mode ink darkening and the system controls with it.
    @discardableResult
    mutating func applyGroundOverrides(_ colours: [String: String]?, colorScheme: ColorScheme?) -> ColorScheme? {
        guard let colours else { return colorScheme }
        var scheme = colorScheme
        if let c = colours[ThemeColourRole.ground.rawValue].flatMap({ Color(hex: $0) }) {
            ground = c; panelTop = c; panelMid = c; panelBottom = c; onAccent = c
            let isLight = Self.contrastRatio(c, .black) > Self.contrastRatio(c, .white)
            scheme = isLight ? .light : (colorScheme == .light ? .dark : colorScheme)
        }
        if let c = colours[ThemeColourRole.well.rawValue].flatMap({ Color(hex: $0) }) { well = c }
        return scheme
    }

    /// Applies user colour picks on top of the pack. The band stays `bandBlack`; derived ink and band variants follow,
    /// and a pick that would leave the band unreadable keeps the pack's own band colour. Returns the effective scheme.
    @discardableResult
    mutating func applyColourOverrides(_ colours: [String: String]?, colorScheme: ColorScheme?) -> ColorScheme? {
        guard let colours else { return colorScheme }
        func pick(_ role: ThemeColourRole) -> Color? { colours[role.rawValue].flatMap { Color(hex: $0) } }
        let scheme = applyGroundOverrides(colours, colorScheme: colorScheme)
        let isLight = scheme == .light
        /// Ink = fill on dark grounds; on light grounds darken to reach 4.5:1 on the ground and the well.
        func ink(_ c: Color) -> Color { isLight ? Self.darkened(c, againstAll: [ground, well], targetContrast: 4.5) : c }
        /// Amber belongs to Needs you, so a status pick that close to it is refused.
        func status(_ role: ThemeColourRole) -> Color? {
            pick(role).flatMap { Self.isReservedForNeedsYou($0, needsYou: needsYouFill) ? nil : $0 }
        }

        if let c = status(.alive) { aliveFill = c; aliveInk = ink(c); bandAlive = c }
        if let c = status(.failed) { fault = ink(c); bandFault = c }
        if let c = status(.resting) { inkDim = c; bandSlate = c }
        if let c = status(.asleep) { slateDeep = c; bandSlateDeep = c }
        // The band is always #000000, so a text pick that is dim on black keeps the pack's light band ink.
        if let c = pick(.textPrimary) {
            inkPrimary = c
            if Self.contrastRatio(c, bandBlack) >= Self.minimumTextContrast { bandInk = c }
        }
        if let c = pick(.textSecondary) {
            inkSecondary = c
            if Self.contrastRatio(c, bandBlack) >= Self.minimumTextContrast { bandInkSecondary = c }
        }
        if let c = pick(.textDim) { inkDimText = c }
        // Header icons sit at 70% ink on the band well, so the pick only reaches the band while they stay 3:1 on it.
        if let c = pick(.well), Self.contrastRatio(Self.mix(c, bandInk, 0.7), c) >= Self.minimumShapeContrast { bandWell = c }
        if let c = pick(.promptBubble) {
            promptBubbleFill = c
            let white = Color.white, black = Color.black
            promptBubbleInk = Self.contrastRatio(white, c) >= Self.contrastRatio(black, c) ? white : black
        }
        return scheme
    }

    // MARK: - Guardrails

    static let minimumTextContrast = 4.5
    static let minimumShapeContrast = 3.0
    static let hueClashDegrees = 25.0
    /// Two status colours closer than this in contrast also read as one.
    static let statusClashContrast = 1.5

    static func isLowContrast(_ fg: Color, on backgrounds: [Color], minimum: Double = minimumTextContrast) -> Bool {
        backgrounds.contains { contrastRatio(fg, $0) < minimum }
    }

    /// Circular hue distance in degrees, or nil when either colour is too grey to have a meaningful hue.
    static func hueDistance(_ a: Color, _ b: Color) -> Double? {
        func hs(_ c: Color) -> (h: Double, s: Double) {
            let n = NSColor(c).usingColorSpace(.sRGB) ?? NSColor(c)
            return (Double(n.hueComponent) * 360, Double(n.saturationComponent))
        }
        let x = hs(a), y = hs(b)
        guard x.s >= 0.15, y.s >= 0.15 else { return nil }
        let d = abs(x.h - y.h)
        return min(d, 360 - d)
    }

    static func huesClash(_ a: Color, _ b: Color) -> Bool {
        (hueDistance(a, b) ?? 360) < hueClashDegrees
    }

    static func isReservedForNeedsYou(_ colour: Color, needsYou: Color) -> Bool { huesClash(colour, needsYou) }

    /// Whether a hex is a status pick the guard refuses for `role` in `pack`.
    static func isReserved(hex: String, for role: ThemeColourRole, in pack: ThemePack) -> Bool {
        guard role.isStatus, role != .needsYou, let colour = Color(hex: hex) else { return false }
        return isReservedForNeedsYou(colour, needsYou: pack.palette.needsYouFill)
    }

    /// Warnings for the roles the user has actually picked, measured on the palette the picks and Accent produce.
    static func warnings(overrides: ThemeOverrides, pack: ThemePack) -> [ThemeColourRole: [ThemeColourWarning]] {
        let chosen = Set(ThemeColourRole.editable.filter { overrides.colours?[$0.rawValue] != nil })
        guard !chosen.isEmpty else { return [:] }
        // Cards lift a weak ink until it reads; the warning is about the pick itself.
        var asPicked = overrides
        asPicked.layout = .standard
        let p = ResolvedTheme.resolve(pack: pack, overrides: asPicked).palette
        var out: [ThemeColourRole: [ThemeColourWarning]] = [:]
        for role in chosen {
            var list: [ThemeColourWarning] = []
            if role.isText, isLowContrast(role.color(in: p), on: [p.ground, p.well]) { list.append(.lowContrast) }
            if role == .alive, isLowContrast(p.aliveInk, on: [p.ground, p.well]) { list.append(.lowContrast) }
            if role == .failed, isLowContrast(p.fault, on: [p.ground, p.well]) { list.append(.lowContrast) }
            if role == .promptBubble, isLowContrast(p.promptBubbleInk, on: [p.promptBubbleFill]) { list.append(.lowContrast) }
            if role == .ground || role == .well {
                let inks = [ThemeColourRole.textPrimary, .textSecondary, .textDim].map { $0.color(in: p) }
                let bg = role.color(in: p)
                if inks.contains(where: { isLowContrast($0, on: [bg]) }) { list.append(.lowContrast) }
            }
            if role.isOnBand, !role.isText,
               isLowContrast(role.color(in: p), on: [p.bandBlack], minimum: minimumShapeContrast) {
                list.append(.bandHidden)
            }
            if !list.isEmpty { out[role] = list }
        }
        // Busy, Failed and Resting must stay three different things.
        let pairs: [(ThemeColourRole, ThemeColourRole)] = [(.alive, .failed), (.alive, .resting)]
        for (a, b) in pairs where chosen.contains(a) || chosen.contains(b) {
            let x = a.color(in: p), y = b.color(in: p)
            guard huesClash(x, y) || contrastRatio(x, y) < statusClashContrast else { continue }
            if chosen.contains(a) { out[a, default: []].append(.hueClash(b)) }
            if chosen.contains(b) { out[b, default: []].append(.hueClash(a)) }
        }
        // The bubble is not a status role, but amber's meaning has to stay unique there too.
        if chosen.contains(.promptBubble), huesClash(p.needsYouFill, p.promptBubbleFill) {
            out[.promptBubble, default: []].append(.hueClash(.needsYou))
        }
        return out
    }
}
