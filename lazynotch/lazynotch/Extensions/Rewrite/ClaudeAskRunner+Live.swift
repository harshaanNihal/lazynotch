import Foundation

nonisolated extension ClaudeAskRunner {
    @concurrent
    static func run(
        _ request: ClaudeAskRequest,
        onPartial: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws -> String {
        let invocation = try liveInvocation(request)
        return try await run(invocation, input: request.userMessage, timeout: request.folder == nil ? timeout : folderTimeout, onPartial: onPartial)
    }

    private static func liveInvocation(_ request: ClaudeAskRequest) throws -> ClaudeAskInvocation {
        guard let configDirectory = configDirectory(
            accountsWithLazyNotch: ClaudeAccountStore.accountDirectoriesWithLazyNotch(),
            excludedKeys: ClaudeAccountStore.excludedKeys()
        ) else {
            throw ClaudeAskError.noAccount
        }
        guard let executablePath = ClaudeCLIResolver.resolveExecutablePath() else {
            throw ClaudeAskError.cliNotFound
        }
        // Without a folder, an empty directory of its own keeps any project CLAUDE.md out of the prompt.
        let workingDirectory = request.folder ?? workingDirectory(in: FileManager.default.temporaryDirectory)
        do {
            if request.folder == nil { try FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true) }
        } catch {
            throw ClaudeAskError.launchFailed(error.localizedDescription)
        }
        return invocation(
            executablePath: executablePath,
            systemPrompt: request.systemPrompt,
            readsFolder: request.folder != nil,
            home: FileManager.default.homeDirectoryForCurrentUser.path,
            userName: userName(),
            configDirectory: configDirectory,
            workingDirectory: workingDirectory
        )
    }

    private static func userName() -> String {
        let environment = ProcessInfo.processInfo.environment
        let name = NSUserName()
        return name.isEmpty ? environment["USER"] ?? environment["LOGNAME"] ?? "" : name
    }
}
