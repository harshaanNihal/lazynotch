import AppKit
import Observation
import os

private let logger = Logger(subsystem: "com.ruban.notchi", category: "AskStore")

nonisolated enum AskPhase: Equatable, Sendable {
    case idle
    case running
    case done(String)
    case failed(String)
}

/// The Ask page's state. It lives here rather than in the view so it survives the panel collapsing.
@MainActor
@Observable
final class AskStore {
    static let shared = AskStore()

    nonisolated static let maxSourceLength = 20_000
    static let copiedFeedbackDuration: Duration = .seconds(1.5)

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    var sourceText = ""
    var instruction = ""
    private(set) var phase: AskPhase = .idle
    /// The chat so far. A new source or "New chat" starts it over.
    private(set) var turns: [AskTurn] = []
    /// What the running request asked, shown in the chat until its reply lands.
    private(set) var pendingRequest: String?
    private(set) var isShowingCopied = false
    /// Bumped whenever the Ask page should take keyboard focus, even if it's already on screen.
    private(set) var focusRequest = 0
    /// Chips from `rewrite-actions.json`, shown after the built-in ones.
    private(set) var userChips: [RewriteChip] = []
    /// Set by the Rewrite page while it's on screen, so its Cmd+1…9 shortcuts don't fire elsewhere.
    var isPageVisible = false

    private let runner: @Sendable (ClaudeAskRequest) async throws -> String
    private var runTask: Task<Void, Never>?
    // A cancelled run can still finish after the next one starts; only the latest run may set the phase.
    private var runGeneration = 0
    private var copiedResetTask: Task<Void, Never>?

    init(runner: @escaping @Sendable (ClaudeAskRequest) async throws -> String = { try await ClaudeAskRunner.run($0) }) {
        self.runner = runner
    }

    var isRunning: Bool { phase == .running }

    /// The latest reply, which Copy, the chips and follow-ups work on.
    var result: String? { turns.last?.reply }

    /// Takes the clipboard's text as the new source. Anything that isn't text leaves the source as it was.
    func loadClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        setSource(text)
    }

    func setSource(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let truncated = String(text.prefix(Self.maxSourceLength))
        guard truncated != sourceText else { return }
        cancel()
        sourceText = truncated
        turns = []
        phase = .idle
    }

    /// Cmd+1…9: loads that clipboard history entry, but only while the Rewrite page is on screen.
    func loadHistoryEntry(at index: Int) -> Bool {
        let entries = ClipboardHistory.shared.entries
        guard isPageVisible, entries.indices.contains(index) else { return false }
        setSource(entries[index])
        return true
    }

    func requestFocus() {
        focusRequest &+= 1
    }

    /// Works on the latest reply once there is one, so a chip refines the chat's answer.
    func run(action: AskAction) {
        guard let text = result ?? nonEmptySource else { return }
        start(.action(action, source: text), asking: action.title)
    }

    func run(chip: RewriteChip) {
        guard let text = result ?? nonEmptySource else { return }
        start(.custom(instruction: chip.instruction, source: text), asking: chip.title)
    }

    private var nonEmptySource: String? { sourceText.isEmpty ? nil : sourceText }

    func reloadUserChips() {
        userChips = RewriteChip.decodeList(try? Data(contentsOf: RewriteChip.fileURL))
    }

    /// Opens the user chips file, first writing an example one if there's none yet.
    func editUserChips() {
        let url = RewriteChip.fileURL
        if !FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try RewriteChip.exampleFile.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                logger.error("Failed to create rewrite chips file: \(error.localizedDescription, privacy: .public)")
                return
            }
        }
        // With no app set to open JSON, show it in Finder instead.
        if !NSWorkspace.shared.open(url) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func runCustom() {
        let trimmed = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let command = RewriteCommand(trimmed) {
            perform(command)
            return
        }
        let request: ClaudeAskRequest = turns.isEmpty
            ? .custom(instruction: trimmed, source: sourceText)
            : .followUp(instruction: trimmed, source: sourceText, turns: turns)
        instruction = ""
        start(request, asking: trimmed)
    }

    /// Clears the chat but keeps the source.
    func newChat() {
        cancel()
        turns = []
        phase = .idle
        requestFocus()
    }

    private func perform(_ command: RewriteCommand) {
        cancel()
        switch command {
        case .task(let title):
            guard PlannerStore.shared.remindersAccess == .granted else {
                phase = .failed(String(localized: "Allow Reminders on the Day tab to add tasks."))
                return
            }
            PlannerStore.shared.addTask(title: title)
        case .focus(let minutes):
            FocusTimer.shared.start(.focus, duration: TimeInterval(minutes * 60))
        case .open(let url):
            NSWorkspace.shared.open(url)
        }
        instruction = ""
        phase = .idle
    }

    func cancel() {
        runGeneration &+= 1
        runTask?.cancel()
        runTask = nil
        pendingRequest = nil
        if phase == .running { phase = .idle }
    }

    func copyResult() {
        guard let result else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(result, forType: .string)
        isShowingCopied = true
        copiedResetTask?.cancel()
        copiedResetTask = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.copiedFeedbackDuration)
            } catch {
                return
            }
            self?.isShowingCopied = false
        }
    }

    /// Moves the result into the source so another action can build on it.
    func useResultAsSource() {
        guard let result else { return }
        sourceText = result
        turns = []
        phase = .idle
    }

    func clearSource() {
        cancel()
        sourceText = ""
        turns = []
        phase = .idle
    }

    private func start(_ request: ClaudeAskRequest, asking: String) {
        cancel()
        runGeneration &+= 1
        let generation = runGeneration
        pendingRequest = asking
        phase = .running
        isShowingCopied = false
        let runner = runner
        runTask = Task { [weak self] in
            let outcome: AskPhase?
            do {
                outcome = .done(try await runner(request))
            } catch is CancellationError {
                outcome = nil
            } catch {
                logger.error("Ask failed: \(error.localizedDescription, privacy: .public)")
                outcome = .failed(error.localizedDescription)
            }
            guard let self, self.runGeneration == generation, let outcome else { return }
            if case .done(let reply) = outcome {
                self.turns.append(AskTurn(request: asking, reply: reply))
            }
            self.pendingRequest = nil
            self.phase = outcome
            self.runTask = nil
        }
    }
}
