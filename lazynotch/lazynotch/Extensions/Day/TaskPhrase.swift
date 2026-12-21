import Foundation

nonisolated struct TaskPhrase: Equatable, Sendable {
    let title: String
    let due: DateComponents?
    let hasTime: Bool

    private static let dateDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    }()

    static func parse(_ text: String, calendar: Calendar = .current) -> TaskPhrase {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let detector = dateDetector else {
            return TaskPhrase(title: trimmed, due: nil, hasTime: false)
        }

        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        let matches = detector.matches(in: trimmed, options: [], range: nsRange)
        guard let lastMatch = matches.last,
              let date = lastMatch.date,
              let matchRange = Range(lastMatch.range, in: trimmed)
        else {
            return TaskPhrase(title: trimmed, due: nil, hasTime: false)
        }

        let matchedText = String(trimmed[matchRange])
        let hasTime = matchedTextHasTime(matchedText)
        let componentSet: Set<Calendar.Component> = hasTime
            ? [.year, .month, .day, .hour, .minute]
            : [.year, .month, .day]
        let due = calendar.dateComponents(componentSet, from: date)

        let cleanedTitle = removeDateMatch(matchRange, from: trimmed)
        let finalTitle = cleanedTitle.isEmpty ? trimmed : cleanedTitle

        return TaskPhrase(title: finalTitle, due: due, hasTime: hasTime)
    }

    static func matchedTextHasTime(_ matchedText: String) -> Bool {
        matchedText.range(
            of: #"(?i)(?:\d\s*(?:am|pm)\b|\d:|\b(?:noon|midnight)\b)"#,
            options: .regularExpression
        ) != nil
    }

    private static func removeDateMatch(_ matchRange: Range<String.Index>, from text: String) -> String {
        var before = text[..<matchRange.lowerBound].trimmingCharacters(in: .whitespaces)
        let after = text[matchRange.upperBound...].trimmingCharacters(in: .whitespaces)

        for prep in ["at", "on", "by"] {
            if before.lowercased() == prep {
                before = ""
                break
            }
            if before.lowercased().hasSuffix(" " + prep) {
                before = String(before.dropLast(prep.count)).trimmingCharacters(in: .whitespaces)
                break
            }
        }

        return [before, after]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
