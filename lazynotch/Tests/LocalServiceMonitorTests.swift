import XCTest
@testable import lazynotch

final class LocalServiceMonitorTests: XCTestCase {
    private let api = LocalService(name: "api", url: URL(string: "http://localhost:3000")!)
    private let web = LocalService(name: "web", url: URL(string: "http://127.0.0.1:5173")!)

    /// Stands in for the network: the status code each URL answers with; a missing URL fails to connect.
    private var answering: [URL: Int] = [:]
    private var alerts = 0

    private func makeMonitor() -> LocalServiceMonitor {
        // Built with an explicit list so the test never reads or writes the app's real preferences.
        LocalServiceMonitor(
            services: [api, web],
            fetch: { [unowned self] url in
                answering[url].flatMap { HTTPURLResponse(url: url, statusCode: $0, httpVersion: nil, headerFields: nil) }
            },
            onWentDown: { [unowned self] in alerts += 1 }
        )
    }

    func testServicesAreUnknownUntilTheFirstPoll() {
        XCTAssertEqual(makeMonitor().status(of: api), .unknown)
    }

    func testAnyHTTPResponseIsUpEvenAnErrorStatusAndAFailedConnectionIsDown() async {
        let monitor = makeMonitor()
        answering = [api.url: 500]

        await monitor.pollOnce()

        XCTAssertEqual(monitor.status(of: api), .up)
        XCTAssertEqual(monitor.status(of: web), .down)
    }

    func testFirstPollDoesNotAlertEvenWhenServicesAreDown() async {
        let monitor = makeMonitor()

        await monitor.pollOnce()

        XCTAssertEqual(monitor.status(of: api), .down)
        XCTAssertEqual(alerts, 0)
    }

    func testGoingFromUpToDownAlertsOnce() async {
        let monitor = makeMonitor()
        answering = [api.url: 200, web.url: 404]
        await monitor.pollOnce()

        answering = [:]
        await monitor.pollOnce()

        XCTAssertEqual(monitor.status(of: api), .down)
        XCTAssertEqual(alerts, 1, "two services going down in one poll make one sound")
    }

    func testStayingDownOrNeverUpDoesNotAlert() async {
        let monitor = makeMonitor()
        answering = [api.url: 200]
        await monitor.pollOnce()
        answering = [:]
        await monitor.pollOnce()
        await monitor.pollOnce()

        XCTAssertEqual(alerts, 1, "api alerted once on its drop; web was never up")
    }

    func testTransitionRule() {
        XCTAssertTrue(LocalServiceMonitor.wentDown(from: .up, to: .down))
        XCTAssertFalse(LocalServiceMonitor.wentDown(from: nil, to: .down))
        XCTAssertFalse(LocalServiceMonitor.wentDown(from: .down, to: .down))
        XCTAssertFalse(LocalServiceMonitor.wentDown(from: .up, to: .up))
    }

    func testOnlyHTTPAndHTTPSURLsAreAccepted() {
        XCTAssertEqual(LocalService.url(from: " localhost:3000 "), URL(string: "http://localhost:3000"))
        XCTAssertEqual(LocalService.url(from: "https://dash.local/x"), URL(string: "https://dash.local/x"))
        XCTAssertNil(LocalService.url(from: "file:///etc/hosts"))
        XCTAssertNil(LocalService.url(from: "ftp://localhost"))
        XCTAssertNil(LocalService.url(from: ""))
    }
}
