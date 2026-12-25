import Foundation

/// The one model call of a job: the Messages API over an ephemeral session with the user's own key. Nothing here
/// is logged, not the key, the request, the list or the reply.
nonisolated struct MacControlClient: Sendable {
    static let model = "claude-haiku-5-5"
    /// Haiku thinks before it answers and that counts too, so this leaves room for ten steps.
    static let maximumTokens = 2048
    static let timeLimit: TimeInterval = 20
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    var send: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    static let live = MacControlClient { request in
        try await URLSession(configuration: .ephemeral).data(for: request)
    }

    func ask(key: String, system: String, user: String) async throws -> String {
        var request = URLRequest(url: Self.endpoint, timeoutInterval: Self.timeLimit)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": Self.model,
            "max_tokens": Self.maximumTokens,
            "output_config": ["effort": "low"],
            "system": system,
            "messages": [["role": "user", "content": user]],
        ])

        let data: Data
        let response: URLResponse
        NetworkReceipts.note(request.url)
        do {
            (data, response) = try await send(request)
        } catch let error as URLError {
            let offline: [URLError.Code] = [
                .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
                .dnsLookupFailed, .dataNotAllowed,
            ]
            throw offline.contains(error.code) ? MacControlProblem.offline : MacControlProblem.busy
        }
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard let status = (response as? HTTPURLResponse)?.statusCode, status == 200 else {
            throw Self.problem((response as? HTTPURLResponse)?.statusCode ?? 0, object?["error"] as? [String: Any])
        }
        switch object?["stop_reason"] as? String {
        case "end_turn", "stop_sequence": break
        case "refusal": throw MacControlProblem.declined
        // Cut off: half a reply is never read.
        default: throw MacControlProblem.notUnderstood
        }
        // By type, not position: thinking comes first.
        let text = (object?["content"] as? [[String: Any]] ?? [])
            .filter { $0["type"] as? String == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
        guard !text.isEmpty else { throw MacControlProblem.notUnderstood }
        return text
    }

    static func problem(_ status: Int, _ error: [String: Any]?) -> MacControlProblem {
        let type = error?["type"] as? String
        let code = (error?["details"] as? [String: Any])?["error_code"] as? String
        let message = error?["message"] as? String ?? ""
        if status == 402 || type == "billing_error" || code == "enforced_spend_limit_reached"
            || message.localizedCaseInsensitiveContains("credit balance") {
            return .noCredit
        }
        if status == 401 || status == 403 { return .keyRefused }
        return .busy
    }
}
