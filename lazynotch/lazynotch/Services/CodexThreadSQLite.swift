import Foundation
import os

nonisolated struct CodexThreadMetadata: Sendable, Equatable {
    let title: String?
    let archived: Bool
}

nonisolated struct CodexThreadMetadataRequest: Sendable, Equatable {
    let sessionKey: ProviderSessionKey
    let transcriptPath: String
}

nonisolated struct CodexThreadMetadataUpdate: Sendable, Equatable {
    let sessionKey: ProviderSessionKey
    let transcriptPath: String
    let metadata: CodexThreadMetadata?
    let transcriptExists: Bool
}

nonisolated struct CodexCompactionSignal: Sendable, Equatable {
    let observedAt: Date
    let totalUsageTokens: Int
    let estimatedTokenCount: Int?
    let autoCompactLimit: Int
    let tokenLimitReached: Bool
}

nonisolated struct CodexCompactionSignalRequest: Sendable, Equatable {
    let sessionKey: ProviderSessionKey
    let threadId: String
}

nonisolated struct CodexCompactionSignalUpdate: Sendable, Equatable {
    let sessionKey: ProviderSessionKey
    let signal: CodexCompactionSignal?
}

nonisolated final class CodexSQLiteURLCache: Sendable {
    private struct Entry {
        let url: URL
        let cachedAt: Date
    }

    static let shared = CodexSQLiteURLCache(
        ttl: 60,
        list: { CodexFileSystem.scanLatestSQLiteURL(prefix: $0) },
        fileExists: { FileManager.default.fileExists(atPath: $0.path) },
        now: { Date() }
    )

    private let ttl: TimeInterval
    private let list: @Sendable (String) -> URL?
    private let fileExists: @Sendable (URL) -> Bool
    private let now: @Sendable () -> Date
    private let entries = OSAllocatedUnfairLock<[String: Entry]>(initialState: [:])

    init(
        ttl: TimeInterval,
        list: @escaping @Sendable (String) -> URL?,
        fileExists: @escaping @Sendable (URL) -> Bool,
        now: @escaping @Sendable () -> Date
    ) {
        self.ttl = ttl
        self.list = list
        self.fileExists = fileExists
        self.now = now
    }

    func url(prefix: String) -> URL? {
        let currentTime = now()
        if let entry = entries.withLock({ $0[prefix] }),
           currentTime.timeIntervalSince(entry.cachedAt) < ttl,
           fileExists(entry.url) {
            return entry.url
        }

        let resolved = list(prefix)
        entries.withLock { state in
            state[prefix] = resolved.map { Entry(url: $0, cachedAt: currentTime) }
        }
        return resolved
    }
}

nonisolated enum CodexFileSystem {
    static let sqliteSeparator = "\u{1F}"

    private static var codexDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex", isDirectory: true)
    }

    static func latestSQLiteURL(prefix: String) -> URL? {
        CodexSQLiteURLCache.shared.url(prefix: prefix)
    }

    static func scanLatestSQLiteURL(prefix: String) -> URL? {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: codexDirectoryURL,
            includingPropertiesForKeys: nil
        ) else {
            return nil
        }

        return entries.compactMap { url -> (version: Int, url: URL)? in
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix(prefix),
                  url.pathExtension == "sqlite",
                  let version = Int(name.dropFirst(prefix.count)) else {
                return nil
            }
            return (version, url)
        }
        .max { lhs, rhs in lhs.version < rhs.version }?
        .url
    }

    /// An app that closed cleanly leaves no -wal file, and sqlite3 can't open its WAL database read-only without one.
    /// `immutable` skips that step and all locking, which is safe only here: in WAL mode, no -wal means nobody is writing.
    private static func isClosedWALDatabase(_ path: String) -> Bool {
        guard !FileManager.default.fileExists(atPath: path + "-wal"),
              let header = try? FileHandle(forReadingFrom: URL(fileURLWithPath: path)).read(upToCount: 20),
              header.count == 20 else { return false }
        return header[19] == 2 // The file format's "read version": 2 is WAL, 1 is a rollback journal.
    }

    /// Reads another app's database and never writes to it.
    static func runSQLite(query: String, databasePath: String) -> String? {
        let database = isClosedWALDatabase(databasePath)
            ? URL(fileURLWithPath: databasePath).absoluteString + "?immutable=1"
            : databasePath
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-readonly", "-batch", "-noheader", "-separator", sqliteSeparator, database, query]

        let stdoutPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return nil
        }

        // Drain stdout before waiting so sqlite3 cannot block on a full pipe
        // while lazyNotch waits for the process to exit.
        let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            return nil
        }

        let output = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return output?.isEmpty == false ? output : nil
    }
}

