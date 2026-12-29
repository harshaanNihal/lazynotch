import Foundation
import os

private let approvalLogLogger = Logger(subsystem: "com.lazynotch.app", category: "ApprovalLog")

nonisolated enum PermissionRisk: String, Codable, Sendable, Equatable {
    case safe
    case review
    case danger

    private static let readOnlyFileTools: Set<String> = [
        "Read", "Glob", "Grep", "LS", "NotebookRead",
    ]
    private static let writeFileTools: Set<String> = [
        "Write", "Edit", "MultiEdit", "NotebookEdit",
    ]
    private static let allowedBashScalars = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 _./:=@,+-"
    )
    private static let allowedLsFlags: Set<String> = ["-l", "-a", "-la", "-al", "-1", "-R"]
    private static let allowedGitStatusFlags: Set<String> = ["-s", "--short", "-sb"]
    private static let allowedGitDiffFlags: Set<String> = ["--stat", "--name-only", "--cached"]
    private static let allowedGitBranchFlags: Set<String> = ["--list", "-a", "-v"]
    private static let readCommandTools: Set<String> = ["cat", "head", "tail", "wc"]
    private static let gitRevisionScalars = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._^~/-"
    )
    private static let envPattern = #/\.env(?:[^A-Za-z]|$)/#

    private static let sensitiveSubstrings: [(pattern: String, reason: String, caseInsensitive: Bool)] = [
        (".ssh", String(localized: "Touches ~/.ssh"), false),
        ("id_rsa", String(localized: "Touches SSH key"), false),
        ("id_ed25519", String(localized: "Touches SSH key"), false),
        (".aws", String(localized: "Touches ~/.aws"), false),
        (".gnupg", String(localized: "Touches ~/.gnupg"), false),
        ("Keychains", String(localized: "Touches Keychains"), true),
        (".netrc", String(localized: "Touches ~/.netrc"), false),
        (".git/config", String(localized: "Touches .git/config"), false),
    ]

    private static let bashDangerSubstrings: [(pattern: String, reason: String)] = [
        ("rm -rf", String(localized: "Deletes files recursively")),
        ("rm -fr", String(localized: "Deletes files recursively")),
        ("rm -r", String(localized: "Deletes files recursively")),
        ("rm -f", String(localized: "Force-deletes files")),
        ("sudo", String(localized: "Runs as root (sudo)")),
        ("| sh", String(localized: "Pipes into shell")),
        ("| bash", String(localized: "Pipes into shell")),
        ("|sh", String(localized: "Pipes into shell")),
        ("|bash", String(localized: "Pipes into shell")),
        ("chmod -R", String(localized: "Changes permissions recursively")),
        ("chown -R", String(localized: "Changes ownership recursively")),
        ("git push --force", String(localized: "Force-pushes git history")),
        ("git push -f", String(localized: "Force-pushes git history")),
        ("git reset --hard", String(localized: "Resets git working tree")),
        ("git clean -f", String(localized: "Deletes untracked files")),
        ("git clean -fd", String(localized: "Deletes untracked files")),
        ("mkfs", String(localized: "Formats filesystem (mkfs)")),
        ("diskutil erase", String(localized: "Erases disk (diskutil)")),
        ("launchctl", String(localized: "Modifies launch agents")),
        ("> /dev/", String(localized: "Writes to /dev")),
        ("terraform destroy", String(localized: "Destroys Terraform resources")),
        ("kubectl delete", String(localized: "Deletes Kubernetes resources")),
        ("docker system prune", String(localized: "Prunes Docker data")),
    ]

    // SQL keywords are case-insensitive; "truncate" is a statement only when a word follows it,
    // so `truncate -s 0 file` (a shell command) does not match.
    private static let bashDangerPhrasesCaseInsensitive: [(pattern: String, reason: String)] = [
        ("drop table", String(localized: "Drops SQL table")),
        ("drop database", String(localized: "Drops SQL database")),
        ("drop schema", String(localized: "Drops SQL schema")),
    ]
    private static let sqlTruncateStatement = #/(?i)(?:^|[\s;"'(])truncate\s+[a-z_"]/#

    static func classify(
        tool: String?,
        toolInput: [String: Any]?,
        cwd: String,
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> (risk: PermissionRisk, reason: String) {
        // Step 1: Danger first, for every tool.
        if let reason = dangerReasonForStrings(in: toolInput) {
            return (.danger, reason)
        }

        if tool == "Bash", let command = toolInput?["command"] as? String {
            if let reason = bashDangerReason(for: command) {
                return (.danger, reason)
            }
        }

        if let tool, writeFileTools.contains(tool) {
            let paths = extractPathArguments(from: toolInput, keys: ["file_path", "path", "notebook_path"])
            if paths.contains(where: { !isPathInsideCwd($0, cwd: cwd, home: home) }) {
                return (.danger, String(localized: "Writes outside workspace"))
            }
        }

        // Step 2: Read-only file tools.
        if let tool, readOnlyFileTools.contains(tool) {
            let paths = extractPathArguments(from: toolInput, keys: ["file_path", "path", "notebook_path"])
            let requiresExplicitPath = tool == "Read" || tool == "NotebookRead"
            if cwd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return (.review, String(localized: "Unknown workspace"))
            }
            if requiresExplicitPath && paths.isEmpty {
                return (.review, String(localized: "Missing file path"))
            }
            if tool == "Glob", let pattern = toolInput?["pattern"] as? String, globPatternMayEscapeCwd(pattern, cwd: cwd, home: home) {
                return (.review, String(localized: "Accesses files outside workspace"))
            }
            if paths.allSatisfy({ isPathInsideCwd($0, cwd: cwd, home: home) }) {
                return (.safe, String(localized: "Read-only"))
            }
            return (.review, String(localized: "Accesses files outside workspace"))
        }

        // Step 3: Bash.
        if tool == "Bash" {
            if let command = toolInput?["command"] as? String,
               isSafeBashCommand(command, cwd: cwd, home: home) {
                return (.safe, String(localized: "Read-only"))
            }
            return (.review, String(localized: "Shell command"))
        }

        // Step 4: Everything else.
        return (.review, String(localized: "Needs review"))
    }

    private static func dangerReasonForStrings(in toolInput: [String: Any]?) -> String? {
        guard let toolInput else { return nil }
        var strings: [String] = []
        collectStrings(from: toolInput, into: &strings)

        for value in strings {
            if value.contains(envPattern) {
                return String(localized: "Touches .env")
            }
            for entry in sensitiveSubstrings {
                let matched = entry.caseInsensitive
                    ? value.localizedCaseInsensitiveContains(entry.pattern)
                    : value.contains(entry.pattern)
                if matched {
                    return entry.reason
                }
            }
        }
        return nil
    }

    private static func collectStrings(from value: Any, into result: inout [String]) {
        if let str = value as? String {
            result.append(str)
        } else if let dict = value as? [String: Any] {
            for key in dict.keys.sorted() {
                if let child = dict[key] {
                    collectStrings(from: child, into: &result)
                }
            }
        } else if let array = value as? [Any] {
            for element in array {
                collectStrings(from: element, into: &result)
            }
        }
    }

    /// Conservative gate for the "allowed N times" hint: true means never offer it. Only `Bash(<prefix>)` and
    /// `WebFetch(domain:<host>)` can pass, and a Bash prefix fails if it, or any word-boundary tail of it, is
    /// a danger pattern or a prefix of one (`rtk git *` fails because `git` begins `git push --force`).
    static func isDangerousRule(_ rule: String) -> Bool {
        splitRules(rule).contains(where: isDangerousSingleRule)
    }

    /// Splits "Read, Bash(a:*)" on ", " outside parentheses.
    private static func splitRules(_ text: String) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "(" { depth += 1 } else if c == ")" { depth = max(0, depth - 1) }
            if depth == 0, c == ",", i + 1 < chars.count, chars[i + 1] == " " {
                parts.append(current)
                current = ""
                i += 2
                continue
            }
            current.append(c)
            i += 1
        }
        parts.append(current)
        return parts.map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func isDangerousSingleRule(_ rule: String) -> Bool {
        if rule.hasPrefix("WebFetch(domain:"), rule.hasSuffix(")") {
            return rule.dropFirst(16).dropLast().trimmingCharacters(in: .whitespaces).isEmpty
        }
        guard rule.hasPrefix("Bash("), rule.hasSuffix(")") else { return true }
        let content = String(rule.dropFirst(5).dropLast())
        let operators = ["&", ";", "|", "`", "$(", ">", "<", "\n"]
        if operators.contains(where: content.contains) { return true }

        // Anything after a wildcard is unknown, so judge only what precedes it.
        var prefix = content.prefix { $0 != "*" }.trimmingCharacters(in: .whitespacesAndNewlines)
        if prefix.hasSuffix(":") { prefix.removeLast() }
        var tokens = prefix.split(whereSeparator: \.isWhitespace).map { token -> String in
            token.contains("/") ? String(token.split(separator: "/").last ?? "") : String(token)
        }
        while let first = tokens.first, first.contains("="), !first.hasPrefix("=") { tokens.removeFirst() }
        if tokens.isEmpty || tokens.contains(where: { commandCarriers.contains($0) }) { return true }

        let patterns = bashDangerSubstrings.map(\.pattern) + bashDangerPhrasesCaseInsensitive.map(\.pattern)
        return tokens.indices.contains { k in
            let tail = tokens[k...].joined(separator: " ")
            return bashDangerReason(for: tail) != nil || patterns.contains {
                $0.lowercased().hasPrefix(tail.lowercased()) || tail.lowercased().hasPrefix($0.lowercased())
            }
        }
    }

    /// Commands that run other commands, so a prefix rule on them would allow anything.
    private static let commandCarriers: Set<String> = [
        "sh", "bash", "zsh", "fish", "env", "sudo", "doas", "eval", "exec", "xargs", "nohup", "time",
        "command", "builtin", "osascript", "python", "python3", "node", "ruby", "perl", "php", "deno", "bun",
    ]

    private static func bashDangerReason(for command: String) -> String? {
        for entry in bashDangerSubstrings {
            if command.contains(entry.pattern) {
                return entry.reason
            }
        }
        for entry in bashDangerPhrasesCaseInsensitive {
            if command.localizedCaseInsensitiveContains(entry.pattern) {
                return entry.reason
            }
        }
        if command.contains(sqlTruncateStatement) {
            return String(localized: "Truncates SQL table")
        }
        if (" " + command + " ").contains(" dd ") {
            return String(localized: "Writes raw blocks (dd)")
        }
        return nil
    }

    private static func extractPathArguments(from toolInput: [String: Any]?, keys: [String]) -> [String] {
        guard let toolInput else { return [] }
        return keys.compactMap { key in
            guard let raw = toolInput[key] as? String else { return nil }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
    }

    private static func globPatternMayEscapeCwd(_ pattern: String, cwd: String, home: String) -> Bool {
        if pattern.hasPrefix("~") {
            return !isPathInsideCwd(pattern, cwd: cwd, home: home)
        }
        if pattern.hasPrefix("/") {
            return !isPathInsideCwd(pattern, cwd: cwd, home: home)
        }
        return pattern.split(separator: "/").contains("..")
    }

    static func resolvePath(_ raw: String, cwd: String, home: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let expanded: String
        if trimmed == "~" {
            expanded = home
        } else if trimmed.hasPrefix("~/") {
            let trimmedHome = home.hasSuffix("/") ? String(home.dropLast()) : home
            expanded = trimmedHome + String(trimmed.dropFirst())
        } else if trimmed.hasPrefix("~") {
            return nil
        } else if trimmed.hasPrefix("/") {
            expanded = trimmed
        } else {
            guard !cwd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            let base = cwd.hasSuffix("/") ? cwd : cwd + "/"
            expanded = base + trimmed
        }

        // Follow symlinks so a link inside the project can't make ~/.ssh look like a project file.
        return resolvingSymlinksOfExistingPrefix(URL(fileURLWithPath: expanded).standardized.path)
    }

    /// `resolvingSymlinksInPath` only works for paths that exist, so resolve the deepest existing
    /// ancestor and re-append the rest (a file about to be created still gets its real parent).
    private static func resolvingSymlinksOfExistingPrefix(_ path: String) -> String {
        var existing = URL(fileURLWithPath: path)
        var rest: [String] = []
        while !FileManager.default.fileExists(atPath: existing.path), existing.path != "/" {
            rest.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        var resolved = existing.resolvingSymlinksInPath()
        for component in rest { resolved.appendPathComponent(component) }
        return resolved.path
    }

    static func isPathInsideCwd(_ rawPath: String, cwd: String, home: String) -> Bool {
        guard !cwd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let resolvedCwd = resolvePath(cwd, cwd: cwd, home: home),
              let resolvedTarget = resolvePath(rawPath, cwd: resolvedCwd, home: home) else {
            return false
        }

        if resolvedCwd == "/" {
            return resolvedTarget.hasPrefix("/")
        }
        return resolvedTarget == resolvedCwd || resolvedTarget.hasPrefix(resolvedCwd + "/")
    }

    private static func isSafeBashCommand(_ command: String, cwd: String, home: String) -> Bool {
        guard !cwd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !command.isEmpty,
              command.unicodeScalars.allSatisfy({ allowedBashScalars.contains($0) }) else {
            return false
        }

        let words = command.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard let first = words.first, !first.contains("=") else {
            return false
        }

        switch first {
        case "pwd":
            return words.count == 1
        case "ls":
            for arg in words.dropFirst() {
                if arg.hasPrefix("-") {
                    guard allowedLsFlags.contains(arg) else { return false }
                } else {
                    guard isPathInsideCwd(arg, cwd: cwd, home: home) else { return false }
                }
            }
            return true
        case "git":
            return isSafeGitCommand(words: words, cwd: cwd, home: home)
        case let cmd where readCommandTools.contains(cmd):
            return isSafeReadCommand(words: words, cwd: cwd, home: home)
        default:
            return false
        }
    }

    private static func isSafeGitCommand(words: [String], cwd: String, home: String) -> Bool {
        guard words.count >= 2 else { return false }
        let subcommand = words[1]
        let args = Array(words.dropFirst(2))

        switch subcommand {
        case "status":
            return args.allSatisfy { allowedGitStatusFlags.contains($0) }
        case "diff":
            for arg in args {
                if arg.hasPrefix("-") {
                    guard allowedGitDiffFlags.contains(arg) else { return false }
                } else {
                    guard isPathInsideCwd(arg, cwd: cwd, home: home) else { return false }
                }
            }
            return true
        case "log":
            var idx = 0
            while idx < args.count {
                let arg = args[idx]
                if arg == "--oneline" {
                    idx += 1
                } else if arg == "-n" {
                    guard idx + 1 < args.count, isDigitsOnly(args[idx + 1]) else { return false }
                    idx += 2
                } else if arg.hasPrefix("-"), arg.count > 1, isDigitsOnly(String(arg.dropFirst())) {
                    idx += 1
                } else {
                    return false
                }
            }
            return true
        case "show":
            var revisionCount = 0
            for arg in args {
                if arg == "--stat" {
                    continue
                } else if arg.hasPrefix("-") {
                    return false
                } else {
                    revisionCount += 1
                    guard revisionCount <= 1,
                          !arg.isEmpty,
                          arg.unicodeScalars.allSatisfy({ gitRevisionScalars.contains($0) }) else {
                        return false
                    }
                }
            }
            return true
        case "branch":
            return args.allSatisfy { allowedGitBranchFlags.contains($0) }
        default:
            return false
        }
    }

    private static func isSafeReadCommand(words: [String], cwd: String, home: String) -> Bool {
        var idx = 1
        var pathCount = 0
        while idx < words.count {
            let arg = words[idx]
            if arg == "-n" {
                guard idx + 1 < words.count, isDigitsOnly(words[idx + 1]) else { return false }
                idx += 2
            } else if arg == "-l" || arg == "-c" {
                idx += 1
            } else if arg.hasPrefix("-") {
                return false
            } else {
                guard isPathInsideCwd(arg, cwd: cwd, home: home) else { return false }
                pathCount += 1
                idx += 1
            }
        }
        return pathCount > 0
    }

    private static func isDigitsOnly(_ string: String) -> Bool {
        !string.isEmpty && string.unicodeScalars.allSatisfy { $0 >= "0" && $0 <= "9" }
    }
}

nonisolated enum ApprovalDecision: String, Codable, Sendable, Equatable {
    case allow
    case allowRemember = "allow_remember"
    case deny
}

nonisolated enum ApprovalActor: String, Codable, Sendable, Equatable {
    case user
    case approveAll = "approve_all"
    case collapsed
    case phone
}

nonisolated struct ApprovalRecord: Codable, Sendable, Equatable {
    let time: Date
    let provider: AgentProvider
    let sessionId: String
    let cwd: String
    let tool: String?
    let risk: PermissionRisk
    let decision: ApprovalDecision
    let by: ApprovalActor
    let summary: String
    /// The rule Claude Code would remember for this request, e.g. `Bash(npm test:*)`. Nil in older lines.
    var rule: String? = nil
    /// Where that rule would be saved (`localSettings`, `projectSettings`, ...).
    var ruleDestination: String? = nil
}

nonisolated final class ApprovalLog: @unchecked Sendable {
    static let defaultMaxFileSizeBytes: UInt64 = 5 * 1024 * 1024
    static let defaultRecentLimit = 50
    static let summaryDetailMaxLength = 120

    static let shared: ApprovalLog = {
        if NSClassFromString("XCTestCase") != nil || CaptureMode.isOn {
            return ApprovalLog(fileURL: nil)
        }
        return ApprovalLog(fileURL: defaultFileURL())
    }()

    let fileURL: URL?
    let maxFileSizeBytes: UInt64
    private let queue = DispatchQueue(label: "com.lazynotch.app.approvals-log")
    /// Tallies of the newest records, seeded off-main once and kept current by `append`. Nil until seeded.
    private let tallies = OSAllocatedUnfairLock<ApprovalHistory?>(initialState: nil)
    static let tallyRecordLimit = 1000

    init(
        fileURL: URL?,
        maxFileSizeBytes: UInt64 = ApprovalLog.defaultMaxFileSizeBytes
    ) {
        self.fileURL = fileURL
        self.maxFileSizeBytes = maxFileSizeBytes
        if fileURL != nil { seedTallies() }
    }

    /// How often the user allowed this remembered rule from the notch in this folder, when it is worth offering
    /// "Don't ask again". Memory only; nil until the first read of the log has finished.
    func standing(rule: String, cwd: String) -> Int? {
        guard fileURL != nil else { return nil }
        return tallies.withLock { $0?.standing(rule: rule, cwd: cwd) }
    }

    private func seedTallies() {
        queue.async { [self] in
            guard tallies.withLock({ $0 == nil }) else { return }
            let history = ApprovalHistory(records: readRecentLocked(limit: Self.tallyRecordLimit))
            tallies.withLock { $0 = history }
        }
    }

    static func defaultFileURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> URL {
        home
            .appendingPathComponent("Library/Application Support/lazyNotch", isDirectory: true)
            .appendingPathComponent("approvals.jsonl", isDirectory: false)
    }

    static func makeSummary(tool: String?, toolInput: [String: Any]?) -> String {
        let toolName = tool?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTool = (toolName?.isEmpty == false) ? toolName! : "Tool"

        let candidateKeys = ["command", "file_path", "notebook_path", "path", "url", "pattern"]
        let detail = candidateKeys.compactMap { key -> String? in
            guard let raw = toolInput?[key] as? String else { return nil }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }.first

        guard let detail else {
            return resolvedTool
        }

        let cappedDetail = String(detail.prefix(summaryDetailMaxLength))
        return "\(resolvedTool): \(cappedDetail)"
    }

    func append(_ record: ApprovalRecord) {
        guard let fileURL else { return }

        queue.sync {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            guard var lineData = try? encoder.encode(record) else { return }
            lineData.append(0x0A)

            let fileManager = FileManager.default
            let parent = fileURL.deletingLastPathComponent()
            do {
                try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)
                rotateIfNeeded(beforeAppendingBytes: UInt64(lineData.count), at: fileURL, fileManager: fileManager)

                if fileManager.fileExists(atPath: fileURL.path) {
                    let handle = try FileHandle(forWritingTo: fileURL)
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    try handle.write(contentsOf: lineData)
                } else {
                    try lineData.write(to: fileURL, options: .atomic)
                }
                tallies.withLock { $0?.add(record) }
            } catch {
                approvalLogLogger.error("Failed to append approval log: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func recent(limit: Int = ApprovalLog.defaultRecentLimit) -> [ApprovalRecord] {
        guard let fileURL, limit > 0 else { return [] }

        return queue.sync { readRecentLocked(limit: limit) }
    }

    /// Call only on `queue`.
    private func readRecentLocked(limit: Int) -> [ApprovalRecord] {
        guard let fileURL, limit > 0 else { return [] }
        var records = readRecordsNewestFirst(from: fileURL, limit: limit)
        if records.count < limit {
            let backupURL = Self.backupURL(for: fileURL)
            let remaining = limit - records.count
            records.append(contentsOf: readRecordsNewestFirst(from: backupURL, limit: remaining))
        }
        return records
    }

    private func rotateIfNeeded(
        beforeAppendingBytes newBytes: UInt64,
        at fileURL: URL,
        fileManager: FileManager
    ) {
        guard maxFileSizeBytes > 0,
              let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
              let existingSize = attributes[.size] as? UInt64,
              existingSize > 0,
              existingSize >= maxFileSizeBytes || existingSize + newBytes > maxFileSizeBytes else {
            return
        }

        let backup = Self.backupURL(for: fileURL)
        try? fileManager.removeItem(at: backup)
        do {
            try fileManager.moveItem(at: fileURL, to: backup)
        } catch {
            approvalLogLogger.error("Failed to rotate approval log: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func backupURL(for fileURL: URL) -> URL {
        URL(fileURLWithPath: fileURL.path + ".1")
    }

    private func readRecordsNewestFirst(from url: URL, limit: Int) -> [ApprovalRecord] {
        guard limit > 0,
              let data = try? Data(contentsOf: url),
              let content = String(data: data, encoding: .utf8) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        var parsed: [ApprovalRecord] = []
        let lines = content.split(separator: "\n", omittingEmptySubsequences: true)
        for line in lines.reversed() {
            guard let lineData = String(line).data(using: .utf8),
                  let record = try? decoder.decode(ApprovalRecord.self, from: lineData) else {
                continue
            }
            parsed.append(record)
            if parsed.count >= limit {
                break
            }
        }
        return parsed
    }
}
