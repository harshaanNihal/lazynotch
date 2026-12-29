import AppKit
import Observation
import os

private let logger = Logger(subsystem: "com.lazynotch.app", category: "AskStore")

nonisolated enum AskPhase: Equatable, Sendable {
    case idle
    case running
    case done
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
    /// The length before the source was cut to `maxSourceLength`.
    private(set) var sourceFullLength = 0
    /// The folder questions are about, read only. Never set together with a source text.
    private(set) var folder: URL?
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
    /// True when `rewrite-actions.json` exists but can't be read, so the user knows why their chips are missing.
    private(set) var userChipsUnreadable = false
    /// Confirms a `>` command, since it otherwise runs silently. Cleared when the instruction changes.
    var commandNote: String?
    /// The last request sent, kept so a failure can be retried.
    private var lastRequest: (request: ClaudeAskRequest, asking: String, typed: Bool)?
    /// Set by the Rewrite page while it's on screen, so its Cmd+1…9 shortcuts don't fire elsewhere.
    var isPageVisible = false
    /// The prompt line starts an agent (Dispatch) instead of asking Claude about the text.
    var isAgentMode = false

    /// The reply so far while a run streams in; empty before the first text and once it ends.
    private(set) var partialReply = ""

    private let runner: @Sendable (ClaudeAskRequest, @escaping @Sendable (String) -> Void) async throws -> String
    private var runTask: Task<Void, Never>?
    // A cancelled run can still finish after the next one starts; only the latest run may set the phase.
    private var runGeneration = 0
    private var copiedResetTask: Task<Void, Never>?

    init(streamingRunner: @escaping @Sendable (ClaudeAskRequest, @escaping @Sendable (String) -> Void) async throws -> String = {
        try await ClaudeAskRunner.run($0, onPartial: $1)
    }) {
        runner = streamingRunner
        #if DEBUG
        if CaptureMode.isOn { setSource(Self.captureSampleText) }
        #endif
    }

    #if DEBUG
    /// Capture mode (`NOTCHDECK_CAPTURE=1`): the neutral text Rewrite shows, so no real clipboard is ever read.
    nonisolated static let captureSampleText = "Hi team, just a quick update: the draft is ready for review. Let me know if anything looks off and I'll fix it before Friday."
    #endif

    convenience init(runner: @escaping @Sendable (ClaudeAskRequest) async throws -> String) {
        self.init(streamingRunner: { request, _ in try await runner(request) })
    }

    var isRunning: Bool { phase == .running }

    /// What the failed run asked, so the chat can still show it above the error.
    var failedRequestText: String? {
        if case .failed = phase { return lastRequest?.asking }
        return nil
    }

    /// True only when a Claude run failed. A `>` command that fails (Reminders denied, a URL that won't open) has
    /// nothing to do with Claude, so the page shows that command's own message without Claude's headline.
    var isClaudeFailure: Bool { failedRequestText != nil }

    /// The failed run couldn't start because Claude isn't set up (no profile, or no `claude` command). Its own sentence is the whole message.
    private(set) var setupFailure: ClaudeAskError?

    /// Trying again can't help while no Claude account is set up; a missing CLI can be installed and retried.
    var canRetry: Bool { failedRequestText != nil && setupFailure != .noAccount }

    /// Opens a URL for `> open` and says whether it opened. Swapped out in tests.
    @ObservationIgnored var openURL: (URL) -> Bool = { NSWorkspace.shared.open($0) }

    /// Editing the instruction dismisses a failed `>` command (it has no request to retry); a failed Claude run stays.
    func clearCommandFailure() {
        if case .failed = phase, lastRequest == nil { phase = .idle }
    }

    func retry() {
        guard case .failed = phase, let lastRequest else { return }
        start(lastRequest.request, asking: lastRequest.asking, typed: lastRequest.typed)
    }

    /// The latest reply, which Copy, the chips and follow-ups work on.
    var result: String? { turns.last?.reply }

    /// Takes the clipboard's text as the new source. Anything that isn't text leaves the source as it was.
    func loadClipboard() {
        loadClipboard(from: .general)
    }

    /// Choosing the Rewrite tab: the same load as the shortcut, but only when nothing is loaded or in progress,
    /// never in agent mode (a load would flip Dispatch back to Rewrite), and quiet about a clipboard with no text.
    /// The password guard still applies. Callers: an explicit tab switch only, never an open that restores the tab.
    func loadClipboardIfEmpty(from pasteboard: NSPasteboard = .general) {
        guard !isAgentMode, folder == nil, sourceText.isEmpty, turns.isEmpty, !isRunning, instruction.isEmpty else { return }
        loadClipboard(from: pasteboard, announcesMissingText: false)
    }

    func loadClipboard(from pasteboard: NSPasteboard, announcesMissingText: Bool = true) {
        #if DEBUG
        if CaptureMode.isOn { return setSource(Self.captureSampleText) }
        #endif
        // Checked before the text is read, so a password manager's secret never reaches the source.
        guard !ClipboardHistory.isConcealed(types: (pasteboard.types ?? []).map(\.rawValue)) else {
            announceClipboardNote(String(localized: "The clipboard holds a password or other secret, so it wasn't used."))
            return
        }
        guard let text = pasteboard.string(forType: .string) else {
            if announcesMissingText { announceClipboardNote(String(localized: "The clipboard has no text.")) }
            return
        }
        setSource(text)
    }

    private func announceClipboardNote(_ note: String) {
        commandNote = note
        AccessibilityNotification.Announcement(note).post()
    }

    /// A paste into the empty instruction field that is clearly text to work on (a paragraph, not a question)
    /// becomes the source and leaves the field empty. Returns whether it did.
    @discardableResult
    func absorbPastedSource() -> Bool {
        guard folder == nil, sourceText.isEmpty, turns.isEmpty, !isRunning,
              instruction.contains("\n") || instruction.count > Self.pastedSourceThreshold,
              !instruction.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(">") else { return false }
        let text = instruction
        instruction = ""
        setSource(text)
        return true
    }

    nonisolated static let pastedSourceThreshold = 200

    func setSource(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // Picking text to work on means rewriting, so the line leaves agent mode.
        isAgentMode = false
        let truncated = String(text.prefix(Self.maxSourceLength))
        guard truncated != sourceText else { return }
        resetChat()
        folder = nil
        sourceText = truncated
        sourceFullLength = text.count
    }

    /// Asks about `url` from now on; nil goes back to text. The whole home folder is refused: it holds keys and mail.
    func setFolder(_ url: URL?) {
        if let url, !Self.canAsk(about: url) {
            commandNote = String(localized: "Pick a folder inside your home folder, not all of it.")
            return
        }
        resetChat()
        sourceText = ""
        commandNote = nil
        folder = url
        requestFocus()
    }

    nonisolated static func canAsk(about url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let folder = url.resolvingSymlinksInPath().pathComponents
        return !home.resolvingSymlinksInPath().pathComponents.starts(with: folder)
    }

    /// Cmd+1…9: loads that clipboard history entry, but only while the Rewrite page is on screen.
    func loadHistoryEntry(at index: Int) -> Bool {
        let entries = ClipboardHistory.shared.entries
        // Loading a source empties the chat, so a thread in progress is left alone.
        guard isPageVisible, turns.isEmpty, entries.indices.contains(index) else { return false }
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
        let data = try? Data(contentsOf: RewriteChip.fileURL)
        userChips = RewriteChip.decodeList(data)
        userChipsUnreadable = data.map { (try? JSONDecoder().decode([RewriteChip].self, from: $0)) == nil } ?? false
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
        // A malformed command would otherwise go to Claude as an instruction, along with the source text.
        if trimmed.hasPrefix(">") {
            cancel()
            lastRequest = nil
            phase = .idle
            // A usage hint, not an error: it stays in the quiet ink and clears when the line is edited.
            let note = String(localized: "Commands: \(RewriteCommand.usage(canDispatch: ExtensionID.dispatch.isOn() && DispatchBackend.current != nil))")
            commandNote = note
            AccessibilityNotification.Announcement(note).post()
            return
        }
        let request: ClaudeAskRequest = if let folder {
            .aboutFolder(folder, question: trimmed, turns: turns)
        } else if turns.isEmpty {
            .custom(instruction: trimmed, source: sourceText)
        } else {
            .followUp(instruction: trimmed, source: sourceText, turns: turns)
        }
        instruction = ""
        // A question about a folder is no use as a chip, which works on text.
        start(request, asking: trimmed, typed: folder == nil)
    }

    /// Adds a chip to `rewrite-actions.json`. Returns false when the file can't be updated, and leaves it as it was.
    @discardableResult
    func addUserChip(title: String, instruction: String) -> Bool {
        let title = RewriteChip.clipped(title.trimmingCharacters(in: .whitespacesAndNewlines))
        let instruction = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !instruction.isEmpty else { return false }
        let url = RewriteChip.fileURL
        let existing = try? Data(contentsOf: url)
        guard let data = RewriteChip.appending(RewriteChip(title: title, instruction: instruction), to: existing) else {
            userChipsUnreadable = true
            return false
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            logger.error("Failed to save rewrite chip: \(error.localizedDescription, privacy: .public)")
            return false
        }
        reloadUserChips()
        return true
    }

    /// The task after a leading `> agent`, or nil when the line doesn't start with it.
    nonisolated static func agentTask(in line: String) -> String? {
        guard let (verb, rest) = RewriteCommand.split(line), verb == "agent" else { return nil }
        return rest
    }

    /// Typing `> agent` turns the line into Dispatch's, carrying anything after it over as the task.
    func switchToAgentModeIfPrefixed() {
        guard let task = Self.agentTask(in: instruction) else { return }
        if !task.isEmpty { DispatchStore.shared.task = task }
        instruction = ""
        isAgentMode = true
        requestFocus()
    }

    /// Clears the chat but keeps the source.
    func newChat() {
        resetChat()
        requestFocus()
    }

    private static var dayOffNote: String { String(localized: "Turn on Day in Extensions to use this.") }

    private func perform(_ command: RewriteCommand) {
        cancel()
        lastRequest = nil
        let note: String
        switch command {
        case .task(let title):
            guard ExtensionID.day.isOn() else {
                phase = .failed(Self.dayOffNote)
                return
            }
            guard PlannerStore.shared.remindersAccess == .granted else {
                phase = .failed(String(localized: "Allow Reminders on the Day tab to add tasks."))
                return
            }
            guard PlannerStore.shared.addTask(title: title) != nil else {
                phase = .failed(String(localized: "Couldn't save the task. Check Reminders and try again."))
                return
            }
            note = String(localized: "Added to Reminders: \(title)")
        case .focus(let minutes):
            guard ExtensionID.day.isOn() else {
                phase = .failed(Self.dayOffNote)
                return
            }
            FocusTimer.shared.start(.focus, duration: TimeInterval(minutes * 60))
            note = String(localized: "Focus started · \(Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow)))")
        case .open(let url):
            guard openURL(url) else {
                phase = .failed(String(localized: "Couldn't open \(url.host ?? url.absoluteString)."))
                return
            }
            note = String(localized: "Opening \(url.host ?? url.absoluteString)")
        }
        instruction = ""
        phase = .idle
        commandNote = note
        AccessibilityNotification.Announcement(note).post()
    }

    func cancel() {
        runGeneration &+= 1
        runTask?.cancel()
        runTask = nil
        pendingRequest = nil
        partialReply = ""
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

    func clearSource() {
        resetChat()
        sourceText = ""
    }

    private func resetChat() {
        cancel()
        turns = []
        phase = .idle
    }

    private func start(_ request: ClaudeAskRequest, asking: String, typed: Bool = false) {
        cancel()
        let generation = runGeneration
        pendingRequest = asking
        lastRequest = (request, asking, typed)
        phase = .running
        setupFailure = nil
        isShowingCopied = false
        let runner = runner
        runTask = Task { [weak self] in
            let outcome: Result<String, Error>?
            do {
                outcome = .success(try await runner(request) { text in
                    Task { @MainActor [weak self] in
                        guard let self, self.runGeneration == generation, self.phase == .running else { return }
                        self.partialReply = text
                    }
                })
            } catch is CancellationError {
                outcome = nil
            } catch {
                logger.error("Ask failed: \(error.localizedDescription, privacy: .public)")
                outcome = .failure(error)
            }
            guard let self, self.runGeneration == generation, let outcome else { return }
            switch outcome {
            case .success(let reply):
                self.turns.append(AskTurn(request: asking, reply: reply, isTyped: typed))
                AccessibilityNotification.Announcement(String(localized: "Reply ready")).post()
                self.phase = .done
            case .failure(let error):
                AccessibilityNotification.Announcement(error.localizedDescription).post()
                if let askError = error as? ClaudeAskError, askError == .noAccount || askError == .cliNotFound {
                    self.setupFailure = askError
                }
                self.phase = .failed(error.localizedDescription)
            }
            self.pendingRequest = nil
            self.partialReply = ""
            self.runTask = nil
        }
    }
}
