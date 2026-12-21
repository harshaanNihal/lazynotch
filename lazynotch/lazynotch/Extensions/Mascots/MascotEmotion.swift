import Foundation

/// A session's feeling, worked out on this Mac from tool results and turn endings. No prompt text is read.
/// It only picks which sheet an upstream mascot plays; it never touches PetMood, colours or needs-you.
enum MascotEmotion {
    enum Kind: String, Equatable, Sendable { case neutral, happy, elated, sad, sob }

    struct Signals: Equatable, Sendable {
        var failureTimes: [Date] = []
        var blockedSince: Date?
        var lastTurnEndedAt: Date?
        var lastTurnWasClean = false
        var cleanTurnStreak = 0
    }

    static let sobFailures = 3
    static let sobWindow: TimeInterval = 600
    static let sobBlocked: TimeInterval = 600
    static let sadWindow: TimeInterval = 300
    static let elatedStreak = 3
    static let elatedWindow: TimeInterval = 120

    static func derive(_ signals: Signals, now: Date) -> Kind {
        let failures = signals.failureTimes
        if failures.filter({ now.timeIntervalSince($0) <= sobWindow }).count >= sobFailures { return .sob }
        if let since = signals.blockedSince, now.timeIntervalSince(since) > sobBlocked { return .sob }
        if failures.contains(where: { now.timeIntervalSince($0) <= sadWindow }) { return .sad }
        if signals.lastTurnWasClean, let ended = signals.lastTurnEndedAt {
            if signals.cleanTurnStreak >= elatedStreak, now.timeIntervalSince(ended) <= elatedWindow { return .elated }
            return .happy
        }
        return .neutral
    }

    /// Sheet fallback when the requested emotion has none: sob to sad, elated to happy, then neutral.
    static func fallbacks(for emotion: Kind) -> [Kind] {
        switch emotion {
        case .sob: [.sob, .sad, .neutral]
        case .elated: [.elated, .happy, .neutral]
        default: emotion == .neutral ? [.neutral] : [emotion, .neutral]
        }
    }
}

extension SessionData {
    var mascotSignals: MascotEmotion.Signals {
        MascotEmotion.Signals(
            failureTimes: recentEvents.filter { $0.status == .error }.map(\.timestamp),
            blockedSince: waitingSince,
            lastTurnEndedAt: lastTurnEndedAt,
            lastTurnWasClean: lastTurnWasClean,
            cleanTurnStreak: cleanTurnStreak
        )
    }

    var mascotEmotion: MascotEmotion.Kind { MascotEmotion.derive(mascotSignals, now: Date()) }
}
