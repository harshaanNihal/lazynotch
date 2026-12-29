import Observation
import SwiftUI

/// A yes or no question a script asked with `lazynotch ask`. The script waits for the answer.
nonisolated struct ScriptQuestion: Identifiable, Equatable, Sendable {
    let id: String
    let text: String
    let yes: String
    let no: String
    /// The script asks for the answer every second; once it stops, nobody is waiting any more.
    var lastHeard: Date

    static let maxText = 200
    static let maxLabel = 24

    /// Nil without a question. Line breaks become spaces, so a script can't draw a page of its own.
    static func make(text: String?, yes: String?, no: String?, now: Date) -> ScriptQuestion? {
        guard let text = clean(text, max: maxText) else { return nil }
        return ScriptQuestion(
            id: UUID().uuidString, text: text,
            yes: clean(yes, max: maxLabel) ?? String(localized: "Yes"), no: clean(no, max: maxLabel) ?? String(localized: "No"),
            lastHeard: now
        )
    }

    private static func clean(_ text: String?, max: Int) -> String? {
        TerminalBackends.sanitizeReplyText(text ?? "").map { String($0.prefix(max)) }
    }
}

@MainActor
@Observable
final class ScriptQuestionStore {
    static let shared = ScriptQuestionStore()

    enum Answer: String { case yes, no, closed }

    static let maxOpen = 3
    static let maxPerMinute = 10
    /// A script that was stopped can't say so: its question goes once it has been silent this long.
    static let silence: TimeInterval = 6
    nonisolated static let readoutPrefix = "script-question:"

    private(set) var questions: [ScriptQuestion] = []
    /// Given, but not collected yet.
    @ObservationIgnored private var answers: [String: (answer: Answer, at: Date)] = [:]
    @ObservationIgnored private var asked: [Date] = []
    @ObservationIgnored private var sweep: Task<Void, Never>?
    @ObservationIgnored private let announce: @MainActor (ScriptQuestion) -> Void

    init(announce: @escaping @MainActor (ScriptQuestion) -> Void = ScriptQuestionStore.showInNotch) { self.announce = announce }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    /// The question's id, or nil when too many are open or were asked in the last minute.
    func ask(_ question: ScriptQuestion, now: Date = Date()) -> String? {
        dropSilent(now: now)
        asked = asked.filter { now.timeIntervalSince($0) < 60 }
        guard questions.count < Self.maxOpen, asked.count < Self.maxPerMinute else { return nil }
        asked.append(now)
        questions.append(question)
        announce(question)
        startSweep()
        return question.id
    }

    /// What the waiting script gets each second: nil while the question is still open.
    func collect(_ id: String, now: Date = Date()) -> Answer? {
        if let given = answers.removeValue(forKey: id) { return given.answer }
        guard let index = questions.firstIndex(where: { $0.id == id }) else { return .closed }
        questions[index].lastHeard = now
        return nil
    }

    func answer(_ id: String, _ answer: Answer, now: Date = Date()) {
        guard questions.contains(where: { $0.id == id }) else { return }
        questions.removeAll { $0.id == id }
        answers[id] = (answer, now)
    }

    func dropSilent(now: Date) {
        let kept = questions.filter { now.timeIntervalSince($0.lastHeard) < Self.silence }
        if kept.count != questions.count { questions = kept }
        answers = answers.filter { now.timeIntervalSince($0.value.at) < Self.silence }
    }

    /// Runs only while something is open.
    private func startSweep() {
        guard sweep == nil else { return }
        sweep = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard let self else { return }
                self.dropSilent(now: Date())
                if self.questions.isEmpty, self.answers.isEmpty { self.sweep = nil; return }
            }
        }
    }

    /// Grey words beside the notch, never amber: that is only for an agent that needs you.
    static func showInNotch(_ question: ScriptQuestion) {
        AttentionDelivery.signalArrived()
        guard !CallQuiet.shared.isQuiet else { return }
        EarReadoutController.shared.offer(EarReadout(
            sessionId: readoutPrefix + question.id, name: String(localized: "Script"), status: .quiet, ask: question.text, dwell: 12, now: Date()
        ))
        AccessibilityNotification.Announcement(String(localized: "A script asks: \(question.text)")).post()
    }
}

/// The open questions on Fleet, each with its two answers.
struct ScriptQuestionRows: View {
    let questions: [ScriptQuestion]
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            ForEach(questions) { question in
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                        Image(systemName: "terminal")
                            .panelIcon(size: 11, weight: .semibold)
                            .foregroundColor(TerminalColors.secondaryText)
                            .accessibilityHidden(true)
                        Text(verbatim: question.text)
                            .panelFont(size: 12, weight: .semibold)
                            .foregroundColor(TerminalColors.primaryText)
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 14 * panelScale) {
                        PanelTextAction(title: "\(question.yes)", role: .alive) { ScriptQuestionStore.shared.answer(question.id, .yes) }
                        PanelTextAction(title: "\(question.no)", role: .quiet) { ScriptQuestionStore.shared.answer(question.id, .no) }
                        Spacer(minLength: 0)
                        PanelTextAction(title: "Dismiss", role: .quiet, size: .small) { ScriptQuestionStore.shared.answer(question.id, .closed) }
                            .help(String(localized: "The script goes on without an answer"))
                    }
                    .padding(.leading, 19 * panelScale)
                }
                .accessibilityElement(children: .contain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
