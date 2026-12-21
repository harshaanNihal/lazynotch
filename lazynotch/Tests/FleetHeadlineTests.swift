import XCTest
@testable import lazynotch

final class FleetHeadlineTests: XCTestCase {
    func testNeedsYouOutranksWorking() {
        XCTAssertEqual(FleetHeadline(moods: [.working, .needsYou, .needsYou, .idle]), .needYou(2))
    }

    func testWorkingCountsOnlyWorking() {
        XCTAssertEqual(FleetHeadline(moods: [.working, .working, .idle, .asleep]), .atWork(2))
    }

    func testQuietWhenEmptyOrIdle() {
        XCTAssertEqual(FleetHeadline(moods: []), .quiet)
        XCTAssertEqual(FleetHeadline(moods: [.idle, .asleep]), .quiet)
    }

    func testPluralTextInEnglish() throws {
        try XCTSkipUnless(Locale.current.language.languageCode?.identifier == "en")
        XCTAssertEqual(FleetHeadline.needYou(1).text, "1 agent needs you")
        XCTAssertEqual(FleetHeadline.needYou(2).text, "2 agents need you")
        XCTAssertEqual(FleetHeadline.atWork(1).text, "1 agent at work")
        XCTAssertEqual(FleetHeadline.atWork(4).text, "4 agents at work")
        XCTAssertEqual(FleetHeadline.quiet.text, "All quiet")
    }
}

final class FleetHeadlineColourTests: XCTestCase {
    func testOnlyNeedsYouIsAmber() {
        XCTAssertTrue(FleetHeadline.needYou(1).isNeedsYou)
        XCTAssertFalse(FleetHeadline.atWork(3).isNeedsYou)
        XCTAssertFalse(FleetHeadline.quiet.isNeedsYou)
    }

    func testFleetMastheadShowsOnlyOnFleetWithHeadline() {
        XCTAssertTrue(PanelPageTabs.showsFleetMasthead(selection: nil, headline: "4 agents need you"))
        XCTAssertTrue(PanelPageTabs.showsFleetMasthead(selection: nil, headline: "All quiet"))
        XCTAssertFalse(PanelPageTabs.showsFleetMasthead(selection: nil, headline: nil))
        XCTAssertFalse(PanelPageTabs.showsFleetMasthead(selection: .planner, headline: "4 agents need you"))
        XCTAssertFalse(PanelPageTabs.showsFleetMasthead(selection: .clips, headline: "All quiet"))
        XCTAssertFalse(PanelPageTabs.showsFleetMasthead(selection: .ask, headline: "2 agents at work"))
    }
}
