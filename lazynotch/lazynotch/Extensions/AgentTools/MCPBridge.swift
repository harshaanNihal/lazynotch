import Darwin
import Foundation

nonisolated enum MCPBridge {
    struct ToolCall {
        let tool: String
        let arguments: [String: Any]

        func socketPayload() -> Data? {
            let envelope: [String: Any] = [
                "mcp": [
                    "tool": tool,
                    "arguments": arguments,
                ]
            ]
            guard JSONSerialization.isValidJSONObject(envelope) else { return nil }
            return try? JSONSerialization.data(withJSONObject: envelope)
        }
    }

    private static let socketTimeout: TimeInterval = 5.0

    static func run() {
        while let line = readLine(strippingNewline: true) {
            if line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                continue
            }
            let requestData = Data(line.utf8)
            if let reply = response(for: requestData, forward: { forwardOverSocket($0) }) {
                var output = reply
                output.append(UInt8(ascii: "\n"))
                FileHandle.standardOutput.write(output)
            }
        }
    }

    static func response(for request: Data, forward: (ToolCall) -> Data?) -> Data? {
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: request)
        } catch {
            return jsonRPCError(code: -32700, message: "Parse error", id: NSNull())
        }

        guard let object = parsed as? [String: Any] else {
            return jsonRPCError(code: -32600, message: "Invalid Request", id: NSNull())
        }

        // JSON-RPC notifications have no "id" member and must receive no response.
        guard let requestID = object["id"] else {
            return nil
        }

        guard let method = object["method"] as? String else {
            return jsonRPCError(code: -32600, message: "Invalid Request", id: requestID)
        }

        switch method {
        case "initialize":
            let params = object["params"] as? [String: Any]
            let requestedVersion = params?["protocolVersion"] as? String
            let negotiatedVersion = requestedVersion.flatMap {
                MCPTools.supportedProtocolVersions.contains($0) ? $0 : nil
            } ?? MCPTools.defaultProtocolVersion
            let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            return jsonRPCResult([
                "protocolVersion": negotiatedVersion,
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": [
                    "name": "lazyNotch",
                    "version": appVersion,
                ],
            ], id: requestID)

        case "ping", "notifications/initialized":
            return jsonRPCResult([String: Any](), id: requestID)

        case "tools/list":
            return jsonRPCResult(["tools": MCPTools.definitions], id: requestID)

        case "tools/call":
            return handleToolsCall(params: object["params"], id: requestID, forward: forward)

        default:
            return jsonRPCError(code: -32601, message: "Method not found: \(method)", id: requestID)
        }
    }

    private static func handleToolsCall(
        params rawParams: Any?,
        id requestID: Any,
        forward: (ToolCall) -> Data?
    ) -> Data? {
        guard let params = rawParams as? [String: Any],
              let toolName = params["name"] as? String,
              MCPTools.knownToolNames.contains(toolName) else {
            return jsonRPCError(code: -32602, message: "Unknown tool", id: requestID)
        }

        let arguments: [String: Any]
        if let rawArgs = params["arguments"], !(rawArgs is NSNull) {
            guard let dict = rawArgs as? [String: Any] else {
                return jsonRPCError(code: -32602, message: "Invalid tool arguments", id: requestID)
            }
            arguments = dict
        } else {
            arguments = [:]
        }

        guard let replyData = forward(ToolCall(tool: toolName, arguments: arguments)),
              !replyData.isEmpty else {
            return toolResult(text: "lazyNotch isn't running, or didn't answer in time", isError: true, id: requestID)
        }

        if let replyObject = try? JSONSerialization.jsonObject(with: replyData) as? [String: Any],
           let errorText = replyObject["error"] as? String {
            return toolResult(text: errorText, isError: true, id: requestID)
        }

        let text = String(data: replyData, encoding: .utf8) ?? ""
        return toolResult(text: text, isError: false, id: requestID)
    }

    static func forwardOverSocket(
        _ call: ToolCall,
        socketPath: String = SocketServer.socketPath,
        timeout: TimeInterval = socketTimeout
    ) -> Data? {
        guard let payload = call.socketPayload() else { return nil }

        let maxPathLength = MemoryLayout.size(ofValue: sockaddr_un().sun_path) - 1
        guard socketPath.utf8.count <= maxPathLength else {
            logDiagnostic("Socket path too long: \(socketPath)")
            return nil
        }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            logDiagnostic("Failed to create socket: \(errno)")
            return nil
        }
        defer { close(fd) }

        var suppressSigPipe: Int32 = 1
        _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &suppressSigPipe, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        socketPath.withCString { ptr in
            withUnsafeMutablePointer(to: &addr.sun_path) { pathPtr in
                let buffer = UnsafeMutableRawPointer(pathPtr).assumingMemoryBound(to: CChar.self)
                strcpy(buffer, ptr)
            }
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                connect(fd, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connectResult == 0 else {
            logDiagnostic("Failed to connect to lazyNotch socket: \(errno)")
            return nil
        }

        guard writeAll(payload, to: fd) else {
            logDiagnostic("Failed to write MCP payload to socket: \(errno)")
            return nil
        }

        // Half-close write side so SocketServer's readClientPayload reaches EOF and can still write the reply.
        _ = shutdown(fd, SHUT_WR)

        return readToEOF(from: fd, timeout: timeout)
    }

    private static func writeAll(_ data: Data, to fd: Int32) -> Bool {
        data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.bindMemory(to: UInt8.self).baseAddress else { return true }
            var totalWritten = 0
            while totalWritten < data.count {
                let written = write(fd, base.advanced(by: totalWritten), data.count - totalWritten)
                if written > 0 {
                    totalWritten += written
                    continue
                }
                if written < 0, errno == EINTR {
                    continue
                }
                return false
            }
            return true
        }
    }

    private static func readToEOF(from fd: Int32, timeout: TimeInterval) -> Data? {
        let deadline = Date().addingTimeInterval(max(timeout, 0))
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)

        while true {
            let remainingMs = Int32(min(max(0, Int((deadline.timeIntervalSinceNow * 1000).rounded(.up))), Int(Int32.max)))
            var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let pollResult = poll(&descriptor, 1, remainingMs)

            if pollResult < 0 {
                if errno == EINTR { continue }
                return nil
            }
            if pollResult == 0 {
                logDiagnostic("Timed out waiting for lazyNotch MCP reply")
                return nil
            }
            if descriptor.revents & Int16(POLLNVAL | POLLERR) != 0 {
                return nil
            }

            let bytesRead = read(fd, &buffer, buffer.count)
            if bytesRead > 0 {
                result.append(contentsOf: buffer[0..<bytesRead])
                continue
            }
            if bytesRead == 0 {
                return result.isEmpty ? nil : result
            }
            if errno == EINTR {
                continue
            }
            return nil
        }
    }

    private static func toolResult(text: String, isError: Bool, id: Any) -> Data? {
        var result: [String: Any] = [
            "content": [
                [
                    "type": "text",
                    "text": text,
                ]
            ]
        ]
        if isError {
            result["isError"] = true
        }
        return jsonRPCResult(result, id: id)
    }

    private static func jsonRPCResult(_ result: [String: Any], id: Any) -> Data? {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "result": result,
        ]
        return try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }

    private static func jsonRPCError(code: Int, message: String, id: Any) -> Data? {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "error": [
                "code": code,
                "message": message,
            ],
        ]
        return try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }

    private static func logDiagnostic(_ message: String) {
        FileHandle.standardError.write(Data("[lazynotch --mcp] \(message)\n".utf8))
    }
}
