import Foundation
import os

private let logger = Logger(subsystem: "com.lazynotch.app", category: "SessionPersistence")

/// What survives a relaunch of one session: identity and runtime only. Never prompt text, pending questions or tool input.
nonisolated struct PersistedSession: Codable, Equatable, Sendable {
    let provider: AgentProvider
    let sessionId: String
    let cwd: String
    let startedAt: Date
    var lastActivity: Date?
    var interactive: Bool?
    var sleeping: Bool?
    /// Saved mid-turn or at a prompt. Absent in files written before it existed, which read as busy.
    var busy: Bool?
    var transcriptPath: String?
    var processId: Int?
    var processStartedAt: TimeInterval?
    var codexOrigin: CodexOrigin?
    var hostBundleId: String?
    var herdrPaneId: String?
    var terminal: [String: String]?
    var t3ThreadId: String?
    var claudeConfigDir: String?
    var permissionMode: String?
    /// A finished turn the user hasn't seen yet; absent in files written before it existed, which read as seen.
    var unseen: UnseenFinish?

    var sessionKey: ProviderSessionKey { ProviderSessionKey(provider: provider, rawSessionId: sessionId) }
}

extension PersistedSession {
    /// Whole minutes, rounded down, so a session ticking along every second doesn't change the record (and rewrite the file) every second.
    /// A restored session reads at most a minute older, which only matters against the hours-long idle cutoff.
    static func minutePrecision(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.down) * 60)
    }

    /// A session that was waiting is saved as awake, so it restores as idle: its card and request ids died with the app.
    @MainActor init(_ session: SessionData) {
        let runtime = session.lifecycle.runtime
        self.init(
            provider: session.provider,
            sessionId: session.rawSessionId,
            cwd: session.cwd,
            startedAt: session.sessionStartTime,
            lastActivity: Self.minutePrecision(session.lastActivity),
            interactive: session.isInteractive,
            sleeping: session.task == .sleeping,
            busy: session.isProcessing || session.lifecycle.isWaitingOnUser || session.lifecycle.isUnconfirmed
                || !session.lifecycle.helpers.isEmpty || (session.task != .idle && session.task != .sleeping),
            transcriptPath: runtime.transcriptPath,
            processId: runtime.processId,
            processStartedAt: runtime.processStartedAt,
            codexOrigin: runtime.codexOrigin,
            hostBundleId: session.hostBundleIdentifier,
            herdrPaneId: runtime.herdrPaneId,
            terminal: runtime.terminal,
            t3ThreadId: runtime.t3ThreadId,
            claudeConfigDir: runtime.claudeConfigDir,
            permissionMode: session.permissionMode,
            unseen: session.unseen
        )
    }
}

enum SessionPersistence {
    static let currentVersion = 1
    /// The age cap for a pid-less record when the sleep-retirement setting is "Never".
    static let neverRetireAgeCap: TimeInterval = 24 * 3600

    static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("lazyNotch", isDirectory: true)
            .appendingPathComponent("sessions.json")
    }

    private struct Header: Decodable { let version: Int }
    private struct File: Codable {
        var version: Int
        var savedAt: Date
        var sessions: [PersistedSession]
    }

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// The records worth restoring. Never throws. A corrupt or unknown-version file is moved to `sessions.json.bad`
    /// (so the next save cannot silently overwrite it) and reads as empty.
    /// `isAlive(pid, startedAt)` says whether that very process is still running.
    static func load(
        from url: URL = defaultURL,
        now: Date = Date(),
        isAlive: (Int, TimeInterval) -> Bool,
        maxIdleAge: TimeInterval,
        excludedAccountKeys: Set<String> = []
    ) -> [PersistedSession] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let header = try? decoder().decode(Header.self, from: data), header.version == currentVersion,
              let file = try? decoder().decode(File.self, from: data) else {
            logger.error("Ignoring unreadable sessions file; moving it aside")
            moveAside(url)
            return []
        }
        return file.sessions.filter { record in
            if record.provider.capabilities.accounts,
               let directory = SessionData.claudeConfigDirectory(transcriptPath: record.transcriptPath, rawConfigDir: record.claudeConfigDir),
               excludedAccountKeys.contains(ClaudeAccountStore.key(for: directory)) {
                return false
            }
            // A pid without a recorded start time can't be checked for reuse, so it counts as no pid.
            if let pid = record.processId, let started = record.processStartedAt {
                return isAlive(pid, started)
            }
            return now.timeIntervalSince(record.lastActivity ?? record.startedAt) < maxIdleAge
        }
    }

    /// Atomic (temp file, then rename) and mode 0600 from the first byte. Returns false when it could not write.
    @discardableResult
    static func save(_ records: [PersistedSession], to url: URL = defaultURL, now: Date = Date()) -> Bool {
        do {
            let data = try encoder().encode(File(version: currentVersion, savedAt: now, sessions: records))
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let temp = url.appendingPathExtension("tmp")
            try? FileManager.default.removeItem(at: temp)
            guard FileManager.default.createFile(atPath: temp.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            guard rename(temp.path, url.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            return true
        } catch {
            logger.error("Could not save sessions: \(error.localizedDescription)")
            return false
        }
    }

    private static func moveAside(_ url: URL) {
        let bad = url.appendingPathExtension("bad")
        try? FileManager.default.removeItem(at: bad)
        try? FileManager.default.moveItem(at: url, to: bad)
    }
}
