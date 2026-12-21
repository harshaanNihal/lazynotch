import Foundation
import XCTest
@testable import lazynotch

final class MCPBridgeTests: XCTestCase {
    private var servers: [(server: SocketServer, path: String)] = []

    override func tearDown() async throws {
        for entry in servers {
            entry.server.stop()
            let deadline = Date().addingTimeInterval(1)
            while FileManager.default.fileExists(atPath: entry.path), Date() < deadline {
                try? await Task.sleep(for: .milliseconds(20))
            }
            unlink(entry.path)
            try? FileManager.default.removeItem(atPath: (entry.path as NSString).deletingLastPathComponent)
        }
        servers.removeAll()
        try await super.tearDown()
    }

    func testInitializeNegotiatesSupportedVersionAndDoesNotTouchSocket() throws {
        var forwardCalled = false
        let request = Data(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26"}}"#.utf8)

        let replyData = try XCTUnwrap(MCPBridge.response(for: request) { _ in
            forwardCalled = true
            return nil
        })
        XCTAssertFalse(forwardCalled)

        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: replyData) as? [String: Any])
        XCTAssertEqual(json["jsonrpc"] as? String, "2.0")
        XCTAssertEqual(json["id"] as? Int, 1)

        let result = try XCTUnwrap(json["result"] as? [String: Any])
        XCTAssertEqual(result["protocolVersion"] as? String, "2025-03-26")

        let capabilities = try XCTUnwrap(result["capabilities"] as? [String: Any])
        XCTAssertNotNil(capabilities["tools"])

