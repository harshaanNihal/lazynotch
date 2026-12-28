import Foundation

/// The one thing a pack's own home says about an agent, the most urgent first.
nonisolated enum HomeMoment: Int, Comparable, Sendable {
    case needsYou, failed, finished, working, resting, asleep

    static func < (a: HomeMoment, b: HomeMoment) -> Bool { a.rawValue < b.rawValue }

    init(mood: PetMood, unseen: UnseenFinish?) {
        self = switch (mood, unseen) {
        case (.needsYou, _): .needsYou
        case (.working, _): .working
        case (_, .failed): .failed
        case (_, .finished): .finished
        case (.idle, nil): .resting
        case (.asleep, nil): .asleep
        }
    }

    var word: String {
        switch self {
        case .needsYou: String(localized: "Needs you")
        case .failed: String(localized: "Failed")
        case .finished: String(localized: "Finished")
        case .working: String(localized: "Working")
        case .resting: String(localized: "Resting")
        case .asleep: String(localized: "Asleep")
        }
    }
}

extension FlockMember {
    var moment: HomeMoment { HomeMoment(mood: mood, unseen: unseen) }
}

/// Which agent a pack's own home leads with: the user's pick, until an agent starts waiting that was not when they picked.
nonisolated struct HomeFocus: Equatable {
    private(set) var pickedId: String?
    private var waitingAtPick: Set<String> = []

    mutating func pick(_ id: String, waiting: Set<String>) {
        pickedId = id
        waitingAtPick = waiting
    }

    /// Ordered by urgency, the roster's order inside each. Nil with nobody about.
    @MainActor
    func lead(of members: [FlockMember]) -> FlockMember? {
        let waiting = members.filter { $0.mood == .needsYou }
        if let picked = members.first(where: { $0.id == pickedId }),
           picked.mood == .needsYou || waiting.allSatisfy({ waitingAtPick.contains($0.id) }) {
            return picked
        }
        return members.enumerated().min { ($0.element.moment, $0.offset) < ($1.element.moment, $1.offset) }?.element
    }
}

/// "2m", "3h": one unit, never less than a minute, for the bubbles and chips of a pack's own home.
nonisolated enum HomeTime {
    static func short(since start: Date, now: Date, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(max(60, Int(now.timeIntervalSince(start)))).formatted(
            .units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 1, fractionalPart: .hide(rounded: .down))
                .locale(locale)
        )
    }
}
