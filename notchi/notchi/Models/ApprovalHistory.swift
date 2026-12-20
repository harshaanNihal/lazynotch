import Foundation

/// What the approvals log says about each remembered rule, per project folder: which rules the user keeps
/// allowing from the notch, so the card can offer "Don't ask again". Pure; built from records, updated by `add`.
nonisolated struct ApprovalHistory: Sendable {
    struct Entry: Sendable, Equatable {
        let rule: String
        let cwd: String
        let allows: Int
        let last: Date
        var id: String { rule + "\n" + cwd }
    }

    static let threshold = 3

    private struct Key: Hashable, Sendable {
        let rule: String
        let cwd: String
    }

    private struct Tally: Sendable {
        var allows = 0
        var denies = 0
        var disqualified = false
        var last = Date.distantPast
    }

    private var tallies: [Key: Tally] = [:]

    init(records: [ApprovalRecord] = []) {
        for record in records { add(record) }
    }

    mutating func add(_ record: ApprovalRecord) {
        guard let rule = record.rule, record.ruleDestination == "localSettings" else { return }
        let key = Key(rule: rule, cwd: record.cwd)
        var tally = tallies[key] ?? Tally()
        // Danger and "already remembered" disqualify whoever recorded them; only the user's own choices are counted.
        if record.risk == .danger || record.decision == .allowRemember { tally.disqualified = true }
        if record.by == .user {
            switch record.decision {
            case .allow: tally.allows += 1
            case .deny: tally.denies += 1
            case .allowRemember: break
            }
            tally.last = max(tally.last, record.time)
        }
        tallies[key] = tally
    }

    /// The allow count when this rule is worth offering to remember here; nil otherwise.
    func standing(rule: String, cwd: String) -> Int? {
        guard let tally = tallies[Key(rule: rule, cwd: cwd)] else { return nil }
        return qualifies(tally, rule: rule) ? tally.allows : nil
    }

    /// Qualifying rules, most-allowed first.
    func frequent(limit: Int) -> [Entry] {
        tallies
            .filter { qualifies($0.value, rule: $0.key.rule) }
            .map { Entry(rule: $0.key.rule, cwd: $0.key.cwd, allows: $0.value.allows, last: $0.value.last) }
            .sorted { ($0.allows, $0.last) > ($1.allows, $1.last) }
            .prefix(limit)
            .map { $0 }
    }

    private func qualifies(_ tally: Tally, rule: String) -> Bool {
        tally.allows >= Self.threshold
            && tally.denies == 0
            && !tally.disqualified
            && !PermissionRisk.isDangerousRule(rule)
    }
}
