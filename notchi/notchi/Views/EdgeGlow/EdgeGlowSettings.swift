import AppKit
import SwiftUI

/// Where the light runs. Any combination; an empty set loads as Whole screen.
struct EdgeGlowArea: OptionSet, Hashable {
    let rawValue: Int

    static let notch = EdgeGlowArea(rawValue: 1)
    static let topBar = EdgeGlowArea(rawValue: 2)
    static let screen = EdgeGlowArea(rawValue: 4)
    /// Bottom to top, so the notch's light sits over the others.
    static let ordered: [EdgeGlowArea] = [.screen, .topBar, .notch]
    static let pickerOrder: [EdgeGlowArea] = [.notch, .topBar, .screen]

    var label: String {
        switch self {
        case .notch: String(localized: "Notch only")
        case .topBar: String(localized: "Top bar")
        default: String(localized: "Whole screen")
        }
    }

    /// Stroke width and blur relative to the whole-screen light.
    var scale: (width: CGFloat, blur: CGFloat) {
        switch self {
        case .notch: (0.8, 0.6)
        case .topBar: (0.7, 0.7)
        default: (1, 1)
        }
    }

    /// Seconds for the colour to travel once round the area's full outline.
    var lap: TimeInterval {
        switch self {
        case .notch: 2.6
        case .topBar: 4.5
        default: 7
        }
    }

    /// What draws on one screen: without a notch, the notch's light runs along the menu bar from the top centre instead.
    func resolved(hasNotch: Bool) -> EdgeGlowArea {
        hasNotch || !contains(.notch) ? self : subtracting(.notch).union(.topBar)
    }
}

enum EdgeGlowPreset: String, CaseIterable {
    // The first two raw values are the old colour modes', so a saved choice carries over under the same key.
    case mood, firefly, spectrum, intelligence, aurora, ocean, glacier, orchid, mono, nightSky

    var label: String {
        switch self {
        case .mood: String(localized: "Mood")
        case .firefly: String(localized: "Firefly")
        case .spectrum: String(localized: "Accent spectrum")
        case .intelligence: String(localized: "Intelligence")
        case .aurora: String(localized: "Aurora")
        case .ocean: String(localized: "Ocean")
        case .glacier: String(localized: "Glacier")
        case .orchid: String(localized: "Orchid")
        case .mono: String(localized: "Mono")
        case .nightSky: String(localized: "Night sky")
        }
    }

    /// The finish colours in order along the edge; nil takes the theme's alive colour.
    var finish: [Color]? {
        switch self {
        case .mood: nil
        case .firefly: Self.hex(0xE9F7A1, 0xD6F57C)
        case .spectrum: AccentChoice.allCases.map(\.fill)
        // The community Apple Intelligence set with its orange #FFBA71 swapped for cyan, so amber stays needs-you's.
        case .intelligence: Self.hex(0x8D9FFF, 0x5CD6FF, 0xBC82F3, 0xF5B9EA, 0xFF6778, 0xC686FF)
        case .aurora: Self.hex(0x4ADE80, 0x2DD4BF, 0x22D3EE, 0xA78BFA)
        case .ocean: Self.hex(0x2563EB, 0x06B6D4, 0x5EEAD4)
        case .glacier: Self.hex(0xA5DCFF, 0x8FE6F5, 0xF2FAFF)
        case .orchid: Self.hex(0xD8B8FF, 0xF5B0EC, 0xFF8FC8)
        case .mono: Self.hex(0xF4F4F6)
        case .nightSky: Self.hex(0x4F46E5, 0x6D5BF5, 0x8B5CF6, 0x3730A3)
        }
    }

    /// The crisp core line's colour on a finish; nil draws a whitened tint of the finish colours.
    var core: Color? {
        switch self {
        case .firefly: Self.hex(0xFFFFF2)[0]
        case .mono: Self.hex(0xFFFFFF)[0]
        default: nil
        }
    }

    /// Lap-time factor: bigger is slower.
    var lapFactor: Double {
        switch self {
        case .firefly: 1.5
        case .intelligence: 0.85
        case .aurora: 1.8
        case .glacier: 1.3
        case .nightSky: 1.4
        default: 1
        }
    }

    var twinkles: Bool { self == .nightSky }

    func swatches(_ palette: ThemePalette) -> [Color] {
        self == .mood ? [palette.needsYouFill, palette.aliveInk, palette.fault] : (finish ?? []) + [core].compactMap { $0 }
    }

    private static func hex(_ values: UInt32...) -> [Color] {
        values.map { Color(red: Double($0 >> 16 & 0xFF) / 255, green: Double($0 >> 8 & 0xFF) / 255, blue: Double($0 & 0xFF) / 255) }
    }
}

enum EdgeGlowIntensity: String, CaseIterable {
    case subtle, normal, bright

    var label: String {
        switch self {
        case .subtle: String(localized: "Subtle")
        case .normal: String(localized: "Normal")
        case .bright: String(localized: "Bright")
        }
    }
    /// Scales every layer's opacity, capped at 1.
    var factor: Float { [0.62, 1, 1.35][index] }
    private var index: Int { Self.allCases.firstIndex(of: self)! }
}

enum EdgeGlowThickness: String, CaseIterable {
    case thin, medium

