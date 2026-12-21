import XCTest
@testable import lazynotch

final class QuestionAnswersTests: XCTestCase {
    func testNextUnansweredWrapsAroundAndSkipsAnswered() {
        var answers = QuestionAnswers()
        answers.select(option: 0, for: 1)
        answers.select(option: 0, for: 2)
        XCTAssertEqual(answers.nextUnanswered(after: 2, count: 3), 0)
        XCTAssertEqual(answers.nextUnanswered(after: 0, count: 3), 0)
        answers.select(option: 1, for: 0)
        XCTAssertNil(answers.nextUnanswered(after: 0, count: 3))
        XCTAssertTrue(answers.allAnswered(count: 3))
    }

    func testOpenedButEmptyFreeTextIsUnansweredButStillSubmitsAsEmptyString() {
        var answers = QuestionAnswers()
        answers.select(option: 2, for: 0)
        answers.beginCustom(for: 0)
        XCTAssertFalse(answers.hasAnswer(0))
        XCTAssertNil(answers.selectedOption(for: 0))
        XCTAssertEqual(answers.customAnswers, [0: ""])
        XCTAssertEqual(answers.optionIndexes, [:])
        answers.setCustom("   ", for: 0)
        XCTAssertFalse(answers.hasAnswer(0))
    }

    func testBeginCustomKeepsTypedText() {
        var answers = QuestionAnswers()
        answers.setCustom("hello", for: 0)
        answers.beginCustom(for: 0)
        XCTAssertEqual(answers.custom(for: 0), "hello")
    }

    func testSubmitDictionariesSplitOptionsFromCustomAndLastWriteWins() {
        var answers = QuestionAnswers()
        answers.select(option: 1, for: 0)
        answers.setCustom("mine", for: 1)
        answers.setCustom("typed", for: 2)
        answers.select(option: 0, for: 2)
        XCTAssertEqual(answers.optionIndexes, [0: 1, 2: 0])
        XCTAssertEqual(answers.customAnswers, [1: "mine"])
    }
}
