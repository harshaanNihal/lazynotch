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
    /// Applies user colour picks on top of the pack. The band stays `bandBlack`; derived ink and band variants follow.
    mutating func applyColourOverrides(_ colours: [String: String]?, colorScheme: ColorScheme?) {
        guard let colours else { return }
        func pick(_ role: ThemeColourRole) -> Color? { colours[role.rawValue].flatMap { Color(hex: $0) } }
        let isLight = colorScheme == .light

        if let c = pick(.ground) {
            ground = c; panelTop = c; panelMid = c; panelBottom = c; onAccent = c
        }
        if let c = pick(.well) { well = c; bandWell = c }
        /// Ink = fill on dark grounds; on light grounds darken to reach 4.5:1.
        func ink(_ c: Color) -> Color { isLight ? Self.darkened(c, against: ground, targetContrast: 4.5) : c }

        if let c = pick(.alive) { aliveFill = c; aliveInk = ink(c); bandAlive = c }
        if let c = pick(.needsYou) { needsYouFill = c; needsYouInk = ink(c); bandNeedsYou = c }
        if let c = pick(.failed) { fault = ink(c); bandFault = c }
        if let c = pick(.resting) { inkDim = c; bandSlate = c }
        if let c = pick(.asleep) { slateDeep = c; bandSlateDeep = c }
        if let c = pick(.textPrimary) { inkPrimary = c; bandInk = c }
        if let c = pick(.textSecondary) { inkSecondary = c; bandInkSecondary = c }
        if let c = pick(.textDim) { inkDimText = c }
        if let c = pick(.promptBubble) {
            promptBubbleFill = c
            let white = Color.white, black = Color.black
            promptBubbleInk = Self.contrastRatio(white, c) >= Self.contrastRatio(black, c) ? white : black
            bubbleLink = promptBubbleInk
        }
    }

    // MARK: - Guardrails (warn, never block)

    static let minimumTextContrast = 4.5
    static let minimumShapeContrast = 3.0
    static let hueClashDegrees = 25.0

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

    /// Warnings for the roles the user has actually picked. Band-hidden uses the band variants against #000000.
    static func warnings(overrides: ThemeOverrides, pack: ThemePack) -> [ThemeColourRole: [ThemeColourWarning]] {
        let chosen = Set(ThemeColourRole.allCases.filter { overrides.colours?[$0.rawValue] != nil })
        guard !chosen.isEmpty else { return [:] }
        var p = pack.palette
        p.applyColourOverrides(overrides.colours, colorScheme: pack.colorScheme)
        var out: [ThemeColourRole: [ThemeColourWarning]] = [:]
        for role in chosen {
            var list: [ThemeColourWarning] = []
            if role.isText, isLowContrast(role.color(in: p), on: [p.ground, p.well]) { list.append(.lowContrast) }
            if role == .ground || role == .well {
                let inks = [ThemeColourRole.textPrimary, .textSecondary, .textDim].map { $0.color(in: p) }
                let bg = role.color(in: p)
                if inks.contains(where: { isLowContrast($0, on: [bg]) }) { list.append(.lowContrast) }
            }
            if role.isOnBand,
               isLowContrast(role.color(in: p), on: [p.bandBlack], minimum: role.isText ? minimumTextContrast : minimumShapeContrast) {
                list.append(.bandHidden)
            }
            if !list.isEmpty { out[role] = list }
        }
        // Amber's meaning must stay unique: flag needs-you against any other status role when either side was picked.
        let amber = ThemeColourRole.needsYou.color(in: p)
        for other in ThemeColourRole.allCases where other.isStatus && other != .needsYou && huesClash(amber, other.color(in: p)) {
            if chosen.contains(.needsYou) { out[.needsYou, default: []].append(.hueClash(other)) }
            if chosen.contains(other) { out[other, default: []].append(.hueClash(.needsYou)) }
        }
        return out
    }
}
