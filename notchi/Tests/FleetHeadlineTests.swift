import XCTest
@testable import notchi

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
}
