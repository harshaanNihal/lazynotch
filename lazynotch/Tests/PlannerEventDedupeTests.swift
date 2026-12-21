import SwiftUI
import XCTest
@testable import lazynotch

final class PlannerEventDedupeTests: XCTestCase {
    func testSameMeetingOnTwoCalendarsShowsOnceWithTheFirstColor() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let end = start.addingTimeInterval(1800)
        let events = [
            event("a", "Standup", start, end, .blue),
            event("b", "Standup", start, end, .green),
            event("c", "Standup", start, start.addingTimeInterval(3600), .green),
            event("d", "Review", start, end, .green),
        ]

        let merged = PlannerStore.mergingDuplicates(events)

        XCTAssertEqual(merged.map(\.id), ["a", "c", "d"])
        XCTAssertEqual(merged.first?.color, .blue)
    }

    private func event(_ id: String, _ title: String, _ start: Date, _ end: Date, _ color: Color) -> PlannerEvent {
        PlannerEvent(id: id, calendarItemIdentifier: id, title: title, start: start, end: end, isAllDay: false, color: color)
    }
}
