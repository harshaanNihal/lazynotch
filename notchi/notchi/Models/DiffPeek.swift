import Foundation

/// The few changed lines an Edit or Write permission request shows, so the change is in view when you approve it.
nonisolated enum DiffPeek {
    struct Line: Equatable, Hashable {
        enum Kind: Equatable, Hashable { case removed, added }
        let kind: Kind
        let text: String
    }

    static let lineLimit = 6

    static func lines(tool: String?, toolInput: [String: Any]?) -> [Line]? {
        guard let toolInput else { return nil }
        switch tool {
        case "Edit":
            return lines(old: toolInput["old_string"] as? String, new: toolInput["new_string"] as? String)
        case "Write":
            return lines(old: nil, new: toolInput["content"] as? String)
        default:
            return nil
        }
    }

    /// Drops the lines both sides share at the start and end, then splits the budget: removed lines get up to half,
    /// added lines the rest, and either side takes what the other leaves unused.
    static func lines(old: String?, new: String?, limit: Int = lineLimit) -> [Line]? {
        var removed = split(old)
        var added = split(new)
        while let first = removed.first, first == added.first {
            removed.removeFirst()
            added.removeFirst()
        }
        while let last = removed.last, last == added.last {
            removed.removeLast()
            added.removeLast()
        }
        guard !removed.isEmpty || !added.isEmpty else { return nil }
        let removedCount = min(removed.count, max(limit / 2, limit - added.count))
        let addedCount = min(added.count, limit - removedCount)
        return removed.prefix(removedCount).map { Line(kind: .removed, text: $0) }
            + added.prefix(addedCount).map { Line(kind: .added, text: $0) }
    }

    private static func split(_ text: String?) -> [String] {
        guard let text else { return [] }
        var lines = text.components(separatedBy: .newlines)
        while lines.last?.isEmpty == true { lines.removeLast() }
        return lines
    }
}
