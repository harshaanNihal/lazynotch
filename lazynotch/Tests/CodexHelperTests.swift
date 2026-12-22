import Foundation
import XCTest
@testable import lazynotch

/// Codex helpers (subagents): named in the parent's transcript, followed through their own.
@MainActor
final class CodexHelperTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
    }

    override func tearDown() async throws {
        Array(SessionStore.shared.sessions.keys).forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetTestingHooks()
        LazyNotchStateMachine.shared.resetTestingHooks()
        try await super.tearDown()
    }

    // MARK: Parser

    func testParserReportsHelpersThatStartedOrWereContinued() async throws {
        let helpers = try await parseHelperActivity(afterMarkingPosition: true)

        XCTAssertEqual(helpers, [
            CodexSubagent(threadId: "thread-1", name: "Count txt"),
            CodexSubagent(threadId: "thread-2", name: "Count md"),
        ])
    }

    func testParserSkipsEarlierHelpersWhenCatchingUpOnASession() async throws {
        let helpers = try await parseHelperActivity(afterMarkingPosition: false)

        XCTAssertEqual(helpers, [])
    }

    func testAHelpersTranscriptReportsOnlyItsOwnWorkAndTurns() async throws {
        let threadId = "helper-\(UUID().uuidString)"
        let key = ProviderSessionKey(provider: .codex, rawSessionId: threadId)
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        try Self.helperTranscript(endingTurn: true).write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)

        let commands = result.events.compactMap { kind -> String? in
            if case .toolStarted(let call, _) = kind { call.input?["command"]?.value as? String } else { nil }
        }
        XCTAssertEqual(commands, ["ls *.txt"], "the copied parent history is not the helper's")
        guard case .helperStarted(let started)? = result.events.first, case .helperStopped(let stopped)? = result.events.last else {
            return XCTFail("expected the helper's turn to start and end, got \(result.events)")
        }
        XCTAssertEqual(started, threadId)
        XCTAssertEqual(stopped, threadId)
    }

    func testALongHelperTranscriptStillSkipsTheCopiedHistoryOnItsFirstTailRead() async throws {
        let threadId = "helper-\(UUID().uuidString)"
        let key = ProviderSessionKey(provider: .codex, rawSessionId: threadId)
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        // The copied parent history is longer than the tail a first read takes.
        let padding = String(repeating: "x", count: 300 * 1024)
        let copied = (1...4).map { ordinal in
            #"{"type":"response_item","ordinal":\#(ordinal),"payload":{"type":"message","role":"user","content":"\#(padding)"}}"#
        }
        let lines = [#"{"type":"session_meta","ordinal":0,"payload":{"subagent_history_start_ordinal":5}}"#] + copied + [
            #"{"type":"response_item","ordinal":4,"payload":{"type":"function_call","name":"exec_command","arguments":"{\"cmd\":\"pwd\"}","call_id":"parent-call"}}"#,
            #"{"type":"event_msg","ordinal":5,"payload":{"type":"task_started","turn_id":"turn-1"}}"#,
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)

        XCTAssertEqual(result.events.count, 1, "only the helper's own turn start, not the parent's copied call: \(result.events)")
        guard case .helperStarted? = result.events.first else { return XCTFail("expected the helper's turn to start") }
    }

    func testAHelperTranscriptWithoutAStartOrdinalStartsAndFinishesItsHelper() async throws {
        let threadId = "helper-\(UUID().uuidString)"
        let key = ProviderSessionKey(provider: .codex, rawSessionId: threadId)
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        // Codex 0.167 and later: the first record names the parent and the subagent source, with no start ordinal.
        let lines = [
            #"{"type":"session_meta","ordinal":0,"payload":{"id":"\#(threadId)","parent_thread_id":"parent","source":{"subagent":{"thread_spawn":{}}},"thread_source":"subagent","history_mode":"paginated"}}"#,
            #"{"type":"event_msg","ordinal":1,"payload":{"type":"task_started","turn_id":"turn-1"}}"#,
            #"{"type":"response_item","ordinal":2,"payload":{"type":"function_call","name":"exec_command","arguments":"{\"cmd\":\"ls *.txt\"}","call_id":"own-call"}}"#,
            #"{"type":"event_msg","ordinal":3,"payload":{"type":"task_complete","turn_id":"turn-1"}}"#,
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)

        guard case .helperStarted(let started)? = result.events.first, case .helperStopped(let stopped)? = result.events.last else {
            return XCTFail("expected the helper's turn to start and end, got \(result.events)")
        }
        XCTAssertEqual(started, threadId)
        XCTAssertEqual(stopped, threadId)
    }

    func testAnOrdinarySessionsTurnsAreNotTakenForAHelpers() async throws {
        let key = ProviderSessionKey(provider: .codex, rawSessionId: "codex-\(UUID().uuidString)")
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        let lines = [
            #"{"type":"session_meta","ordinal":0,"payload":{"id":"x","source":"cli"}}"#,
            #"{"type":"event_msg","ordinal":1,"payload":{"type":"task_started","turn_id":"turn-1"}}"#,
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)

        XCTAssertFalse(result.events.contains { if case .helperStarted = $0 { true } else { false } })
    }

    func testTheParentsOwnCompletedRecordFinishesTheHelper() async throws {
        let key = ProviderSessionKey(provider: .codex, rawSessionId: "codex-\(UUID().uuidString)")
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        await ConversationParser.shared.markCurrentPosition(sessionKey: key, transcriptPath: transcript.path)
        try (#"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"SubAgentActivity","kind":"completed","agent_thread_id":"thread-1","agent_path":"/root/count_txt"}}}"# + "\n")
            .write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)

        guard case .helperStopped(let stopped)? = result.events.first else {
            return XCTFail("expected the helper to stop, got \(result.events)")
        }
        XCTAssertEqual(stopped, "thread-1")
    }

    func testCodexTranscriptPathFindsAThreadInItsCreationDaysFolder() throws {
        let fixture = try makeSessionsFolder()
        try "{}\n".write(to: fixture.helperTranscript, atomically: true, encoding: .utf8)

        XCTAssertEqual(
            ConversationParser.codexTranscriptPath(threadId: fixture.threadId, inSessionsOf: fixture.parentTranscript.path),
            fixture.helperTranscript.path
        )
    }

    // MARK: Following

    func testAHelperShowsItsOwnCommandsUnderItsParentUntilItsTranscriptSaysItFinished() async throws {
        let codex = try await startCodexSession()
        try Self.helperTranscript(endingTurn: false).write(to: codex.helperTranscript, atomically: true, encoding: .utf8)
        try append(codex.helperStarted, to: codex.parentTranscript)
        let session = try XCTUnwrap(SessionStore.shared.session(for: codex.sessionKey))

        let appeared = await waitUntil { session.lifecycle.helpers[codex.threadId]?.events.isEmpty == false }
        XCTAssertTrue(appeared)
        XCTAssertEqual(session.lifecycle.helpers[codex.threadId]?.title, "Count txt")
        XCTAssertEqual(session.lifecycle.helpers[codex.threadId]?.events.map(\.description), ["ls *.txt"])
        XCTAssertEqual(SessionStore.shared.sessions.count, 1, "a helper is never a session of its own")

        try append(#"{"type":"event_msg","ordinal":4,"payload":{"type":"task_complete","turn_id":"turn-1"}}"#, to: codex.helperTranscript)
        let finished = await waitUntil { session.runningHelpers.isEmpty }

        XCTAssertTrue(finished)
        XCTAssertNotNil(session.feedHelpers.first?.finishedAt)
    }

    func testAHelperAppearsWhenItsTranscriptIsWrittenAfterItsParentNamesIt() async throws {
        let codex = try await startCodexSession()
        try append(codex.helperStarted, to: codex.parentTranscript)
        try await Task.sleep(for: .milliseconds(500))

        try Self.helperTranscript(endingTurn: false).write(to: codex.helperTranscript, atomically: true, encoding: .utf8)
        let session = try XCTUnwrap(SessionStore.shared.session(for: codex.sessionKey))

        let appeared = await waitUntil { session.runningHelpers.contains(codex.threadId) }
        XCTAssertTrue(appeared)
    }

    // MARK: Fixtures

    private struct CodexSessionFixture {
        let sessionKey: ProviderSessionKey
        let threadId: String
        let parentTranscript: URL
        let helperTranscript: URL

        var helperStarted: String {
            #"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"SubAgentActivity","kind":"started","agent_thread_id":"\#(threadId)","agent_path":"/root/count_txt"}}}"#
        }
    }

    /// Opens with a copy of the parent's history, which isn't the helper's own work.
    private static func helperTranscript(endingTurn: Bool) -> String {
        var lines = [
            #"{"type":"session_meta","ordinal":0,"payload":{"subagent_history_start_ordinal":2}}"#,
            #"{"type":"response_item","ordinal":1,"payload":{"type":"function_call","name":"exec_command","arguments":"{\"cmd\":\"pwd\"}","call_id":"parent-call"}}"#,
            #"{"type":"event_msg","ordinal":2,"payload":{"type":"task_started","turn_id":"turn-1"}}"#,
            #"{"type":"response_item","ordinal":3,"payload":{"type":"function_call","name":"exec_command","arguments":"{\"cmd\":\"ls *.txt\"}","call_id":"own-call"}}"#,
        ]
        if endingTurn { lines.append(#"{"type":"event_msg","ordinal":4,"payload":{"type":"task_complete","turn_id":"turn-1"}}"#) }
        return lines.joined(separator: "\n") + "\n"
    }

    private func makeSessionsFolder() throws -> CodexSessionFixture {
        let threadId = Self.codexThreadId(createdAt: Date())
        let sessionsFolder = FileManager.default.temporaryDirectory.appendingPathComponent("codex-sessions-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: sessionsFolder) }
        let dayFolder = sessionsFolder.appendingPathComponent(Date().formatted(.verbatim(
            "\(year: .defaultDigits)/\(month: .twoDigits)/\(day: .twoDigits)",
            timeZone: .current,
            calendar: Calendar(identifier: .gregorian)
        )))
        try FileManager.default.createDirectory(at: dayFolder, withIntermediateDirectories: true)
        return CodexSessionFixture(
            sessionKey: ProviderSessionKey(provider: .codex, rawSessionId: "codex-helper-\(UUID().uuidString)"),
            threadId: threadId,
            parentTranscript: dayFolder.appendingPathComponent("rollout-parent.jsonl"),
            helperTranscript: dayFolder.appendingPathComponent("rollout-\(threadId).jsonl")
        )
    }

    private func startCodexSession() async throws -> CodexSessionFixture {
        let codex = try makeSessionsFolder()
        try "{}\n".write(to: codex.parentTranscript, atomically: true, encoding: .utf8)
        LazyNotchStateMachine.shared.handleEvent(hookObservation(
            provider: .codex,
            rawSessionId: codex.sessionKey.rawSessionId,
            transcriptPath: codex.parentTranscript.path,
            cwd: "/tmp",
            event: .userPromptSubmitted,
            userPrompt: "count files",
            interactive: true
        ))
        try await Task.sleep(for: .milliseconds(200))
        return codex
    }

    private func parseHelperActivity(afterMarkingPosition marksPosition: Bool) async throws -> [CodexSubagent] {
        let key = ProviderSessionKey(provider: .codex, rawSessionId: "codex-\(UUID().uuidString)")
        let transcript = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        addTeardownBlock { try? FileManager.default.removeItem(at: transcript) }
        if marksPosition {
            await ConversationParser.shared.markCurrentPosition(sessionKey: key, transcriptPath: transcript.path)
        }
        let activities = [
            ("started", "thread-1", "/root/count_txt"),
            ("completed", "thread-1", "/root/count_txt"),
            ("interacted", "thread-2", "/root/count_md"),
            ("interrupted", "thread-2", "/root/count_md"),
        ]
        try activities.map { kind, threadId, path in
            #"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"SubAgentActivity","kind":"\#(kind)","agent_thread_id":"\#(threadId)","agent_path":"\#(path)"}}}"# + "\n"
        }.joined().write(to: transcript, atomically: true, encoding: .utf8)

        let result = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: transcript.path)
        await ConversationParser.shared.resetState(for: key)
        return result.helpers
    }

    private static func codexThreadId(createdAt date: Date) -> String {
        let time = String(format: "%012llx", UInt64(date.timeIntervalSince1970 * 1000))
        return "\(time.prefix(8))-\(time.suffix(4))-7000-8000-\(UUID().uuidString.suffix(12).lowercased())"
    }

    private func append(_ line: String, to file: URL) throws {
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((line + "\n").utf8))
    }

    private func waitUntil(timeout: TimeInterval = 20, _ condition: @escaping () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return condition()
    }
}