nonisolated enum CodexThreadMetadataResolver {
    private static var stateURL: URL? {
        CodexFileSystem.latestSQLiteURL(prefix: "state_")
    }

    // WHY: One sqlite3 spawn resolves every tracked session; the monitor loop
    // calls this on a 5s cadence, so per-session spawns multiply quickly.
    static func metadata(forTranscriptPaths transcriptPaths: [String]) -> [String: CodexThreadMetadata] {
        let requestedPaths = transcriptPaths.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !requestedPaths.isEmpty,
              let stateURL,
              FileManager.default.fileExists(atPath: stateURL.path) else {
            return [:]
        }

        let query = threadsQuery(matchingTranscriptPaths: requestedPaths)
        guard let output = CodexFileSystem.runSQLite(query: query, databasePath: stateURL.path) else {
            return [:]
        }

        return metadata(fromSQLiteOutput: output, matchingTranscriptPaths: requestedPaths)
    }

    static func metadata(
        fromSQLiteOutput output: String,
        matchingTranscriptPaths transcriptPaths: [String]
    ) -> [String: CodexThreadMetadata] {
        var metadataByPath: [String: CodexThreadMetadata] = [:]
        for transcriptPath in transcriptPaths {
            let trimmedPath = transcriptPath.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedPath.isEmpty else { continue }
            metadataByPath[transcriptPath] = metadata(
                fromSQLiteOutput: output,
                matchingTranscriptPath: trimmedPath
            )
        }
        return metadataByPath
    }

    // WHY: Dumping every thread row makes the periodic monitor loop re-parse the
    // whole table; filtering in SQLite keeps the output to the tracked sessions'
    // row(s) while still resolving every session in one sqlite invocation.
    static func threadsQuery(matchingTranscriptPaths transcriptPaths: [String]) -> String {
        let trimmedPaths = transcriptPaths
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let rolloutLiterals = trimmedPaths.map { "'\(sqlEscaped($0))'" }
        let threadIdLiterals = trimmedPaths.compactMap(codexThreadId).map { "'\(sqlEscaped($0))'" }

        var conditions = ["rollout_path IN (\(rolloutLiterals.joined(separator: ", ")))"]
        if !threadIdLiterals.isEmpty {
            conditions.append("id IN (\(threadIdLiterals.joined(separator: ", ")))")
        }

        return "SELECT id, rollout_path, hex(title), archived FROM threads " +
            "WHERE \(conditions.joined(separator: " OR "));"
    }

    private static func sqlEscaped(_ value: String) -> String {
        value.replacingOccurrences(of: "'", with: "''")
    }

    static func metadata(fromSQLiteOutput output: String, matchingTranscriptPath transcriptPath: String) -> CodexThreadMetadata? {
        let threadId = codexThreadId(from: transcriptPath)

        for row in output.split(separator: "\n", omittingEmptySubsequences: false) {
            let parts = row.split(separator: Character(CodexFileSystem.sqliteSeparator), omittingEmptySubsequences: false)
            guard parts.count >= 4 else { continue }

            let rowId = String(parts[0])
            let rolloutPath = String(parts[1])
            let matchesThreadId = threadId.map { $0 == rowId } ?? false
            guard rolloutPath == transcriptPath || matchesThreadId else { continue }

            let title = decodeHexString(String(parts[2]))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let archived = String(parts[3]).trimmingCharacters(in: .whitespacesAndNewlines) != "0"

            return CodexThreadMetadata(
                title: title?.isEmpty == false ? title : nil,
                archived: archived
            )
        }

        return nil
    }

    private static func codexThreadId(from transcriptPath: String) -> String? {
        let fileName = URL(fileURLWithPath: transcriptPath).deletingPathExtension().lastPathComponent
        let components = fileName.split(separator: "-")
        guard components.count >= 5 else { return nil }

        let idComponents = components.suffix(5)
        let id = idComponents.joined(separator: "-")
        return id.count == 36 ? id : nil
    }

    private static func decodeHexString(_ hexString: String) -> String? {
        guard !hexString.isEmpty, hexString.count.isMultiple(of: 2) else { return nil }

        var bytes: [UInt8] = []
        bytes.reserveCapacity(hexString.count / 2)

        var index = hexString.startIndex
        while index < hexString.endIndex {
            let nextIndex = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<nextIndex], radix: 16) else {
                return nil
            }
            bytes.append(byte)
            index = nextIndex
        }

        return String(bytes: bytes, encoding: .utf8)
    }
}

