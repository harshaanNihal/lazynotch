import XCTest
@testable import lazynotch

/// Every request goes to a stub: no test here reaches the network or the Keychain.
final class MacControlClientTests: XCTestCase {
    private final class Sent: @unchecked Sendable { var requests: [URLRequest] = [] }

    private func client(_ status: Int, _ body: String, sent: Sent = Sent()) -> MacControlClient {
        MacControlClient { request in
            sent.requests.append(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            return (Data(body.utf8), response)
        }
    }

    private func problem(_ client: MacControlClient) async -> MacControlProblem? {
        do {
            _ = try await client.ask(key: "test-key", system: "s", user: "u")
            return nil
        } catch {
            return error as? MacControlProblem
        }
    }

    func testOneRequestInTheDocumentedShape() async throws {
        let sent = Sent()
        let reply = try await client(200, #"{"content":[{"type":"thinking","thinking":""},{"type":"text","text":"{}"}],"stop_reason":"end_turn"}"#, sent: sent)
            .ask(key: "test-key", system: "rules", user: "request")

        XCTAssertEqual(reply, "{}")
        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(sent.requests.count, 1)
        XCTAssertEqual(request.url, MacControlClient.endpoint)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
        XCTAssertNotNil(request.value(forHTTPHeaderField: "anthropic-version"))
        XCTAssertEqual(request.timeoutInterval, MacControlClient.timeLimit)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, "claude-haiku-5-5")
        XCTAssertEqual(body["max_tokens"] as? Int, MacControlClient.maximumTokens)
        XCTAssertEqual((body["output_config"] as? [String: String])?["effort"], "low")
        XCTAssertNil(body["temperature"])
    }

    func testACutOffOrRefusedReplyIsNeverRead() async {
        let cut = await problem(client(200, #"{"content":[{"type":"text","text":"{\"do\":["}],"stop_reason":"max_tokens"}"#))
        let refused = await problem(client(200, #"{"content":[],"stop_reason":"refusal"}"#))
        XCTAssertEqual(cut, .notUnderstood)
        XCTAssertEqual(refused, .declined)
    }

    func testErrorsInPlainWords() async {
        func error(_ status: Int, _ type: String, _ message: String = "", code: String? = nil) async -> MacControlProblem? {
            let details = code.map { #","details":{"error_code":"\#($0)"}"# } ?? ""
            return await problem(client(status, #"{"type":"error","error":{"type":"\#(type)","message":"\#(message)"\#(details)}}"#))
        }
        let refused = await error(401, "authentication_error")
        let billing = await error(402, "billing_error")
        let balance = await error(400, "invalid_request_error", "Your credit balance is too low")
        let cap = await error(429, "rate_limit_error", code: "enforced_spend_limit_reached")
        let limited = await error(429, "rate_limit_error")
        let overloaded = await error(529, "overloaded_error")
        XCTAssertEqual(refused, .keyRefused)
        XCTAssertEqual([billing, balance, cap], [.noCredit, .noCredit, .noCredit])
        XCTAssertEqual([limited, overloaded], [.busy, .busy])

        let offline = await problem(MacControlClient { _ in throw URLError(.notConnectedToInternet) })
        let slow = await problem(MacControlClient { _ in throw URLError(.timedOut) })
        XCTAssertEqual(offline, .offline)
        XCTAssertEqual(slow, .busy)
    }
}
