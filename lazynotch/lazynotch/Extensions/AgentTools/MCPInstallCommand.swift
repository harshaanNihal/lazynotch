import Foundation

nonisolated enum MCPInstallCommand {
    struct Commands: Equatable, Sendable {
        let add: String
        let remove: String
    }

    static func isTranslocated(executablePath: String?) -> Bool {
        executablePath?.contains("/AppTranslocation/") == true
    }

    static func commands(
        for account: ClaudeAccount,
        excludedKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        executablePath: String? = Bundle.main.executablePath,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Commands? {
        guard !HerdrService.dispatchAccounts([account], excludedKeys: excludedKeys).isEmpty else {
            return nil
        }
        guard let executablePath,
              !executablePath.isEmpty,
              !isTranslocated(executablePath: executablePath) else {
            return nil
        }

        let prefix: String
        if let configDir = HerdrService.configDirEnvironment(for: account.directory, home: home) {
            prefix = "CLAUDE_CONFIG_DIR=\(shellSingleQuoted(configDir)) "
        } else {
            prefix = "env -u CLAUDE_CONFIG_DIR "
        }

        let quotedExecutable = shellSingleQuoted(executablePath)
        return Commands(
            add: "\(prefix)claude mcp add --scope user notchdeck -- \(quotedExecutable) --mcp",
            remove: "\(prefix)claude mcp remove --scope user notchdeck"
        )
    }

    private static func shellSingleQuoted(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\\''"))'"
    }
}
