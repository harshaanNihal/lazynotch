import XCTest
@testable import lazynotch

final class DispatchTests: XCTestCase {
    private func account(_ path: String, isDefault: Bool = false) -> ClaudeAccount {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: isDefault,
                             name: url.lastPathComponent, color: .allCases[0], isLazyNotchEnabled: true)
    }

    func testExcludedProfilesAreNeverOffered() {
        let work = account("/tmp/nd/.claude", isDefault: true)
        let personal = account("/tmp/nd/.claude-personal")
        let offered = HerdrService.dispatchAccounts([work, personal], excludedKeys: [work.key])
        XCTAssertEqual(offered.map(\.key), [personal.key])
    }

    func testDispatchRefusesAnExcludedProfile() async throws {
        let work = account("/tmp/nd-refuse/.claude", isDefault: true)
        let suiteName = "DispatchTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set([work.key], forKey: ClaudeAccountStore.excludedAccountsKey)
        do {
            try await HerdrService.dispatch(
                task: "x",
                directory: URL(fileURLWithPath: "/tmp"),
                account: work,
                defaults: defaults
            )
            XCTFail("dispatch ran under an excluded profile")
        } catch DispatchError.accountExcluded {
        } catch {
            XCTFail("Expected accountExcluded, got \(error)")
        }
    }

    func testProfilesWithoutNotchDeckAreNotOffered() {
        let off = ClaudeAccount(key: "/tmp/nd/.claude-work", directory: URL(fileURLWithPath: "/tmp/nd/.claude-work"),
                                isDefault: false, name: "Work", color: .allCases[0], isLazyNotchEnabled: false)
        XCTAssertTrue(HerdrService.dispatchAccounts([off], excludedKeys: []).isEmpty)
    }

    func testDefaultLaunchProfileStillGetsAnExplicitConfigDir() {
        let home = URL(fileURLWithPath: "/tmp/nd-home", isDirectory: true)
        XCTAssertEqual(HerdrService.configDirEnvironment(for: home.appendingPathComponent(".claude-personal"), home: home), "/tmp/nd-home/.claude-personal")
        XCTAssertNil(HerdrService.configDirEnvironment(for: home.appendingPathComponent(".claude"), home: home))
    }

    func testReadsRootPaneFromTabCreate() {
        let json = #"{"result":{"root_pane":{"pane_id":"w7:p3"},"tab":{"tab_id":"w7:t2"},"type":"tab_created"}}"#
        XCTAssertEqual(HerdrService.rootPaneId(fromTabCreate: Data(json.utf8)), "w7:p3")
        XCTAssertNil(HerdrService.rootPaneId(fromTabCreate: Data("{}".utf8)))
    }
}

final class DispatchWorktreeFailureTests: XCTestCase {
    func testAFailedLaunchNamesTheWorktreeItLeftBehind() {
        let tree = URL(fileURLWithPath: "/tmp/repo-wt/fix-bug")
        XCTAssertTrue(DispatchStore.failureMessage("tmux isn't running.", leftWorktree: tree).contains("/tmp/repo-wt/fix-bug"))
        XCTAssertEqual(DispatchStore.failureMessage("tmux isn't running.", leftWorktree: nil), "tmux isn't running.")
    }

    func testFolderChipNameAddsTheParentOnlyWhenAnotherFolderSharesIt() {
        let app = URL(fileURLWithPath: "/work/web/app", isDirectory: true)
        let other = URL(fileURLWithPath: "/work/api/app", isDirectory: true)
        let docs = URL(fileURLWithPath: "/work/docs", isDirectory: true)
        XCTAssertEqual(DispatchStore.chipName(for: docs, among: [app, other, docs]), "docs")
        XCTAssertEqual(DispatchStore.chipName(for: app, among: [app, docs]), "app")
        XCTAssertEqual(DispatchStore.chipName(for: app, among: [app, other, docs]), "web/app")
        XCTAssertEqual(DispatchStore.chipName(for: other, among: [app, other, docs]), "api/app")
    }
}