        let serverInfo = try XCTUnwrap(result["serverInfo"] as? [String: Any])
        XCTAssertEqual(serverInfo["name"] as? String, "lazyNotch")
        XCTAssertNotNil(serverInfo["version"] as? String)
    }

    func testInitializeFallsBackToDefaultVersionForUnsupportedClientVersion() throws {
        let request = Data(#"{"jsonrpc":"2.0","id":"init-1","method":"initialize","params":{"protocolVersion":"2099-01-01"}}"#.utf8)
        let replyData = try XCTUnwrap(MCPBridge.response(for: request) { _ in nil })
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: replyData) as? [String: Any])
        XCTAssertEqual(json["id"] as? String, "init-1")

        let result = try XCTUnwrap(json["result"] as? [String: Any])
        XCTAssertEqual(result["protocolVersion"] as? String, "2025-06-18")
    }

    func testNotificationsProduceNoReply() {
        var forwardCalled = false
        let initialized = Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)
        XCTAssertNil(MCPBridge.response(for: initialized) { _ in
            forwardCalled = true
            return nil
        })
        let unknownNotification = Data(#"{"jsonrpc":"2.0","method":"notifications/something_else"}"#.utf8)
        XCTAssertNil(MCPBridge.response(for: unknownNotification) { _ in
            forwardCalled = true
            return nil
        })
        XCTAssertFalse(forwardCalled)
    }

    func testPingReturnsEmptyObjectWithoutSocket() throws {
        var forwardCalled = false
        let request = Data(#"{"jsonrpc":"2.0","id":42,"method":"ping"}"#.utf8)
        let replyData = try XCTUnwrap(MCPBridge.response(for: request) { _ in
            forwardCalled = true
            return nil
        })
        XCTAssertFalse(forwardCalled)

        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: replyData) as? [String: Any])
        XCTAssertEqual(json["id"] as? Int, 42)
        let result = try XCTUnwrap(json["result"] as? [String: Any])
        XCTAssertTrue(result.isEmpty)
    }

    func testToolsListReturnsExactlyTheFourToolsWithSchemas() throws {
        var forwardCalled = false
        let request = Data(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.utf8)
        let replyData = try XCTUnwrap(MCPBridge.response(for: request) { _ in
            forwardCalled = true
            return nil
        })
        XCTAssertFalse(forwardCalled)

        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: replyData) as? [String: Any])
        let result = try XCTUnwrap(json["result"] as? [String: Any])
        let tools = try XCTUnwrap(result["tools"] as? [[String: Any]])
        XCTAssertEqual(tools.compactMap { $0["name"] as? String }, ["notify", "add_task", "today", "focus_status", "fleet_status"])

        for tool in tools {
            XCTAssertNotNil(tool["description"] as? String)
            let schema = try XCTUnwrap(tool["inputSchema"] as? [String: Any])
            XCTAssertEqual(schema["type"] as? String, "object")
            XCTAssertNotNil(schema["properties"] as? [String: Any])
        }

        let notifySchema = try XCTUnwrap(tools[0]["inputSchema"] as? [String: Any])
        XCTAssertEqual(notifySchema["required"] as? [String], ["title"])
        let notifyProperties = try XCTUnwrap(notifySchema["properties"] as? [String: Any])
        XCTAssertNotNil(notifyProperties["detail"], "the handler accepts detail, so the schema must advertise it")
        let addTaskSchema = try XCTUnwrap(tools[1]["inputSchema"] as? [String: Any])
        XCTAssertEqual(addTaskSchema["required"] as? [String], ["title"])
    }

    func testUnknownMethodAndUnparseableInputReturnExpectedJSONRPCErrors() throws {
        let unknownRequest = Data(#"{"jsonrpc":"2.0","id":"req-9","method":"resources/list"}"#.utf8)
        let unknownReply = try XCTUnwrap(MCPBridge.response(for: unknownRequest) { _ in nil })
        let unknownJSON = try XCTUnwrap(try JSONSerialization.jsonObject(with: unknownReply) as? [String: Any])
        XCTAssertEqual(unknownJSON["id"] as? String, "req-9")
        let unknownError = try XCTUnwrap(unknownJSON["error"] as? [String: Any])
        XCTAssertEqual(unknownError["code"] as? Int, -32601)

        let badJSON = Data("{not valid json".utf8)
        let parseReply = try XCTUnwrap(MCPBridge.response(for: badJSON) { _ in nil })
        let parseJSON = try XCTUnwrap(try JSONSerialization.jsonObject(with: parseReply) as? [String: Any])
        XCTAssertTrue(parseJSON["id"] is NSNull)
        let parseError = try XCTUnwrap(parseJSON["error"] as? [String: Any])
        XCTAssertEqual(parseError["code"] as? Int, -32700)
    }

    func testUnknownToolReturnsInvalidParamsErrorWithoutForwarding() throws {
        var forwardCalled = false
        let request = Data(#"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"delete_all"}}"#.utf8)
        let reply = try XCTUnwrap(MCPBridge.response(for: request) { _ in
            forwardCalled = true
            return nil
        })
        XCTAssertFalse(forwardCalled)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: reply) as? [String: Any])
        let error = try XCTUnwrap(json["error"] as? [String: Any])
        XCTAssertEqual(error["code"] as? Int, -32602)
    }

    func testToolsCallForwardsAndHandlesMissingAppAndAppErrors() throws {
        var capturedCall: MCPBridge.ToolCall?
        let callReq = Data(#"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"focus_status"}}"#.utf8)

        let okReply = try XCTUnwrap(MCPBridge.response(for: callReq) { call in
            capturedCall = call
            return Data(#"{"inFocus":true,"minutesLeft":12}"#.utf8)
        })
        XCTAssertEqual(capturedCall?.tool, "focus_status")
        XCTAssertTrue(capturedCall?.arguments.isEmpty == true)

        let okJSON = try XCTUnwrap(try JSONSerialization.jsonObject(with: okReply) as? [String: Any])
        let okResult = try XCTUnwrap(okJSON["result"] as? [String: Any])
        XCTAssertNil(okResult["isError"])
        let okContent = try XCTUnwrap(okResult["content"] as? [[String: Any]])
        XCTAssertEqual(okContent.first?["type"] as? String, "text")
        XCTAssertEqual(okContent.first?["text"] as? String, #"{"inFocus":true,"minutesLeft":12}"#)

        let notRunningReply = try XCTUnwrap(MCPBridge.response(for: callReq) { _ in nil })
        let notRunningJSON = try XCTUnwrap(try JSONSerialization.jsonObject(with: notRunningReply) as? [String: Any])
        let notRunningResult = try XCTUnwrap(notRunningJSON["result"] as? [String: Any])
        XCTAssertEqual(notRunningResult["isError"] as? Bool, true)
        let notRunningContent = try XCTUnwrap(notRunningResult["content"] as? [[String: Any]])
        XCTAssertEqual(notRunningContent.first?["text"] as? String, "lazyNotch isn't running, or didn't answer in time")

        let appErrorReply = try XCTUnwrap(MCPBridge.response(for: callReq) { _ in
            Data(#"{"error":"Agent tools are disabled"}"#.utf8)
        })
        let appErrorJSON = try XCTUnwrap(try JSONSerialization.jsonObject(with: appErrorReply) as? [String: Any])
        let appErrorResult = try XCTUnwrap(appErrorJSON["result"] as? [String: Any])
        XCTAssertEqual(appErrorResult["isError"] as? Bool, true)
        let appErrorContent = try XCTUnwrap(appErrorResult["content"] as? [[String: Any]])
        XCTAssertEqual(appErrorContent.first?["text"] as? String, "Agent tools are disabled")
    }

    func testForwardOverSocketRoundTripsThroughSocketServer() async throws {
        let dir = "/tmp/lazynotch-mcp-test-\(UUID().uuidString.prefix(8))"
        let socketPath = dir + "/test.sock"
        let server = SocketServer(socketPath: socketPath, clientReadTimeout: 1.0) { request in
            XCTAssertEqual(request.tool, "focus_status")
            return Data(#"{"inFocus":false,"minutesLeft":null}"#.utf8)
        }
        servers.append((server, socketPath))
        server.start { _, _ in nil }

        let deadline = Date().addingTimeInterval(2)
        while !FileManager.default.fileExists(atPath: socketPath), Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: socketPath))

        let call = MCPBridge.ToolCall(tool: "focus_status", arguments: [:])
        let reply = await Task.detached {
            MCPBridge.forwardOverSocket(call, socketPath: socketPath, timeout: 2.0)
        }.value

        let replyData = try XCTUnwrap(reply)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: replyData) as? [String: Any])
        XCTAssertEqual(json["inFocus"] as? Bool, false)
    }
}
