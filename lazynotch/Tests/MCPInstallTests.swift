import Foundation
import XCTest
@testable import lazynotch

final class MCPInstallTests: XCTestCase {
    private let home = URL(fileURLWithPath: "/Users/alice", isDirectory: true)
    private let executablePath = "/Applications/NotchDeck.app/Contents/MacOS/lazynotch"

    private func makeAccount(
        path: String,
        isDefault: Bool = false,
        isLazyNotchEnabled: Bool = true
    ) -> ClaudeAccount {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return ClaudeAccount(
            key: ClaudeAccountStore.key(for: url),
            directory: url,
            isDefault: isDefault,
            name: url.lastPathComponent,
            color: .orange,
            isLazyNotchEnabled: isLazyNotchEnabled
        )
    }

    func testDefaultAccountUsesEnvUnsetPrefixForAddAndRemove() throws {
        let account = makeAccount(path: "/Users/alice/.claude", isDefault: true)
        let commands = try XCTUnwrap(MCPInstallCommand.commands(
            for: account,
            excludedKeys: [],
            executablePath: executablePath,
            home: home
        ))

        XCTAssertEqual(
            commands.add,
            "env -u CLAUDE_CONFIG_DIR claude mcp add --scope user notchdeck -- '/Applications/NotchDeck.app/Contents/MacOS/lazynotch' --mcp"
        )
        XCTAssertEqual(
            commands.remove,
            "env -u CLAUDE_CONFIG_DIR claude mcp remove --scope user notchdeck"
        )
    }

    func testCustomAccountUsesExplicitConfigDirPrefixForAddAndRemove() throws {
        let account = makeAccount(path: "/Users/alice/.claude-personal")
        let commands = try XCTUnwrap(MCPInstallCommand.commands(
            for: account,
            excludedKeys: [],
            executablePath: executablePath,
            home: home
        ))

        XCTAssertEqual(
            commands.add,
            "CLAUDE_CONFIG_DIR='/Users/alice/.claude-personal' claude mcp add --scope user notchdeck -- '/Applications/NotchDeck.app/Contents/MacOS/lazynotch' --mcp"
        )
        XCTAssertEqual(
            commands.remove,
            "CLAUDE_CONFIG_DIR='/Users/alice/.claude-personal' claude mcp remove --scope user notchdeck"
        )
    }

    func testExcludedOrDisabledAccountYieldsNothing() {
        let account = makeAccount(path: "/Users/alice/.claude-work")
        XCTAssertNil(MCPInstallCommand.commands(
            for: account,
            excludedKeys: [account.key],
            executablePath: executablePath,
            home: home
        ))

        let disabled = makeAccount(path: "/Users/alice/.claude-personal", isLazyNotchEnabled: false)
        XCTAssertNil(MCPInstallCommand.commands(
            for: disabled,
            excludedKeys: [],
            executablePath: executablePath,
            home: home
        ))
    }

    func testTranslocatedExecutablePathYieldsNothing() {
        let account = makeAccount(path: "/Users/alice/.claude-personal")
        let translocated = "/private/var/folders/xx/yy/T/AppTranslocation/1234/d/NotchDeck.app/Contents/MacOS/lazynotch"
        XCTAssertTrue(MCPInstallCommand.isTranslocated(executablePath: translocated))
        XCTAssertNil(MCPInstallCommand.commands(
            for: account,
            excludedKeys: [],
            executablePath: translocated,
            home: home
        ))
    }
}
