import Foundation

// TEMPORARY, for the A2 migration only: the old SessionData mutators, now thin wrappers over the lifecycle.
// Each writer group moves to `SessionStore.apply`; this file is deleted with the last one.
extension SessionData {
    private func mutate<T>(_ body: (inout SessionLifecycle) -> T) -> T {
        var next = lifecycle
        let result = body(&next)
        apply(next)
        return result
    }

    func updateTask(_ newTask: NotchiTask) {
        if mutate({ $0.updateTask(newTask, now: Date()) }) { resetSleepTimer() }
    }

    func updateProcessingState(isProcessing: Bool) {
        mutate { $0.updateProcessingState(isProcessing: isProcessing, now: Date()) }
    }

    func recordUserPrompt(
        _ prompt: String?,
        hasAttachments: Bool = false,
        imageAttachments: [UserPromptImageAttachment] = [],
        hasOtherAttachments: Bool = false
    ) {
        let record = PromptRecord(
            text: prompt,
            hasAttachments: hasAttachments,
            imageAttachments: imageAttachments,
            hasOtherAttachments: hasOtherAttachments
        )
        mutate { $0.recordUserPrompt(record, provider: provider, now: Date()) }
    }

    func backfillUserPrompt(_ prompt: String) { mutate { $0.backfillUserPrompt(prompt, provider: provider) } }
    func updatePermissionMode(_ mode: String) { mutate { $0.permissionMode = mode } }
    func clearAssistantMessages() { mutate { $0.clearAssistantMessages() } }
    func clearRecentEvents() { mutate { $0.clearRecentEvents() } }
    func recordAnswer(_ answer: SessionAnswer) { mutate { $0.recordAnswer(answer) } }
    func recordAssistantMessages(_ messages: [AssistantMessage]) { mutate { $0.recordAssistantMessages(messages, now: Date()) } }
    func clearRunningHelpers() { mutate { $0.clearRunningHelpers() } }
    func noteTouchedFile(_ path: String, at date: Date = Date()) { mutate { $0.noteTouchedFile(path, at: date) } }

    func recordPreToolUse(tool: String?, toolInput: [String: Any]?, toolUseId: String?) {
        mutate { $0.recordPreToolUse(tool: tool, toolInput: toolInput, toolUseId: toolUseId, now: Date()) }
    }

    func recordPostToolUse(tool: String?, toolUseId: String?, success: Bool) {
        mutate { $0.recordPostToolUse(tool: tool, toolUseId: toolUseId, success: success, now: Date()) }
    }

    func insertRunningHelper(_ id: String, at seenAt: Date = Date()) {
        mutate { $0.insertRunningHelper(id, now: Date(), seenAt: seenAt) }
    }

    func removeRunningHelper(_ id: String) { mutate { $0.removeRunningHelper(id, now: Date()) } }

    func pruneStaleHelpers(now: Date = Date(), staleAfter: TimeInterval) {
        mutate { $0.pruneStaleHelpers(now: now, staleAfter: staleAfter) }
    }

    func setPendingQuestions(_ questions: [PendingQuestion], responseContext: PendingQuestionResponseContext? = nil) {
        mutate { $0.setPendingQuestions(questions, responseContext: responseContext, now: Date()) }
    }

    func clearPendingQuestions() {
        if mutate({ $0.clearPendingQuestions() }) { resetSleepTimer() }
    }

    func updateHerdrPane(_ paneId: String?) {
        mutate { if let paneId, !paneId.isEmpty { $0.runtime.herdrPaneId = paneId } }
    }

    func updateTerminal(_ terminal: [String: String]?) {
        mutate { if let terminal, !terminal.isEmpty { $0.runtime.terminal = terminal } }
    }

    func updateClaudeAccount(configDir: String?, transcriptPath: String?) {
        guard provider == .claude else { return }
        mutate {
            $0.runtime.claudeConfigDir = configDir
            $0.runtime.claudeConfigDirectory = Self.claudeConfigDirectory(transcriptPath: transcriptPath, rawConfigDir: configDir)
        }
    }

    func updateClaudeRuntime(processId: Int?) { updateProcessId(processId, for: .claude) }
    func updateDevinRuntime(processId: Int?) { updateProcessId(processId, for: .devin) }

    func updateCodexRuntime(processId: Int?, origin: CodexOrigin?) {
        guard provider == .codex else { return }
        updateProcessId(processId, for: .codex)
        if let origin { mutate { $0.runtime.codexOrigin = origin } }
    }

    private func updateProcessId(_ processId: Int?, for provider: AgentProvider) {
        guard self.provider == provider, let processId, SessionLifecycle.isValidProcessId(processId) else { return }
        mutate { $0.runtime.processId = processId }
    }

    func updateCodexThreadMetadata(transcriptPath: String, metadata: CodexThreadMetadata?) {
        guard provider == .codex else { return }
        let trimmedPath = transcriptPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { return }
        mutate { $0.runtime.transcriptPath = trimmedPath }
        updateCodexThreadMetadata(metadata)
    }

    func updateCodexCompactionSignal(_ signal: CodexCompactionSignal?) {
        guard provider == .codex else { return }
        let observation = AgentObservation(sessionKey: sessionKey, context: nil, kind: .compactionSignal(signal))
        let (next, effects) = SessionReducer.reduce(lifecycle, observation, now: Date())
        apply(next)
        if effects.contains(.armSleepTimer) { resetSleepTimer() }
    }

    func resetSleepTimer() {
        legacySleepTimer?.cancel()
        legacySleepTimer = Task {
            try? await Task.sleep(for: Self.sleepDelay)
            guard !Task.isCancelled else { return }
            // Waiting on the user is not idleness. The timer is re-armed when the wait ends.
            guard !lifecycle.isWaitingOnUser else { return }
            updateTask(.sleeping)
        }
    }

    func endSession() {
        legacySleepTimer?.cancel()
        legacySleepTimer = nil
        mutate { $0.end() }
    }
}
