import CryptoKit
import Foundation

nonisolated struct ParseResult: Sendable {
    let messages: [AssistantMessage]
    let interrupted: Bool
    let events: [AgentObservation.Kind]
    /// Speed of the newest Claude reply in this chunk; nil when no reply reported one.
    let isFastMode: Bool?
    /// Context the newest main-thread Claude reply was sent with; nil when no reply reported usage.
    let contextTokens: Int?
    /// Largest context among this chunk's main-thread replies, so a compact doesn't hide a bigger window.
    let peakContextTokens: Int?
    /// This was the session's first read, with no cursor: it replays history rather than reporting live activity.
    let isCatchUp: Bool
    /// Codex helpers this parent's transcript says started or were given more to do.
    let helpers: [CodexSubagent]

    init(
        messages: [AssistantMessage],
        interrupted: Bool,
        events: [AgentObservation.Kind] = [],
        isFastMode: Bool? = nil,
        contextTokens: Int? = nil,
        peakContextTokens: Int? = nil,
        isCatchUp: Bool = false,
        helpers: [CodexSubagent] = []
    ) {
        self.isCatchUp = isCatchUp
        self.helpers = helpers
        self.messages = messages
        self.interrupted = interrupted
        self.events = events
        self.isFastMode = isFastMode
        self.contextTokens = contextTokens
        self.peakContextTokens = peakContextTokens
    }
}

/// A Codex helper (subagent) its parent's transcript says has started or been given more to do.
nonisolated struct CodexSubagent: Equatable, Sendable {
    let threadId: String
    let name: String?
}

nonisolated private struct CodexToolCall: Sendable {
    let tool: String
    let input: [String: AnyCodable]?
    let requiresApproval: Bool
}

