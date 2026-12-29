import XCTest
@testable import lazynotch

@MainActor
final class ScriptCommandTests: XCTestCase {
    private func run(_ command: String, _ words: [String], answers: [[String: Any]] = []) throws -> (code: Int32, sent: [(String, [String: Any])], said: [String]) {
        var sent: [(String, [String: Any])] = [], said: [String] = [], left = answers
        let code = try ScriptCommand.run(command, words, send: { tool, arguments in
            sent.append((tool, arguments))
            return tool == "ask" ? ["id": "q1"] : left.isEmpty ? [:] : left.removeFirst()
        }, sleep: { _ in }, output: { said.append($0) })
        return (code, sent, said)
    }

    func testNotifySendsTheNote() throws {
        let done = try run("notify", ["Deploy done", "--detail", "web-app", "--alert"])
        XCTAssertEqual(done.code, 0)
        XCTAssertEqual(done.sent.first?.1 as? [String: String], ["title": "Deploy done", "detail": "web-app", "level": "alert"])
        XCTAssertThrowsError(try run("notify", ["x", "--url", "file:///etc/passwd"]))
        XCTAssertThrowsError(try run("notify", ["two", "words"]), "a forgotten pair of quotes")
        XCTAssertThrowsError(try run("notify", ["x", "--sound"]))
    }

    /// `lazynotch ask … && deploy` runs only on a real yes: no answer, a closed question and a stopped app are never one.
    func testOnlyAYesEndsWithZero() throws {
        let yes = try run("ask", ["Ship it?"], answers: [[:], [:], ["answer": "yes"]])
        XCTAssertEqual(yes.code, 0)
        XCTAssertEqual(yes.said, ["yes"])
        XCTAssertEqual(try run("ask", ["Ship it?"], answers: [["answer": "no"]]).code, 1)
        XCTAssertThrowsError(try run("ask", ["Ship it?"], answers: [["answer": "closed"]]))
        XCTAssertThrowsError(try run("ask", ["Ship it?", "--wait", "3"]))
        XCTAssertThrowsError(try run("ask", ["Ship it?", "--wait", "soon"]))
        XCTAssertEqual(ScriptCommand.noAnswer, 2)
    }

    func testAQuestionIsAskedAnsweredAndCollectedOnce() async throws {
        var shown: [String] = []
        let store = ScriptQuestionStore { shown.append($0.text) }
        var on = true
        let handler = MCPRequestHandler(isEnabled: { on }, questions: store)
        func call(_ tool: String, _ arguments: [String: Any]) async throws -> [String: Any] {
            let data = await handler.handle(tool: tool, arguments: arguments)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        let taken = try await call("ask", ["question": "Ship\nit?", "yes": "Ship"])
        let id = try XCTUnwrap(taken["id"] as? String)
        XCTAssertEqual(shown, ["Ship it?"])
        XCTAssertEqual(store.questions.first?.yes, "Ship")
        var reply = try await call("ask_answer", ["id": id])
        XCTAssertTrue(reply.isEmpty)
        store.answer(id, .yes)
        reply = try await call("ask_answer", ["id": id])
        XCTAssertEqual(reply["answer"] as? String, "yes")
        reply = try await call("ask_answer", ["id": id])
        XCTAssertEqual(reply["answer"] as? String, "closed", "an answer is given once")
        reply = try await call("ask", ["question": "  "])
        XCTAssertNotNil(reply["error"])
        on = false
        reply = try await call("ask", ["question": "Ship it?"])
        XCTAssertNotNil(reply["error"], "Agent tools is off")
    }

    func testASilentScriptsQuestionGoesAndTheNumberIsCapped() throws {
        let store = ScriptQuestionStore { _ in }
        let start = Date()
        func ask(_ at: Date) -> String? { ScriptQuestion.make(text: "Ship it?", yes: nil, no: nil, now: at).flatMap { store.ask($0, now: at) } }
        let ids = (0..<ScriptQuestionStore.maxOpen).compactMap { _ in ask(start) }
        XCTAssertEqual(ids.count, ScriptQuestionStore.maxOpen)
        XCTAssertNil(ask(start))
        XCTAssertNil(store.collect(ids[0], now: start.addingTimeInterval(5)))
        store.dropSilent(now: start.addingTimeInterval(ScriptQuestionStore.silence + 1))
        XCTAssertEqual(store.questions.map(\.id), [ids[0]])
        XCTAssertEqual(store.collect(ids[1], now: start), .closed)
        XCTAssertEqual(ScriptQuestion.make(text: String(repeating: "a", count: 900), yes: nil, no: nil, now: start)?.text.count, ScriptQuestion.maxText)
    }
}