    var label: String {
        switch self {
        case .thin: String(localized: "Thin")
        case .medium: String(localized: "Medium")
        }
    }
    /// Multiplies every layer's width and blur.
    var scale: CGFloat { self == .thin ? 1 : 2 }
}

enum EdgeGlowDuration: String, CaseIterable {
    case short, long

    var label: String {
        let seconds = Duration.seconds(EdgeGlowTiming(self, still: false).total)
            .formatted(.units(allowed: [.seconds], width: .narrow, fractionalPart: .hide(rounded: .toNearestOrAwayFromZero)))
        switch self {
        case .short: return String(localized: "Short · \(seconds)", comment: "Edge glow length; the argument is its duration, for example 2s.")
        case .long: return String(localized: "Long · \(seconds)", comment: "Edge glow length; the argument is its duration, for example 3s.")
        }
    }
}

/// The burst's phases in seconds: an ease-out pour, a hold and a slow fade. Still (Reduce Motion or the Still
/// motion style) fades in and out in place instead of pouring.
struct EdgeGlowTiming: Equatable {
    let reveal: TimeInterval
    let hold: TimeInterval
    let fade: TimeInterval
    var total: TimeInterval { reveal + hold + fade }

    init(_ duration: EdgeGlowDuration, still: Bool) {
        switch (duration, still) {
        case (.short, false): (reveal, hold, fade) = (0.7, 0.35, 1.2)
        case (.long, false): (reveal, hold, fade) = (1.1, 1.0, 1.2)
        case (.short, true): (reveal, hold, fade) = (0.4, 0.9, 0.45)
        case (.long, true): (reveal, hold, fade) = (0.4, 1.75, 0.45)
        }
    }
}

struct EdgeGlowSettings: Equatable {
    var enabled = false
    var onNeedsYou = true
    var onFinished = false
    var onFailed = false
    var onlyWhenMuted = false
    var areas = EdgeGlowArea.screen
    var preset = EdgeGlowPreset.mood
    var intensity = EdgeGlowIntensity.normal
    var thickness = EdgeGlowThickness.thin
    var duration = EdgeGlowDuration.short
    var allScreens = false

    static func load(from defaults: UserDefaults = .standard) -> EdgeGlowSettings {
        func bool(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
        func choice<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
            defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
        }
        let base = EdgeGlowSettings()
        let areas = EdgeGlowArea(rawValue: defaults.integer(forKey: AppSettings.edgeGlowAreasKey)).intersection([.notch, .topBar, .screen])
        return EdgeGlowSettings(
            enabled: bool(AppSettings.edgeGlowEnabledKey, base.enabled),
            onNeedsYou: bool(AppSettings.edgeGlowOnNeedsYouKey, base.onNeedsYou),
            onFinished: bool(AppSettings.edgeGlowOnFinishedKey, base.onFinished),
            onFailed: bool(AppSettings.edgeGlowOnFailedKey, base.onFailed),
            onlyWhenMuted: bool(AppSettings.edgeGlowOnlyWhenMutedKey, base.onlyWhenMuted),
            areas: areas.isEmpty ? base.areas : areas,
            preset: choice(AppSettings.edgeGlowPresetKey, base.preset),
            intensity: choice(AppSettings.edgeGlowIntensityKey, base.intensity),
            thickness: choice(AppSettings.edgeGlowThicknessKey, base.thickness),
            duration: choice(AppSettings.edgeGlowDurationKey, base.duration),
            allScreens: bool(AppSettings.edgeGlowAllScreensKey, base.allScreens)
        )
    }

    /// Focus holds every finish, failed ones included, the same way the ears and sounds do; needs-you always gets through.
    func shouldFire(_ status: EarReadout.Status, isMuted: Bool, holdFinishes: Bool) -> Bool {
        guard enabled, !(onlyWhenMuted && !isMuted) else { return false }
        switch status {
        case .needsYou: return onNeedsYou
        case .done: return onFinished && !holdFinishes
        case .failed: return onFailed && !holdFinishes
        }
    }

    /// Amber stays needs-you's alone, and fault red stays failure's; a preset only colours a finish.
    static func colors(for status: EarReadout.Status, preset: EdgeGlowPreset, palette: ThemePalette) -> [Color] {
        switch status {
        case .needsYou: [palette.needsYouFill]
        case .failed: [palette.fault]
        case .done: preset.finish ?? [palette.aliveInk]
        }
    }
}

/// One burst per interval; anything arriving inside it merges into the burst already showing,
/// unless it outranks that burst (needs-you over a failure over a finish), which then takes over.
struct EdgeGlowRateLimiter {
    static let interval: TimeInterval = 3
    /// A new burst waits for the last one to finish fading (plus a beat), however long the Duration choice made it.
    static let settle: TimeInterval = 0.3
    private var last: (at: Date, priority: Int, length: TimeInterval)?

    mutating func admit(_ status: EarReadout.Status, now: Date, burstLength: TimeInterval = 0) -> Bool {
        if let last, now.timeIntervalSince(last.at) < max(Self.interval, last.length + Self.settle), status.priority <= last.priority { return false }
        last = (now, status.priority, burstLength)
        return true
    }
}
