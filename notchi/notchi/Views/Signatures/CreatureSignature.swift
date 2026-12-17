import SwiftUI

/// A slow ambient drift a working creature runs inside its timeline, at well under 30fps.
enum CreatureDrift: Equatable {
    /// Sun disc: the band cuts sink and widen.
    case horizon
    /// Monogram: a faint hairline sweeps down the tile.
    case scanLine
    /// Orb: the highlight wanders as if under moving leaves.
    case leafLight

    /// Creature moments belong to the avatar style, wherever it is picked; `packId` is kept for the callers and no longer gates.
    init?(style: AvatarStyle, mood: PetMood, packId: String, size: CGFloat) {
        guard mood == .working else { return nil }
        switch style {
        // At ear size moving cuts shimmer, so the bands hold still there.
        case .sunDisc where size > 15: self = .horizon
        case .monogram: self = .scanLine
        case .orb: self = .leafLight
        default: return nil
        }
    }

    var frameInterval: Double {
        switch self {
        case .horizon, .scanLine: 1.0 / 20
        case .leafLight: 1.0 / 12
        }
    }
}

/// A one-shot moment a mood change plays on the creature itself.
enum CreatureBeat: Equatable {
    /// Glow: answered, the amber creature flares once and cuts to lime.
    case relit
    /// Monogram: needs-you flips the tile like a split-flap display.
    case flip
    /// Sun disc: needs-you lifts the disc from behind the baseline.
    case sunrise

    /// Gated by avatar style alone, like the drifts; `packId` is kept for the callers and no longer gates.
    init?(from old: PetMood, to new: PetMood, style: AvatarStyle, packId: String = "") {
        switch style {
        case .glow where old == .needsYou && new == .working: self = .relit
        case .monogram where old != .needsYou && new == .needsYou: self = .flip
        case .sunDisc where old != .needsYou && new == .needsYou: self = .sunrise
        default: return nil
        }
    }

    /// How long the flock column waits on the beat: Relit holds its colours, the flip holds the pop, the sunrise holds the baseline mask.
    var duration: Double {
        switch self {
        case .relit: CreatureSignature.relitHold
        case .flip: CreatureSignature.flipDuration
        case .sunrise: CreatureSignature.riseDuration
        }
    }
}

/// One frame of a beat's keyframes. The resting values draw nothing extra.
struct CreatureBeatFrame {
    /// Relit's 1.3x glow layer, 0...1.
    var flare = 0.0
    /// Relit holds the needs-you colour until the drop's midpoint, then cuts.
    var amber = 0.0
    /// Split-flap progress, 1 when the tile rests.
    var flip = 1.0
    /// The needs-you badge waits for the flip or the sunrise to land.
    var badge = 1.0
    /// Neo Mirai's sunrise progress, 1 when the disc rests.
    var rise = 1.0

    static let start = CreatureBeatFrame(flare: 0, amber: 1, flip: 0, badge: 0, rise: 0)
}

/// One band cut across the sun disc, as fractions of its diameter.
struct SunBand: Equatable {
    var top: Double
    var height: Double
    var opacity: Double = 1

    static let resting = [SunBand(top: 0.56, height: 0.05), SunBand(top: 0.7, height: 0.07), SunBand(top: 0.85, height: 0.09)]
}

enum CreatureSignature {
    static let horizonPeriod = 7.0
    static let scanPeriod = 4.0
    static let flipDuration = 0.35
    /// Relit's amber hold before the cut to lime.
    static let relitHold = 0.175
    static let riseDuration = 0.9
    static let riseCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.16, y: 1), endControlPoint: UnitPoint(x: 0.3, y: 1))

    /// The sunrise stretches the bands to 1.8x about the disc's centre and lets them settle as the disc clears the horizon.
    static func compressed(_ bands: [SunBand], rise: Double) -> [SunBand] {
        guard rise < 1 else { return bands }
        let k = 1 + 0.8 * (1 - rise)
        return bands.map { band in
            let height = band.height * k
            return SunBand(top: 0.5 + (band.top + band.height / 2 - 0.5) * k - height / 2, height: height, opacity: band.opacity)
        }
    }

    /// The three cuts sink from the disc's centre past its rim and widen, a third of a period apart,
    /// each fading in at the top of its travel.
    static func horizonBands(at t: Double) -> [SunBand] {
        (0..<3).map { k in
            let p = fraction(t / horizonPeriod + Double(k) / 3)
            let eased = pow(p, 1.6)
            let height = 0.015 + 0.106 * eased
            return SunBand(top: 0.5 + 0.535 * eased - height / 2, height: height, opacity: min(1, p / 0.1))
        }
    }

    /// Lab's scan line: its top as a fraction of the tile height and its opacity, or nil between sweeps.
    static func scanLine(at t: Double) -> (y: Double, opacity: Double)? {
        let p = fraction(t / scanPeriod)
        guard p < 0.4 else { return nil }
        return (p / 0.4, 0.22 * min(1, p / 0.04, (0.4 - p) / 0.04))
    }

    /// Fern's highlight centre: two ease-in-out sweeps, x 0.30...0.42 each 3.5s and y 0.26...0.34 each 4.6s.
    static func leafLight(at t: Double) -> UnitPoint {
        UnitPoint(x: 0.36 - 0.06 * cos(.pi * t / 3.5), y: 0.30 - 0.04 * cos(.pi * t / 4.6))
    }

    /// Split-flap halves in degrees: the old top folds down first (0 to 90), then the new bottom lands (-90 to 0).
    static func flapAngles(progress p: Double) -> (top: Double, bottom: Double) {
        let p = min(max(p, 0), 1)
        if p < 0.5 {
            let x = p / 0.5
            return (90 * x * x * x, -90)
        }
        let x = (p - 0.5) / 0.5
        return (90, -90 * pow(1 - x, 3))
    }

    static let revealDuration = 1.0

    /// Night and Velvet open their panel dark and uncovers the glows, so only glowing packs that move do it.
    static func revealsGlow(packId: String, glow: GlowStyle, motion: MotionStyle) -> Bool {
        (packId == ThemePack.night.id || packId == ThemePack.velvet.id) && glow != .off && motion != .still
    }

    /// One creature's glow at shared reveal progress 0...1: after the panel's own fade, rank 0 (needs-you) first,
    /// then the others by column, 60ms apart, the last within 240ms of the first.
    static func revealStrength(progress: Double, rank: Int) -> Double {
        guard progress < 1 else { return 1 }
        let delay = 0.30 + 0.06 * Double(min(max(rank, 0), 4))
        let x = min(max((progress * revealDuration - delay) / 0.45, 0), 1)
        return 1 - pow(1 - x, 3)
    }

    private static func fraction(_ x: Double) -> Double {
        x - floor(x)
    }
}
