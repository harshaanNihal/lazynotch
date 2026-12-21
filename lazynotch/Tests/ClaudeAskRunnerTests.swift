import XCTest
@testable import lazynotch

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
            executablePath: "/opt/homebrew/bin/claude",
            inherited: [:]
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
            workingDirectory: URL(fileURLWithPath: "/tmp/lazynotch-ask")
        )

        XCTAssertEqual(invocation.executablePath, "/opt/homebrew/bin/claude")
        XCTAssertEqual(invocation.environment["PATH"], "/opt/homebrew/bin:\(base)")
        XCTAssertEqual(invocation.environment["HOME"], "/Users/test")
        XCTAssertEqual(invocation.arguments.last, "system")
    }

    func testEnvironmentForwardsOnlyProxyCertAndProviderVariables() {
        let environment = ClaudeAskRunner.environment(
            home: "/Users/test",
            userName: "test",
            configDirectory: URL(fileURLWithPath: "/Users/test/.claude-b"),
            executablePath: "/opt/homebrew/bin/claude",
            inherited: [
                "HTTPS_PROXY": "http://proxy:3128", "https_proxy": "http://proxy:3128",
                "NO_PROXY": "localhost", "NODE_EXTRA_CA_CERTS": "/ca.pem", "SSL_CERT_FILE": "/ca.pem",
                "ANTHROPIC_BASE_URL": "https://gw", "CLAUDE_CODE_USE_BEDROCK": "1",
                "CLAUDE_CONFIG_DIR": "/app/own", "PATH": "/evil", "HOME": "/evil",
                "GITHUB_TOKEN": "secret", "AWS_SECRET_ACCESS_KEY": "secret",
            ]
        )

        XCTAssertEqual(environment["HTTPS_PROXY"], "http://proxy:3128")
        XCTAssertEqual(environment["https_proxy"], "http://proxy:3128")
        XCTAssertEqual(environment["NO_PROXY"], "localhost")
        XCTAssertEqual(environment["NODE_EXTRA_CA_CERTS"], "/ca.pem")
        XCTAssertEqual(environment["SSL_CERT_FILE"], "/ca.pem")
        XCTAssertEqual(environment["ANTHROPIC_BASE_URL"], "https://gw")
        XCTAssertEqual(environment["CLAUDE_CODE_USE_BEDROCK"], "1")
        XCTAssertEqual(environment["CLAUDE_CONFIG_DIR"], "/Users/test/.claude-b")
        XCTAssertEqual(environment["HOME"], "/Users/test")
        XCTAssertEqual(environment["PATH"], "/opt/homebrew/bin:\(base)")
        XCTAssertNil(environment["GITHUB_TOKEN"])
        XCTAssertNil(environment["AWS_SECRET_ACCESS_KEY"])
    }

    private func shell(_ script: String) -> ClaudeAskInvocation {
        ClaudeAskInvocation(
            executablePath: "/bin/sh",
            arguments: ["-c", script],
            environment: ["PATH": "/usr/bin:/bin"],
            workingDirectory: URL(fileURLWithPath: NSTemporaryDirectory())
        )
    }

    func testCancelKillsACLIThatIgnoresSIGTERM() async throws {
        let task = Task {
            try await ClaudeAskRunner.run(
                shell("trap '' TERM; echo ready; while :; do sleep 1; done"),
                input: "", timeout: 60, terminationGrace: 0.3
            )
        }
        try await Task.sleep(for: .milliseconds(500))
        let started = Date()
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("expected cancellation")
        } catch is CancellationError {}
        XCTAssertLessThan(Date().timeIntervalSince(started), 3)
    }

    func testRunReturnsWhenAGrandchildKeepsThePipesOpen() async throws {
        let started = Date()
        do {
            _ = try await ClaudeAskRunner.run(
                shell("sleep 6 & exit 0"),
                input: "", timeout: 60, terminationGrace: 0.3
            )
            XCTFail("expected an error for the empty reply")
        } catch {}
        XCTAssertLessThan(Date().timeIntervalSince(started), 4)
    }
}
