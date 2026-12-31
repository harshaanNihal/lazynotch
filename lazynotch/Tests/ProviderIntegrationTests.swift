import Foundation
import XCTest
@testable import lazynotch

final class ProviderIntegrationTests: XCTestCase {
    private struct TestIntegration: ProviderIntegration {
        nonisolated let provider: AgentProvider
        nonisolated let available: Bool
        nonisolated let installed: Bool
        nonisolated let installSucceeds: Bool
        nonisolated let onUninstall: @Sendable () -> Void

        nonisolated init(
            provider: AgentProvider,
            available: Bool,
            installed: Bool,
            installSucceeds: Bool = true,
            onUninstall: @escaping @Sendable () -> Void = {}
        ) {
            self.provider = provider
            self.available = available
            self.installed = installed
            self.installSucceeds = installSucceeds
            self.onUninstall = onUninstall
        }

        nonisolated func installIfNeeded() -> Bool { installSucceeds }
        nonisolated func uninstall() { onUninstall() }
        nonisolated func isProviderAvailable() -> Bool { available }
        nonisolated func isInstalled() -> Bool { installed }
        nonisolated var hookScriptURL: URL? { URL(fileURLWithPath: "/dev/null") }
        nonisolated func configureForLaunch() {}
        nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? { nil }
        nonisolated var capabilities: ProviderCapabilities { ProviderCapabilities() }
        nonisolated var displayName: String { "Test" }
        nonisolated var spinnerVerb: String { "Testing" }
        nonisolated var transcriptFormat: TranscriptFormat? { nil }
    }

    private nonisolated final class HooksPreferenceRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var enabledByProvider: [AgentProvider: Bool] = [:]

        func set(_ enabled: Bool, for provider: AgentProvider) {
            lock.lock()
            defer { lock.unlock() }
            enabledByProvider[provider] = enabled
        }

