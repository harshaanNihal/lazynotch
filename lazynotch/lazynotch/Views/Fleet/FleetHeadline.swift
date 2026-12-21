import Foundation

/// The Fleet page headline: the state of the whole flock in one line.
enum FleetHeadline: Equatable {
    case needYou(Int)
    case atWork(Int)
    case quiet

    /// Needing you outranks working; anything else is quiet.
    init(moods: [PetMood]) {
        let needing = moods.filter { $0 == .needsYou }.count
        let busy = moods.filter { $0 == .working }.count
        self = needing > 0 ? .needYou(needing) : busy > 0 ? .atWork(busy) : .quiet
    }

    /// Amber while any agent needs you (the needs-you token), ink otherwise.
    var isNeedsYou: Bool {
        if case .needYou = self { return true }
        return false
    }

    /// Plural forms live in the String Catalog.
    var text: String {
        switch self {
        case .needYou(let n): String(localized: "\(n) agents need you")
        case .atWork(let n): String(localized: "\(n) agents at work")
        case .quiet: String(localized: "All quiet")
        }
    }
}
