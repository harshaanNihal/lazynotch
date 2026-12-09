import Foundation

/// One answer per question: a chosen option or free text. A free-text row that was opened but left empty is `.custom("")`.
struct QuestionAnswers: Equatable {
    enum Answer: Equatable {
        case option(Int)
        case custom(String)
    }

    private(set) var byQuestion: [Int: Answer] = [:]

    mutating func select(option: Int, for question: Int) {
        byQuestion[question] = .option(option)
    }

    mutating func setCustom(_ text: String, for question: Int) {
        byQuestion[question] = .custom(text)
    }

    /// Opens the free-text row: drops a chosen option, keeps any text already typed.
    mutating func beginCustom(for question: Int) {
        if case .custom = byQuestion[question] { return }
        byQuestion[question] = .custom("")
    }

    func selectedOption(for question: Int) -> Int? {
        if case .option(let index) = byQuestion[question] { return index }
        return nil
    }

    func custom(for question: Int) -> String? {
        if case .custom(let text) = byQuestion[question] { return text }
        return nil
    }

    func hasAnswer(_ question: Int) -> Bool {
        switch byQuestion[question] {
        case .option: true
        case .custom(let text): !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case nil: false
        }
    }

    func allAnswered(count: Int) -> Bool {
        (0..<count).allSatisfy(hasAnswer)
    }

    func nextUnanswered(after index: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        for offset in 1...count {
            let candidate = (index + offset) % count
            if !hasAnswer(candidate) { return candidate }
        }
        return nil
    }

    var optionIndexes: [Int: Int] {
        byQuestion.compactMapValues { if case .option(let index) = $0 { index } else { nil } }
    }

    var customAnswers: [Int: String] {
        byQuestion.compactMapValues { if case .custom(let text) = $0 { text } else { nil } }
    }
}
