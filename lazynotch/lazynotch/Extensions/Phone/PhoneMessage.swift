import Foundation

/// What a message may do to the agent it is about.
nonisolated enum PhoneAnswer: Equatable, Sendable { case allow, deny, option(Int) }

/// One message about an agent: its words, and the answers it may offer. Nothing can be allowed that the message doesn't
/// show in full, that lazyNotch calls risky, or for good: those wait for the Mac.
struct PhoneMessage: Equatable {
    var text: TelegramBot.Text
    var answers: [(label: String, answer: PhoneAnswer)] = []
    var takesText = false

    static func == (a: Self, b: Self) -> Bool {
        a.text == b.text && a.takesText == b.takesText && a.answers.map(\.label) == b.answers.map(\.label) && a.answers.map(\.answer) == b.answers.map(\.answer)
    }

    /// Leaves room for the line that says how it ended.
    static let longest = TelegramBot.maxText - 600

    static func finished(_ name: String, failed: Bool) -> Self {
        let name = line(name)
        let first = failed ? String(localized: "\(name) stopped with an error.") : String(localized: "\(name) finished.")
        return Self(text: .init(plain: first + "\n" + String(localized: "Reply to this message to give it more work.")), takesText: true)
    }

    static func request(_ session: SessionData, name: String, full: Bool) -> Self {
        let name = line(name)
        let needs = String(localized: "\(name) needs you.")
        guard full else { return Self(text: .init(plain: needs)) }
        let onMac = Self(text: .init(plain: needs + "\n" + String(localized: "Answer it on your Mac.")))
        guard let context = session.pendingQuestionResponseContext, let question = session.pendingQuestions.first else { return onMac }
        var message: Self
        switch context.kind {
        case .permissionRequest:
            guard let risk = context.permissionRiskClassification(fallbackCwd: session.cwd) else { return onMac }
            // Its words stay here too: they may name the key or file that makes it risky.
            guard risk.risk != .danger else {
                return Self(text: .init(plain: needs + "\n" + String(localized: "It's risky: \(risk.reason). Answer it on your Mac.")))
            }
            message = Self(text: .init(plain: String(localized: "\(name) asks to use \(line(context.tool ?? "?")):") + "\n"))
            message.text.append(code: details(context.toolInput?.mapValues(\.value) ?? [:]))
            message.answers = [(PermissionRequestDecision.allowOnceLabel, .allow), (PermissionRequestDecision.denyLabel, .deny)]
        case .askUserQuestion:
            guard session.pendingQuestions.count == 1 else { return onMac }
            let options = question.options.enumerated().filter { !PendingQuestion.isFreeTextOptionLabel($0.element.label) }
            message = Self(text: .init(plain: String(localized: "\(name) asks:") + "\n"))
            message.text.append(code: visible(([question.question] + options.map { option in
                "\(option.offset + 1). " + option.element.label + (option.element.description.map { ": " + $0 } ?? "")
            }).joined(separator: "\n")))
            message.answers = options.map { ("\($0.offset + 1). " + visible(String($0.element.label.prefix(40))), .option($0.offset)) }
            message.takesText = question.takesOwnAnswer
            if message.takesText { message.text.plain += "\n" + String(localized: "Tap an answer, or reply to this message with your own.") }
        }
        guard message.text.length <= longest else {
            return Self(text: .init(plain: needs + "\n" + String(localized: "It's too long to show here. Answer it on your Mac.")))
        }
        return message
    }

    /// Everything the tool was given, so that what is allowed is what was read. The command comes first.
    static func details(_ input: [String: Any]) -> String {
        let keys = input.keys.filter { $0 == "command" } + input.keys.filter { $0 != "command" }.sorted()
        return visible(keys.map { key in
            let value = input[key] ?? ""
            let text = value as? String
                ?? (try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys])).map { String(decoding: $0, as: UTF8.self) }
                ?? String(describing: value)
            return key == "command" ? text : key + ": " + text
        }.joined(separator: "\n"))
    }

    /// A name inside a sentence: what hides is written out, and it stays on one line.
    static func line(_ text: String) -> String { visible(text).split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    /// Characters that hide or reorder text are written out, so a command can't look like another one.
    static func visible(_ text: String) -> String {
        text.unicodeScalars.map { scalar in
            switch scalar.properties.generalCategory {
            case .control where scalar == "\n" || scalar == "\t": String(scalar)
            case .control, .format, .lineSeparator, .paragraphSeparator, .privateUse, .unassigned, .surrogate: "\\u{\(String(scalar.value, radix: 16))}"
            default: String(scalar)
            }
        }.joined()
    }
}
