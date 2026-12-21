import XCTest
@testable import lazynotch

final class PlanProgressTests: XCTestCase {
    private let todos: [[String: Any]] = [
        ["content": "Alpha", "status": "completed", "activeForm": "Doing alpha"],
        ["content": "Beta", "status": "in_progress", "activeForm": "Doing beta"],
        ["content": "Gamma", "status": "pending", "activeForm": "Doing gamma"],
        ["content": "Delta", "status": "pending", "activeForm": "Doing delta"],
    ]

    func testCountsCompletedAndPicksActiveForm() {
        let progress = PlanProgress.from(todos: todos)
        XCTAssertEqual(progress, PlanProgress(total: 4, completed: 1, current: "Doing beta"))
        XCTAssertEqual(progress?.fraction, "1/4")
    }

    func testAllCompleteHasNoCurrentStep() {
        let done = todos.map { $0.merging(["status": "completed"]) { $1 } }
        let progress = PlanProgress.from(todos: done)
        XCTAssertEqual(progress?.isComplete, true)
        XCTAssertNil(progress?.current)
    }

    func testMalformedPayloadGivesNil() {
        XCTAssertNil(PlanProgress.from(todos: "nope"))
        XCTAssertNil(PlanProgress.from(todos: [[String: Any]]()))
        XCTAssertNil(PlanProgress.from(todos: [["status": "pending"]]))
    }

    func testTaskEventsFoldIntoAList() {
        var tracker = PlanTracker()
        tracker.apply(tool: "TaskCreate", input: ["subject": "One", "activeForm": "Doing one"])
        tracker.apply(tool: "TaskCreate", input: ["subject": "Two"])
        tracker.apply(tool: "TaskUpdate", input: ["taskId": "1", "status": "completed"])
        tracker.apply(tool: "TaskUpdate", input: ["taskId": "2", "status": "in_progress"])
        XCTAssertEqual(tracker.progress, PlanProgress(total: 2, completed: 1, current: "Two"))
        tracker.apply(tool: "TaskUpdate", input: ["taskId": "1", "status": "deleted"])
        XCTAssertEqual(tracker.progress?.total, 1)
    }

    func testCaptionShowsFractionOnlyWhileWorking() {
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .working, minutes: 12, planFraction: "2/4"), "2/4 · 12m")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .needsYou, minutes: 12, planFraction: "2/4"), "needs you · 12m")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .needsYou, minutes: 3, narrow: true), "3m")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .needsYou, minutes: 0.2, narrow: true), "now")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .working, minutes: 3, narrow: true), "\(PetMood.working.label) · 3m")
    }
}
