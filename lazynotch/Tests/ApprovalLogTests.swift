import XCTest
@testable import lazynotch

final class ApprovalLogTests: XCTestCase {
    private var tempDirectory: URL!
    private var createdSessionKeys: [ProviderSessionKey] = []

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ApprovalLogTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        await MainActor.run {
            let store = SessionStore.shared
            store.setApprovalLogForTesting(.shared)
            for key in createdSessionKeys {
                _ = store.process(hookObservation(
                    provider: key.provider,
                    rawSessionId: key.rawSessionId,
                    transcriptPath: nil,
                    cwd: "/tmp/project",
                    event: .sessionEnded
                ))
            }
            createdSessionKeys.removeAll()
        }
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    func testSharedLogIsNoOpUnderXCTest() {
        XCTAssertNil(ApprovalLog.shared.fileURL)
        ApprovalLog.shared.append(makeRecord(summary: "Bash: git status", secondsOffset: 0))
        XCTAssertEqual(ApprovalLog.shared.recent(limit: 50), [])
    }

    func testAppendAndReadLastNNewestFirst() {
        let logURL = tempDirectory.appendingPathComponent("approvals.jsonl")
        let log = ApprovalLog(fileURL: logURL)

        for index in 1...60 {
            log.append(makeRecord(summary: "Read: file-\(index).swift", secondsOffset: TimeInterval(index)))
        }

        let recent = log.recent(limit: 50)
        XCTAssertEqual(recent.count, 50)
        XCTAssertEqual(recent.first?.summary, "Read: file-60.swift")
        XCTAssertEqual(recent.last?.summary, "Read: file-11.swift")
    }

    func testRotationAtSizeLimitKeepsOneBackup() throws {
        let logURL = tempDirectory.appendingPathComponent("approvals.jsonl")
        let backupURL = URL(fileURLWithPath: logURL.path + ".1")
        let tinyLimit: UInt64 = 450
        let log = ApprovalLog(fileURL: logURL, maxFileSizeBytes: tinyLimit)

        for index in 1...8 {
            log.append(makeRecord(summary: "Bash: git status \(index)", secondsOffset: TimeInterval(index)))
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: logURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))

        let activeAttributes = try FileManager.default.attributesOfItem(atPath: logURL.path)
        let activeSize = try XCTUnwrap(activeAttributes[.size] as? UInt64)
        XCTAssertLessThanOrEqual(activeSize, tinyLimit)

