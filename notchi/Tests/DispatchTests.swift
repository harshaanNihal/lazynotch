import XCTest
@testable import notchi

final class DispatchTests: XCTestCase {
    private func account(_ path: String, isDefault: Bool = false) -> ClaudeAccount {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: isDefault,
                             name: url.lastPathComponent, color: .allCases[0], isNotchiEnabled: true)
    }

    func testExcludedProfilesAreNeverOffered() {
        let work = account("/tmp/nd/.claude", isDefault: true)
        let personal = account("/tmp/nd/.claude-personal")
        let offered = HerdrService.dispatchAccounts([work, personal], excludedKeys: [work.key])
        XCTAssertEqual(offered.map(\.key), [personal.key])
    }

    func testDispatchRefusesAnExcludedProfile() async {
        let work = account("/tmp/nd-refuse/.claude", isDefault: true)
        let defaults = UserDefaults.standard
        let saved = defaults.stringArray(forKey: ClaudeAccountStore.excludedAccountsKey)
        defaults.set([work.key], forKey: ClaudeAccountStore.excludedAccountsKey)
        defer { defaults.set(saved, forKey: ClaudeAccountStore.excludedAccountsKey) }
        do {
            try await HerdrService.dispatch(task: "x", directory: URL(fileURLWithPath: "/tmp"), account: work)
            XCTFail("dispatch ran under an excluded profile")
        } catch {}
    }

    func testProfilesWithoutNotchDeckAreNotOffered() {
        let off = ClaudeAccount(key: "/tmp/nd/.claude-work", directory: URL(fileURLWithPath: "/tmp/nd/.claude-work"),
                                isDefault: false, name: "Work", color: .allCases[0], isNotchiEnabled: false)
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
