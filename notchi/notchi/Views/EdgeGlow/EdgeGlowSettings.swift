import SwiftUI

enum EdgeGlowColorMode: String, CaseIterable {
    case mood, spectrum

    var label: String {
        switch self {
        case .mood: String(localized: "Mood")
        case .spectrum: String(localized: "Accent spectrum")
        }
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
    var coreOpacity: Float { [0.55, 0.8, 1][index] }
    var bloomOpacity: Float { [0.35, 0.55, 0.8][index] }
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
    /// The visible width inside the screen edge; the stroke is twice this, because the screen clips the outer half.
    var visibleWidth: CGFloat { self == .thin ? 3 : 6 }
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

/// The burst's phases in seconds. Still (Reduce Motion or the Still motion style) fades in place instead of pouring.
struct EdgeGlowTiming: Equatable {
    let reveal: TimeInterval
    let hold: TimeInterval
    let fade: TimeInterval
    var total: TimeInterval { reveal + hold + fade }

    init(_ duration: EdgeGlowDuration, still: Bool) {
        switch (duration, still) {
        case (.short, false): (reveal, hold, fade) = (0.7, 0.35, 0.75)
        case (.long, false): (reveal, hold, fade) = (1.1, 1.0, 0.9)
        case (.short, true): (reveal, hold, fade) = (0.35, 0.7, 0.75)
        case (.long, true): (reveal, hold, fade) = (0.35, 1.75, 0.9)
        }
    }
}

struct EdgeGlowSettings: Equatable {
    var enabled = false
    var onNeedsYou = true
    var onFinished = false
    var onFailed = false
    var onlyWhenMuted = false
    var colorMode = EdgeGlowColorMode.mood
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
        return EdgeGlowSettings(
            enabled: bool(AppSettings.edgeGlowEnabledKey, base.enabled),
            onNeedsYou: bool(AppSettings.edgeGlowOnNeedsYouKey, base.onNeedsYou),
            onFinished: bool(AppSettings.edgeGlowOnFinishedKey, base.onFinished),
            onFailed: bool(AppSettings.edgeGlowOnFailedKey, base.onFailed),
            onlyWhenMuted: bool(AppSettings.edgeGlowOnlyWhenMutedKey, base.onlyWhenMuted),
            colorMode: choice(AppSettings.edgeGlowColorModeKey, base.colorMode),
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

    /// Amber stays needs-you's alone, and fault red stays failure's; only a finish takes the spectrum.
    static func colors(for status: EarReadout.Status, mode: EdgeGlowColorMode, palette: ThemePalette) -> [Color] {
        switch status {
        case .needsYou: [palette.needsYouFill]
        case .failed: [palette.fault]
        case .done: mode == .spectrum ? spectrum : [palette.aliveInk]
        }
    }

    static let spectrum = AccentChoice.allCases.map(\.fill)
}

/// One burst per interval; anything arriving inside it merges into the burst already showing,
/// unless it outranks that burst (needs-you over a failure over a finish), which then takes over.
struct EdgeGlowRateLimiter {
    static let interval: TimeInterval = 3
    private var last: (at: Date, priority: Int)?

    mutating func admit(_ status: EarReadout.Status, now: Date) -> Bool {
        if let last, now.timeIntervalSince(last.at) < Self.interval, status.priority <= last.priority { return false }
        last = (now, status.priority)
        return true
    }
}
