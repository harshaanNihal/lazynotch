import Foundation

nonisolated struct ClaudeAskRequest: Equatable, Sendable {
    let systemPrompt: String
    let userMessage: String
    /// The folder Claude may read to answer, and nothing outside it.
    var folder: URL?
}

nonisolated enum ClaudeAskError: LocalizedError, Equatable {
    case noAccount
    case cliNotFound
    case launchFailed(String)
    case timedOut
    case exited(status: Int32, message: String)
    case emptyResult

    var errorDescription: String? {
        switch self {
        case .noAccount: String(localized: "No Claude account is set up in lazyNotch. Turn a profile on in Settings.")
        case .cliNotFound: String(localized: "Couldn't find the claude command. Install Claude Code, then try again.")
        case .launchFailed(let reason): String(localized: "Couldn't start claude: \(reason)")
        case .timedOut: String(localized: "Claude took too long to answer")
        case .exited(_, let message): message
        case .emptyResult: String(localized: "Claude returned an empty reply")
        }
    }
}

nonisolated struct ClaudeAskInvocation: Equatable, Sendable {
    let executablePath: String
    let arguments: [String]
    let environment: [String: String]
    let workingDirectory: URL
}

/// Runs one-shot `claude -p` calls for the Ask page.
nonisolated enum ClaudeAskRunner {
    static let timeout: TimeInterval = 90
    static let model = "haiku"
    /// A question about a folder takes several searches, so it gets a stronger model and longer.
    static let folderModel = "sonnet"
    static let folderTimeout: TimeInterval = 300
    /// All it may use there: no editing, no commands, no internet.
    static let folderTools = "Read,Grep,Glob"
    static let searchPath = "/usr/bin:/bin:/usr/sbin:/sbin"
    static let failureMessageLimit = 300
    static let terminationGrace: TimeInterval = 5
    /// Cap on the raw stdout kept for error messages; only its first few hundred characters are ever shown.
    static let rawLimit = failureMessageLimit * 4

    private static let forwardedNames: Set<String> = [
        "HTTPS_PROXY", "HTTP_PROXY", "NO_PROXY", "https_proxy", "http_proxy", "no_proxy",
        "NODE_EXTRA_CA_CERTS", "SSL_CERT_FILE",
    ]
    private static let forwardedPrefixes = ["ANTHROPIC_", "CLAUDE_CODE_USE_"]

    /// The first account running lazynotch that the user hasn't marked "Never touch".
    static func configDirectory(accountsWithLazyNotch: [URL], excludedKeys: Set<String>) -> URL? {
        accountsWithLazyNotch.first { !excludedKeys.contains(ClaudeAccountStore.key(for: $0)) }
    }

    static func workingDirectory(in temporaryDirectory: URL) -> URL {
        temporaryDirectory.appendingPathComponent("lazynotch-ask", isDirectory: true)
    }

    static func arguments(systemPrompt: String, readsFolder: Bool = false) -> [String] {
        [
            "-p",
            "--model", readsFolder ? folderModel : model,
            // No setting sources means no hooks fire for these calls, lazynotch's own included, and nothing in the
            // folder's own settings can allow more.
            "--setting-sources", "",
            "--tools", readsFolder ? folderTools : "",
            // Reading outside the folder would need asking, and here nobody is asked: it is refused.
            "--permission-mode", "dontAsk",
            "--strict-mcp-config",
            "--disable-slash-commands",
            "--no-session-persistence",
            // Streamed JSON lines, so the reply card can fill as Claude writes.
            "--output-format", "stream-json",
            "--verbose",
            "--include-partial-messages",
            "--system-prompt", systemPrompt,
        ]
    }

    /// The directories of the claude script and of what it links to come first, so an npm or nvm install's
    /// `#!/usr/bin/env node` finds the node beside it.
    static func searchPath(executablePath: String) -> String {
        var directories: [String] = []
        for path in [executablePath, URL(fileURLWithPath: executablePath).resolvingSymlinksInPath().path] {
            let directory = URL(fileURLWithPath: path).deletingLastPathComponent().path
            if !directories.contains(directory) { directories.append(directory) }
        }
        return (directories + [searchPath]).joined(separator: ":")
    }

    /// Built from scratch so nothing the app inherited, like its own `CLAUDE_CONFIG_DIR`, reaches the CLI.
    /// Only proxy, CA and provider variables are copied from `inherited`, so setups behind a proxy or on
    /// Bedrock/Vertex keep working.
    static func environment(
        home: String,
        userName: String,
        configDirectory: URL,
        executablePath: String,
        inherited: [String: String] = ProcessInfo.processInfo.environment
    ) -> [String: String] {
        var forwarded = inherited.filter { name, _ in
            forwardedNames.contains(name) || forwardedPrefixes.contains { name.hasPrefix($0) }
        }
        forwarded.merge([
            "HOME": home,
            // Without these the CLI can't find its Keychain login and reports "Not logged in".
            "USER": userName,
            "LOGNAME": userName,
            "PATH": searchPath(executablePath: executablePath),
            "CLAUDE_CONFIG_DIR": configDirectory.path,
        ]) { _, scrubbed in scrubbed }
        return forwarded
    }

    static func invocation(
        executablePath: String,
        systemPrompt: String,
        readsFolder: Bool = false,
        home: String,
        userName: String,
        configDirectory: URL,
        workingDirectory: URL
    ) -> ClaudeAskInvocation {
        ClaudeAskInvocation(
            executablePath: executablePath,
            arguments: arguments(systemPrompt: systemPrompt, readsFolder: readsFolder),
            environment: environment(
                home: home,
                userName: userName,
                configDirectory: configDirectory,
                executablePath: executablePath
            ),
            workingDirectory: workingDirectory
        )
    }

    /// Sends `input` on stdin and returns the reply. `onPartial` gets the text so far as it streams in.
    /// Cancelling the task terminates the process.
    @concurrent
    static func run(
        _ invocation: ClaudeAskInvocation,
        input: String,
        timeout: TimeInterval,
        terminationGrace: TimeInterval = terminationGrace,
        onPartial: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws -> String {
        let handle = ProcessHandle(grace: terminationGrace)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(with: Result {
                        try runBlocking(invocation, input: input, timeout: timeout, grace: terminationGrace, handle: handle, onPartial: onPartial)
                    })
                }
            }
        } onCancel: {
            handle.cancel()
        }
    }

    static func failureMessage(status: Int32, stderr: String, stdout: String) -> String {
        let output = [stderr, stdout]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        guard let output else {
            return String(localized: "claude exited with status \(Int(status))")
        }
        guard output.count > failureMessageLimit else { return output }
        return String(output.prefix(failureMessageLimit)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private static func runBlocking(
        _ invocation: ClaudeAskInvocation,
        input: String,
        timeout: TimeInterval,
        grace: TimeInterval,
        handle: ProcessHandle,
        onPartial: @escaping @Sendable (String) -> Void
    ) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: invocation.executablePath)
        process.arguments = invocation.arguments
        process.environment = invocation.environment
        process.currentDirectoryURL = invocation.workingDirectory

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        // A CLI that exits before reading its input would otherwise kill the app with SIGPIPE.
        _ = fcntl(stdinPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        do {
            guard try handle.launch(process) else { throw CancellationError() }
        } catch let error as CancellationError {
            throw error
        } catch {
            throw ClaudeAskError.launchFailed(error.localizedDescription)
        }

        // Both pipes drain while the process runs, since a full 64 KB pipe would stall it.
        let drained = DispatchGroup()
        let state = DrainState()
        DispatchQueue.global(qos: .userInitiated).async(group: drained) {
            let reader = stdoutPipe.fileHandleForReading
            var pending = Data()
            while true {
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                pending.append(chunk)
                var lines: [Data] = []
                while let newline = pending.firstIndex(of: 0x0A) {
                    lines.append(Data(pending[pending.startIndex..<newline]))
                    pending.removeSubrange(pending.startIndex...newline)
                }
                if let text = state.consume(chunk: chunk, lines: lines) { onPartial(text) }
            }
            if let text = state.consume(chunk: Data(), lines: [pending]) { onPartial(text) }
        }
        DispatchQueue.global(qos: .userInitiated).async(group: drained) {
            let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            state.setStderr(data)
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let writer = stdinPipe.fileHandleForWriting
            try? writer.write(contentsOf: Data(input.utf8))
            try? writer.close()
        }

        var didTimeOut = false
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            didTimeOut = true
            process.terminate()
            if exited.wait(timeout: .now() + grace) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                exited.wait()
            }
        }
        // A grandchild that inherited the pipes can keep them open after the CLI is gone.
        if drained.wait(timeout: .now() + grace) == .timedOut { state.seal() }

        if handle.isCancelled { throw CancellationError() }
        if didTimeOut { throw ClaudeAskError.timedOut }

        let (parser, raw, stderrData) = state.snapshot()
        let output = parser.result ?? parser.text
        guard process.terminationReason == .exit, process.terminationStatus == 0, !parser.isError else {
            throw ClaudeAskError.exited(
                status: process.terminationStatus,
                message: failureMessage(
                    status: process.terminationStatus,
                    stderr: String(decoding: stderrData, as: UTF8.self),
                    stdout: output.isEmpty ? String(decoding: raw, as: UTF8.self) : output
                )
            )
        }
        let result = parser.reply
        guard !result.isEmpty else { throw ClaudeAskError.emptyResult }
        return result
    }
}

