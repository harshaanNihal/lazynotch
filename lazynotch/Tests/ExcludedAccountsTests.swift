import XCTest
@testable import lazynotch

final class ExcludedAccountsTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "ExcludedAccountsTests"
    private let work = URL(fileURLWithPath: "/tmp/notchdeck-test/.claude", isDirectory: true)
    private let personal = URL(fileURLWithPath: "/tmp/notchdeck-test/.claude-personal", isDirectory: true)

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testExcludedDefaultAccountIsNeverSeededOrInstalled() {
        defaults.set([ClaudeAccountStore.key(for: work)], forKey: ClaudeAccountStore.excludedAccountsKey)
        let install = ClaudeAccountStore.accountsToInstall(defaultDirectory: work, migrated: [work, personal], in: defaults)
        XCTAssertEqual(install.map(ClaudeAccountStore.key(for:)), [ClaudeAccountStore.key(for: personal)])
    }

    func testWithoutExclusionsTheDefaultAccountIsSeeded() {
        let install = ClaudeAccountStore.accountsToInstall(defaultDirectory: work, migrated: [], in: defaults)
        XCTAssertEqual(install.map(ClaudeAccountStore.key(for:)), [ClaudeAccountStore.key(for: work)])
    }

    func testRewriteSkipsExcludedAccounts() {
        let excluded: Set = [ClaudeAccountStore.key(for: work)]
        XCTAssertEqual(ClaudeAskRunner.configDirectory(accountsWithLazyNotch: [work, personal], excludedKeys: excluded), personal)
        XCTAssertNil(ClaudeAskRunner.configDirectory(accountsWithLazyNotch: [work], excludedKeys: excluded))
    }
}
