import XCTest
@testable import lazynotch

final class TaskPhraseTests: XCTestCase {
    func testCallMomTomorrowAt5pm() {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        let expectedDay = calendar.dateComponents([.year, .month, .day], from: tomorrow)

        let phrase = TaskPhrase.parse("call mom tomorrow at 5pm", calendar: calendar)

        XCTAssertEqual(phrase.title, "call mom")
        XCTAssertTrue(phrase.hasTime)
        XCTAssertEqual(phrase.due?.year, expectedDay.year)
        XCTAssertEqual(phrase.due?.month, expectedDay.month)
        XCTAssertEqual(phrase.due?.day, expectedDay.day)
        XCTAssertEqual(phrase.due?.hour, 17)
        XCTAssertEqual(phrase.due?.minute, 0)
    }

    func testPayRentOnFridayIsDateOnly() {
        let phrase = TaskPhrase.parse("pay rent on friday")

        XCTAssertEqual(phrase.title, "pay rent")
        XCTAssertFalse(phrase.hasTime)
        XCTAssertNotNil(phrase.due?.year)
        XCTAssertNotNil(phrase.due?.month)
        XCTAssertNotNil(phrase.due?.day)
        XCTAssertNil(phrase.due?.hour)
    }

    func testBuyMilkHasNoDueDate() {
        let phrase = TaskPhrase.parse("buy milk")

        XCTAssertEqual(phrase.title, "buy milk")
        XCTAssertNil(phrase.due)
        XCTAssertFalse(phrase.hasTime)
    }

    func testDateOnlyInputKeepsFullTextAsTitle() {
        let phrase = TaskPhrase.parse("tomorrow at 5pm")

        XCTAssertEqual(phrase.title, "tomorrow at 5pm")
        XCTAssertTrue(phrase.hasTime)
        XCTAssertNotNil(phrase.due)
    }

    func testMeetAt3Ambiguity() {
        // NSDataDetector does not treat bare "at 3" without am/pm or colon as a date/time match.
        let phrase = TaskPhrase.parse("meet at 3")

        XCTAssertEqual(phrase.title, "meet at 3")
        XCTAssertNil(phrase.due)
        XCTAssertFalse(phrase.hasTime)
    }
}
