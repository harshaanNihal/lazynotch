import Foundation
import XCTest
@testable import lazynotch

@MainActor
final class SessionPersistenceTests: XCTestCase {
    private var directory: URL!
    private var url: URL { directory.appendingPathComponent("sessions.json") }
    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-persist-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
    }

    override func tearDown() async throws {
        SessionStore.shared.stopPersistingForTesting()
        Array(SessionStore.shared.sessions.keys).forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetTestingHooks()
        LazyNotchStateMachine.shared.resetTestingHooks()
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    private func record(
        id: String = UUID().uuidString,
        provider: AgentProvider = .claude,
        pid: Int? = nil,
        started: TimeInterval? = nil,
        lastActivity: Date? = nil,
        sleeping: Bool? = nil
    ) -> PersistedSession {
        PersistedSession(
            provider: provider, sessionId: id, cwd: "/tmp/proj", startedAt: now.addingTimeInterval(-600),
            lastActivity: lastActivity ?? now.addingTimeInterval(-60), interactive: true, sleeping: sleeping,
            transcriptPath: "/tmp/t.jsonl", processId: pid, processStartedAt: started, hostBundleId: "com.example.term",
            terminal: ["TERM_PROGRAM": "iTerm.app"], permissionMode: "plan"
        )
    }

    private func load(maxIdleAge: TimeInterval = 5 * 3600, isAlive: @escaping (Int, TimeInterval) -> Bool = { _, _ in true }) -> [PersistedSession] {
        SessionPersistence.load(from: url, now: now, isAlive: isAlive, maxIdleAge: maxIdleAge, excludedAccountKeys: [])
    }

    func testRoundTrip() {
        let records = [record(pid: 10, started: 100.5), record(provider: .codex)]
        XCTAssertTrue(SessionPersistence.save(records, to: url, now: now))
        XCTAssertEqual(Set(load().map(\.sessionId)), Set(records.map(\.sessionId)))
        XCTAssertEqual(load().first { $0.provider == .claude }, records[0])
    }

    func testFileIsMode0600() throws {
        SessionPersistence.save([record()], to: url)
        let mode = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        XCTAssertEqual(mode, 0o600)
        SessionPersistence.save([record()], to: url)  // an overwrite keeps it
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int, 0o600)
    }

    func testDeadPidIsDropped() {
        SessionPersistence.save([record(id: "alive", pid: 1, started: 500), record(id: "dead", pid: 2, started: 500)], to: url)
        XCTAssertEqual(load { pid, _ in pid == 1 }.map(\.sessionId), ["alive"])
    }

    func testReusedPidIsNotRestored() {
        let machine = LazyNotchStateMachine.shared
        machine.dependencies.isProcessAlive = { _ in true }
        // Pid 11 still has its recorded start time (within a second); pid 12 now belongs to a different process.
        SessionStore.shared.setProcessStartTimeForTesting { $0 == 11 ? 500.4 : 9_000 }
        let same = record(id: "same-\(UUID().uuidString)", pid: 11, started: 500)
        let reused = record(id: "reused-\(UUID().uuidString)", pid: 12, started: 500)
        SessionPersistence.save([same, reused], to: url)

        machine.restoreSessions(from: url, now: now, excludedAccountKeys: [])

        XCTAssertNotNil(SessionStore.shared.session(for: same.sessionKey))
        XCTAssertNil(SessionStore.shared.session(for: reused.sessionKey))
    }

    func testPidlessRecordIsKeptOnlyWhileRecent() {
        SessionPersistence.save([record(id: "fresh"), record(id: "old", lastActivity: now.addingTimeInterval(-6 * 3600))], to: url)
        XCTAssertEqual(load(maxIdleAge: 5 * 3600).map(\.sessionId), ["fresh"])
    }

    func testPidWithoutStartTimeCountsAsPidless() {
        SessionPersistence.save([record(id: "no-start", pid: 99)], to: url)
        XCTAssertEqual(load { _, _ in false }.map(\.sessionId), ["no-start"])
    }

    func testExcludedClaudeAccountIsDropped() {
        var excluded = record(id: "excluded")
        excluded.claudeConfigDir = "/tmp/lazynotch-excluded-account"
        SessionPersistence.save([excluded, record(id: "other")], to: url)
        let key = ClaudeAccountStore.key(for: URL(fileURLWithPath: "/tmp/lazynotch-excluded-account", isDirectory: true))
        let kept = SessionPersistence.load(from: url, now: now, isAlive: { _, _ in true }, maxIdleAge: 3600, excludedAccountKeys: [key])
        XCTAssertEqual(kept.map(\.sessionId), ["other"])
    }

    func testCorruptFileIsIgnoredAndMovedAside() throws {
        try Data("{ not json".utf8).write(to: url)
        XCTAssertEqual(load(), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(try String(contentsOf: url.appendingPathExtension("bad"), encoding: .utf8), "{ not json")
    }

    func testUnknownVersionIsIgnoredAndMovedAside() throws {
        try Data(#"{"version": 2, "savedAt": "2026-12-12T09:41:00Z", "sessions": []}"#.utf8).write(to: url)
        XCTAssertEqual(load(), [])
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.appendingPathExtension("bad").path))
    }

    func testMissingFileLoadsEmptyWithoutSideEffects() {
        XCTAssertEqual(load(), [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
    }

    func testFileHoldsNoPromptText() throws {
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "secret-\(UUID().uuidString)")
        let session = SessionStore.shared.process(hookObservation(
            rawSessionId: key.rawSessionId, transcriptPath: nil, cwd: "/tmp/proj", event: .userPromptSubmitted,
            userPrompt: "my password is hunter2", interactive: true
        ))
        SessionPersistence.save([PersistedSession(session)], to: url)
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertTrue(text.contains(key.rawSessionId))
    }

    // MARK: Restore

    func testWaitingSessionIsSavedAndRestoredAsIdle() {
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "waiting-\(UUID().uuidString)")
        let session = SessionStore.shared.process(hookObservation(
            rawSessionId: key.rawSessionId, transcriptPath: nil, cwd: "/tmp/proj", event: .permissionRequest,
            tool: "Bash", toolInput: ["command": AnyCodable("ls")], interactive: true
        ))
        XCTAssertEqual(session.task, .waiting)
        SessionPersistence.save(SessionStore.shared.persistableSessions, to: url)
        SessionStore.shared.dismissSession(key)

        LazyNotchStateMachine.shared.dependencies.isProcessAlive = { _ in true }
        LazyNotchStateMachine.shared.restoreSessions(from: url, now: Date(), excludedAccountKeys: [])
        guard let restored = SessionStore.shared.session(for: key) else { return XCTFail("session was not restored") }
        XCTAssertEqual(restored.task, .idle)
        XCTAssertTrue(restored.pendingQuestions.isEmpty)
        XCTAssertFalse(restored.isProcessing)
        XCTAssertNil(restored.waitingSince)
    }

    func testAnOpenQuestionComesBackAfterARelaunchUntilTheSessionMovesOn() async throws {
        let transcript = url.deletingLastPathComponent().appendingPathComponent("open-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: transcript) }
        try #"""
        {"type":"user","message":{"content":"tidy the sign-in page"}}
        {"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"AskUserQuestion","input":{"questions":[{"question":"Which form should stay?","options":[{"label":"The new one"}]}]}}]}}

        """#.write(to: transcript, atomically: true, encoding: .utf8)
        var r = record(id: "asks-\(UUID().uuidString)")
        r.transcriptPath = transcript.path
        r.waiting = true
        let store = SessionStore.shared
        store.apply(AgentObservation(sessionKey: r.sessionKey, context: nil, kind: .restored(r)))
        let session = try XCTUnwrap(store.session(for: r.sessionKey))
        for _ in 0..<200 where session.pendingQuestions.isEmpty { try await Task.sleep(for: .milliseconds(10)) }

        XCTAssertEqual(session.task, .waiting)
        XCTAssertEqual(session.pendingQuestions.first?.question, "Which form should stay?")
        XCTAssertNil(session.pendingQuestionResponseContext, "its hook is gone, so only the terminal can answer")
        XCTAssertNotNil(session.expiredQuestionRequestId)
        XCTAssertEqual(PersistedSession(session).waiting, true, "a second relaunch keeps it too")

        store.process(hookObservation(
            rawSessionId: r.sessionKey.rawSessionId, transcriptPath: transcript.path, cwd: "/tmp/proj", event: .postToolUse,
            tool: "AskUserQuestion", toolInput: nil, interactive: true
        ))
        XCTAssertTrue(session.pendingQuestions.isEmpty)
        XCTAssertNil(PersistedSession(session).waiting)
    }

    func testOnlyACallNobodyAnsweredIsOpen() {
        func use(_ id: String, _ name: String) -> String {
            #"{"type":"assistant","message":{"content":[{"type":"tool_use","id":"\#(id)","name":"\#(name)","input":{"command":"ls"}}]}}"#
        }
        func result(_ id: String) -> String { #"{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"\#(id)"}]}}"# }
        let typed = #"{"type":"user","message":{"content":"never mind"}}"#
        func open(_ lines: String...) -> String? { ClaudeOpenCallReader.openCall(inTranscriptTail: lines.joined(separator: "\n"))?.id }

        XCTAssertEqual(open(use("a", "Bash"), result("a"), use("b", "Bash")), "b")
        XCTAssertNil(open(use("a", "Bash"), result("a")), "answered while lazyNotch was away")
        XCTAssertNil(open(use("a", "Bash"), typed), "the user moved on")
        XCTAssertNil(open(use("a", "Bash"), use("b", "Edit")), "either could be the one that asks")
        XCTAssertEqual(open(use("a", "AskUserQuestion"), use("b", "Edit")), "a")
    }

    func testSleepingSessionRestoresAsSleeping() {
        let r = record(id: "sleepy-\(UUID().uuidString)", sleeping: true)
        let session = SessionStore.shared.apply(AgentObservation(sessionKey: r.sessionKey, context: nil, kind: .restored(r)), runEffects: false).session
        XCTAssertEqual(session?.task, .sleeping)
        XCTAssertEqual(session?.permissionMode, "plan")
        XCTAssertEqual(session?.hostBundleIdentifier, "com.example.term")
        XCTAssertEqual(session?.sessionStartTime, r.startedAt)
    }

    func testRestoreMarksTranscriptBeforeWatchingAndRaisesNoAttention() {
        let r = record(id: "order-\(UUID().uuidString)")
        let effects = SessionStore.shared.apply(AgentObservation(sessionKey: r.sessionKey, context: nil, kind: .restored(r)), runEffects: false).effects
        let mark = effects.firstIndex(of: .markTranscriptPosition(path: "/tmp/t.jsonl"))
        let watch = effects.firstIndex(of: .watchTranscript(path: "/tmp/t.jsonl"))
        XCTAssertNotNil(mark)
        XCTAssertNotNil(watch)
        XCTAssertLessThan(mark!, watch!)
        XCTAssertTrue(effects.contains(.armSleepTimer))
        XCTAssertFalse(effects.contains { if case .attention = $0 { true } else { false } })
    }

    func testRestoredSessionKeepsItsPidAndStartTime() {
        let r = record(id: "pid-\(UUID().uuidString)", pid: 4321, started: 1234.5)
        SessionStore.shared.setProcessStartTimeForTesting { _ in 9999 }  // must not overwrite the saved one
        let session = SessionStore.shared.apply(AgentObservation(sessionKey: r.sessionKey, context: nil, kind: .restored(r)), runEffects: false).session
        XCTAssertEqual(session?.lifecycle.runtime.processId, 4321)
        XCTAssertEqual(session?.lifecycle.runtime.processStartedAt, 1234.5)
    }

    func testStartTimeIsReadOnceWhenThePidFirstArrives() {
        SessionStore.shared.setProcessStartTimeForTesting { _ in 777 }
        let session = SessionStore.shared.process(hookObservation(
            rawSessionId: "stamp-\(UUID().uuidString)", transcriptPath: nil, cwd: "/tmp", event: .userPromptSubmitted,
            userPrompt: "hi", interactive: true, claudeProcessId: 4242
        ))
        XCTAssertEqual(session.lifecycle.runtime.processStartedAt, 777)
    }

    // MARK: Saving

    func testChangesAreWrittenOnceAfterTheDebounce() async throws {
        SessionStore.shared.startPersisting(to: url, debounce: .milliseconds(60))
        let id = "debounce-\(UUID().uuidString)"
        for _ in 0..<5 {
            SessionStore.shared.process(hookObservation(rawSessionId: id, transcriptPath: nil, cwd: "/tmp", event: .userPromptSubmitted, userPrompt: "x", interactive: true))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        try await Task.sleep(for: .milliseconds(300))
        let first = try Data(contentsOf: url)
        XCTAssertTrue(String(decoding: first, as: UTF8.self).contains(id))
        let writtenAt = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date, writtenAt)
    }

    func testPersistedLastActivityIsRoundedDownToTheMinute() {
        XCTAssertEqual(
            PersistedSession.minutePrecision(Date(timeIntervalSince1970: 1_200 + 59.9)),
            Date(timeIntervalSince1970: 1_200)
        )
        let a = record(lastActivity: Date(timeIntervalSince1970: 1_200 + 3))
        var b = a
        b.lastActivity = PersistedSession.minutePrecision(Date(timeIntervalSince1970: 1_200 + 41))
        var c = a
        c.lastActivity = PersistedSession.minutePrecision(a.lastActivity!)
        XCTAssertEqual(b, c, "records that differ by seconds compare equal, so no extra write")
        XCTAssertNotEqual(a, c)
    }

    func testFlushWritesImmediately() {
        SessionStore.shared.startPersisting(to: url, debounce: .seconds(60))
        let id = "flush-\(UUID().uuidString)"
        SessionStore.shared.process(hookObservation(rawSessionId: id, transcriptPath: nil, cwd: "/tmp", event: .userPromptSubmitted, userPrompt: "x", interactive: true))
        SessionStore.shared.flushPersistence()
        XCTAssertTrue((try? String(contentsOf: url, encoding: .utf8))?.contains(id) == true)
    }

    func testNothingIsWrittenUntilPersistingStarts() {
        SessionStore.shared.process(hookObservation(rawSessionId: "off-\(UUID().uuidString)", transcriptPath: nil, cwd: "/tmp", event: .userPromptSubmitted, userPrompt: "x", interactive: true))
        SessionStore.shared.flushPersistence()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testUnseenFlagRoundTripsAndOldFilesReadAsSeen() throws {
        var unseen = record(id: "u"); unseen.unseen = .failed
        XCTAssertTrue(SessionPersistence.save([unseen, record(id: "s")], to: url, now: now))
        let loaded = load()
        XCTAssertEqual(loaded.first { $0.sessionId == "u" }?.unseen, .failed)
        XCTAssertNil(loaded.first { $0.sessionId == "s" }?.unseen)
        // A file written before the field existed decodes with no flag.
        let old = """
        {"version":1,"savedAt":"2033-05-18T03:33:20Z","sessions":[{"provider":"claude","sessionId":"old","cwd":"/tmp","startedAt":"2033-05-18T03:00:00Z","lastActivity":"2033-05-18T03:30:00Z"}]}
        """
        try Data(old.utf8).write(to: url)
        XCTAssertEqual(load().map(\.sessionId), ["old"])
        XCTAssertNil(load().first?.unseen)
    }
}
