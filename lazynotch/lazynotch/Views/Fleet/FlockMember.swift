import SwiftUI

/// Numbers for monograms whose first letters collide, so "N1" and "N2" tell two sessions apart.
enum MonogramLabel {
    /// Reuses the "#N" session number in a title; otherwise ranks the title among its colliding names.
    static func numbers(for titles: [String]) -> [Int?] {
        let letters = titles.map { $0.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } }
        return titles.indices.map { i in
            guard let letter = letters[i], letters.filter({ $0 == letter }).count > 1 else { return nil }
            if let range = titles[i].range(of: " #", options: .backwards), let n = Int(titles[i][range.upperBound...]) {
                return n
            }
            let rank = titles.indices.filter { j in
                letters[j] == letter && (titles[j], j) < (titles[i], i)
            }.count
            return rank + 1
        }
    }
}

extension SessionData {
    var mascotSlot: MascotSlot { MascotSlot(provider) }
}

/// One creature in the flock: a hooked session or an agent seen only through Herdr.
struct FlockMember: Identifiable {
    let id: String
    var title: String
    let mood: PetMood
    let startedAt: Date?
    /// When a needs-you session began waiting; nil for agents seen only through Herdr or a process scan.
    var waitingSince: Date? = nil
    var mascotSlot: MascotSlot? = nil
    var emotion: MascotEmotion.Kind = .neutral
    var compacting = false
    var caption: String? = nil
    var collision: String? = nil
    /// The collision caption for a column too narrow for `collision`.
    var collisionShort: String? = nil
    var helperCount: Int = 0
    var planFraction: String? = nil
    /// The agent's todo list, which splits its time capsule into steps.
    var plan: PlanProgress? = nil
    /// Found by process scan, so presence only: no activity, approvals or reply.
    var isUnhooked = false
    /// A turn finished while the user was elsewhere and nobody has looked yet: the creature carries a small mark.
    var unseen: UnseenFinish? = nil

    /// An unseen finish shows on the face even while Claude's own mood reading is off.
    var shownEmotion: MascotEmotion.Kind {
        guard emotion == .neutral else { return emotion }
        return switch moment {
        case .finished: .happy
        case .failed: .sad
        default: .neutral
        }
    }
}
