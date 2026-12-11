import XCTest
@testable import notchi

final class ClaudeAskRunnerTests: XCTestCase {
    private let base = "/usr/bin:/bin:/usr/sbin:/sbin"

    func testEnvironmentPutsTheClaudeDirectoryFirstOnPATH() {
        let environment = ClaudeAskRunner.environment(
            home: "/Users/test",
            userName: "test",
            configDirectory: URL(fileURLWithPath: "/Users/test/.claude"),
            executablePath: "/Users/test/.nvm/versions/node/v22/bin/claude"
        )

        XCTAssertEqual(environment["PATH"], "/Users/test/.nvm/versions/node/v22/bin:\(base)")
    }

    func testEnvironmentAlsoPutsTheSymlinkTargetDirectoryOnPATH() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ask-runner-\(UUID().uuidString)", isDirectory: true)
            .resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: root) }
        let binDirectory = root.appendingPathComponent("bin", isDirectory: true)
        let packageDirectory = root.appendingPathComponent("lib/node_modules/claude/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: packageDirectory, withIntermediateDirectories: true)
        let script = packageDirectory.appendingPathComponent("claude.js")
        try Data("#!/usr/bin/env node\n".utf8).write(to: script)
        let link = binDirectory.appendingPathComponent("claude")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: script)

        let environment = ClaudeAskRunner.environment(
            home: "/Users/test",
            userName: "test",
            configDirectory: URL(fileURLWithPath: "/Users/test/.claude"),
            executablePath: link.path
        )

        XCTAssertEqual(
            environment["PATH"],
            "\(binDirectory.path):\(packageDirectory.path):\(base)"
        )
    }

    func testEnvironmentKeepsOnlyTheScrubbedVariables() {
        let environment = ClaudeAskRunner.environment(
            home: "/Users/test",
            userName: "test",
            configDirectory: URL(fileURLWithPath: "/Users/test/.claude"),
            executablePath: "/opt/homebrew/bin/claude"
        )

        XCTAssertEqual(Set(environment.keys), ["HOME", "USER", "LOGNAME", "PATH", "CLAUDE_CONFIG_DIR"])
        XCTAssertEqual(environment["CLAUDE_CONFIG_DIR"], "/Users/test/.claude")
        XCTAssertEqual(environment["PATH"], "/opt/homebrew/bin:\(base)")
    }

    func testInvocationRunsTheResolvedPathWithTheSameEnvironment() {
        let invocation = ClaudeAskRunner.invocation(
            executablePath: "/opt/homebrew/bin/claude",
            systemPrompt: "system",
            home: "/Users/test",
            userName: "test",
            configDirectory: URL(fileURLWithPath: "/Users/test/.claude"),
            workingDirectory: URL(fileURLWithPath: "/tmp/notchi-ask")
        )

        XCTAssertEqual(invocation.executablePath, "/opt/homebrew/bin/claude")
        XCTAssertEqual(invocation.environment["PATH"], "/opt/homebrew/bin:\(base)")
        XCTAssertEqual(invocation.environment["HOME"], "/Users/test")
        XCTAssertEqual(invocation.arguments.last, "system")
    }
}
