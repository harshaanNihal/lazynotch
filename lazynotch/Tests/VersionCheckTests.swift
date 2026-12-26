import XCTest
@testable import lazynotch

@MainActor
final class VersionCheckTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.lazynotch.app.tests.versioncheck.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private final class Server: @unchecked Sendable {
        var requests: [URLRequest] = []
        var status = 200
        var body = #"{"tag_name":"v1.10.0"}"#
    }

    private final class Clock { var now = Date(timeIntervalSince1970: 1_800_000_000) }

    private func make(_ server: Server, _ clock: Clock = Clock(), running: String = "1.9.0") -> VersionCheck {
        VersionCheck(defaults: defaults, currentVersion: running, fetch: { request in
            server.requests.append(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: server.status, httpVersion: nil, headerFields: nil)!
            return (Data(server.body.utf8), response)
        }, now: { clock.now })
    }

    func testOffByDefaultMeansNoTimerNoRequestAndNoStoredResult() async {
        let server = Server()
        let check = make(server)
        defaults.set("9.0.0", forKey: VersionCheck.latestKey)
        check.sync()
        await check.checkIfDue()

        XCTAssertNil(check.timer)
        XCTAssertNil(check.newerVersion)
        XCTAssertNil(defaults.string(forKey: VersionCheck.latestKey))
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testAsksAtMostOnceADayAlsoAfterAFailure() async {
        let server = Server()
        server.status = 404
        let clock = Clock()
        let check = make(server, clock)
        defaults.set(true, forKey: VersionCheck.enabledKey)

        await check.checkIfDue()
        await check.checkIfDue()
        XCTAssertEqual(server.requests.count, 1)
        XCTAssertNil(check.newerVersion)

        clock.now += VersionCheck.interval
        server.status = 200
        await check.checkIfDue()
        XCTAssertEqual(server.requests.count, 2)
        XCTAssertEqual(check.newerVersion, "1.10.0")

        defaults.set(false, forKey: VersionCheck.enabledKey)
        check.sync()
        XCTAssertNil(check.newerVersion)
        XCTAssertNil(defaults.string(forKey: VersionCheck.latestKey))
    }

    func testTheTimerLivesOnlyWhileTheSwitchIsOn() async {
        let check = make(Server())
        defaults.set(true, forKey: VersionCheck.enabledKey)
        check.sync()
        XCTAssertNotNil(check.timer)
        defaults.set(false, forKey: VersionCheck.enabledKey)
        check.sync()
        XCTAssertNil(check.timer)

        // Cleared behind its back, as Uninstall does: the loop ends itself.
        defaults.set(true, forKey: VersionCheck.enabledKey)
        check.sync()
        let timer = check.timer
        defaults.removeObject(forKey: VersionCheck.enabledKey)
        await timer?.value
        XCTAssertNil(check.timer)
    }

    func testTheRequestCarriesNothingAboutTheUser() {
        let request = VersionCheck.request()
        XCTAssertEqual(request.url?.absoluteString, "https://api.github.com/repos/harshaanNihal/lazynotch/releases/latest")
        XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "lazyNotch")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept-Language"), "en")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    func testOnlyAPlainVersionTagIsRead() {
        func version(_ json: String) -> String? { VersionCheck.version(fromRelease: Data(json.utf8)) }
        XCTAssertEqual(version(#"{"tag_name":"v1.2.3"}"#), "1.2.3")
        for bad in [#"{"tag_name":"1.2.3"}"#, #"{"tag_name":"v1.2"}"#, #"{"tag_name":"v1.2.3-beta"}"#, #"{"tag_name":"v1.2.3\n"}"#,
                    #"{"tag_name":"v1.2.3; rm -rf ~"}"#, #"{"tag_name":"v1234567.0.0"}"#, #"{"tag_name":7}"#, "[]", "not json"] {
            XCTAssertNil(version(bad), bad)
        }
    }

    func testVersionsCompareAsNumbers() {
        XCTAssertTrue(VersionCheck.isNewer("1.10.0", than: "1.9.0"))
        XCTAssertTrue(VersionCheck.isNewer("0.33.0", than: "0.32.2"))
        XCTAssertFalse(VersionCheck.isNewer("1.9.0", than: "1.9.0"))
        XCTAssertFalse(VersionCheck.isNewer("1.8.9", than: "1.9.0"))
        XCTAssertFalse(VersionCheck.isNewer("1.0.0", than: ""))
    }

    func testTheCopiedCommandIsTheInstallOneLiner() {
        XCTAssertEqual(VersionCheck.updateCommand, "curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash")
    }
}