        let recent = log.recent(limit: 5)
        XCTAssertEqual(recent.first?.summary, "Bash: git status 8")
        XCTAssertGreaterThanOrEqual(recent.count, 2)
    }

    func testMakeSummaryCapsDetailAt120AndNeverIncludesFileContents() {
        let longCommand = String(repeating: "a", count: 200)
        let bashSummary = ApprovalLog.makeSummary(tool: "Bash", toolInput: ["command": longCommand])
        XCTAssertEqual(bashSummary, "Bash: " + String(repeating: "a", count: 120))

        let writeSummary = ApprovalLog.makeSummary(
            tool: "Write",
            toolInput: [
                "file_path": "/tmp/project/Secret.swift",
                "content": "SUPER_SECRET_FILE_BODY",
            ]
        )
        XCTAssertEqual(writeSummary, "Write: /tmp/project/Secret.swift")
        XCTAssertFalse(writeSummary.contains("SUPER_SECRET_FILE_BODY"))
    }

    @MainActor
    func testSessionStoreLogsDecisionsOnlyWhenBrokerSubmitsAndIncludesCollapseAndApproveAll() async throws {
        let logURL = tempDirectory.appendingPathComponent("store-approvals.jsonl")
        let log = ApprovalLog(fileURL: logURL)
        let store = SessionStore.shared
        store.setApprovalLogForTesting(log)
        defer { store.setApprovalLogForTesting(.shared) }

        let cwd = "/tmp/project"
        let personalDir = tempDirectory.appendingPathComponent(".claude-personal", isDirectory: true)
        let workDir = tempDirectory.appendingPathComponent(".claude-work", isDirectory: true)
        let excludedKeys: Set<String> = [ClaudeAccountStore.key(for: workDir)]

        // 1. User allow
        let s1 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Bash",
            toolInput: ["command": AnyCodable("npm test")]
        )
        let w1 = startBrokerWaiter(requestId: s1.requestId)
        let r1 = await waitUntil { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: s1.requestId) }
        XCTAssertTrue(r1)
        XCTAssertTrue(store.answerPendingQuestions(in: s1.session.sessionKey, selectedOptionIndexesByQuestion: [0: 0]))
        _ = await w1.value
        // The answer lands in the feed under the id the card's option row morphs from.
        XCTAssertEqual(s1.session.recentAnswers.last?.id, SessionAnswer.landingId(requestId: s1.requestId, optionIndex: 0))
        XCTAssertEqual(s1.session.recentAnswers.last?.text, "You allowed Bash")

        // 2. User allow_remember
        let s2 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Bash",
            toolInput: ["command": AnyCodable("git push")],
            permissionSuggestions: [
                AnyCodable([
                    "type": "addRules",
                    "rules": [["toolName": "Bash", "ruleContent": "git push"]],
                    "behavior": "allow",
                    "destination": "localSettings",
                ]),
            ]
        )
        let w2 = startBrokerWaiter(requestId: s2.requestId)
        let r2 = await waitUntil { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: s2.requestId) }
        XCTAssertTrue(r2)
        XCTAssertTrue(store.answerPendingQuestions(in: s2.session.sessionKey, selectedOptionIndexesByQuestion: [0: 1]))
        _ = await w2.value

        // 3. Collapsed cancel -> deny by collapsed
        let s3 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Bash",
            toolInput: ["command": AnyCodable("rm -rf build")]
        )
        let w3 = startBrokerWaiter(requestId: s3.requestId)
        let r3 = await waitUntil { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: s3.requestId) }
        XCTAssertTrue(r3)
        XCTAssertTrue(store.cancelPendingQuestion(in: s3.session.sessionKey))
        _ = await w3.value

        // 4. Stale / no broker waiter -> must NOT log
        let s4 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Read",
            toolInput: ["file_path": AnyCodable("\(cwd)/stale.swift")]
        )
        XCTAssertFalse(store.answerPendingQuestions(in: s4.session.sessionKey, selectedOptionIndexesByQuestion: [0: 0]))

        // 5. Approve all safe -> approves s5 (safe, personal), skips s6 (safe, excluded) and s7 (review, personal)
        let s5 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Read",
            toolInput: ["file_path": AnyCodable("\(cwd)/safe.swift")]
        )
        let s6 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: workDir,
            tool: "Read",
            toolInput: ["file_path": AnyCodable("\(cwd)/excluded.swift")]
        )
        let s7 = registerPermissionSession(
            store: store,
            cwd: cwd,
            configDir: personalDir,
            tool: "Bash",
            toolInput: ["command": AnyCodable("swift test")]
        )
        let w5 = startBrokerWaiter(requestId: s5.requestId)
        let r5 = await waitUntil { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: s5.requestId) }
        XCTAssertTrue(r5)

        let approved = store.approveAllSafePermissionRequests(excludedAccountKeys: excludedKeys, home: "/Users/dev")
        XCTAssertEqual(approved, 1)
        _ = await w5.value
        XCTAssertTrue(s5.session.pendingQuestions.isEmpty)
        XCTAssertFalse(s6.session.pendingQuestions.isEmpty)
        XCTAssertFalse(s7.session.pendingQuestions.isEmpty)

        let entries = log.recent(limit: 10)
        XCTAssertEqual(entries.count, 4)
        XCTAssertEqual(entries[0].by, .approveAll)
        XCTAssertEqual(entries[0].decision, .allow)
        XCTAssertEqual(entries[0].risk, .safe)
        XCTAssertEqual(entries[0].summary, "Read: \(cwd)/safe.swift")

        XCTAssertEqual(entries[1].by, .collapsed)
        XCTAssertEqual(entries[1].decision, .deny)
        XCTAssertEqual(entries[1].risk, .danger)

        XCTAssertEqual(entries[2].by, .user)
        XCTAssertEqual(entries[2].decision, .allowRemember)
        XCTAssertEqual(entries[2].risk, .review)

        XCTAssertEqual(entries[3].by, .user)
        XCTAssertEqual(entries[3].decision, .allow)
        XCTAssertEqual(entries[3].risk, .review)
    }

    private func denyMessage(reason: String?) throws -> String {
        let data = try XCTUnwrap(HookInteractionResponse.makePermissionRequestResponse(
            decision: .deny,
            hookEventName: NormalizedAgentEvent.permissionRequest.rawValue,
            toolInput: nil,
            permissionSuggestions: nil,
            denyReason: reason
        ))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let hook = try XCTUnwrap(json["hookSpecificOutput"] as? [String: Any])
        let decision = try XCTUnwrap(hook["decision"] as? [String: Any])
        XCTAssertEqual(decision["behavior"] as? String, "deny")
        return try XCTUnwrap(decision["message"] as? String)
    }

    func testDenyResponseCarriesTrimmedCollapsedCappedReason() throws {
        XCTAssertEqual(try denyMessage(reason: "  use pnpm\n  instead \n"), "User denied this action: use pnpm instead")
        let long = try denyMessage(reason: String(repeating: "a", count: 900))
        XCTAssertEqual(long, "User denied this action: " + String(repeating: "a", count: HookInteractionResponse.maxDenyReasonLength))
    }

    func testDenyResponseWithoutReasonKeepsTodaysText() throws {
        for reason in [nil, "", " \n\t "] as [String?] {
            XCTAssertEqual(try denyMessage(reason: reason), "User denied this action.")
        }
    }

    @MainActor
    func testDenyWithReasonSendsReasonButLogsOnlyTheDecision() async throws {
        let logURL = tempDirectory.appendingPathComponent("reason-approvals.jsonl")
        let log = ApprovalLog(fileURL: logURL)
        let store = SessionStore.shared
        store.setApprovalLogForTesting(log)
        defer { store.setApprovalLogForTesting(.shared) }

        let s = registerPermissionSession(
            store: store,
            cwd: "/tmp/project",
            configDir: tempDirectory.appendingPathComponent(".claude-personal", isDirectory: true),
            tool: "Bash",
            toolInput: ["command": AnyCodable("npm install")]
        )
        let waiter = startBrokerWaiter(requestId: s.requestId)
        let registered = await waitUntil { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: s.requestId) }
        XCTAssertTrue(registered)
        let denyIndex = try XCTUnwrap(s.session.pendingQuestions.first?.optionIndex(for: .deny))
        XCTAssertTrue(store.answerPendingQuestions(
            in: s.session.sessionKey,
            selectedOptionIndexesByQuestion: [0: denyIndex],
            denyReason: "use pnpm SECRET-REASON"
        ))

        let awaited = await waiter.value
        let data = try XCTUnwrap(awaited)
        let body = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(body.contains("User denied this action: use pnpm SECRET-REASON"))

        let entries = log.recent(limit: 5)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].decision, .deny)
        let raw = try String(contentsOf: logURL, encoding: .utf8)
        XCTAssertFalse(raw.contains("SECRET-REASON"))
        XCTAssertFalse(raw.contains("pnpm"))
    }

    private func makeRecord(summary: String, secondsOffset: TimeInterval) -> ApprovalRecord {
        ApprovalRecord(
            time: Date(timeIntervalSince1970: 1_700_000_000 + secondsOffset),
            provider: .claude,
            sessionId: "sess-1",
            cwd: "/tmp/project",
            tool: "Bash",
            risk: .safe,
            decision: .allow,
            by: .user,
            summary: summary
        )
    }

    @MainActor
    private func registerPermissionSession(
        store: SessionStore,
        cwd: String,
        configDir: URL,
        tool: String,
        toolInput: [String: AnyCodable],
        permissionSuggestions: [AnyCodable]? = nil
    ) -> (session: SessionData, requestId: String) {
        let sessionId = "approval-log-test-\(UUID().uuidString)"
        let requestId = HookInteractionRequest.id(
            provider: .claude,
            rawSessionId: sessionId,
            hookEventName: NormalizedAgentEvent.permissionRequest.rawValue,
            toolUseId: "tool-\(UUID().uuidString)"
        )
        let event = hookObservation(
            provider: .claude,
            rawSessionId: sessionId,
            transcriptPath: configDir.appendingPathComponent("projects/p/\(sessionId).jsonl").path,
            cwd: cwd,
            event: .permissionRequest,
            tool: tool,
            toolInput: toolInput,
            permissionSuggestions: permissionSuggestions,
            interactive: true,
            claudeConfigDir: configDir.path,
            interactionRequestId: requestId
        )
        let session = store.process(event)
        createdSessionKeys.append(session.sessionKey)
        return (session, requestId)
    }

    private func startBrokerWaiter(requestId: String) -> Task<Data?, Never> {
        HookInteractionResponseBroker.shared.registerRequest(requestId)
        return Task.detached {
            HookInteractionResponseBroker.shared.waitForResponse(requestId: requestId, timeout: 1)
        }
    }

    private func waitUntil(timeout: TimeInterval = 20, condition: @escaping @Sendable () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return condition()
    }
}

