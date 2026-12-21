import XCTest
@testable import lazynotch

final class PetMoodTests: XCTestCase {
    func testWaitingAgentNeedsYou() {
        XCTAssertEqual(PetMood(task: .waiting), .needsYou)
        XCTAssertEqual(PetMood(task: .waiting, isProcessing: true), .needsYou)
    }

    func testProcessingBetweenToolCallsReadsAsWorking() {
        XCTAssertEqual(PetMood(task: .idle, isProcessing: true), .working)
        XCTAssertEqual(PetMood(task: .idle), .idle)
    }

    func testSleepingAndCompactingMap() {
        XCTAssertEqual(PetMood(task: .sleeping), .asleep)
        XCTAssertEqual(PetMood(task: .compacting), .working)
    }
}
