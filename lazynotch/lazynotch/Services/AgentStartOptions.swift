import Foundation

/// What a new agent starts with beyond its folder and profile. Empty means Claude's own defaults.
nonisolated struct AgentStartOptions: Equatable, Sendable {
    enum Model: String, CaseIterable, Sendable {
        case fable, opus, sonnet, haiku
        var name: String { rawValue.capitalized }
    }

    enum Effort: String, CaseIterable, Sendable {
        case low, medium, high, xhigh, max

        var name: String {
            switch self {
            case .low: String(localized: "Low")
            case .medium: String(localized: "Medium")
            case .high: String(localized: "High")
            case .xhigh: String(localized: "Extra high")
            case .max: String(localized: "Max")
            }
        }
    }

    var model: Model?
    var effort: Effort?
    var files: [URL] = []
    /// The id of an earlier session to go on with. It has its own task already, so none is sent.
    var resume: String?
    /// The id a new session gets, so lazyNotch knows it later. Claude ignores it for one without a terminal.
    var sessionId: String?

    /// The flags for `claude`. A list flag comes last, so a task after these needs `--` before it.
    var claudeArguments: [String] {
        var arguments: [String] = []
        if let resume { arguments += ["--resume", resume] }
        if let sessionId { arguments += ["--session-id", sessionId] }
        if let model { arguments += ["--model", model.rawValue] }
        if let effort { arguments += ["--effort", effort.rawValue] }
        let rules = files.compactMap(Self.readRule(for:))
        if !rules.isEmpty { arguments += ["--allowedTools"] + rules }
        return arguments
    }

    /// Lets Claude read this one attached file without asking. A path with a pattern character gets no rule, since it
    /// could match more than the file; Claude asks for that one.
    static func readRule(for file: URL) -> String? {
        let path = file.standardizedFileURL.path
        guard path.hasPrefix("/"), path.rangeOfCharacter(from: patternCharacters) == nil else { return nil }
        return "Read(/\(path))"
    }

    private static let patternCharacters = CharacterSet(charactersIn: "*?[]{}()!,\\\"").union(.newlines).union(.controlCharacters)

    /// The task on one line with the attached paths after it, as a terminal's prompt box takes it.
    func prompt(for task: String) -> String {
        guard !files.isEmpty else { return task }
        return task + " Attached files: " + files.map { "\"\($0.path)\"" }.joined(separator: ", ")
    }
}