final class ApprovalTimestampTests: XCTestCase {
    func testTimestampShowsDateOnlyBeyondAWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let weekOld = now.addingTimeInterval(-7 * 86_400)
        let recent = now.addingTimeInterval(-2 * 86_400)
        let old = ApprovalLogRow.timestamp(for: weekOld, now: now, calendar: calendar)
        let mid = ApprovalLogRow.timestamp(for: recent, now: now, calendar: calendar)
        XCTAssertNotEqual(old, mid)
        XCTAssertFalse(ApprovalLogRow.timestamp(for: now, now: now, calendar: calendar).contains(":ss"))
    }
}

final class ApprovalLogStandingTests: XCTestCase {
    private func record(_ decision: ApprovalDecision = .allow, rule: String = "Bash(npm test:*)", seconds: TimeInterval = 0) -> ApprovalRecord {
        ApprovalRecord(
            time: Date(timeIntervalSince1970: 1_700_000_000 + seconds),
            provider: .claude, sessionId: "s", cwd: "/tmp/project", tool: "Bash",
            risk: .review, decision: decision, by: .user, summary: "Bash: npm test",
            rule: rule, ruleDestination: "localSettings"
        )
    }

    func testAppendUpdatesStandingWithoutRereadingTheFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ApprovalStanding-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let log = ApprovalLog(fileURL: dir.appendingPathComponent("approvals.jsonl"))
        XCTAssertNil(log.standing(rule: "Bash(npm test:*)", cwd: "/tmp/project"))
        for index in 0..<3 { log.append(record(seconds: TimeInterval(index))) }
        XCTAssertEqual(log.standing(rule: "Bash(npm test:*)", cwd: "/tmp/project"), 3)
        // The file is gone; the answer comes from memory.
        try FileManager.default.removeItem(at: dir)
        XCTAssertEqual(log.standing(rule: "Bash(npm test:*)", cwd: "/tmp/project"), 3)
    }

    func testStandingSeedsFromTheFileOnInit() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ApprovalStanding-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("approvals.jsonl")
        let first = ApprovalLog(fileURL: url)
        for index in 0..<4 { first.append(record(seconds: TimeInterval(index))) }
        let second = ApprovalLog(fileURL: url)
        // `recent` runs behind the seeding on the log's queue, so the tallies are ready after it.
        _ = second.recent(limit: 1)
        XCTAssertEqual(second.standing(rule: "Bash(npm test:*)", cwd: "/tmp/project"), 4)
    }

    func testNilFileURLHasNoStanding() {
        let log = ApprovalLog(fileURL: nil)
        for index in 0..<3 { log.append(record(seconds: TimeInterval(index))) }
        XCTAssertNil(log.standing(rule: "Bash(npm test:*)", cwd: "/tmp/project"))
    }

    func testOldLineWithoutRuleDecodes() throws {
        let json = #"{"time":"2026-01-01T00:00:00Z","provider":"claude","sessionId":"s","cwd":"/tmp","tool":"Bash","risk":"safe","decision":"allow","by":"user","summary":"Bash: ls"}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ApprovalRecord.self, from: Data(json.utf8))
        XCTAssertNil(decoded.rule)
        XCTAssertNil(decoded.ruleDestination)
    }

    func testRememberedRulePicksTheLocalSettingsSuggestion() {
        func suggestion(_ destination: String, _ content: String) -> AnyCodable {
            AnyCodable([
                "type": "addRules", "behavior": "allow", "destination": destination,
                "rules": [["toolName": "Bash", "ruleContent": content]],
            ] as [String: Any])
        }
        let picked = HookInteractionResponse.rememberedRule([suggestion("userSettings", "git:*"), suggestion("localSettings", "npm test:*")])
        XCTAssertEqual(picked?.key, "Bash(npm test:*)")
        XCTAssertEqual(picked?.destination, "localSettings")
        XCTAssertNil(HookInteractionResponse.rememberedRule(nil))
    }
}