        func value(for provider: AgentProvider) -> Bool? {
            lock.lock()
            defer { lock.unlock() }
            return enabledByProvider[provider]
        }
    }

    // Only Claude's hook waits for an answer, so only Claude's permission prompts can be answered from the notch.
    func testOnlyClaudePermissionPromptsAreAnswerable() {
        XCTAssertTrue(AgentProvider.claude.capabilities.permissionPrompts)
        XCTAssertFalse(AgentProvider.codex.capabilities.permissionPrompts)
        XCTAssertFalse(AgentProvider.devin.capabilities.permissionPrompts)
    }

    func testCapabilitiesPerIntegration() {
        XCTAssertEqual(ClaudeIntegration().capabilities, ProviderCapabilities(
            permissionPrompts: true, usageResumeTriggers: true, derivedTranscriptFallback: true,
            backfillsPrompt: true, namesSessionsByProcess: true, accounts: true
        ))
        XCTAssertEqual(CodexIntegration().capabilities, ProviderCapabilities(
            permissionModeFromTranscript: true, threadMetadata: true, marksTranscriptOnSessionStart: true,
            waitsFromTranscript: true
        ))
        XCTAssertEqual(DevinIntegration().capabilities, ProviderCapabilities(refreshesUsageOnTurnEnd: true))
        for provider in AgentProvider.allCases {
            XCTAssertEqual(provider.capabilities, provider.integration.capabilities)
            XCTAssertEqual(provider.integration.provider, provider)
        }
    }

    func testDisplayNamesSpinnerVerbsAndTranscriptFormats() {
        XCTAssertEqual(AgentProvider.hooked.map(\.displayName), ["Claude", "Codex", "Devin", "Cursor", "OpenCode", "Gemini CLI", "Copilot CLI"])
        XCTAssertEqual(AgentProvider.hooked.map { $0.integration.spinnerVerb }, ["Clauding", "Codexing", "Devining", "Cursoring", "OpenCoding", "Geminiing", "Copiloting"])
        XCTAssertEqual(AgentProvider.antigravity.displayName, "Antigravity")
        XCTAssertEqual(ClaudeIntegration().transcriptFormat, .claudeJSONL)
        XCTAssertEqual(CodexIntegration().transcriptFormat, .codexRollout)
        XCTAssertNil(DevinIntegration().transcriptFormat)
    }

    private func lifecycle(processId: Int?, origin: CodexOrigin? = nil) -> SessionLifecycle {
        var lifecycle = SessionLifecycle(cwd: "/tmp", isInteractive: true, lastActivity: Date(timeIntervalSince1970: 0))
        lifecycle.runtime.processId = processId
        lifecycle.runtime.codexOrigin = origin
        return lifecycle
    }

    func testClaudeAndDevinMonitorTheirProcessWhateverTheHost() {
        for integration in [ClaudeIntegration() as any ProviderIntegration, DevinIntegration()] {
            XCTAssertEqual(integration.monitoredProcessId(lifecycle(processId: 42), hostBundleId: nil), 42)
            XCTAssertNil(integration.monitoredProcessId(lifecycle(processId: nil), hostBundleId: "com.example.host"))
        }
    }

    func testCodexMonitorsACLISessionOrADesktopSessionWithAKnownHost() {
        let codex = CodexIntegration()
        XCTAssertEqual(codex.monitoredProcessId(lifecycle(processId: 42, origin: .cli), hostBundleId: nil), 42)
        XCTAssertEqual(codex.monitoredProcessId(lifecycle(processId: 42, origin: .desktop), hostBundleId: "com.openai.codex"), 42)
        XCTAssertNil(codex.monitoredProcessId(lifecycle(processId: 42, origin: .desktop), hostBundleId: nil))
        XCTAssertNil(codex.monitoredProcessId(lifecycle(processId: 42, origin: nil), hostBundleId: nil))
        XCTAssertNil(codex.monitoredProcessId(lifecycle(processId: nil, origin: .cli), hostBundleId: "com.openai.codex"))
    }

    // Each integration reads its own provider's pid field off the envelope into the one runtime pid.
    func testEachIntegrationNormalizesItsOwnProcessIdIntoTheContext() {
        CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        defer { CodexIntegration.resetTranscriptBackedSessionTrackingForTests() }
        let cases: [(AgentProvider, AgentHookEnvelope)] = [
            (.claude, AgentHookEnvelope(provider: .claude, sessionId: "s", transcriptPath: nil, cwd: "/tmp", event: "SessionStart", claudeProcessId: 11)),
            (.codex, AgentHookEnvelope(provider: .codex, sessionId: "s", transcriptPath: "/tmp/r.jsonl", cwd: "/tmp", event: "SessionStart", codexProcessId: 22)),
            (.devin, AgentHookEnvelope(provider: .devin, sessionId: "s", transcriptPath: nil, cwd: "/tmp", event: "SessionStart", devinProcessId: 33)),
        ]
        for (provider, envelope) in cases {
            let observation = provider.integration.normalize(envelope)
            XCTAssertEqual(observation?.context?.processId, [AgentProvider.claude: 11, .codex: 22, .devin: 33][provider], "\(provider)")
        }
    }

    func testOnlyCodexDesktopSessionsHaveAnAppURL() {
        XCTAssertEqual(
            CodexIntegration().appURL(rawSessionId: "thread-1", lifecycle(processId: 1, origin: .desktop))?.absoluteString,
            "codex://threads/thread-1"
        )
        XCTAssertNil(CodexIntegration().appURL(rawSessionId: "thread-1", lifecycle(processId: 1, origin: .cli)))
        XCTAssertNil(ClaudeIntegration().appURL(rawSessionId: "s", lifecycle(processId: 1, origin: .desktop)))
        XCTAssertNil(DevinIntegration().appURL(rawSessionId: "s", lifecycle(processId: 1)))
    }

    @MainActor
    func testIntegrationCoordinatorDeliversCodexEventsInReceivedOrder() async throws {
        CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        defer { CodexIntegration.resetTranscriptBackedSessionTrackingForTests() }

        let eventSource = TestAgentHookEventSource()
        let coordinator = IntegrationCoordinator(
            eventSource: eventSource,
            adapters: [CodexIntegration()]
        )
        defer { coordinator.stop() }

        var deliveredPrompts: [String] = []
        let deliveredAllEvents = expectation(description: "Delivered all Codex events")
        deliveredAllEvents.expectedFulfillmentCount = 3

        coordinator.start { event in
            deliveredPrompts.append(event.userPrompt ?? "")
            deliveredAllEvents.fulfill()
        }

        try eventSource.emit(codexEnvelope(prompt: "one"))
        try eventSource.emit(codexEnvelope(prompt: "two"))
        try eventSource.emit(codexEnvelope(prompt: "three"))

        await fulfillment(of: [deliveredAllEvents], timeout: 1)

        XCTAssertEqual(deliveredPrompts, ["one", "two", "three"])
    }

    func testClaudeAdapterNormalizesEnvelopeIntoObservation() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-session",
            "cwd": "/tmp",
            "event": "SessionStart",
            "status": "waiting_for_input",
            "claude_process_id": 12345,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = ClaudeIntegration().normalize(envelope)

        XCTAssertEqual(event?.provider, .claude)
        XCTAssertEqual(event?.hookEvent, .sessionStarted)
        XCTAssertEqual(event?.sessionId, "claude:claude-session")
        XCTAssertEqual(event?.processId, 12345)
    }

    func testClaudeAdapterUnwrapsPastedContentTags() {
        let envelope = AgentHookEnvelope(
            sessionId: "claude-pasted", cwd: "/tmp", event: "UserPromptSubmit",
            userPrompt: "look at this <pasted_content id=\"c32b\">\nfix the bubble\n</pasted_content id=\"c32b\"> please"
        )

        XCTAssertEqual(ClaudeIntegration().normalize(envelope)?.userPrompt, "look at this fix the bubble please")
    }

    func testClaudeAdapterKeepsAPromptThatOnlyMentionsTheTagName() {
        let prompt = "what does <pasted_content> mean in <b>this</b> file?"
        let envelope = AgentHookEnvelope(sessionId: "claude-plain", cwd: "/tmp", event: "UserPromptSubmit", userPrompt: prompt)

        XCTAssertEqual(ClaudeIntegration().normalize(envelope)?.userPrompt, prompt)
    }

    func testCodexAdapterLeavesPastedContentTagsVerbatim() {
        CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        defer { CodexIntegration.resetTranscriptBackedSessionTrackingForTests() }
        let prompt = "why does <pasted_content id=\"x\">text</pasted_content id=\"x\"> show up?"
        let envelope = AgentHookEnvelope(
            provider: .codex, sessionId: "codex-pasted", transcriptPath: "/tmp/rollout.jsonl", cwd: "/tmp",
            event: "UserPromptSubmit", userPrompt: prompt
        )

        XCTAssertEqual(CodexIntegration().normalize(envelope)?.userPrompt, prompt)
    }

    func testClaudeAdapterLeavesCodexStylePreambleIntact() throws {
        let prompt = """
        # Files mentioned by the user:

        ## notes.md: /tmp/notes.md
        """
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "user_prompt": prompt,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = ClaudeIntegration().normalize(envelope)

        XCTAssertEqual(event?.userPrompt, prompt)
        XCTAssertEqual(event?.userPromptHasAttachments, false)
    }

    func testCodexAdapterNormalizesSupportedEnvelopeIntoObservation() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": "hello",
            "codex_process_id": 12345,
            "codex_origin": "cli",
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertEqual(event?.provider, .codex)
        XCTAssertEqual(event?.hookEvent, .userPromptSubmitted)
        XCTAssertEqual(event?.userPrompt, "hello")
        XCTAssertEqual(event?.sessionId, "codex:codex-session")
        XCTAssertEqual(event?.processId, 12345)
        XCTAssertEqual(event?.codexOrigin, .cli)
    }

    func testCodexAdapterStripsFilesMentionedPreambleFromPrompt() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": """
            # Files mentioned by the user:

            ## CleanShot.png: /Users/ruban/Library/Application Support/CleanShot/media/CleanShot.png

            ## My request for Codex:
            testing
            """,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertEqual(event?.userPrompt, "testing")
        XCTAssertEqual(event?.userPromptHasAttachments, true)
    }

    func testCodexAdapterUsesAttachedFilePromptWhenFilesPreambleHasNoRequestText() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": """
            # Files mentioned by the user:

            ## CleanShot.png: /Users/ruban/Library/Application Support/CleanShot/media/CleanShot.png
            """,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertNil(event?.userPrompt)
        XCTAssertEqual(event?.userPromptHasAttachments, true)
    }

    func testCodexAdapterPrependsAttachedFileWhenHookMarksAttachments() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": "testing\n",
            "has_attachments": true,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertEqual(event?.userPrompt, "testing")
        XCTAssertEqual(event?.userPromptHasAttachments, true)
    }

    func testCodexAdapterUsesAttachedFileWhenHookMarksAttachmentsWithoutPrompt() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "has_attachments": true,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertNil(event?.userPrompt)
        XCTAssertEqual(event?.userPromptHasAttachments, true)
    }

    func testCodexAdapterExtractsT3ImageDescriptor() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": """
            can you check this?

            [Attached image "screenshot.png" is saved at: /Users/test/.t3/userdata/attachments/screenshot.png]
            """,
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = CodexIntegration().normalize(envelope)

        XCTAssertEqual(event?.userPrompt, "can you check this?")
        XCTAssertEqual(event?.userPromptHasAttachments, true)
        XCTAssertEqual(event?.userPromptImageAttachments, [
            UserPromptImageAttachment(
                displayName: "screenshot.png",
                path: "/Users/test/.t3/userdata/attachments/screenshot.png"
            ),
        ])
    }

    func testCodexAdapterDropsUnsupportedEnvelope() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "codex-session",
            "cwd": "/tmp",
            "event": "PermissionRequest",
            "status": "waiting_for_input",
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        XCTAssertNil(CodexIntegration().normalize(envelope))
    }

    func testCodexAdapterDropsCodexSessionWithoutTranscriptPath() throws {
        let sessionId = "codex-untrackable-\(UUID().uuidString)"
        let adapter = CodexIntegration()
        addTeardownBlock {
            CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        }

        let promptData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": NSNull(),
            "permission_mode": "bypassPermissions",
            "user_prompt": "internal prompt text should not matter",
        ])
        let promptEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: promptData)
        XCTAssertNil(adapter.normalize(promptEnvelope))

        let stopData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "Stop",
            "status": "waiting_for_input",
            "transcript_path": NSNull(),
            "permission_mode": "bypassPermissions",
        ])
        let stopEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: stopData)
        XCTAssertNil(adapter.normalize(stopEnvelope))
    }

    func testCodexAdapterAllowsTranscriptBackedSessionAndLaterStopWithoutTranscriptPath() throws {
        let sessionId = "codex-trackable-\(UUID().uuidString)"
        let adapter = CodexIntegration()
        addTeardownBlock {
            CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        }

        let promptData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": "hello",
        ])
        let promptEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: promptData)
        XCTAssertEqual(adapter.normalize(promptEnvelope)?.hookEvent, .userPromptSubmitted)

        let stopData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "Stop",
            "status": "waiting_for_input",
            "transcript_path": NSNull(),
        ])
        let stopEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: stopData)
        XCTAssertEqual(adapter.normalize(stopEnvelope)?.hookEvent, .stop)
    }

    func testCodexAdapterClearsTrackingOnStopWithTranscriptPath() throws {
        let sessionId = "codex-trackable-\(UUID().uuidString)"
        let adapter = CodexIntegration()
        addTeardownBlock {
            CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        }

        let promptData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/codex-rollout.jsonl",
            "user_prompt": "hello",
        ])
        let promptEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: promptData)
        XCTAssertEqual(adapter.normalize(promptEnvelope)?.hookEvent, .userPromptSubmitted)

        let stopData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "Stop",
            "status": "waiting_for_input",
            "transcript_path": "/tmp/codex-rollout.jsonl",
        ])
        let stopEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: stopData)
        XCTAssertEqual(adapter.normalize(stopEnvelope)?.hookEvent, .stop)

        let strayData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": NSNull(),
            "user_prompt": "stray",
        ])
        let strayEnvelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: strayData)
        XCTAssertNil(adapter.normalize(strayEnvelope))
    }

    func testClaudeAdapterDropsUnknownEnvelope() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-session",
            "cwd": "/tmp",
            "event": "NotARealClaudeEvent",
            "status": "waiting_for_input",
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        XCTAssertNil(ClaudeIntegration().normalize(envelope))
    }

    func testIntegrationCoordinatorReportsProviderAvailabilityFromAdapters() {
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(provider: .claude, available: false, installed: false),
                TestIntegration(provider: .codex, available: true, installed: false),
            ],
            hooksEnabledPreference: { _ in true },
            setHooksEnabledPreference: { _, _ in }
        )

        XCTAssertFalse(coordinator.isProviderAvailable(for: .claude))
        XCTAssertTrue(coordinator.isProviderAvailable(for: .codex))
    }

    func testIntegrationCoordinatorDistinguishesProviderUnavailableFromInstallFailure() {
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(
                    provider: .claude,
                    available: false,
                    installed: false
                ),
                TestIntegration(
                    provider: .codex,
                    available: true,
                    installed: false,
                    installSucceeds: false
                ),
            ],
            hooksEnabledPreference: { _ in true },
            setHooksEnabledPreference: { _, _ in }
        )

        XCTAssertEqual(coordinator.installStatus(for: .claude), .providerUnavailable)
        XCTAssertEqual(coordinator.installHooksIfNeededStatus(for: .claude), .providerUnavailable)
        XCTAssertEqual(coordinator.installStatus(for: .codex), .notInstalled)
        XCTAssertEqual(coordinator.installHooksIfNeededStatus(for: .codex), .failed)
    }

    func testIntegrationCoordinatorReportsDisabledStatusWhenHooksPreferenceIsOff() {
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(provider: .claude, available: true, installed: true),
            ],
            hooksEnabledPreference: { _ in false },
            setHooksEnabledPreference: { _, _ in }
        )

        XCTAssertEqual(coordinator.installStatus(for: .claude), .disabled)
    }

    func testIntegrationCoordinatorReportsProviderUnavailableOverDisabledPreference() {
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(provider: .claude, available: false, installed: false),
            ],
            hooksEnabledPreference: { _ in false },
            setHooksEnabledPreference: { _, _ in }
        )

        XCTAssertEqual(coordinator.installStatus(for: .claude), .providerUnavailable)
    }

    func testIntegrationCoordinatorPersistsEnabledPreferenceOnlyWhenInstallSucceeds() {
        let recorder = HooksPreferenceRecorder()
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(provider: .claude, available: true, installed: true),
                TestIntegration(provider: .codex, available: true, installed: false, installSucceeds: false),
            ],
            hooksEnabledPreference: { recorder.value(for: $0) ?? true },
            setHooksEnabledPreference: { recorder.set($0, for: $1) }
        )

        XCTAssertEqual(coordinator.setHooksEnabled(true, for: .claude), .installed)
        XCTAssertEqual(recorder.value(for: .claude), true)

        XCTAssertEqual(coordinator.setHooksEnabled(true, for: .codex), .failed)
        XCTAssertEqual(recorder.value(for: .codex), false)
    }

    func testIntegrationCoordinatorSetHooksDisabledUninstallsAndPersistsPreference() {
        let recorder = HooksPreferenceRecorder()
        let uninstallExpectation = expectation(description: "uninstall called")
        let coordinator = IntegrationCoordinator(
            eventSource: SocketServer(socketPath: "/tmp/lazynotch-test-\(UUID().uuidString).sock"),
            adapters: [
                TestIntegration(
                    provider: .claude,
                    available: true,
                    installed: true,
                    onUninstall: { uninstallExpectation.fulfill() }
                ),
            ],
            hooksEnabledPreference: { recorder.value(for: $0) ?? true },
            setHooksEnabledPreference: { recorder.set($0, for: $1) }
        )

        XCTAssertEqual(coordinator.setHooksEnabled(false, for: .claude), .disabled)
        XCTAssertEqual(recorder.value(for: .claude), false)
        wait(for: [uninstallExpectation], timeout: 1)
    }

    func testDevinAdapterNormalizesPromptEnvelopeIntoObservation() throws {
        let envelope = try devinEnvelope([
            "event": "UserPromptSubmit",
            "status": "processing",
            "user_prompt": "hey my friend!",
            "devin_process_id": 4321,
        ])

        let event = DevinIntegration().normalize(envelope)

        XCTAssertEqual(event?.provider, .devin)
        XCTAssertEqual(event?.hookEvent, .userPromptSubmitted)
        XCTAssertEqual(event?.sessionId, "devin:opposite-beechnut")
        XCTAssertEqual(event?.cwd, "/Users/me/devin-project")
        XCTAssertEqual(event?.userPrompt, "hey my friend!")
        XCTAssertEqual(event?.processId, 4321)
        XCTAssertNil(event?.transcriptPath)
    }

    func testDevinAdapterMapsDevinToolNamesToLazyNotchToolNames() throws {
        let expectedToolNames = [
            "exec": "Bash",
            "read": "Read",
            "write": "Write",
            "edit": "Edit",
            "apply_patch": "Edit",
            "grep": "Grep",
            "glob": "Glob",
            "run_subagent": "Task",
            "webfetch": "WebFetch",
            "todo_write": "TodoWrite",
            "mcp__github__create_issue": "mcp__github__create_issue",
        ]

        for (devinTool, lazyNotchTool) in expectedToolNames {
            let envelope = try devinEnvelope([
                "event": "PreToolUse",
                "status": "running_tool",
                "tool": devinTool,
            ])

            XCTAssertEqual(DevinIntegration().normalize(envelope)?.tool, lazyNotchTool, devinTool)
        }
    }

    func testDevinAdapterCarriesLastAssistantMessageOnStop() throws {
        let reply = "The directory contains:\n- `hooks.log`"
        let envelope = try devinEnvelope([
            "event": "Stop",
            "status": "waiting_for_input",
            "last_assistant_message": reply,
        ])

        let event = DevinIntegration().normalize(envelope)

        XCTAssertEqual(event?.hookEvent, .stop)
        XCTAssertEqual(event?.lastAssistantMessage, reply)
    }

    func testDevinAdapterDropsEventsLazyNotchDoesNotRegisterForDevin() throws {
        for unregisteredEvent in ["PermissionRequest", "PostCompaction", "Notification"] {
            let envelope = try devinEnvelope(["event": unregisteredEvent, "status": "unknown"])

            XCTAssertNil(DevinIntegration().normalize(envelope), unregisteredEvent)
        }
    }

    func testDevinSessionsDoNotDeriveAClaudeTranscriptPath() {
        let path = ConversationParser.resolvedTranscriptPath(
            for: .devin,
            sessionId: "opposite-beechnut",
            cwd: "/Users/me/devin-project",
            transcriptPath: nil
        )

        XCTAssertNil(path)
    }

    private func devinEnvelope(_ fields: [String: Any]) throws -> AgentHookEnvelope {
        let base: [String: Any] = [
            "provider": "devin",
            "session_id": "opposite-beechnut",
            "cwd": "/Users/me/devin-project",
        ]
        let data = try JSONSerialization.data(withJSONObject: base.merging(fields) { _, new in new })
        return try JSONDecoder().decode(AgentHookEnvelope.self, from: data)
    }

    private func codexEnvelope(prompt: String) throws -> AgentHookEnvelope {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "ordered-codex-session",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/ordered-codex-rollout.jsonl",
            "user_prompt": prompt,
        ])
        return try JSONDecoder().decode(AgentHookEnvelope.self, from: data)
    }
}

private enum TestAgentHookEventSourceError: Error {
    case missingHandler
}

private final class TestAgentHookEventSource: AgentHookEventSource, @unchecked Sendable {
    private let lock = NSLock()
    private var handler: AgentHookEnvelopeHandler?

    nonisolated func start(onEvent: @escaping AgentHookEnvelopeHandler) {
        lock.lock()
        handler = onEvent
        lock.unlock()
    }

    nonisolated func stop() {
        lock.lock()
        handler = nil
        lock.unlock()
    }

    nonisolated func emit(_ envelope: AgentHookEnvelope) throws {
        lock.lock()
        let currentHandler = handler
        lock.unlock()

        guard let currentHandler else {
            throw TestAgentHookEventSourceError.missingHandler
        }

        // Keep this helper for non-interactive events; interaction requests block
        // the handler while waiting for a response.
        _ = currentHandler(envelope, {})
    }
}