/// Lets a cancel from any thread reach the process, including one that hasn't launched yet.
nonisolated private final class ProcessHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false
    private let grace: TimeInterval

    init(grace: TimeInterval) { self.grace = grace }

    var isCancelled: Bool { lock.withLock { cancelled } }

    /// Returns false, without launching, when the run was already cancelled.
    func launch(_ process: Process) throws -> Bool {
        try lock.withLock {
            guard !cancelled else { return false }
            try process.run()
            self.process = process
            return true
        }
    }

    func cancel() {
        lock.withLock {
            cancelled = true
            if let process, process.isRunning {
                process.terminate()
                // A CLI that ignores SIGTERM must not keep running, with its auth session, until the timeout.
                DispatchQueue.global().asyncAfter(deadline: .now() + grace) {
                    if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                }
            }
        }
    }
}

/// What the two pipe drains collect. After `seal()` a drain that is still stuck can no longer change it.
nonisolated private final class DrainState: @unchecked Sendable {
    private let lock = NSLock()
    private var raw = Data()
    private var parser = ClaudeStreamParser()
    private var stderr = Data()
    private var sealed = false

    /// Returns the reply text so far when `lines` made it grow.
    func consume(chunk: Data, lines: [Data]) -> String? {
        lock.withLock {
            guard !sealed else { return nil }
            if raw.count < ClaudeAskRunner.rawLimit { raw.append(chunk.prefix(ClaudeAskRunner.rawLimit - raw.count)) }
            var grew = false
            for line in lines where parser.consume(line: line) { grew = true }
            return grew ? parser.text.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        }
    }

    func setStderr(_ data: Data) { lock.withLock { if !sealed { stderr = data } } }
    func seal() { lock.withLock { sealed = true } }
    func snapshot() -> (ClaudeStreamParser, Data, Data) { lock.withLock { (parser, raw, stderr) } }
}
