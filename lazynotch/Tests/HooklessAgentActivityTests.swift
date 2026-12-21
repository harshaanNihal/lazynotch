import Foundation
import XCTest
@testable import lazynotch

final class HooklessAgentActivityTests: XCTestCase {
    private var tempDirectoryURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lazynotch-hookless-activity-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectoryURL, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectoryURL {
            try? FileManager.default.removeItem(at: tempDirectoryURL)
        }
        tempDirectoryURL = nil
        try super.tearDownWithError()
    }

    // MARK: - Opt-in default and gating

    @MainActor
    func testOptInDefaultsToFalseInRegisterDefaults() {
        let suiteName = "HooklessOptInTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertFalse(defaults.bool(forKey: AppSettings.readHooklessAgentActivityKey))
        XCTAssertFalse(AppSettings.readHooklessAgentActivity(in: defaults))
    }

    func testOptInOffNeverReadsSessionFilesOrTranscripts() {
        var sessionReads = 0
        var transcriptLookups = 0
        var tailReads = 0
        var stats = 0
        var nextTailCache: [String: CachedTranscriptTail] = [:]
        var nextPathCache: [TranscriptPathCacheKey: URL] = [:]

        let activity = HooklessAgentActivityReader.readActivity(
            pid: 4242,
            agentName: "claude",
            configDirEnv: .unset,
            processCwd: "/tmp/repo",
            processStart: Date(),
            excludedKeys: [],
            optInEnabled: false,
            defaultConfigDir: tempDirectoryURL,
            nextTranscriptCache: &nextTailCache,
            nextPathCache: &nextPathCache,
            readSession: { _, _, _, _ in
                sessionReads += 1
                return nil
            },
            findTranscript: { _, _, _ in
                transcriptLookups += 1
                return nil
            },
            readTail: { _, _ in
                tailReads += 1
                return nil
            },
            statFile: { _ in
                stats += 1
                return nil
            }
        )

        XCTAssertNil(activity)
        XCTAssertEqual(sessionReads, 0)
        XCTAssertEqual(transcriptLookups, 0)
        XCTAssertEqual(tailReads, 0)
        XCTAssertEqual(stats, 0)
        XCTAssertTrue(nextTailCache.isEmpty)
        XCTAssertTrue(nextPathCache.isEmpty)
    }

    func testExcludedAccountsAreNeverReadEvenWhenOptInIsOn() {
        let excludedDir = tempDirectoryURL.appendingPathComponent(".claude-work", isDirectory: true)
        let defaultDir = tempDirectoryURL.appendingPathComponent(".claude", isDirectory: true)
        let excludedKeys: Set<String> = [
            ClaudeAccountStore.key(for: excludedDir),
            ClaudeAccountStore.key(for: defaultDir),
        ]

        var readCount = 0
        var nextTailCache: [String: CachedTranscriptTail] = [:]
        var nextPathCache: [TranscriptPathCacheKey: URL] = [:]

        let cases: [ClaudeConfigEnv] = [
            .set(excludedDir.path),
            .unset,
            .unreadable,
        ]

        for env in cases {
            let result = HooklessAgentActivityReader.readActivity(
                pid: 1234,
                agentName: "claude",
                configDirEnv: env,
                processCwd: "/tmp/repo",
                processStart: Date(),
                excludedKeys: excludedKeys,
                optInEnabled: true,
                defaultConfigDir: defaultDir,
                nextTranscriptCache: &nextTailCache,
                nextPathCache: &nextPathCache,
                readSession: { _, _, _, _ in
                    readCount += 1
                    return nil
                },
                findTranscript: { _, _, _ in
                    readCount += 1
                    return nil
                },
                readTail: { _, _ in
                    readCount += 1
                    return nil
                },
                statFile: { _ in
                    readCount += 1
                    return nil
                }
            )
            XCTAssertNil(result)
        }

        XCTAssertEqual(readCount, 0)
    }

    // MARK: - Session file parsing & stale-pid check

    func testSessionFileParsingWithMissingOptionalFields() throws {
        let sessionsDir = tempDirectoryURL.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)

        let procStart = try XCTUnwrap(ClaudeProcessSessionReader.parseProcStart("Mon Nov 30 06:06:43 2026"))
        let payload = """
        {"procStart":"Mon Nov 30 06:06:43 2026"}
        """
        let pid: pid_t = 5511
        try payload.write(
            to: sessionsDir.appendingPathComponent("\(pid).json"),
            atomically: true,
            encoding: .utf8
        )

        let parsed = ClaudeProcessSessionReader.read(
            pid: pid,
            configDir: tempDirectoryURL.path,
            processStart: procStart.addingTimeInterval(1.5)
        )

        XCTAssertNotNil(parsed)
        XCTAssertNil(parsed?.sessionId)
        XCTAssertNil(parsed?.name)
        XCTAssertNil(parsed?.startedAt)
        XCTAssertNil(parsed?.status)
    }

    func testSessionFileParsesAllFieldsAndTwoSpaceSingleDigitDay() throws {
        let sessionsDir = tempDirectoryURL.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)

        let procStart = try XCTUnwrap(ClaudeProcessSessionReader.parseProcStart("Fri Dec  4 06:06:43 2026"))
        let startedMs: Double = 1_796_364_403_000
        let payload = """
        {
          "sessionId": "abc-123",
          "cwd": "/tmp/my-app",
          "name": "fix auth",
          "startedAt": \(Int64(startedMs)),
          "status": "busy",
          "procStart": "Fri Dec  4 06:06:43 2026"
        }
        """
        let pid: pid_t = 7788
        try payload.write(
            to: sessionsDir.appendingPathComponent("\(pid).json"),
            atomically: true,
            encoding: .utf8
        )

        let parsed = ClaudeProcessSessionReader.read(
            pid: pid,
            configDir: nil,
            processStart: procStart,
            defaultConfigDir: tempDirectoryURL
        )

        XCTAssertEqual(parsed?.sessionId, "abc-123")
        XCTAssertEqual(parsed?.name, "fix auth")
        XCTAssertEqual(parsed?.startedAt?.timeIntervalSince1970 ?? 0, startedMs / 1000.0, accuracy: 0.001)
        XCTAssertEqual(parsed?.status, "busy")
    }

    func testStaleProcStartIsRejected() throws {
        let sessionsDir = tempDirectoryURL.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)

        let procStart = try XCTUnwrap(ClaudeProcessSessionReader.parseProcStart("Mon Nov 30 06:06:43 2026"))
        let payload = """
        {"sessionId":"old-session","status":"busy","procStart":"Mon Nov 30 06:06:43 2026"}
        """
        let pid: pid_t = 9001
        try payload.write(
            to: sessionsDir.appendingPathComponent("\(pid).json"),
            atomically: true,
            encoding: .utf8
        )

        // > 2s off -> rejected
        XCTAssertNil(ClaudeProcessSessionReader.read(
            pid: pid,
            configDir: tempDirectoryURL.path,
            processStart: procStart.addingTimeInterval(3.0)
        ))
        XCTAssertNil(ClaudeProcessSessionReader.read(
            pid: pid,
            configDir: tempDirectoryURL.path,
            processStart: procStart.addingTimeInterval(-3.0)
        ))
        // Within ±2s -> accepted
        XCTAssertNotNil(ClaudeProcessSessionReader.read(
            pid: pid,
            configDir: tempDirectoryURL.path,
            processStart: procStart.addingTimeInterval(2.0)
        ))
    }

    func testStatusMapping() {
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "busy"), .working)
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "idle"), .idle)
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "waiting"), .needsYou)
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "needs_user"), .needsYou)
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "blocked"), .needsYou)
        XCTAssertEqual(ClaudeProcessSessionReader.mood(forStatus: "need_permission"), .needsYou)
        XCTAssertNil(ClaudeProcessSessionReader.mood(forStatus: "unknown_state"))
        XCTAssertNil(ClaudeProcessSessionReader.mood(forStatus: nil))
    }

    func testTranscriptLookupFindsBySessionIdAcrossProjects() throws {
        let projectDir = tempDirectoryURL
            .appendingPathComponent("projects", isDirectory: true)
            .appendingPathComponent("some-arbitrary-dir-name", isDirectory: true)
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)
        let expected = projectDir.appendingPathComponent("sess-42.jsonl")
        try "{}".write(to: expected, atomically: true, encoding: .utf8)

        let found = ClaudeProcessSessionReader.transcriptURL(
            sessionId: "sess-42",
            configDir: tempDirectoryURL.path
        )
        XCTAssertEqual(found?.standardizedFileURL.path, expected.standardizedFileURL.path)
        XCTAssertNil(ClaudeProcessSessionReader.transcriptURL(sessionId: "missing", configDir: tempDirectoryURL.path))
    }

    // MARK: - Transcript tail reader & caches

    func testTranscriptTailExtractsPromptReplyModelAndContext() throws {
        let transcript = tempDirectoryURL.appendingPathComponent("sess.jsonl")
        let longReply = String(repeating: "a", count: 350)
        let lines = [
            #"{"type":"user","message":{"role":"user","content":"older prompt"}}"#,
            #"{"type":"assistant","message":{"role":"assistant","model":"claude-opus-4-5-20251101","content":[{"type":"text","text":"older reply"}],"usage":{"input_tokens":10,"cache_creation_input_tokens":20,"cache_read_input_tokens":30}}}"#,
            #"{"type":"user","message":{"role":"user","content":[{"type":"text","text":"check the tests"}]}}"#,
            #"{"type":"user","isMeta":true,"message":{"role":"user","content":"meta should be skipped"}}"#,
            #"{"type":"user","message":{"role":"user","content":"<command-name>/status</command-name>"}}"#,
            #"{"type":"user","message":{"role":"user","content":"[Request interrupted by user]"}}"#,
            #"{"type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"ok"}]}}"#,
            #"{"type":"assistant","message":{"role":"assistant","model":"claude-sonnet-4-6","content":[{"type":"text","text":""# + longReply + #""}],"usage":{"input_tokens":100,"cache_creation_input_tokens":2000,"cache_read_input_tokens":45000}}}"#,
            #"{"type":"assistant","isSidechain":true,"message":{"role":"assistant","model":"claude-haiku-4-5","content":[{"type":"text","text":"subagent reply"}],"usage":{"input_tokens":5,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}"#,
            #"{"type":"assistant","message":{"role":"assistant","model":"<synthetic>","content":[{"type":"text","text":"synthetic"}]}}"#,
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: transcript, atomically: true, encoding: .utf8)

        let result = try XCTUnwrap(TranscriptTail.read(path: transcript.path))
        XCTAssertEqual(result.lastPrompt, "check the tests")
        XCTAssertEqual(result.lastReply?.count, TranscriptTail.maxReplyCharacters)
        XCTAssertEqual(result.lastReply, String(repeating: "a", count: 300))
        XCTAssertEqual(result.model, "claude-sonnet-4-6")
        XCTAssertEqual(result.contextTokens, 47_100)
        XCTAssertEqual(ClaudeLastPromptReader.lastPrompt(transcriptPath: transcript.path), "check the tests")
    }

    func testNewPromptWithNoReplyYetGivesNilLastReply() {
        let tail = [
            #"{"type":"user","message":{"role":"user","content":"old prompt"}}"#,
            #"{"type":"assistant","message":{"role":"assistant","model":"claude-sonnet-4-6","content":[{"type":"text","text":"old reply"}],"usage":{"input_tokens":20,"cache_creation_input_tokens":30,"cache_read_input_tokens":50}}}"#,
            #"{"type":"user","message":{"role":"user","content":"new prompt without reply"}}"#,
        ].joined(separator: "\n")

        let result = TranscriptTail.parse(tail: tail)
        XCTAssertEqual(result.lastPrompt, "new prompt without reply")
        XCTAssertNil(result.lastReply)
        XCTAssertEqual(result.model, "claude-sonnet-4-6")
        XCTAssertEqual(result.contextTokens, 100)
    }

    func testPromptIsCappedAtStoredPromptMaxLengthAndSidechainAssistantSkipped() {
        let oversized = String(repeating: "p", count: SessionData.storedPromptMaxLength + 250)
        let tail = [
            #"{"type":"user","message":{"role":"user","content":""# + oversized + #""}}"#,
            #"{"type":"assistant","isSidechain":true,"message":{"role":"assistant","model":"claude-haiku-4-5","content":[{"type":"text","text":"sidechain text"}]}}"#,
        ].joined(separator: "\n")

        let result = TranscriptTail.parse(tail: tail)
        XCTAssertEqual(result.lastPrompt?.count, SessionData.storedPromptMaxLength)
        XCTAssertNil(result.lastReply)
        XCTAssertNil(result.model)
    }

    func testTranscriptTailReadsOnlyLastMaxBytesForLargeFiles() throws {
        let transcript = tempDirectoryURL.appendingPathComponent("large.jsonl")
        let paddingLine = #"{"type":"user","message":{"role":"user","content":"stale early prompt "# + String(repeating: "x", count: 400) + #""}}"#
        var lines = Array(repeating: paddingLine, count: 20)
        lines.append(#"{"type":"user","message":{"role":"user","content":"recent prompt"}}"#)
        lines.append(#"{"type":"assistant","message":{"role":"assistant","model":"claude-sonnet-4-6","content":[{"type":"text","text":"recent reply"}],"usage":{"input_tokens":50,"cache_creation_input_tokens":150,"cache_read_input_tokens":800}}}"#)

        let content = lines.joined(separator: "\n") + "\n"
        try content.write(to: transcript, atomically: true, encoding: .utf8)
        XCTAssertGreaterThan(content.utf8.count, 1024)

        let result = try XCTUnwrap(TranscriptTail.read(path: transcript.path, maxBytes: 1024))
        XCTAssertEqual(result.lastPrompt, "recent prompt")
        XCTAssertEqual(result.lastReply, "recent reply")
        XCTAssertEqual(result.model, "claude-sonnet-4-6")
        XCTAssertEqual(result.contextTokens, 1000)
    }

    func testTranscriptTailCacheSkipsUnchangedFilesAndEvictsUnusedEntries() {
        var readCount = 0
        var previousCache: [String: CachedTranscriptTail] = [:]
        var nextCache: [String: CachedTranscriptTail] = [:]
        var currentStamp = TranscriptFileStamp(size: 100, mtime: 1000)
        let sample = TranscriptTailResult(lastPrompt: "hi", lastReply: "hello", model: "claude-sonnet-4-6", contextTokens: 120)

        let first = TranscriptTail.readCached(
            path: "/tmp/t1.jsonl",
            previousCache: previousCache,
            nextCache: &nextCache,
            readTail: { _, _ in
                readCount += 1
                return sample
            },
            statFile: { _ in currentStamp }
        )
        XCTAssertEqual(first, sample)
        XCTAssertEqual(readCount, 1)

        // Second scan carries t1.jsonl forward without re-reading.
        previousCache = nextCache
        previousCache["/tmp/stale.jsonl"] = CachedTranscriptTail(stamp: currentStamp, result: sample)
        nextCache = [:]

        let second = TranscriptTail.readCached(
            path: "/tmp/t1.jsonl",
            previousCache: previousCache,
            nextCache: &nextCache,
            readTail: { _, _ in
                readCount += 1
                return sample
            },
            statFile: { _ in currentStamp }
        )
        XCTAssertEqual(second, sample)
        XCTAssertEqual(readCount, 1)
        XCTAssertNil(nextCache["/tmp/stale.jsonl"])

        // Changed stamp re-reads.
        previousCache = nextCache
        nextCache = [:]
        currentStamp = TranscriptFileStamp(size: 200, mtime: 1005)
        _ = TranscriptTail.readCached(
            path: "/tmp/t1.jsonl",
            previousCache: previousCache,
            nextCache: &nextCache,
            readTail: { _, _ in
                readCount += 1
                return sample
            },
            statFile: { _ in currentStamp }
        )
        XCTAssertEqual(readCount, 2)
    }

    func testTranscriptPathCacheAvoidsRelistingProjectsAcrossScans() {
        var findCount = 0
        let procStart = Date(timeIntervalSince1970: 1_700_000_000)
        let fakeSession = ClaudeProcessSession(
            sessionId: "sess-cached",
            name: nil,
            startedAt: procStart,
            status: "busy",
            procStart: procStart
        )
        let fakeURL = URL(fileURLWithPath: "/tmp/projects/p/sess-cached.jsonl")
        let fakeTail = TranscriptTailResult(lastPrompt: "p", lastReply: "r", model: "claude-sonnet-4-6", contextTokens: 42)
        let stamp = TranscriptFileStamp(size: 10, mtime: 10)

        var tailCache1: [String: CachedTranscriptTail] = [:]
        var pathCache1: [TranscriptPathCacheKey: URL] = [:]
        _ = HooklessAgentActivityReader.readActivity(
            pid: 100,
            agentName: "claude",
            configDirEnv: .unset,
            processCwd: "/tmp/repo",
            processStart: procStart,
            excludedKeys: [],
            optInEnabled: true,
            defaultConfigDir: tempDirectoryURL,
            nextTranscriptCache: &tailCache1,
            nextPathCache: &pathCache1,
            readSession: { _, _, _, _ in fakeSession },
            findTranscript: { _, _, _ in
                findCount += 1
                return fakeURL
            },
            readTail: { _, _ in fakeTail },
            statFile: { _ in stamp },
            fileExists: { _ in true }
        )
        XCTAssertEqual(findCount, 1)

        var tailCache2: [String: CachedTranscriptTail] = [:]
        var pathCache2: [TranscriptPathCacheKey: URL] = [:]
        _ = HooklessAgentActivityReader.readActivity(
            pid: 100,
            agentName: "claude",
            configDirEnv: .unset,
            processCwd: "/tmp/repo",
            processStart: procStart,
            excludedKeys: [],
            optInEnabled: true,
            defaultConfigDir: tempDirectoryURL,
            previousTranscriptCache: tailCache1,
            nextTranscriptCache: &tailCache2,
            previousPathCache: pathCache1,
            nextPathCache: &pathCache2,
            readSession: { _, _, _, _ in fakeSession },
            findTranscript: { _, _, _ in
                findCount += 1
                return fakeURL
            },
            readTail: { _, _ in fakeTail },
            statFile: { _ in stamp },
            fileExists: { _ in true }
        )
        XCTAssertEqual(findCount, 1)
    }

    // MARK: - Herdr sessionId keying, never-touch hiding & opt-out race

    func testHerdrParseListExtractsAgentSessionValue() {
        let json = """
        {"result":{"agents":[
          {"agent":"claude","agent_status":"working","cwd":"/tmp/same","pane_id":"w1:p1","agent_session":{"value":"sess-1"}},
          {"agent":"claude","agent_status":"idle","cwd":"/tmp/same","pane_id":"w1:p2","agent_session":{"value":"sess-2"}},
          {"agent":"agy","agent_status":"blocked","cwd":"/tmp/same","pane_id":"w1:p3"}
        ]}}
        """
        let agents = HerdrAgent.parseList(Data(json.utf8))
        XCTAssertEqual(agents.count, 3)
        XCTAssertEqual(agents[0].sessionId, "sess-1")
        XCTAssertEqual(agents[1].sessionId, "sess-2")
        XCTAssertNil(agents[2].sessionId)
    }

    @MainActor
    func testTwoHerdrPanesInSameCwdGetDifferentActivitiesAndNeverTouchStaysHidden() {
        let pane1 = HerdrAgent(paneId: "w1:p1", kind: "claude", status: "idle", cwd: "/tmp/shared", sessionId: "sess-1")
        let pane2 = HerdrAgent(paneId: "w1:p2", kind: "claude", status: "idle", cwd: "/tmp/shared", sessionId: "sess-2")
        let excludedClaude = HerdrAgent(paneId: "w1:p3", kind: "claude", status: "working", cwd: "/tmp/shared", sessionId: "sess-excluded")
        let unmatchedCodex = HerdrAgent(paneId: "w1:p4", kind: "codex", status: "working", cwd: "/tmp/shared", sessionId: nil)
        let agy = HerdrAgent(paneId: "w1:p5", kind: "agy", status: "blocked", cwd: "/tmp/shared", sessionId: nil)

        let started1 = Date(timeIntervalSince1970: 1_700_000_000)
        let started2 = Date(timeIntervalSince1970: 1_700_001_000)
        let activity1 = HooklessActivity(
            sessionId: "sess-1",
            sessionName: nil,
            startedAt: started1,
            mood: .working,
            model: "claude-sonnet-4-6",
            contextTokens: 1000,
            lastPrompt: "prompt 1",
            lastReply: "reply 1"
        )
        let activity2 = HooklessActivity(
            sessionId: "sess-2",
            sessionName: nil,
            startedAt: started2,
            mood: .needsYou,
            model: "claude-opus-4-5-20251101",
            contextTokens: 2000,
            lastPrompt: "prompt 2",
            lastReply: "reply 2"
        )
        let activitiesBySession = [
            "sess-1": activity1,
            "sess-2": activity2,
        ]

        let store = SessionStore.shared
        store.hooklessInputs = {
            HooklessInputs(herdr: [pane1, pane2, excludedClaude, unmatchedCodex, agy], activities: activitiesBySession)
        }
        addTeardownBlock { @MainActor in store.resetTestingHooks() }
        let visible = FlockRoster(sessionStore: store, showHooklessAgents: true, readHooklessAgentActivity: true)
            .makeFlockMembers(collisions: [])

        // Unmatched claude (e.g. Never-touch) and unmatched codex are hidden; matched panes + agy show, needs-you first.
        let byId = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0) })
        XCTAssertEqual(visible.map(\.id), ["herdr:w1:p2", "herdr:w1:p5", "herdr:w1:p1"])
        XCTAssertTrue(visible.allSatisfy(\.isUnhooked))
        XCTAssertEqual(byId["herdr:w1:p1"]?.caption, "Sonnet 4.6")
        XCTAssertEqual(byId["herdr:w1:p1"]?.startedAt, started1)
        XCTAssertEqual(byId["herdr:w1:p2"]?.caption, "Opus 4.5")
        XCTAssertEqual(byId["herdr:w1:p2"]?.startedAt, started2)
        XCTAssertEqual(byId["herdr:w1:p5"]?.caption, "Antigravity")
        XCTAssertNil(byId["herdr:w1:p5"]?.startedAt)

        let hidden = FlockRoster(sessionStore: store, showHooklessAgents: false, readHooklessAgentActivity: true)
            .makeFlockMembers(collisions: [])
        XCTAssertTrue(hidden.isEmpty)
    }

    func testOptOutRaceDropsActivityAndCachesBeforePublishing() {
        let activity = HooklessActivity(
            sessionId: "s1",
            sessionName: nil,
            startedAt: Date(),
            mood: .needsYou,
            model: "claude-sonnet-4-6",
            contextTokens: 500,
            lastPrompt: "secret",
            lastReply: "secret reply"
        )
        let scanResult = ProcessDiscoveryService.ScanResult(
            agents: [DiscoveredAgent(pid: 123, name: "claude", cwd: "/tmp/repo", mood: .needsYou, activity: activity)],
            cpuTimes: [123: 1.5],
            cpuMoods: [123: .idle],
            herdrActivities: ["s1": activity],
            transcriptCache: ["/tmp/t.jsonl": CachedTranscriptTail(stamp: TranscriptFileStamp(size: 1, mtime: 1), result: TranscriptTailResult(lastPrompt: "secret", lastReply: nil, model: nil, contextTokens: nil))],
            transcriptPathCache: [TranscriptPathCacheKey(configDir: nil, sessionId: "s1"): URL(fileURLWithPath: "/tmp/t.jsonl")]
        )

        let dropped = ProcessDiscoveryService.publishedState(from: scanResult, optInEnabled: false)
        XCTAssertTrue(dropped.herdrActivities.isEmpty)
        XCTAssertTrue(dropped.transcriptCache.isEmpty)
        XCTAssertTrue(dropped.transcriptPathCache.isEmpty)
        XCTAssertEqual(dropped.agents.count, 1)
        XCTAssertNil(dropped.agents[0].activity)
        XCTAssertEqual(dropped.agents[0].mood, .idle)
    }

    @MainActor
    func testDiscoveredFlockMemberCaptionAndDetailHelpers() {
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let agent = DiscoveredAgent(pid: 888, name: "claude", cwd: "/tmp/demo", mood: .idle)
        let withoutActivity = ExpandedPanelView.discoveredFlockMember(agent: agent, activity: nil)
        XCTAssertEqual(withoutActivity.caption, "Claude")
        XCTAssertNil(withoutActivity.startedAt)
        XCTAssertTrue(withoutActivity.isUnhooked)

        let activity = HooklessActivity(
            sessionId: "s2",
            sessionName: nil,
            startedAt: startedAt,
            mood: .needsYou,
            model: "claude-opus-4-5-20251101",
            contextTokens: 250_000,
            lastPrompt: "help",
            lastReply: "waiting"
        )
        let withActivity = ExpandedPanelView.discoveredFlockMember(agent: agent, activity: activity)
        XCTAssertEqual(withActivity.mood, .needsYou)
        XCTAssertEqual(withActivity.startedAt, startedAt)
        XCTAssertEqual(withActivity.caption, "Opus 4.5")

        XCTAssertEqual(HooklessAgentDetailView.contextWindowTokens(for: 100_000), SessionData.standardContextWindow)
        XCTAssertEqual(HooklessAgentDetailView.contextWindowTokens(for: 250_000), SessionData.extendedContextWindow)
        XCTAssertFalse(HooklessAgentDetailView.formattedUptime(from: startedAt, now: startedAt.addingTimeInterval(125)).isEmpty)
    }

    func testEndToEndActivityReaderWithTempSessionAndTranscript() throws {
        let sessionsDir = tempDirectoryURL.appendingPathComponent("sessions", isDirectory: true)
        let projectDir = tempDirectoryURL
            .appendingPathComponent("projects", isDirectory: true)
            .appendingPathComponent("custom-project", isDirectory: true)
        try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)

        let pid: pid_t = 3210
        let procStart = try XCTUnwrap(ClaudeProcessSessionReader.parseProcStart("Mon Nov 30 06:06:43 2026"))
        let sessionJSON = """
        {"sessionId":"sess-e2e","cwd":"/tmp/demo","name":"e2e","startedAt":1796018803000,"status":"waiting","procStart":"Mon Nov 30 06:06:43 2026"}
        """
        try sessionJSON.write(to: sessionsDir.appendingPathComponent("\(pid).json"), atomically: true, encoding: .utf8)

        let transcript = [
            #"{"type":"user","message":{"role":"user","content":"run tests"}}"#,
            #"{"type":"assistant","message":{"role":"assistant","model":"claude-sonnet-4-6","content":[{"type":"text","text":"Need approval"}],"usage":{"input_tokens":10,"cache_creation_input_tokens":40,"cache_read_input_tokens":50}}}"#,
        ].joined(separator: "\n") + "\n"
        try transcript.write(to: projectDir.appendingPathComponent("sess-e2e.jsonl"), atomically: true, encoding: .utf8)

        var tailCache: [String: CachedTranscriptTail] = [:]
        var pathCache: [TranscriptPathCacheKey: URL] = [:]
        let activity = try XCTUnwrap(HooklessAgentActivityReader.readActivity(
            pid: pid,
            agentName: "claude",
            configDirEnv: .set(tempDirectoryURL.path),
            processCwd: "/tmp/demo",
            processStart: procStart,
            excludedKeys: [],
            optInEnabled: true,
            nextTranscriptCache: &tailCache,
            nextPathCache: &pathCache
        ))

        XCTAssertEqual(activity.sessionId, "sess-e2e")
        XCTAssertEqual(activity.sessionName, "e2e")
        XCTAssertEqual(activity.mood, .needsYou)
        XCTAssertEqual(activity.model, "claude-sonnet-4-6")
        XCTAssertEqual(activity.contextTokens, 100)
        XCTAssertEqual(activity.lastPrompt, "run tests")
        XCTAssertEqual(activity.lastReply, "Need approval")
        XCTAssertEqual(tailCache.count, 1)
        XCTAssertEqual(pathCache.count, 1)

        XCTAssertEqual(
            ProcessDiscoveryService.resolvedConfigDirectory(for: .set(".claude-alt"), processCwd: "/tmp/home"),
            "/tmp/home/.claude-alt"
        )
        XCTAssertNil(ProcessDiscoveryService.resolvedConfigDirectory(for: .unset, processCwd: "/tmp/home"))
    }
}