actor ConversationParser {
    static let shared = ConversationParser()
    nonisolated static let defaultClaudeProjectsRootPath = "\(NSHomeDirectory())/.claude/projects"
    private static let claudeProjectsRootPathLock = NSLock()
    nonisolated(unsafe) private static var lockedClaudeProjectsRootPath = defaultClaudeProjectsRootPath
    nonisolated static var claudeProjectsRootPath: String {
        get {
            claudeProjectsRootPathLock.lock()
            defer { claudeProjectsRootPathLock.unlock() }
            return lockedClaudeProjectsRootPath
        }
        set {
            claudeProjectsRootPathLock.lock()
            defer { claudeProjectsRootPathLock.unlock() }
            lockedClaudeProjectsRootPath = newValue
        }
    }

    private struct TranscriptCursor {
        var offset: UInt64 = 0
        var seenMessages: Set<String> = []
        var seenEvents: Set<String> = []
        var codexToolCalls: [String: CodexToolCall] = [:]
        /// Where a Codex helper's own records begin; its transcript opens with a copy of its parent's.
        var codexHelperHistoryStart: Int?
        /// Survives truncation and position marks: the extended-window search runs once per session.
        var searchedExtendedWindow = false
    }

    private struct UsageAccumulator {
        var isFastMode: Bool?
        var contextTokens: Int?
        var peakContextTokens: Int?

        mutating func fold(_ usage: (speed: String?, contextTokens: Int?)) {
            if let speed = usage.speed { isFastMode = speed == "fast" }
            if let tokens = usage.contextTokens {
                contextTokens = tokens
                peakContextTokens = max(peakContextTokens ?? 0, tokens)
            }
        }
    }

    private var cursors: [String: TranscriptCursor] = [:]

    private static let emptyResult = ParseResult(messages: [], interrupted: false, events: [])
    private static let newline = UInt8(ascii: "\n")

    nonisolated static func configureClaudeProjectsRootPath(using claudeConfig: ClaudeConfigDirectoryResolution) {
        claudeProjectsRootPath = claudeConfig.projectsDirectoryURL.path
    }

    nonisolated static func resolvedTranscriptPath(
        for provider: AgentProvider,
        sessionId: String,
        cwd: String,
        transcriptPath: String?
    ) -> String? {
        if let trimmedPath = transcriptPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !trimmedPath.isEmpty {
            return trimmedPath
        }

        guard provider.capabilities.derivedTranscriptFallback else {
            return nil
        }

        return derivedClaudeTranscriptPath(sessionId: sessionId, cwd: cwd)
    }

    func parseIncremental(sessionKey: ProviderSessionKey, transcriptPath: String) -> ParseResult {
        let stateKey = Self.stateKey(for: sessionKey)

        guard FileManager.default.fileExists(atPath: transcriptPath) else {
            return Self.emptyResult
        }

        guard let fileHandle = FileHandle(forReadingAtPath: transcriptPath) else {
            return Self.emptyResult
        }
        defer { try? fileHandle.close() }

        let fileSize: UInt64
        do {
            fileSize = try fileHandle.seekToEnd()
        } catch {
            return Self.emptyResult
        }

        let isCatchUp = cursors[stateKey] == nil
        var cursor = cursors[stateKey] ?? TranscriptCursor()

        if fileSize < cursor.offset {
            cursor = TranscriptCursor(searchedExtendedWindow: cursor.searchedExtendedWindow)
        }
        // A first read only needs the latest replies, so skip a long history.
        var currentOffset = cursors[stateKey] == nil && fileSize > Self.positionMarkTailBytes
            ? fileSize - Self.positionMarkTailBytes
            : cursor.offset
        let startsMidFile = currentOffset > cursor.offset

        if fileSize == currentOffset {
            return Self.emptyResult
        }
        // A helper's transcript says where its own records begin in its first line, which a tail read skips.
        if isCatchUp, sessionKey.provider.integration.transcriptFormat == .codexRollout {
            cursor.codexHelperHistoryStart = Self.firstLine(of: fileHandle).flatMap(Self.codexHelperHistoryStart(from:))
        }

        do {
            try fileHandle.seek(toOffset: currentOffset)
        } catch {
            return Self.emptyResult
        }

        // Writers can flush one JSONL line across several writes, so leave an unterminated tail for the next read.
        guard var newData = try? fileHandle.readToEnd() else { return Self.emptyResult }
        if startsMidFile {
            // The first line of a tail read is cut off.
            guard let firstNewline = newData.firstIndex(of: Self.newline) else { return Self.emptyResult }
            currentOffset += UInt64(newData.distance(from: newData.startIndex, to: firstNewline) + 1)
            newData = newData[newData.index(after: firstNewline)...]
        }
        guard let lastNewline = newData.lastIndex(of: Self.newline) else {
            return Self.emptyResult
        }
        let completeData = newData[newData.startIndex...lastNewline]
        guard let newContent = String(data: completeData, encoding: .utf8) else {
            return Self.emptyResult
        }

        var messages: [AssistantMessage] = []
        var events: [AgentObservation.Kind] = []
        var interrupted = false
        var helpers: [CodexSubagent] = []
        var usageFold = UsageAccumulator()
        let lines = newContent.components(separatedBy: "\n")

        let format = sessionKey.provider.integration.transcriptFormat
        for line in lines where !line.isEmpty {
            switch format {
            case .claudeJSONL:
                if !interrupted &&
                    line.contains("\"type\":\"user\"") &&
                    line.contains("\"text\":\"[Request interrupted by user") {
                    interrupted = true
                }

                guard let json = Self.decodeClaudeAssistantLine(line) else { continue }
                if let usage = Self.parseClaudeReplyUsage(from: json) { usageFold.fold(usage) }

                guard let message = Self.parseClaudeAssistantMessage(from: json) else { continue }
                guard !cursor.seenMessages.contains(message.id) else { continue }

                cursor.seenMessages.insert(message.id)
                messages.append(message)

            case .codexRollout:
                guard let lineData = line.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else {
                    continue
                }

                if let historyStart = cursor.codexHelperHistoryStart {
                    // A helper's own transcript: skip the copy of its parent's history, and report its turns.
                    guard let ordinal = json["ordinal"] as? Int, ordinal >= historyStart else { continue }
                    if let (id, kind) = Self.parseCodexHelperTurn(from: json, helperId: sessionKey.rawSessionId),
                       !cursor.seenEvents.contains(id) {
                        cursor.seenEvents.insert(id)
                        events.append(kind)
                    }
                }
                // The parent's own record that a helper finished ends it, whether or not its transcript is followed.
                if !isCatchUp, let finished = Self.parseCodexHelperCompletion(from: json),
                   !cursor.seenEvents.contains("helper-done-\(finished)") {
                    cursor.seenEvents.insert("helper-done-\(finished)")
                    events.append(.helperStopped(id: finished))
                }
                // Catching up on a session we never saw start would replay every helper it ever had.
                if !isCatchUp || cursor.codexHelperHistoryStart != nil,
                   let helper = Self.parseCodexHelperActivity(from: json) {
                    helpers.append(helper)
                }

                if !interrupted && Self.isCodexTurnAborted(json) {
                    interrupted = true
                }

                if let message = Self.parseCodexAssistantMessage(from: json, originalLine: line),
                   !cursor.seenMessages.contains(message.id) {
                    cursor.seenMessages.insert(message.id)
                    messages.append(message)
                }

                let parsedEvents = Self.parseCodexSessionEvents(from: json, toolCallsById: &cursor.codexToolCalls)
                for (id, kind) in parsedEvents where !cursor.seenEvents.contains(id) {
                    cursor.seenEvents.insert(id)
                    events.append(kind)
                }

            case .cancelMarks:
                // Both quotes would be escaped inside a message, so only the agent's own record matches.
                interrupted = interrupted || line.contains(#""type":"info","content":"Request cancelled.""#)
                    || line.hasPrefix(#"{"type":"abort""#)

            case nil:
                continue
            }
        }

        cursor.offset = currentOffset + UInt64(completeData.count)
        cursors[stateKey] = cursor

        return ParseResult(
            messages: messages,
            interrupted: interrupted,
            events: events,
            isFastMode: usageFold.isFastMode,
            contextTokens: usageFold.contextTokens,
            peakContextTokens: usageFold.peakContextTokens,
            isCatchUp: isCatchUp,
            helpers: helpers
        )
    }

    func resetState(for sessionKey: ProviderSessionKey) {
        let stateKey = Self.stateKey(for: sessionKey)
        cursors[stateKey] = nil
    }

    // Enough to reach the latest reply behind a few large tool results without reading whole transcripts.
    private static let positionMarkTailBytes: UInt64 = 256 * 1024
    private static let extendedWindowSearchChunkBytes: UInt64 = 1024 * 1024

    /// Skips the existing transcript, but reports the latest Claude reply's usage so state it carries
    /// (like fast mode) is known before the next reply arrives.
    @discardableResult
    func markCurrentPosition(sessionKey: ProviderSessionKey, transcriptPath: String) -> ParseResult {
        let stateKey = Self.stateKey(for: sessionKey)

        let searched = cursors[stateKey]?.searchedExtendedWindow ?? false
        guard let fileHandle = FileHandle(forReadingAtPath: transcriptPath) else {
            cursors[stateKey] = TranscriptCursor(searchedExtendedWindow: searched)
            return Self.emptyResult
        }
        defer { try? fileHandle.close() }

        let fileSize = (try? fileHandle.seekToEnd()) ?? 0
        cursors[stateKey] = TranscriptCursor(offset: fileSize, searchedExtendedWindow: searched)

        guard sessionKey.provider.integration.transcriptFormat == .claudeJSONL else { return Self.emptyResult }
        let tailStart = fileSize > Self.positionMarkTailBytes ? fileSize - Self.positionMarkTailBytes : 0
        guard (try? fileHandle.seek(toOffset: tailStart)) != nil,
              let tail = try? fileHandle.readToEnd(),
              let tailContent = String(data: tail, encoding: .utf8) else {
            return Self.emptyResult
        }

        // A cut-off first line fails to parse and is skipped.
        var usageFold = UsageAccumulator()
        for line in tailContent.components(separatedBy: "\n") where !line.isEmpty {
            if let json = Self.decodeClaudeAssistantLine(line), let usage = Self.parseClaudeReplyUsage(from: json) {
                usageFold.fold(usage)
            }
        }
        // A compact can leave the reply that proved a 1M window outside the tail, so look once per session.
        if (usageFold.peakContextTokens ?? 0) <= SessionData.standardContextWindow, !searched {
            cursors[stateKey]?.searchedExtendedWindow = true
            if let extended = Self.firstContextTokens(
                in: fileHandle,
                upTo: fileSize,
                above: SessionData.standardContextWindow
            ) {
                usageFold.peakContextTokens = extended
            }
        }

        return ParseResult(
            messages: [],
            interrupted: false,
            isFastMode: usageFold.isFastMode,
            contextTokens: usageFold.contextTokens,
            peakContextTokens: usageFold.peakContextTokens
        )
    }

    /// Streams the transcript from the start and stops at the first main-thread reply above `threshold`.
    private static func firstContextTokens(in fileHandle: FileHandle, upTo end: UInt64, above threshold: Int) -> Int? {
        guard (try? fileHandle.seek(toOffset: 0)) != nil else { return nil }
        let newline = UInt8(ascii: "\n")
        var remaining = end
        var pending = Data()
        while remaining > 0 {
            let count = Int(min(remaining, extendedWindowSearchChunkBytes))
            guard let chunk = try? fileHandle.read(upToCount: count), !chunk.isEmpty else { return nil }
            remaining -= UInt64(chunk.count)
            pending.append(chunk)

            var lineStart = pending.startIndex
            while let lineEnd = pending[lineStart...].firstIndex(of: newline) {
                let line = String(decoding: pending[lineStart..<lineEnd], as: UTF8.self)
                if let json = decodeClaudeAssistantLine(line),
                   let tokens = parseClaudeReplyUsage(from: json)?.contextTokens, tokens > threshold {
                    return tokens
                }
                lineStart = pending.index(after: lineEnd)
            }
            pending = Data(pending[lineStart...])
        }
        return nil
    }

    // The substring check keeps non-assistant lines from being JSON-decoded.
    private static func decodeClaudeAssistantLine(_ line: String) -> [String: Any]? {
        guard line.contains("\"type\":\"assistant\""),
              let lineData = line.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: lineData) as? [String: Any]
    }

    private static func parseClaudeReplyUsage(from json: [String: Any]) -> (speed: String?, contextTokens: Int?)? {
        guard let message = json["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any] else {
            return nil
        }
        // Subagent replies run in their own context, so they say nothing about the session's.
        let isMainThread = json["isSidechain"] as? Bool != true && message["model"] as? String != "<synthetic>"
        let promptKeys = ["input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"]
        let promptTokens = promptKeys.compactMap { (usage[$0] as? NSNumber)?.intValue }
        let contextTokens = isMainThread && !promptTokens.isEmpty ? promptTokens.reduce(0, +) : nil
        return (usage["speed"] as? String, contextTokens)
    }

    private static func parseClaudeAssistantMessage(from json: [String: Any]) -> AssistantMessage? {
        guard let type = json["type"] as? String,
              type == "assistant",
              let uuid = json["uuid"] as? String else {
            return nil
        }

        if json["isMeta"] as? Bool == true {
            return nil
        }

        guard let messageDict = json["message"] as? [String: Any] else {
            return nil
        }

        if messageDict["model"] as? String == "<synthetic>" {
            return nil
        }

        let timestamp = parseTimestamp(from: json["timestamp"] as? String)
        let fullText = extractClaudeText(from: messageDict)
        guard !fullText.isEmpty else { return nil }

        return AssistantMessage(id: uuid, text: fullText, timestamp: timestamp)
    }

    private static func parseCodexAssistantMessage(from json: [String: Any], originalLine: String) -> AssistantMessage? {
        guard let type = json["type"] as? String,
              type == "response_item",
              let payload = json["payload"] as? [String: Any],
              payload["type"] as? String == "message",
              payload["role"] as? String == "assistant" else {
            return nil
        }

        let timestampString = json["timestamp"] as? String
        let timestamp = parseTimestamp(from: timestampString)
        let phase = payload["phase"] as? String ?? "assistant"

        guard let contentBlocks = payload["content"] as? [[String: Any]] else {
            return nil
        }

        let textParts = contentBlocks.compactMap { block -> String? in
            guard let blockType = block["type"] as? String else { return nil }
            guard blockType == "output_text" || blockType == "text" else { return nil }
            return block["text"] as? String
        }

        let fullText = textParts.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fullText.isEmpty else { return nil }

        let identifier = "\(phase)-\(timestampString ?? "unknown")-\(stableContentDigest(for: originalLine))"
        return AssistantMessage(id: identifier, text: fullText, timestamp: timestamp)
    }

    /// The first line of a file, read from the start; nil past 4 MB without a newline.
    private static func firstLine(of fileHandle: FileHandle) -> [String: Any]? {
        guard (try? fileHandle.seek(toOffset: 0)) != nil else { return nil }
        var data = Data()
        while data.count < 4 * 1024 * 1024, let chunk = try? fileHandle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            if let newline = chunk.firstIndex(of: newline) {
                data.append(chunk[chunk.startIndex..<newline])
                return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            data.append(chunk)
        }
        return nil
    }

    private static func codexHelperHistoryStart(from json: [String: Any]) -> Int? {
        // The copied history has its parent's session_meta too; only the first record is the helper's.
        guard json["type"] as? String == "session_meta", json["ordinal"] as? Int == 0 else { return nil }
        let payload = json["payload"] as? [String: Any]
        if let start = payload?["subagent_history_start_ordinal"] as? Int { return start }
        // Codex 0.167 and later write no start ordinal: a transcript that says it is a subagent's holds only its own records.
        return (payload?["source"] as? [String: Any])?["subagent"] != nil ? 0 : nil
    }

    /// A helper's turn starting or ending, from its own transcript.
    private static func parseCodexHelperTurn(from json: [String: Any], helperId: String) -> (String, AgentObservation.Kind)? {
        guard json["type"] as? String == "event_msg", let payload = json["payload"] as? [String: Any] else { return nil }
        let turn = payload["turn_id"] as? String ?? ""
        switch payload["type"] as? String {
        case "task_started": return ("helper-start-\(turn)", .helperStarted(id: helperId))
        case "task_complete", "turn_aborted": return ("helper-stop-\(turn)", .helperStopped(id: helperId))
        default: return nil
        }
    }

    /// The thread of a helper the parent recorded as completed.
    private static func parseCodexHelperCompletion(from json: [String: Any]) -> String? {
        guard let payload = json["payload"] as? [String: Any],
              payload["type"] as? String == "item_completed",
              let item = payload["item"] as? [String: Any],
              item["type"] as? String == "SubAgentActivity",
              item["kind"] as? String == "completed" else { return nil }
        return item["agent_thread_id"] as? String
    }

    private static func parseCodexHelperActivity(from json: [String: Any]) -> CodexSubagent? {
        guard let payload = json["payload"] as? [String: Any],
              payload["type"] as? String == "item_completed",
              let item = payload["item"] as? [String: Any],
              item["type"] as? String == "SubAgentActivity",
              let kind = item["kind"] as? String, ["started", "interacted"].contains(kind),
              let threadId = item["agent_thread_id"] as? String else {
            return nil
        }
        // Codex names helpers by path, e.g. "/root/count_txt".
        let name = (item["agent_path"] as? String)?
            .split(separator: "/").last?
            .replacingOccurrences(of: "_", with: " ")
        return CodexSubagent(threadId: threadId, name: name.map { $0.prefix(1).uppercased() + $0.dropFirst() })
    }

    /// Finds a thread's transcript in the same sessions folder as `transcriptPath`. Codex files transcripts
    /// by the day they were created, which the thread's id (a UUIDv7) starts with.
    nonisolated static func codexTranscriptPath(threadId: String, inSessionsOf transcriptPath: String) -> String? {
        guard let milliseconds = UInt64(threadId.replacingOccurrences(of: "-", with: "").prefix(12), radix: 16) else {
            return nil
        }
        let created = Calendar(identifier: .gregorian).dateComponents(
            [.year, .month, .day],
            from: Date(timeIntervalSince1970: Double(milliseconds) / 1000)
        )
        guard let year = created.year, let month = created.month, let day = created.day else { return nil }

        // sessions/<year>/<month>/<day>/<transcript>
        var sessionsFolder = URL(fileURLWithPath: transcriptPath)
        for _ in 0..<4 { sessionsFolder.deleteLastPathComponent() }
        let dayFolder = sessionsFolder.appendingPathComponent(String(format: "%04d/%02d/%02d", year, month, day))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dayFolder.path)) ?? []
        return files.first { $0.hasSuffix("-\(threadId).jsonl") }.map { dayFolder.appendingPathComponent($0).path }
    }

    private static func isCodexTurnAborted(_ json: [String: Any]) -> Bool {
        guard json["type"] as? String == "event_msg",
              let payload = json["payload"] as? [String: Any] else {
            return false
        }

        return payload["type"] as? String == "turn_aborted"
    }

    private static func parseCodexSessionEvents(
        from json: [String: Any],
        toolCallsById: inout [String: CodexToolCall]
    ) -> [(id: String, kind: AgentObservation.Kind)] {
        guard let type = json["type"] as? String,
              type == "response_item",
              let payload = json["payload"] as? [String: Any],
              let payloadType = payload["type"] as? String else {
            return []
        }

        switch payloadType {
        case "function_call", "custom_tool_call":
            guard let callID = payload["call_id"] as? String,
                  let toolCall = parseCodexToolCall(from: payload) else {
                return []
            }

            toolCallsById[callID] = toolCall
            let call = ToolCall(id: callID, name: toolCall.tool, input: toolCall.input)
            var events: [(id: String, kind: AgentObservation.Kind)] = [("tool-start-\(callID)", .toolStarted(call, requestId: nil))]
            if toolCall.requiresApproval {
                events.append(("permission-request-\(callID)", .permissionRequested(call, suggestions: nil, requestId: nil)))
            }
            return events

        case "function_call_output", "custom_tool_call_output":
            guard let callID = payload["call_id"] as? String,
                  let toolCall = toolCallsById.removeValue(forKey: callID) else {
                return []
            }

            let output = codexToolOutputText(payload["output"])
            return [("tool-end-\(callID)", .toolFinished(
                ToolCall(id: callID, name: toolCall.tool, input: nil),
                succeeded: isSuccessfulCodexToolOutput(output)
            ))]

        default:
            return []
        }
    }

    private static func parseCodexToolCall(from payload: [String: Any]) -> CodexToolCall? {
        guard let name = payload["name"] as? String else { return nil }

        switch name {
        case "exec_command":
            let arguments = parseCodexExecArguments(from: payload["arguments"] as? String)
            var input: [String: AnyCodable] = [:]
            if let command = arguments?["cmd"] as? String {
                input["command"] = AnyCodable(command)
            }
            if let justification = arguments?["justification"] as? String {
                input["justification"] = AnyCodable(justification)
            }
            return CodexToolCall(
                tool: "Bash",
                input: input.isEmpty ? nil : input,
                requiresApproval: arguments?["sandbox_permissions"] as? String == "require_escalated"
            )

        // Newer Codex versions run commands from a short script: `tools.exec_command({cmd:"ls"})`.
        case "exec":
            guard let script = payload["input"] as? String, script.contains("tools.exec_command") else { return nil }
            let arguments = codexScriptArguments(in: script)
            let input = ["command": arguments["cmd"], "justification": arguments["justification"]]
                .compactMapValues { $0.map { AnyCodable($0) } }
            return CodexToolCall(
                tool: "Bash",
                input: input.isEmpty ? nil : input,
                requiresApproval: arguments["sandbox_permissions"] == "require_escalated"
            )

        default:
            return nil
        }
    }

    /// The string arguments in a Codex script, keeping the first of each name. Matching every string whole
    /// keeps text inside a command from being read as an argument.
    private static func codexScriptArguments(in script: String) -> [String: String] {
        let string = #/
            (?: ["']? (?<name> \w+ ) ["']? \s* : \s* )?
            (?<literal>
                "  [^"\\\n]* (?: \\. [^"\\\n]* )* "
              | '  [^'\\\n]* (?: \\. [^'\\\n]* )* '
              | `  [^`\\]*   (?: \\. [^`\\]*   )* `
            )
        /#.dotMatchesNewlines()

        return script.matches(of: string).reduce(into: [:]) { arguments, match in
            guard let name = match.output.name.map(String.init), arguments[name] == nil else { return }
            arguments[name] = unescapedScriptString(match.output.literal)
        }
    }

    private static func unescapedScriptString(_ literal: Substring) -> String {
        if let decoded = try? JSONSerialization.jsonObject(with: Data(literal.utf8), options: .fragmentsAllowed) as? String {
            return decoded
        }

        // Only double-quoted strings can be JSON.
        return String(literal.dropFirst().dropLast()).replacing(#/\\(.)/#.dotMatchesNewlines()) { match in
            switch match.output.1 {
            case "n": "\n"
            case "t": "\t"
            default: String(match.output.1)
            }
        }
    }

    /// Function calls output plain text; scripts output a list of text parts.
    private static func codexToolOutputText(_ output: Any?) -> String {
        if let parts = output as? [[String: Any]] {
            return parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
        }
        return output as? String ?? ""
    }

    private static func parseCodexExecArguments(from arguments: String?) -> [String: Any]? {
        guard let arguments,
              let data = arguments.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        return json
    }

    private static func isSuccessfulCodexToolOutput(_ output: String) -> Bool {
        if output.hasPrefix("Script failed") || output.hasPrefix("aborted") {
            return false
        }

        if let match = output.firstMatch(of: /Process exited with code (\d+)/) {
            return match.1 == "0"
        }

        if output.localizedCaseInsensitiveContains("rejected by user") ||
            output.localizedCaseInsensitiveContains("permission denied") {
            return false
        }

        return !output.contains("Process exited with signal")
    }

    private static func extractClaudeText(from messageDict: [String: Any]) -> String {
        var textParts: [String] = []

        if let content = messageDict["content"] as? String {
            if !content.hasPrefix("<command-name>") &&
                !content.hasPrefix("[Request interrupted") {
                textParts.append(content)
            }
        } else if let contentArray = messageDict["content"] as? [[String: Any]] {
            for block in contentArray {
                guard let blockType = block["type"] as? String else { continue }

                if blockType == "text", let text = block["text"] as? String,
                   !text.hasPrefix("[Request interrupted") {
                    textParts.append(text)
                }
            }
        }

        return textParts.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseTimestamp(from timestampString: String?) -> Date {
        guard let timestampString else { return Date() }
        return ISO8601Timestamps.date(from: timestampString) ?? Date()
    }

    private static func stableContentDigest(for line: String) -> String {
        // WHY: Swift's hashValue is seeded per process, so dedupe IDs would change
        // across app restarts; a short SHA256 prefix keeps them deterministic.
        let digest = SHA256.hash(data: Data(line.utf8))
        return digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    private static func derivedClaudeTranscriptPath(sessionId: String, cwd: String) -> String {
        let projectDir = cwd.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ".", with: "-")
        return "\(claudeProjectsRootPath)/\(projectDir)/\(sessionId).jsonl"
    }

    private static func stateKey(for sessionKey: ProviderSessionKey) -> String {
        sessionKey.stableId
    }
}