// WHY: Codex does not currently emit a documented compaction hook, and the
// rollout JSONL exposes token counts but not a stable "compacting" state. Until
// there is a public event, use Codex's local token-usage log as a best-effort
// internal signal and fail closed if its shape changes.
nonisolated enum CodexCompactionSignalResolver {
    private static var logsURL: URL? {
        CodexFileSystem.latestSQLiteURL(prefix: "logs_")
    }

    static func latestSignals(threadIds: [String]) -> [String: CodexCompactionSignal] {
        let validThreadIds = Array(Set(threadIds.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }))
            .filter { UUID(uuidString: $0) != nil }

        guard !validThreadIds.isEmpty,
              let logsURL,
              FileManager.default.fileExists(atPath: logsURL.path) else {
            return [:]
        }

        let threadIdList = validThreadIds
            .map { "'\($0.replacingOccurrences(of: "'", with: "''"))'" }
            .joined(separator: ", ")
        let query = """
        SELECT thread_id, ts, ts_nanos, feedback_log_body
        FROM (
            SELECT thread_id, ts, ts_nanos, feedback_log_body,
                   ROW_NUMBER() OVER (
                       PARTITION BY thread_id
                       ORDER BY ts DESC, ts_nanos DESC, id DESC
                   ) AS row_number
            FROM logs
            WHERE thread_id IN (\(threadIdList))
              AND target = 'codex_core::session::turn'
              AND feedback_log_body LIKE '%post sampling token usage%'
        )
        WHERE row_number = 1;
        """

        guard let output = CodexFileSystem.runSQLite(query: query, databasePath: logsURL.path) else {
            return [:]
        }

        return latestSignals(fromSQLiteOutput: output)
    }

    static func latestSignals(fromSQLiteOutput output: String) -> [String: CodexCompactionSignal] {
        var signals: [String: CodexCompactionSignal] = [:]

        for row in output.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = row.split(separator: Character(CodexFileSystem.sqliteSeparator), maxSplits: 3, omittingEmptySubsequences: false)
            guard parts.count == 4,
                  UUID(uuidString: String(parts[0])) != nil,
                  let seconds = TimeInterval(String(parts[1])),
                  let nanoseconds = TimeInterval(String(parts[2])),
                  let signal = parseLogBody(
                    String(parts[3]),
                    observedAt: Date(timeIntervalSince1970: seconds + (nanoseconds / 1_000_000_000))
                  ) else {
                continue
            }

            signals[String(parts[0])] = signal
        }

        return signals
    }

    private static func parseLogBody(_ body: String, observedAt: Date) -> CodexCompactionSignal? {
        guard let totalUsageTokens = intValue(named: "total_usage_tokens", in: body),
              let autoCompactLimit = intValue(named: "auto_compact_limit", in: body),
              let tokenLimitReached = boolValue(named: "token_limit_reached", in: body) else {
            return nil
        }

        return CodexCompactionSignal(
            observedAt: observedAt,
            totalUsageTokens: totalUsageTokens,
            estimatedTokenCount: optionalIntValue(named: "estimated_token_count", in: body),
            autoCompactLimit: autoCompactLimit,
            tokenLimitReached: tokenLimitReached
        )
    }

    private static func intValue(named name: String, in text: String) -> Int? {
        guard let range = text.range(
            of: "\\b\(name)=([0-9]+)",
            options: .regularExpression
        ) else {
            return nil
        }

        let value = text[range].dropFirst(name.count + 1)
        return Int(value)
    }

    private static func optionalIntValue(named name: String, in text: String) -> Int? {
        guard let range = text.range(
            of: "\\b\(name)=Some\\(([0-9]+)\\)",
            options: .regularExpression
        ) else {
            return nil
        }

        let matched = text[range]
        let prefix = "\(name)=Some("
        return Int(matched.dropFirst(prefix.count).dropLast())
    }

    private static func boolValue(named name: String, in text: String) -> Bool? {
        guard let range = text.range(
            of: "\\b\(name)=(true|false)",
            options: .regularExpression
        ) else {
            return nil
        }

        return text[range].hasSuffix("true")
    }

}
