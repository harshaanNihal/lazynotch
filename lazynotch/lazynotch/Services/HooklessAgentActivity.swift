import Darwin
import Foundation

/// Live state read from an unhooked Claude process's session and transcript files (opt-in only).
nonisolated struct HooklessActivity: Equatable, Sendable {
    let sessionId: String?
    let sessionName: String?
    let startedAt: Date?
    let mood: PetMood?
    let model: String?
    let contextTokens: Int?
    let lastPrompt: String?
    let lastReply: String?

    @MainActor var shortModelName: String? {
        guard let model, !model.isEmpty else { return nil }
        return CostStatFormatter.modelName(CostPricing.normalizeClaudeModel(model))
    }
}

nonisolated struct ClaudeProcessSession: Equatable, Sendable {
    let sessionId: String?
    let name: String?
    let startedAt: Date?
    let status: String?
    let procStart: Date
}

nonisolated struct TranscriptPathCacheKey: Hashable, Sendable {
    let configDir: String?
    let sessionId: String
}

/// Reads `<configDir>/sessions/<pid>.json` and locates `<configDir>/projects/*/<sessionId>.jsonl`.
/// Never reads `sessions/*.key` files.
nonisolated enum ClaudeProcessSessionReader {
    static let staleProcessStartTolerance: TimeInterval = 2.0

    private static let procStartFormatterLock = NSLock()
    private static let procStartFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE MMM d HH:mm:ss yyyy"
        return formatter
    }()

    static func defaultClaudeDirectory() -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true)
    }

    static func configDirectoryURL(
        configDir: String?,
        defaultConfigDir: URL = defaultClaudeDirectory()
    ) -> URL {
        if let configDir, !configDir.isEmpty {
            return URL(fileURLWithPath: configDir, isDirectory: true)
        }
        return defaultConfigDir
    }

    static func processStart(pid: pid_t) -> Date? {
        guard pid > 1 else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        let result = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size)
        guard result == size, info.pbi_start_tvsec > 0 else { return nil }
        return Date(
            timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000.0
        )
    }

    static func parseProcStart(_ raw: String) -> Date? {
        let normalized = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !normalized.isEmpty else { return nil }
        procStartFormatterLock.lock()
        defer { procStartFormatterLock.unlock() }
        return procStartFormatter.date(from: normalized)
    }

    static func read(
        pid: pid_t,
        configDir: String?,
        processStart: Date?,
        defaultConfigDir: URL = defaultClaudeDirectory()
    ) -> ClaudeProcessSession? {
        guard let processStart else { return nil }
        let sessionURL = configDirectoryURL(configDir: configDir, defaultConfigDir: defaultConfigDir)
            .appendingPathComponent("sessions", isDirectory: true)
            .appendingPathComponent("\(pid).json", isDirectory: false)
        guard let data = try? Data(contentsOf: sessionURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawProcStart = json["procStart"] as? String,
              let parsedProcStart = parseProcStart(rawProcStart),
              abs(parsedProcStart.timeIntervalSince(processStart)) <= staleProcessStartTolerance else {
            return nil
        }

        return ClaudeProcessSession(
            sessionId: nonEmpty(json["sessionId"] as? String),
            name: nonEmpty(json["name"] as? String),
            startedAt: parseEpochMillis(json["startedAt"]),
            status: nonEmpty(json["status"] as? String),
            procStart: parsedProcStart
        )
    }

    static func mood(forStatus status: String?) -> PetMood? {
        guard let normalized = status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !normalized.isEmpty else {
            return nil
        }
        if normalized == "busy" { return .working }
        if normalized == "idle" { return .idle }
        if normalized == "waiting" || normalized == "needs_user" || normalized == "blocked" || normalized.contains("need") {
            return .needsYou
        }
        return nil
    }

    static func transcriptURL(
        sessionId: String,
        configDir: String?,
        defaultConfigDir: URL = defaultClaudeDirectory()
    ) -> URL? {
        guard !sessionId.isEmpty,
              !sessionId.contains("/"),
              !sessionId.contains("..") else {
            return nil
        }
        let projectsURL = configDirectoryURL(configDir: configDir, defaultConfigDir: defaultConfigDir)
            .appendingPathComponent("projects", isDirectory: true)
        let fm = FileManager.default
        guard let projectDirs = try? fm.contentsOfDirectory(
            at: projectsURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        let filename = "\(sessionId).jsonl"
        for dir in projectDirs {
            let isDir = (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let candidate = dir.appendingPathComponent(filename, isDirectory: false)
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private static func parseEpochMillis(_ value: Any?) -> Date? {
        guard let millis = (value as? NSNumber)?.doubleValue, millis > 0 else {
            return nil
        }
        return Date(timeIntervalSince1970: millis / 1000.0)
    }
}

nonisolated struct TranscriptTailResult: Equatable, Sendable {
    let lastPrompt: String?
    let lastReply: String?
    let model: String?
    let contextTokens: Int?
}

nonisolated struct TranscriptFileStamp: Equatable, Sendable {
    let size: UInt64
    let mtime: TimeInterval
}

nonisolated struct CachedTranscriptTail: Equatable, Sendable {
    let stamp: TranscriptFileStamp
    let result: TranscriptTailResult
}

/// Stateless reader for the tail of a Claude `.jsonl` transcript.
nonisolated enum TranscriptTail {
    static let defaultMaxBytes = 256_000
    static let maxReplyCharacters = 300

    static func read(path: String, maxBytes: Int = defaultMaxBytes) -> TranscriptTailResult? {
        guard maxBytes > 0,
              let handle = FileHandle(forReadingAtPath: path) else {
            return nil
        }
        defer { try? handle.close() }
        guard let fileSize = try? handle.seekToEnd() else { return nil }
        let limit = UInt64(maxBytes)
        let offset = fileSize > limit ? fileSize - limit : 0
        do {
            try handle.seek(toOffset: offset)
        } catch {
            return nil
        }
        guard let data = try? handle.readToEnd() else { return nil }
        return parse(tail: String(decoding: data, as: UTF8.self))
    }

    static func fileStamp(at path: String) -> TranscriptFileStamp? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let size = (attrs[.size] as? NSNumber)?.uint64Value else {
            return nil
        }
        let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return TranscriptFileStamp(size: size, mtime: mtime)
    }

    static func readCached(
        path: String,
        previousCache: [String: CachedTranscriptTail],
        nextCache: inout [String: CachedTranscriptTail],
        maxBytes: Int = defaultMaxBytes,
        readTail: (String, Int) -> TranscriptTailResult? = TranscriptTail.read(path:maxBytes:),
        statFile: (String) -> TranscriptFileStamp? = TranscriptTail.fileStamp(at:)
    ) -> TranscriptTailResult? {
        if let alreadyCached = nextCache[path] {
            return alreadyCached.result
        }
        guard let stamp = statFile(path) else { return nil }
        if let cached = previousCache[path], cached.stamp == stamp {
            nextCache[path] = cached
            return cached.result
        }
        guard let result = readTail(path, maxBytes) else { return nil }
        nextCache[path] = CachedTranscriptTail(stamp: stamp, result: result)
        return result
    }

    static func parse(tail: String) -> TranscriptTailResult {
        var lastPrompt: String?
        var lastReply: String?
        var model: String?
        var contextTokens: Int?

        for line in tail.split(separator: "\n").reversed() {
            if lastPrompt != nil && model != nil && contextTokens != nil {
                break
            }
            guard line.contains("\"user\"") || line.contains("\"assistant\""),
                  let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let type = json["type"] as? String else {
                continue
            }

            if type == "user", lastPrompt == nil {
                if let prompt = ClaudeLastPromptReader.extractUserPrompt(from: json) {
                    lastPrompt = String(prompt.prefix(SessionData.storedPromptMaxLength))
                }
            } else if type == "assistant" {
                guard json["isMeta"] as? Bool != true,
                      json["isSidechain"] as? Bool != true,
                      let message = json["message"] as? [String: Any],
                      message["model"] as? String != "<synthetic>" else {
                    continue
                }
                if model == nil, let rawModel = message["model"] as? String, !rawModel.isEmpty {
                    model = rawModel
                }
                // Only take a reply that followed the latest prompt; once the prompt is found, stop looking.
                if lastPrompt == nil, lastReply == nil, let reply = extractAssistantReply(from: message) {
                    lastReply = String(reply.prefix(maxReplyCharacters))
                }
                if contextTokens == nil,
                   let usage = message["usage"] as? [String: Any] {
                    contextTokens = extractContextTokens(from: usage)
                }
            }
        }

        return TranscriptTailResult(
            lastPrompt: lastPrompt,
            lastReply: lastReply,
            model: model,
            contextTokens: contextTokens
        )
    }

    private static func extractAssistantReply(from message: [String: Any]) -> String? {
        var parts: [String] = []
        if let text = message["content"] as? String {
            if !text.hasPrefix("<command-name>"), !text.hasPrefix("[Request interrupted") {
                parts.append(text)
            }
        } else if let blocks = message["content"] as? [[String: Any]] {
            for block in blocks where block["type"] as? String == "text" {
                if let text = block["text"] as? String, !text.hasPrefix("[Request interrupted") {
                    parts.append(text)
                }
            }
        }
        let joined = parts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : joined
    }

    private static func extractContextTokens(from usage: [String: Any]) -> Int? {
        let keys = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
        let counts = keys.compactMap { (usage[$0] as? NSNumber)?.intValue }
        return counts.isEmpty ? nil : counts.reduce(0, +)
    }
}

/// Coordinates opt-in, excluded-account, session-file, and transcript-tail checks for unhooked Claude processes.
nonisolated enum HooklessAgentActivityReader {
    static func readActivity(
        pid: pid_t,
        agentName: String,
        configDirEnv: ClaudeConfigEnv,
        processCwd: String,
        processStart: Date?,
        excludedKeys: Set<String>,
        optInEnabled: Bool,
        defaultConfigDir: URL = ClaudeProcessSessionReader.defaultClaudeDirectory(),
        previousTranscriptCache: [String: CachedTranscriptTail] = [:],
        nextTranscriptCache: inout [String: CachedTranscriptTail],
        previousPathCache: [TranscriptPathCacheKey: URL] = [:],
        nextPathCache: inout [TranscriptPathCacheKey: URL],
        readSession: (pid_t, String?, Date?, URL) -> ClaudeProcessSession? = { pid, configDir, start, defaultDir in
            ClaudeProcessSessionReader.read(pid: pid, configDir: configDir, processStart: start, defaultConfigDir: defaultDir)
        },
        findTranscript: (String, String?, URL) -> URL? = { sessionId, configDir, defaultDir in
            ClaudeProcessSessionReader.transcriptURL(sessionId: sessionId, configDir: configDir, defaultConfigDir: defaultDir)
        },
        readTail: (String, Int) -> TranscriptTailResult? = TranscriptTail.read(path:maxBytes:),
        statFile: (String) -> TranscriptFileStamp? = TranscriptTail.fileStamp(at:),
        fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> HooklessActivity? {
        guard optInEnabled,
              agentName == "claude",
              !ProcessDiscoveryService.shouldSkipClaude(
                  configDir: configDirEnv,
                  processCwd: processCwd,
                  excludedKeys: excludedKeys,
                  defaultClaudeDirectory: defaultConfigDir
              ) else {
            return nil
        }

        let resolvedConfigDir = ProcessDiscoveryService.resolvedConfigDirectory(
            for: configDirEnv,
            processCwd: processCwd
        )

        guard let session = readSession(pid, resolvedConfigDir, processStart, defaultConfigDir) else {
            return nil
        }

        let tail: TranscriptTailResult?
        if let sessionId = session.sessionId,
           let transcriptURL = resolvedTranscriptURL(
               sessionId: sessionId,
               configDir: resolvedConfigDir,
               defaultConfigDir: defaultConfigDir,
               previousPathCache: previousPathCache,
               nextPathCache: &nextPathCache,
               findTranscript: findTranscript,
               fileExists: fileExists
           ) {
            tail = TranscriptTail.readCached(
                path: transcriptURL.path,
                previousCache: previousTranscriptCache,
                nextCache: &nextTranscriptCache,
                readTail: readTail,
                statFile: statFile
            )
        } else {
            tail = nil
        }

        return HooklessActivity(
            sessionId: session.sessionId,
            sessionName: session.name,
            startedAt: session.startedAt,
            mood: ClaudeProcessSessionReader.mood(forStatus: session.status),
            model: tail?.model,
            contextTokens: tail?.contextTokens,
            lastPrompt: tail?.lastPrompt,
            lastReply: tail?.lastReply
        )
    }

    private static func resolvedTranscriptURL(
        sessionId: String,
        configDir: String?,
        defaultConfigDir: URL,
        previousPathCache: [TranscriptPathCacheKey: URL],
        nextPathCache: inout [TranscriptPathCacheKey: URL],
        findTranscript: (String, String?, URL) -> URL?,
        fileExists: (String) -> Bool
    ) -> URL? {
        let key = TranscriptPathCacheKey(configDir: configDir, sessionId: sessionId)
        if let cached = nextPathCache[key], fileExists(cached.path) {
            return cached
        }
        if let previous = previousPathCache[key], fileExists(previous.path) {
            nextPathCache[key] = previous
            return previous
        }
        guard let found = findTranscript(sessionId, configDir, defaultConfigDir) else {
            return nil
        }
        nextPathCache[key] = found
        return found
    }
}
