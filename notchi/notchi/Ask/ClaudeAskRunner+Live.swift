import Foundation

nonisolated extension ClaudeAskRunner {
    @concurrent
    static func run(_ request: ClaudeAskRequest) async throws -> String {
        let invocation = try liveInvocation(systemPrompt: request.systemPrompt)
        return try await run(invocation, input: request.userMessage, timeout: timeout)
    }

    private static func liveInvocation(systemPrompt: String) throws -> ClaudeAskInvocation {
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard let configDirectory = configDirectory(
            accountsWithNotchi: ClaudeAccountStore.accountDirectoriesWithNotchi(),
            home: home
        ) else {
            throw ClaudeAskError.noAccount
        }
        guard let executablePath = ClaudeCLIResolver.resolveExecutablePath() else {
            throw ClaudeAskError.cliNotFound
        }
        // An empty directory of its own keeps any project CLAUDE.md out of the prompt.
        let workingDirectory = workingDirectory(in: FileManager.default.temporaryDirectory)
        do {
            try FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
        } catch {
            throw ClaudeAskError.launchFailed(error.localizedDescription)
        }
        return invocation(
            executablePath: executablePath,
            systemPrompt: systemPrompt,
            home: home.path,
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
