import Foundation

/// A word-level comparison of a reply against the text it was made from.
nonisolated enum WordDiff {
    enum Kind: Equatable, Sendable { case same, removed, added }

    struct Segment: Equatable, Sendable {
        let kind: Kind
        let text: String
    }

    /// Past this many tokens a side is too long to compare cheaply, so no comparison is offered.
    static let maxTokens = 3_000

    /// Han, kana and fullwidth text has no spaces between words, so each character is its own token.
    private static func isUnspaced(_ character: Character) -> Bool {
        character.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F, 0xFF66...0xFF9F: return true
            default: return false
            }
        }
    }

    /// Words and the whitespace between them, so joining the segments rebuilds both texts exactly.
    static func tokens(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentIsSpace: Bool?
        for character in text {
            if isUnspaced(character) {
                if !current.isEmpty { tokens.append(current); current = ""; currentIsSpace = nil }
                tokens.append(String(character))
                continue
            }
            let isSpace = character.isWhitespace
            if let currentIsSpace, currentIsSpace != isSpace {
                tokens.append(current)
                current = ""
            }
            currentIsSpace = isSpace
            current.append(character)
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    static func segments(from old: String, to new: String) -> [Segment]? {
        let oldTokens = tokens(old)
        let newTokens = tokens(new)
        guard oldTokens.count <= maxTokens, newTokens.count <= maxTokens else { return nil }
        let difference = newTokens.difference(from: oldTokens)
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in difference {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var result: [Segment] = []
        func append(_ kind: Kind, _ text: String) {
            if let last = result.last, last.kind == kind {
                result[result.count - 1] = Segment(kind: kind, text: last.text + text)
            } else {
                result.append(Segment(kind: kind, text: text))
            }
        }
        var i = 0, j = 0
        while i < oldTokens.count || j < newTokens.count {
            if i < oldTokens.count, removed.contains(i) {
                append(.removed, oldTokens[i]); i += 1
            } else if j < newTokens.count, inserted.contains(j) {
                append(.added, newTokens[j]); j += 1
            } else {
                append(.same, newTokens[j]); i += 1; j += 1
            }
        }
        return result
    }
}

extension WordDiff {
    /// The comparison as one sentence for VoiceOver, since strike-through and weight don't speak.
    static func spoken(_ segments: [Segment]) -> String {
        segments.map { segment in
            let words = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !words.isEmpty else { return segment.kind == .removed ? "" : segment.text }
            switch segment.kind {
            case .same: return segment.text
            case .removed: return String(localized: "[removed: \(words)]")
            case .added: return String(localized: "[added: \(words)]")
            }
        }.joined()
    }
}

/// Reads `claude -p --output-format stream-json --include-partial-messages` output one line at a time.
nonisolated struct ClaudeStreamParser: Sendable {
    /// Text received so far, from the streamed deltas.
    private(set) var text = ""
    /// The final `result` line's text, once the CLI sends it.
    private(set) var result: String?
    private(set) var isError = false

    /// The reply: the CLI's own final text when it arrived, otherwise what streamed in.
    var reply: String { (result ?? text).trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Returns true when the streamed text grew.
    @discardableResult
    mutating func consume(line: Data) -> Bool {
        guard !line.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let type = object["type"] as? String else { return false }
        switch type {
        case "stream_event":
            guard let event = object["event"] as? [String: Any],
                  event["type"] as? String == "content_block_delta",
                  let delta = event["delta"] as? [String: Any],
                  delta["type"] as? String == "text_delta",
                  let piece = delta["text"] as? String else { return false }
            text += piece
            return true
        case "result":
            result = object["result"] as? String
            isError = object["is_error"] as? Bool ?? false
            return false
        default:
            return false
        }
    }
}
