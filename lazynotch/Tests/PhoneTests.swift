import SwiftUI
import XCTest
@testable import lazynotch

/// Stands in for Telegram: hands out updates, and keeps what the bot was asked to do.
private actor FakeTelegram {
    struct Call { let method: String, body: [String: Any] }
    private var waiting: [[String: Any]] = []
    private(set) var calls: [Call] = []
    private var nextUpdate = 100
    private var nextMessage = 500
    var status = 200

    func fail(with status: Int) { self.status = status }

    func add(_ update: [String: Any]) {
        nextUpdate += 1
        waiting.append(update.merging(["update_id": nextUpdate]) { a, _ in a })
    }

    func said(_ text: String, by person: Int64, in chat: Int64? = nil, type: String = "private", replyTo: Int? = nil, date: Date = Date()) {
        var message: [String: Any] = [
            "message_id": 1, "from": ["id": person], "chat": ["id": chat ?? person, "type": type], "date": date.timeIntervalSince1970, "text": text,
        ]
        if let replyTo { message["reply_to_message"] = ["message_id": replyTo] }
        add(["message": message])
    }

    func pressed(_ code: String, on message: Int, by person: Int64, in chat: Int64? = nil) {
        add(["callback_query": ["id": "press", "from": ["id": person], "data": code, "message": ["message_id": message, "chat": ["id": chat ?? person, "type": "private"]]]])
    }

    func take(_ request: URLRequest) -> (Data, Int) {
        let method = request.url?.lastPathComponent ?? ""
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        guard status == 200 else { return (Data(#"{"ok":false,"description":"no"}"#.utf8), status) }
        var result: Any = true
        switch method {
        case "getMe": result = ["id": 1, "username": "my_test_bot"]
        case "getUpdates":
            let offset = body["offset"] as? Int ?? 0
            if offset < 0 { waiting = waiting.suffix(1) } else { waiting.removeAll { ($0["update_id"] as? Int ?? 0) < offset } }
            result = waiting
        case "sendMessage":
            nextMessage += 1
            result = ["message_id": nextMessage]
            calls.append(Call(method: method, body: body.merging(["message_id": nextMessage]) { a, _ in a }))
        default:
            if method == "editMessageText" { result = ["message_id": body["message_id"]] }
            calls.append(Call(method: method, body: body))
        }
        return ((try? JSONSerialization.data(withJSONObject: ["ok": true, "result": result])) ?? Data(), 200)
    }

    var sent: [(id: Int, chat: Int64, text: String, buttons: [(String, String)])] {
        calls.filter { $0.method == "sendMessage" }.map { call in
            let rows = (call.body["reply_markup"] as? [String: Any])?["inline_keyboard"] as? [[[String: String]]] ?? []
            return (call.body["message_id"] as? Int ?? 0, (call.body["chat_id"] as? NSNumber)?.int64Value ?? 0, call.body["text"] as? String ?? "",
                    rows.flatMap { $0 }.map { ($0["text"] ?? "", $0["callback_data"] ?? "") })
        }
    }
    var texts: [String] { calls.compactMap { $0.body["text"] as? String } }
}

@MainActor
final class PhoneTests: XCTestCase {
    private static let key = "12345678:" + String(repeating: "a", count: 35)
    private static let me: Int64 = 777
    private let agents = SessionStore.shared
    private let telegram = FakeTelegram()
    private var phone: PhoneStore?
    private var created: [ProviderSessionKey] = []
    private var savedKey: String?
    private var savedChat: Int64?
    private var typed: [String] = []
    private var clock = Date()
    private var excluded: Set<String> = []

    override func tearDown() async throws {
        phone?.stop()
        phone = nil
        for key in created {
            agents.cancelPendingQuestion(in: key)
            agents.dismissSession(key)
        }
        created = []
    }

    private func start(paired: Bool = true, full: Bool = true, finished: Bool = false, delay: Duration = .zero) {
        savedKey = Self.key
        savedChat = paired ? Self.me : nil
        let telegram = telegram
        let phone = PhoneStore(PhoneEnvironment(
            fetch: { await telegram.take($0) },
            key: { self.savedKey }, saveKey: { self.savedKey = $0; return true },
            chat: { self.savedChat }, saveChat: { self.savedChat = $0; return true },
            sessions: { self.created.compactMap { self.agents.sessions[$0] } },
            excluded: { self.excluded },
            name: { _ in "web-app" },
            sendsRequest: { full }, tellsFinished: { finished }, delay: { delay },
            allow: { self.agents.answerPermissionFromPhone(sessionKey: $0, requestId: $1, allow: $2) },
            answer: { self.agents.answerQuestionFromPhone(sessionKey: $0, requestId: $1, option: $2, text: $3) },
            type: { text, _ in self.typed.append(text); return nil },
            now: { self.clock },
            sleep: { try await Task.sleep(for: min($0, .milliseconds(20))) },
            code: { "123456" }
        ))
        self.phone = phone
        phone.start()
    }

    private func until(_ what: String, file: StaticString = #filePath, line: UInt = #line, _ done: () async -> Bool) async {
        for _ in 0..<300 {
            if await done() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail(what, file: file, line: line)
    }

    private func message(_ index: Int = 0) async throws -> (id: Int, chat: Int64, text: String, buttons: [(String, String)]) {
        let sent = await telegram.sent
        return try XCTUnwrap(sent.indices.contains(index) ? sent[index] : nil)
    }

    /// Long enough for a few rounds of questions, for the things that must not happen.
    private func settle() async { try? await Task.sleep(for: .milliseconds(200)) }

    private func ask(tool: String = "Bash", _ input: [String: AnyCodable] = ["command": AnyCodable("npm run build")]) async -> (key: ProviderSessionKey, request: String, response: Task<Data?, Never>) {
        let id = "phone-\(UUID().uuidString)"
        let event: NormalizedAgentEvent = tool == "AskUserQuestion" ? .preToolUse : .permissionRequest
        let request = HookInteractionRequest.id(provider: .claude, rawSessionId: id, hookEventName: event.rawValue, toolUseId: "tool-\(UUID().uuidString)")
        HookInteractionResponseBroker.shared.registerRequest(request)
        let response = Task.detached { HookInteractionResponseBroker.shared.waitForResponse(requestId: request, timeout: 5) }
        let session = agents.process(hookObservation(
            provider: .claude, rawSessionId: id, transcriptPath: "/tmp/\(id).jsonl", cwd: "/tmp/project",
            event: event, tool: tool, toolInput: input, interactive: true, interactionRequestId: request
        ))
        created.append(session.sessionKey)
        await until("the hook waits") { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: request) }
        phone?.sync()
        return (session.sessionKey, request, response)
    }

    private func isWaiting(_ request: String) -> Bool { HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: request) }

    // MARK: Whose phone

    func testOnlyTheChatThatSendsTheCodeIsEverAnswered() async {
        start(paired: false)
        phone?.newCode()
        XCTAssertEqual(phone?.code, "123456")
        await settle()
        await telegram.said("/start", by: 5)
        await telegram.said("000000", by: 5)
        await telegram.said("123456", by: 5, in: -900, type: "group")
        await settle()
        XCTAssertNil(savedChat)
        await telegram.said("123 456", by: Self.me)
        await until("paired") { self.savedChat == Self.me }
        XCTAssertNil(phone?.code, "a code works once")
        await telegram.said("123456", by: 5)
        await telegram.said("hello", by: 5)
        await settle()
        XCTAssertEqual(savedChat, Self.me)
        let chats = await telegram.sent.map(\.chat)
        XCTAssertEqual(Set(chats), [Self.me], "a stranger never hears back")
    }

    func testFiveWrongCodesOrTenMinutesEndTheCode() async {
        start(paired: false)
        phone?.newCode()
        await settle()
        for _ in 0..<PhoneStore.wrongCodes { await telegram.said("111111", by: 5) }
        await until("the code is gone") { self.phone?.code == nil }
        await telegram.said("123456", by: 5)
        await settle()
        XCTAssertNil(savedChat)

        phone?.newCode()
        clock.addTimeInterval(PhoneStore.codeLasts + 1)
        await telegram.said("123456", by: 5)
        await until("it ran out") { self.phone?.code == nil }
        XCTAssertNil(savedChat)
    }

    func testWordsSentBeforeItStartedAreDropped() async {
        await telegram.said("123456", by: 5)
        start(paired: false)
        phone?.newCode()
        await settle()
        XCTAssertNil(savedChat)
    }

    // MARK: Answering

    func testAllowReachesTheAgentOnceAndIsLoggedAsThePhone() async throws {
        start()
        let asked = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        let message = try await message()
        XCTAssertTrue(message.text.contains("npm run build"))
        XCTAssertEqual(message.buttons.count, 2, "never “always allow”")
        XCTAssertTrue(message.buttons.allSatisfy { $0.1.utf8.count <= 64 && !$0.1.contains(asked.request) })

        // Someone else's press, and the right press on another message.
        await telegram.pressed(message.buttons[0].1, on: message.id, by: 5)
        await telegram.pressed(message.buttons[0].1, on: message.id + 1, by: Self.me)
        await settle()
        XCTAssertTrue(isWaiting(asked.request))

        await telegram.pressed(message.buttons[0].1, on: message.id, by: Self.me)
        let answered = await asked.response.value
        let data = try XCTUnwrap(answered)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("allow"))
        await until("it says so") { await self.telegram.calls.contains { $0.method == "editMessageText" } }
        let before = await telegram.calls.count
        await telegram.pressed(message.buttons[0].1, on: message.id, by: Self.me)
        await until("a second press is told no") { await self.telegram.calls.count == before + 1 }
        let last = await telegram.texts.last
        XCTAssertEqual(last, "This is no longer open.")
    }

    func testDenyReachesTheAgent() async throws {
        start()
        let asked = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        let message = try await message()
        await telegram.pressed(message.buttons[1].1, on: message.id, by: Self.me)
        let answered = await asked.response.value
        XCTAssertTrue(String(decoding: try XCTUnwrap(answered), as: UTF8.self).contains("deny"))
    }

    func testRiskyLongAndBriefRequestsCanOnlyBeAnsweredOnTheMac() async {
        start()
        let risky = await ask(["command": AnyCodable("rm -rf build")])
        let long = await ask(["command": AnyCodable("echo " + String(repeating: "x", count: 5000))])
        await until("told") { await self.telegram.sent.count == 2 }
        let sent = await telegram.sent
        XCTAssertTrue(sent.allSatisfy { $0.buttons.isEmpty && $0.text.contains("on your Mac") })
        XCTAssertFalse(sent.contains { $0.text.contains("rm -rf") || $0.text.contains("xxxx") })
        XCTAssertFalse(agents.answerPermissionFromPhone(sessionKey: risky.key, requestId: risky.request, allow: true), "the store refuses it too")
        XCTAssertFalse(agents.answerPermissionFromPhone(sessionKey: long.key, requestId: "another", allow: true))
        XCTAssertTrue(isWaiting(risky.request))
    }

    func testOnlyTheFolderIsSentUnlessTheUserChoseMore() async throws {
        start(full: false)
        _ = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        let message = try await message()
        XCTAssertEqual(message.text, "project needs you.")
        XCTAssertTrue(message.buttons.isEmpty)
    }

    func testAQuestionTakesAnOptionOrTheUsersOwnWords() async throws {
        start()
        let input: [String: AnyCodable] = ["questions": AnyCodable([["question": "Which path?", "options": [["label": "Left"], ["label": "Right"]]]])]
        let first = await ask(tool: "AskUserQuestion", input)
        await until("told") { await self.telegram.sent.count == 1 }
        let one = try await message()
        XCTAssertEqual(one.buttons.map(\.0), ["1. Left", "2. Right"])
        await telegram.pressed(one.buttons[1].1, on: one.id, by: Self.me)
        let right = await first.response.value
        XCTAssertTrue(String(decoding: try XCTUnwrap(right), as: UTF8.self).contains("Right"))

        let second = await ask(tool: "AskUserQuestion", input)
        await until("told again") { await self.telegram.sent.contains { $0.text.contains("Which path?") && $0.id != one.id } }
        let two = await telegram.sent.last { $0.text.contains("Which path?") }
        await telegram.said("Straight on", by: Self.me)
        await telegram.said("Too late", by: Self.me, replyTo: two?.id, date: clock.addingTimeInterval(-3600))
        await settle()
        XCTAssertTrue(isWaiting(second.request), "words that answer no message, or come late, do nothing")
        await telegram.said("Straight on", by: Self.me, replyTo: two?.id)
        let words = await second.response.value
        XCTAssertTrue(String(decoding: try XCTUnwrap(words), as: UTF8.self).contains("Straight on"))
    }

    func testAnEmptyReplyLeavesTheQuestionOpen() async throws {
        start()
        let asked = await ask(tool: "AskUserQuestion", ["questions": AnyCodable([["question": "Which path?", "options": [["label": "Left"], ["label": "Right"]]]])])
        await until("told") { await self.telegram.sent.count == 1 }
        let message = try await message()
        await telegram.said("   ", by: Self.me, replyTo: message.id)
        await until("told no") { await self.telegram.texts.contains("That was empty, so nothing was done.") }
        await telegram.pressed(message.buttons[0].1, on: message.id, by: Self.me)
        let left = await asked.response.value
        XCTAssertTrue(String(decoding: try XCTUnwrap(left), as: UTF8.self).contains("Left"))
    }

    func testARequestThatRanOutIsNotToldAgain() async {
        start()
        let asked = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        agents.expireInteractionRequest(asked.request)
        phone?.sync()
        await until("settled") { await self.telegram.texts.contains { $0.hasSuffix("No longer waiting.") } }
        await settle()
        let count = await telegram.sent.count
        XCTAssertEqual(count, 1)
    }

    func testAFinishedAgentTakesOneReplyAndNoneAfterItWorkedAgain() async throws {
        // Whoever runs the tests may have a terminal in front.
        agents.setTerminalFocusForTesting { false }
        defer { agents.setTerminalFocusForTesting { TerminalFocusDetector.isTerminalFocused() } }
        start(finished: true)
        let id = "phone-\(UUID().uuidString)"
        func turn(_ event: NormalizedAgentEvent, prompt: String? = nil) {
            let session = agents.process(hookObservation(provider: .claude, rawSessionId: id, transcriptPath: "/tmp/\(id).jsonl", cwd: "/tmp/project", event: event, userPrompt: prompt, interactive: true))
            if created.isEmpty { created.append(session.sessionKey) }
            phone?.sync()
        }
        turn(.userPromptSubmitted, prompt: "one")
        turn(.stop)
        await until("told") { await self.telegram.sent.count == 1 }
        let first = try await message()
        await telegram.said("more", by: Self.me, replyTo: first.id)
        await telegram.said("and more", by: Self.me, replyTo: first.id)
        await until("typed") { !self.typed.isEmpty }
        await settle()
        XCTAssertEqual(typed, ["more"])

        turn(.userPromptSubmitted, prompt: "more")
        turn(.stop)
        await until("told again") { await self.telegram.sent.contains { $0.text.contains("finished") && $0.id != first.id } }
        let second = await telegram.sent.last { $0.text.contains("finished") }
        turn(.userPromptSubmitted, prompt: "typed on the Mac")
        await telegram.said("late", by: Self.me, replyTo: second?.id)
        await settle()
        XCTAssertEqual(typed, ["more"], "it has worked again since")
    }

    func testWordsNeverAnswerAPermissionRequest() async throws {
        start()
        let asked = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        let message = try await message()
        await telegram.said("yes", by: Self.me, replyTo: message.id)
        await until("told no") { await self.telegram.texts.contains("This one takes no words. Answer it on your Mac.") }
        XCTAssertTrue(isWaiting(asked.request))
        XCTAssertTrue(typed.isEmpty)
    }

    func testAnsweringOnTheMacTakesTheButtonsAwayAndSendsNothingLate() async {
        start()
        let asked = await ask()
        await until("told") { await self.telegram.sent.count == 1 }
        agents.cancelPendingQuestion(in: asked.key)
        phone?.sync()
        await until("settled") { await self.telegram.texts.contains { $0.hasSuffix("No longer waiting.") } }

        phone?.stop()
        start(delay: .seconds(5))
        let quick = await ask()
        agents.cancelPendingQuestion(in: quick.key)
        phone?.sync()
        await settle()
        let count = await telegram.sent.count
        XCTAssertEqual(count, 1)
    }

    func testAnAccountKeptOutOfLazyNotchStaysOffThePhone() async {
        excluded = ["/some/account"]
        start()
        _ = await ask()
        await settle()
        let count = await telegram.sent.count
        XCTAssertEqual(count, 0)
    }

    // MARK: Off, and trouble

    func testOffAsksTelegramNothingAndDisconnectForgetsBoth() async {
        start()
        await settle()
        phone?.disconnect()
        XCTAssertNil(savedKey)
        XCTAssertNil(savedChat)
        XCTAssertEqual(phone?.hasKey, false)
        _ = await ask()
        await settle()
        let calls = await telegram.calls.count
        XCTAssertEqual(calls, 0)
    }

    func testARefusedKeyIsNotKept() async {
        start(paired: false)
        phone?.disconnect()
        await phone?.connect("not a key")
        XCTAssertEqual(phone?.trouble, .badKey)
        await telegram.fail(with: 401)
        await phone?.connect(Self.key)
        XCTAssertEqual(phone?.trouble, .badKey)
        XCTAssertNil(savedKey)
    }

    /// The two screens that need a bot: `NOTCHFLY_CARD_PREVIEWS` names the folder.
    func testDrawsPairingAndConnected() async throws {
        guard CaptureMode.isOn, let folder = ProcessInfo.processInfo.environment["NOTCHFLY_CARD_PREVIEWS"], !folder.isEmpty else { throw XCTSkip("NOTCHDECK_CAPTURE is not set") }
        for paired in [false, true] {
            start(paired: paired)
            phone?.newCode()
            await settle()
            let view = PhoneSettingsView(store: try XCTUnwrap(phone)).environment(\.cardPage, CardPage(height: 330)).frame(width: 330).padding(14)
                .background(ThemeStore.shared.resolved.palette.ground).fixedSize()
            let host = NSHostingView(rootView: view)
            let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 400, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = host
            window.orderBack(nil)
            try await Task.sleep(for: .milliseconds(600))
            host.frame = CGRect(origin: .zero, size: host.fittingSize)
            let picture = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: picture)
            window.close()
            try XCTUnwrap(picture.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: folder).appendingPathComponent("phone-\(paired ? "connected" : "pairing").png"))
            phone?.stop()
        }
    }

    // MARK: Words

    func testNothingInARequestIsHidden() {
        XCTAssertEqual(PhoneMessage.finished("web\n\u{202E}app", failed: false).text.plain.split(separator: "\n").first, "web \\u{202e}app finished.")
        let text = PhoneMessage.details(["description": "tidy", "command": "ls\u{202E}\u{200B}\nrm x", "deep": ["b": 1, "a": true] as [String: Any]])
        XCTAssertEqual(text, "ls\\u{202e}\\u{200b}\nrm x\ndeep: {\"a\":true,\"b\":1}\ndescription: tidy")
    }

    func testOneUnreadableUpdateDoesNotHideTheOthers() throws {
        let data = Data(#"[{"update_id":1,"message":{"odd":true}},{"update_id":2,"callback_query":{"id":"a","from":{"id":7},"data":"x"}}]"#.utf8)
        let updates = try JSONDecoder().decode([TelegramBot.Update].self, from: data)
        XCTAssertEqual(updates.map(\.id), [1, 2])
        XCTAssertNil(updates[0].message)
        XCTAssertEqual(updates[1].press?.data, "x")
    }
}
