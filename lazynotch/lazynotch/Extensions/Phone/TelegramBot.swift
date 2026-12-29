import Foundation

/// The four things lazyNotch asks of the user's own Telegram bot. The key is part of every address, so an address or a
/// system error is never logged or shown: what went wrong is only ever a `Problem`.
nonisolated struct TelegramBot: Sendable {
    typealias Fetch = @Sendable (URLRequest) async throws -> (data: Data, status: Int)

    enum Problem: Error, Equatable { case badKey, usedElsewhere, slowDown(Int), offline, refused }

    static let host = "api.telegram.org"
    static let maxText = 4096
    /// How long Telegram holds a question open when there is nothing new.
    static let holdSeconds = 50

    private let key: String
    private let fetch: Fetch

    init?(key: String, fetch: @escaping Fetch = TelegramBot.live) {
        guard key.wholeMatch(of: /[0-9]{5,20}:[A-Za-z0-9_-]{30,80}/) != nil else { return nil }
        self.key = key
        self.fetch = fetch
    }

    struct Button: Equatable, Sendable { let label: String, code: String }

    /// Text with one part set as code, which also stops Telegram from making links of it.
    struct Text: Equatable, Sendable {
        var plain = ""
        /// In UTF-16 units, as Telegram counts.
        var code: Range<Int>?

        var length: Int { plain.utf16.count }

        mutating func append(code text: String) {
            let start = length
            plain += text
            code = start..<length
        }
    }

    struct Chat: Decodable, Equatable, Sendable { let id: Int64, type: String }
    struct Person: Decodable, Equatable, Sendable { let id: Int64 }
    struct Replied: Decodable, Equatable, Sendable { let message_id: Int }
    struct Message: Decodable, Equatable, Sendable {
        let message_id: Int
        let from: Person?
        let chat: Chat
        let date: TimeInterval
        let text: String?
        let reply_to_message: Replied?
    }
    struct Press: Decodable, Equatable, Sendable {
        let id: String
        let from: Person
        let message: Where?
        let data: String?
        struct Where: Decodable, Equatable, Sendable { let message_id: Int, chat: Chat }
    }
    /// A part that can't be read is dropped, never the whole batch: the same batch would come back for ever.
    struct Update: Decodable, Equatable, Sendable {
        let id: Int
        var message: Message?
        var press: Press?

        enum CodingKeys: String, CodingKey { case update_id, message, callback_query }
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            id = try box.decode(Int.self, forKey: .update_id)
            message = try? box.decode(Message.self, forKey: .message)
            press = try? box.decode(Press.self, forKey: .callback_query)
        }
    }

    /// The bot's own name, which also proves the key.
    func name() async throws -> String {
        struct Me: Decodable { let username: String }
        let name = try await call("getMe", [:], as: Me.self).username
        guard name.wholeMatch(of: /[A-Za-z0-9_]{3,64}/) != nil else { throw Problem.refused }
        return name
    }

    func updates(after last: Int?, hold: Int) async throws -> [Update] {
        try await call("getUpdates", [
            // -1 asks for the newest alone, which drops everything sent before.
            "offset": last.map { $0 + 1 } ?? -1, "limit": 20, "timeout": hold, "allowed_updates": ["message", "callback_query"],
        ], as: [Update].self, timeout: TimeInterval(hold + 15))
    }

    @discardableResult
    func send(_ text: Text, buttons: [Button] = [], to chat: Int64) async throws -> Int {
        var body = Self.body(text, chat: chat)
        if !buttons.isEmpty { body["reply_markup"] = ["inline_keyboard": buttons.map { [["text": $0.label, "callback_data": $0.code]] }] }
        return try await call("sendMessage", body, as: Replied.self).message_id
    }

    /// Without buttons: an edit is only ever how a message says that it is settled.
    func edit(_ message: Int, to text: Text, in chat: Int64) async throws {
        var body = Self.body(text, chat: chat)
        body["message_id"] = message
        _ = try await call("editMessageText", body, as: Replied.self)
    }

    func answer(_ press: String, _ text: String) async throws {
        _ = try await call("answerCallbackQuery", ["callback_query_id": press, "text": String(text.prefix(190))], as: Bool.self)
    }

    private static func body(_ text: Text, chat: Int64) -> [String: Any] {
        var body: [String: Any] = ["chat_id": chat, "text": text.plain, "link_preview_options": ["is_disabled": true]]
        if let code = text.code, !code.isEmpty { body["entities"] = [["type": "pre", "offset": code.lowerBound, "length": code.count]] }
        return body
    }

    private struct Reply<Result: Decodable>: Decodable {
        struct Extra: Decodable { let retry_after: Int? }
        let ok: Bool
        let result: Result?
        let parameters: Extra?
    }

    private func call<Result: Decodable>(_ method: String, _ body: [String: Any], as: Result.Type, timeout: TimeInterval = 20) async throws -> Result {
        guard let url = URL(string: "https://\(Self.host)/bot\(key)/\(method)") else { throw Problem.badKey }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        NetworkReceipts.note(url)
        guard let (data, status) = try? await fetch(request) else {
            try Task.checkCancellation()
            throw Problem.offline
        }
        let reply = try? JSONDecoder().decode(Reply<Result>.self, from: data)
        switch status {
        case 200: break
        case 401, 404: throw Problem.badKey
        case 409: throw Problem.usedElsewhere
        case 429: throw Problem.slowDown(min(max(reply?.parameters?.retry_after ?? 5, 1), 300))
        case 500...: throw Problem.offline
        default: throw Problem.refused
        }
        guard let reply, reply.ok, let result = reply.result else { throw Problem.refused }
        return result
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        return URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    }()

    static let live: Fetch = { request in
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}
