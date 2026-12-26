import Foundation
import XCTest
@testable import lazynotch

actor EventRecorder {
    private var events: [AgentHookEnvelope] = []

    func record(_ event: AgentHookEnvelope) {
        events.append(event)
    }

    func snapshot() -> [AgentHookEnvelope] {
        events
    }
}

final class SocketServerTests: XCTestCase {
    private var activeServers: [(server: SocketServer, path: String)] = []
    private var activeClients: [UnixSocketClient] = []

    override func tearDown() async throws {
        activeClients.forEach { $0.closeConnection() }
        activeClients.removeAll()

        for entry in activeServers {
            entry.server.stop()
            _ = await waitUntil(timeout: 1) {
                !FileManager.default.fileExists(atPath: entry.path)
            }
            unlink(entry.path)
            try? FileManager.default.removeItem(atPath: (entry.path as NSString).deletingLastPathComponent)
        }
        activeServers.removeAll()

        try await super.tearDown()
    }

    func testSignalIsRefusedWhileAgentToolsAreOff() async throws {
        let path = uniqueSocketPath()
        let server = SocketServer(socketPath: path, clientReadTimeout: 0.5, agentToolsEnabled: { false })
        activeServers.append((server, path))
        server.start { _, _ in nil }
        let didStart = await waitUntil(timeout: 1) { FileManager.default.fileExists(atPath: path) }
        XCTAssertTrue(didStart)

        let title = "Refused signal \(UUID().uuidString.prefix(8))"
        let client = try connectClient(to: path)
        try client.send(JSONSerialization.data(withJSONObject: ["signal": ["title": title]]))
        client.shutdownWriting()
        let reply = try JSONSerialization.jsonObject(with: client.readUntilClose()) as? [String: Any]

        XCTAssertNotNil(reply?["error"] as? String)
        let delivered = await MainActor.run { SignalStore.shared.signals.contains { $0.title == title } }
        XCTAssertFalse(delivered)
    }

    func testServerCreatesAnOwnerOnlySocketDirectory() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        XCTAssertEqual(try permissions(atPath: (path as NSString).deletingLastPathComponent), Self.ownerOnlyDirectory)
    }

    func testServerTightensASocketDirectoryOthersCanWrite() async throws {
        let recorder = EventRecorder()
        let path = uniqueSocketPath()
        let directory = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(
            atPath: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o777]
        )
        XCTAssertEqual(try permissions(atPath: directory), 0o777)

        _ = try await makeServer(at: path, clientReadTimeout: 0.5, recorder: recorder)

        XCTAssertEqual(try permissions(atPath: directory), Self.ownerOnlyDirectory)
    }

    func testServerTightensASocketDirectoryOthersCanRead() async throws {
        let recorder = EventRecorder()
        let path = uniqueSocketPath()
        let directory = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(
            atPath: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o755]
        )

        _ = try await makeServer(at: path, clientReadTimeout: 0.5, recorder: recorder)

        XCTAssertEqual(try permissions(atPath: directory), Self.ownerOnlyDirectory)
    }

    func testSocketPathLivesInApplicationSupportWhenItFits() {
        XCTAssertEqual(
            SocketServer.resolvedSocketPath(home: "/Users/ruban"),
            "/Users/ruban/Library/Application Support/lazyNotch/lazynotch.sock"
        )
    }

    func testCaptureModeUsesItsOwnSocketNameOnlyInDebug() {
        let name = SocketServer.socketFileName(environment: ["NOTCHDECK_CAPTURE": "1"])
        #if DEBUG
        XCTAssertEqual(name, "capture.sock")
        #else
        XCTAssertEqual(name, "lazynotch.sock")
        #endif
        XCTAssertEqual(SocketServer.socketFileName(environment: [:]), "lazynotch.sock")
        XCTAssertEqual(
            SocketServer.resolvedSocketPath(home: "/Users/ruban", name: "capture.sock"),
            "/Users/ruban/Library/Application Support/lazyNotch/capture.sock"
        )
    }

    func testSocketPathFallsBackToAStablePathInTheHomeDirectoryForLongHomes() {
        let longHome = "/Users/" + String(repeating: "h", count: 60)

        XCTAssertEqual(SocketServer.resolvedSocketPath(home: longHome), longHome + "/.lazynotch/lazynotch.sock")
    }

    func testServerRefusesASocketPathTooLongForTheSocketAddress() async throws {
        let directory = "/tmp/lazynotch-tests-\(UUID().uuidString.prefix(8))"
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let path = directory + "/" + String(repeating: "x", count: 200) + ".sock"
        let server = SocketServer(socketPath: path, clientReadTimeout: 0.5)
        activeServers.append((server, path))

        server.start { _, _ in nil }
        let boundAnything = await waitUntil(timeout: 0.5) {
            !((try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []).isEmpty
        }

        XCTAssertFalse(boundAnything)
    }

    func testStalledClientIsDroppedAndLaterConnectionsStillDeliver() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        let stalledClient = try connectClient(to: path)
        let validClient = try connectClient(to: path)

        try validClient.send(makeEventPayload(sessionId: "second"))
        validClient.closeConnection()

        // Events apply in accept order, so "second" waits for the stalled client's read to time out.
        let delivered = await waitUntil(timeout: 3) {
            await recorder.snapshot().map(\.sessionId) == ["second"]
        }

        XCTAssertTrue(delivered)
        XCTAssertTrue(stalledClient.isOpen)
    }

    func testAcceptBacklogProcessesAllQueuedClients() async throws {
        let recorder = EventRecorder()
        let eventCount = 5
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        let clients = try (0..<eventCount).map { _ in
            try connectClient(to: path)
        }

        for (index, client) in clients.enumerated() {
            try client.send(makeEventPayload(sessionId: "queued-\(index)"))
            client.closeConnection()
        }

        let receivedAllEvents = await waitUntil(timeout: 1) {
            await recorder.snapshot().count == eventCount
        }

        XCTAssertTrue(receivedAllEvents, "All queued client events should be processed")
        let receivedSessionIds = Set(await recorder.snapshot().map(\.sessionId))
        let expectedSessionIds = Set((0..<eventCount).map { "queued-\($0)" })
        XCTAssertEqual(receivedSessionIds, expectedSessionIds)
    }

    func testSilentClientTimesOutAndServerStillAcceptsNextEvent() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.15, recorder: recorder)

        let silentClient = try connectClient(to: path)

        try await Task.sleep(nanoseconds: 300_000_000)
        let noEventsAfterTimeout = await recorder.snapshot().isEmpty
        XCTAssertTrue(noEventsAfterTimeout)

        let validClient = try connectClient(to: path)
        try validClient.send(makeEventPayload(sessionId: "after-timeout"))
        validClient.closeConnection()

        let validEventDelivered = await waitUntil(timeout: 0.5) {
            await recorder.snapshot().map(\.sessionId) == ["after-timeout"]
        }

        XCTAssertTrue(validEventDelivered, "Server should continue accepting clients after timing out a silent one")
        silentClient.closeConnection()
    }

    func testPartialPayloadCloseDoesNotBreakNextClient() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.2, recorder: recorder)

        let malformedClient = try connectClient(to: path)
        try malformedClient.send(Data("{\"session_id\":\"bad\"".utf8))
        malformedClient.closeConnection()

        try await Task.sleep(nanoseconds: 100_000_000)
        let noEventsAfterMalformedPayload = await recorder.snapshot().isEmpty
        XCTAssertTrue(noEventsAfterMalformedPayload)

        let validClient = try connectClient(to: path)
        try validClient.send(makeEventPayload(sessionId: "after-malformed"))
        validClient.closeConnection()

        let validEventDelivered = await waitUntil(timeout: 0.5) {
            await recorder.snapshot().map(\.sessionId) == ["after-malformed"]
        }

        XCTAssertTrue(validEventDelivered, "Malformed payload should not prevent the next client from being processed")
    }

    func testDuplicateServerStartPreservesExistingListener() async throws {
        let firstRecorder = EventRecorder()
        let secondRecorder = EventRecorder()
        let path = uniqueSocketPath()
        let (_, listeningPath) = try await makeServer(
            at: path,
            clientReadTimeout: 0.5,
            recorder: firstRecorder
        )

        let duplicateServer = SocketServer(socketPath: listeningPath, clientReadTimeout: 0.5)
        activeServers.append((duplicateServer, listeningPath))
        duplicateServer.start { event, _ in
            Task {
                await secondRecorder.record(event)
            }
            return nil
        }

        try await Task.sleep(nanoseconds: 100_000_000)

        let client = try connectClient(to: listeningPath)
        try client.send(makeEventPayload(sessionId: "still-connected"))
        client.closeConnection()

        let originalServerReceivedEvent = await waitUntil(timeout: 0.5) {
            await firstRecorder.snapshot().map(\.sessionId) == ["still-connected"]
        }
        let duplicateSnapshot = await secondRecorder.snapshot()

        XCTAssertTrue(originalServerReceivedEvent, "Existing listener should remain connected after duplicate startup")
        XCTAssertTrue(duplicateSnapshot.isEmpty, "Duplicate server should not steal the socket path")
    }

    func testStoppingADuplicateServerLeavesTheOriginalListenerReachable() async throws {
        let recorder = EventRecorder()
        let sessionId = "after-duplicate-stop"
        let (_, listeningPath) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)
        let duplicateServer = SocketServer(socketPath: listeningPath, clientReadTimeout: 0.5)
        duplicateServer.start { _, _ in nil }
        try await Task.sleep(nanoseconds: 100_000_000)

        duplicateServer.stop()
        try await Task.sleep(nanoseconds: 100_000_000)

        let client = try connectClient(to: listeningPath)
        try client.send(makeEventPayload(sessionId: sessionId))
        client.closeConnection()
        let originalServerReceivedEvent = await waitUntil(timeout: 0.5) {
            await recorder.snapshot().map(\.sessionId) == [sessionId]
        }
        XCTAssertTrue(originalServerReceivedEvent)
    }

    func testOnlyTheCopyThatOwnsTheSocketSaysItIsListening() async throws {
        let (server, listeningPath) = try await makeServer(clientReadTimeout: 0.5, recorder: EventRecorder())
        let duplicate = SocketServer(socketPath: listeningPath, clientReadTimeout: 0.5)
        activeServers.append((duplicate, listeningPath))
        duplicate.start { _, _ in nil }

        XCTAssertTrue(server.isListening)
        XCTAssertFalse(duplicate.isListening, "the socket file exists, but this copy hears nothing")
        server.stop()
        XCTAssertFalse(server.isListening)
    }

    func testAServerWhoseSocketFileIsGoneDoesNotSayItIsListening() async throws {
        let (server, listeningPath) = try await makeServer(clientReadTimeout: 0.5, recorder: EventRecorder())
        XCTAssertTrue(server.isListening)

        unlink(listeningPath)

        XCTAssertFalse(server.isListening, "no hook can reach a socket without its file")
    }

    func testStoppingTheListeningServerRemovesItsSocketFile() async throws {
        let (server, listeningPath) = try await makeServer(clientReadTimeout: 0.5, recorder: EventRecorder())

        server.stop()

        let socketFileRemoved = await waitUntil(timeout: 1) {
            !FileManager.default.fileExists(atPath: listeningPath)
        }
        XCTAssertTrue(socketFileRemoved)
    }

    func testDuplicateServerRetriesAndTakesOverAfterOriginalStops() async throws {
        let firstRecorder = EventRecorder()
        let secondRecorder = EventRecorder()
        let probeSessionId = "probe-\(UUID().uuidString)"
        let handoffSessionId = "handoff-\(UUID().uuidString)"
        let path = uniqueSocketPath()
        let (firstServer, listeningPath) = try await makeServer(
            at: path,
            clientReadTimeout: 0.5,
            recorder: firstRecorder
        )

        let duplicateServer = SocketServer(socketPath: listeningPath, clientReadTimeout: 0.5)
        activeServers.append((duplicateServer, listeningPath))
        duplicateServer.start { event, _ in
            Task {
                await secondRecorder.record(event)
            }
            return nil
        }

        firstServer.stop()

        let replacementAcceptedProbe = await waitUntil(timeout: 3) { [self] in
            guard let client = try? UnixSocketClient(path: listeningPath),
                  let payload = try? makeEventPayload(sessionId: probeSessionId) else {
                return false
            }
            defer { client.closeConnection() }

            do {
                try client.send(payload)
                return await secondRecorder.snapshot().contains { $0.sessionId == probeSessionId }
            } catch {
                return false
            }
        }

        XCTAssertTrue(replacementAcceptedProbe, "Duplicate server should take over after the original listener stops")

        let handoffClient = try UnixSocketClient(path: listeningPath)
        try handoffClient.send(makeEventPayload(sessionId: handoffSessionId))
        handoffClient.closeConnection()

        let replacementReceivedEvent = await waitUntil(timeout: 1) {
            await secondRecorder.snapshot().contains { $0.sessionId == handoffSessionId }
        }
        XCTAssertTrue(replacementReceivedEvent)
    }

    func testSocketUsesUserOnlyPermissions() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        XCTAssertEqual(try socketPermissions(at: path), 0o600)
    }

    func testPayloadWithTranscriptPathDecodesAndPreservesField() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)
        let transcriptPath = "/tmp/custom-transcript.jsonl"

        let client = try connectClient(to: path)
        try client.send(makeEventPayload(sessionId: "with-transcript", transcriptPath: transcriptPath))
        client.closeConnection()

        let delivered = await waitUntil(timeout: 0.5) {
            let events = await recorder.snapshot()
            return events.count == 1 && events.first?.transcriptPath == transcriptPath
        }

        XCTAssertTrue(delivered)
    }

    func testEventWithMistypedOptionalFieldsIsStillDelivered() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)
        let json = #"{"session_id":"odd","cwd":"/tmp","event":"Stop","status":"waiting_for_input","interactive":"yes","claude_process_id":"12","tool_input":"x","user_prompt":5}"#

        let client = try connectClient(to: path)
        try client.send(Data(json.utf8))
        client.closeConnection()

        let delivered = await waitUntil(timeout: 0.5) {
            await recorder.snapshot().contains { $0.sessionId == "odd" }
        }
        XCTAssertTrue(delivered)
    }

    func testPayloadWithoutProviderDefaultsToClaude() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        let client = try connectClient(to: path)
        try client.send(makeEventPayload(sessionId: "default-provider"))
        client.closeConnection()

        let delivered = await waitUntil(timeout: 0.5) {
            let events = await recorder.snapshot()
            return events.count == 1 && events.first?.provider == .claude
        }

        XCTAssertTrue(delivered)
    }

    func testPayloadWithCodexProviderDecodesAndPreservesProvider() async throws {
        let recorder = EventRecorder()
        let (_, path) = try await makeServer(clientReadTimeout: 0.5, recorder: recorder)

        let client = try connectClient(to: path)
        try client.send(makeEventPayload(sessionId: "codex-provider", provider: .codex))
        client.closeConnection()

        let delivered = await waitUntil(timeout: 0.5) {
            let events = await recorder.snapshot()
            return events.count == 1 && events.first?.provider == .codex
        }

        XCTAssertTrue(delivered)
    }

    func testAnswerToAClientThatAlreadyHungUpDoesNotStopTheServer() async throws {
        let response = Data("{\"ok\":true}".utf8)
        let hungUpClientCount = 50
        let answerDelay: TimeInterval = 0.05
        let recorder = EventRecorder()
        let path = uniqueSocketPath()
        let server = SocketServer(socketPath: path, clientReadTimeout: 0.5)
        activeServers.append((server, path))
        let answered = AnsweredCounter()
        server.start { event, _ in
            Task { await recorder.record(event) }
            // Answer after the client is gone, like a card answered after a headless hook moved on.
            Thread.sleep(forTimeInterval: answerDelay)
            answered.increment()
            return response
        }
        let didStart = await waitUntil(timeout: 1) { FileManager.default.fileExists(atPath: path) }
        XCTAssertTrue(didStart)

        for index in 0..<hungUpClientCount {
            let client = try connectClient(to: path)
            try client.send(makeEventPayload(sessionId: "hung-up-\(index)"))
            client.closeConnection()
            // One at a time, so a slow machine can't overflow the server's listen backlog.
            _ = await waitUntil(timeout: 1) { await recorder.snapshot().count == index + 1 }
        }
        // The answers are written right after the handler returns; let all of them land before probing.
        let allAnswered = await waitUntil(timeout: 3) { answered.count == hungUpClientCount }
        XCTAssertTrue(allAnswered, "precondition: every hung-up client got an answer")
        try await Task.sleep(for: .milliseconds(200))
        let survivor = try connectClient(to: path)
        try survivor.send(makeEventPayload(sessionId: "after-hang-ups"))
        survivor.closeConnection()
        let delivered = await waitUntil(timeout: 3) {
            await recorder.snapshot().contains { $0.sessionId == "after-hang-ups" }
        }

        XCTAssertTrue(delivered)
    }

    func testServerWritesHandlerResponseToHalfClosedClient() async throws {
        let response = Data("{\"ok\":true}".utf8)
        let path = uniqueSocketPath()
        let server = SocketServer(socketPath: path, clientReadTimeout: 0.5)
        activeServers.append((server, path))

        server.start { _, _ in response }

        let didStart = await waitUntil(timeout: 1) {
            FileManager.default.fileExists(atPath: path)
        }
        XCTAssertTrue(didStart)

        let client = try connectClient(to: path)
        try client.send(makeEventPayload(sessionId: "response-test"))
        client.shutdownWriting()

        let received = try client.readUntilClose()

        XCTAssertEqual(received, response)
    }

    fileprivate func registerForCleanup(_ server: SocketServer, _ path: String) {
        activeServers.append((server, path))
    }

    private func makeServer(
        at path: String? = nil,
        clientReadTimeout: TimeInterval,
        recorder: EventRecorder
    ) async throws -> (SocketServer, String) {
        let path = path ?? uniqueSocketPath()
        let server = SocketServer(socketPath: path, clientReadTimeout: clientReadTimeout)
        activeServers.append((server, path))

        server.start { event, _ in
            Task {
                await recorder.record(event)
            }
            return nil
        }

        let didStart = await waitUntil(timeout: 1) {
            FileManager.default.fileExists(atPath: path)
        }
        XCTAssertTrue(didStart, "Socket server did not start listening at \(path)")

        return (server, path)
    }

    private func connectClient(to path: String) throws -> UnixSocketClient {
        let client = try UnixSocketClient(path: path)
        activeClients.append(client)
        return client
    }

    private static let ownerOnlyDirectory = 0o700

    private func uniqueSocketPath() -> String {
        "/tmp/lazynotch-tests-\(UUID().uuidString.prefix(8))/lazynotch.sock"
    }

    private func permissions(atPath path: String) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: path)
        return try XCTUnwrap(attributes[.posixPermissions] as? NSNumber).intValue
    }

    private func makeEventPayload(
        sessionId: String,
        provider: AgentProvider? = nil,
        transcriptPath: String? = nil
    ) throws -> Data {
        var payload: [String: Any] = [
            "session_id": sessionId,
            "cwd": "/tmp",
            "event": "SessionStart",
            "status": "waiting_for_input",
        ]
        if let provider {
            payload["provider"] = provider.rawValue
        }
        if let transcriptPath {
            payload["transcript_path"] = transcriptPath
        }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func socketPermissions(at path: String) throws -> Int {
        var fileStatus = stat()
        let result = lstat(path, &fileStatus)
        guard result == 0 else {
            throw NSError(
                domain: NSPOSIXErrorDomain,
                code: Int(errno),
                userInfo: [NSLocalizedDescriptionKey: "Failed to inspect socket permissions at \(path)"]
            )
        }
        return Int(fileStatus.st_mode & 0o777)
    }

    private func waitUntil(
        timeout: TimeInterval,
        pollIntervalNanoseconds: UInt64 = 10_000_000,
        condition: @escaping () async -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            if await condition() {
                return true
            }

            try? await Task.sleep(nanoseconds: pollIntervalNanoseconds)
        }

        return await condition()
    }
}

private final class UnixSocketClient {
    private(set) var fileDescriptor: Int32

    var isOpen: Bool {
        fileDescriptor >= 0
    }

    init(path: String) throws {
        fileDescriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fileDescriptor >= 0 else {
            throw posixError(code: errno, message: "Failed to create client socket")
        }

        var noSigPipe: Int32 = 1
        let signalPipeResult = setsockopt(
            fileDescriptor,
            SOL_SOCKET,
            SO_NOSIGPIPE,
            &noSigPipe,
            socklen_t(MemoryLayout<Int32>.size)
        )
        guard signalPipeResult == 0 else {
            let socketOptionError = errno
            closeConnection()
            throw posixError(code: socketOptionError, message: "Failed to disable SIGPIPE")
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        path.withCString { ptr in
            withUnsafeMutablePointer(to: &addr.sun_path) { pathPtr in
                let pathBufferPtr = UnsafeMutableRawPointer(pathPtr)
                    .assumingMemoryBound(to: CChar.self)
                strcpy(pathBufferPtr, ptr)
            }
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                connect(fileDescriptor, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard connectResult == 0 else {
            let connectError = errno
            closeConnection()
            throw posixError(code: connectError, message: "Failed to connect to \(path)")
        }
    }

    deinit {
        closeConnection()
    }

    func send(_ data: Data) throws {
        var totalBytesWritten = 0

        try data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.bindMemory(to: UInt8.self).baseAddress else {
                return
            }

            while totalBytesWritten < data.count {
                let bytesWritten = write(fileDescriptor, baseAddress.advanced(by: totalBytesWritten), data.count - totalBytesWritten)
                if bytesWritten > 0 {
                    totalBytesWritten += bytesWritten
                    continue
                }

                if bytesWritten < 0 && errno == EINTR {
                    continue
                }

                throw posixError(code: errno, message: "Failed to send test payload")
            }
        }
    }

    func shutdownWriting() {
        guard fileDescriptor >= 0 else { return }
        shutdown(fileDescriptor, SHUT_WR)
    }

    func readUntilClose() throws -> Data {
        var allData = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)

        while true {
            let bytesRead = read(fileDescriptor, &buffer, buffer.count)
            if bytesRead > 0 {
                allData.append(contentsOf: buffer[0..<bytesRead])
                continue
            }

            if bytesRead == 0 {
                return allData
            }

            if errno == EINTR {
                continue
            }

            throw posixError(code: errno, message: "Failed to read test response")
        }
    }

    func closeConnection() {
        guard fileDescriptor >= 0 else { return }
        close(fileDescriptor)
        fileDescriptor = -1
    }

    private func posixError(code: Int32, message: String) -> NSError {
        NSError(domain: NSPOSIXErrorDomain, code: Int(code), userInfo: [
            NSLocalizedDescriptionKey: "\(message) (\(code))",
        ])
    }
}

private nonisolated final class AnsweredCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    var count: Int { lock.withLock { value } }

    func increment() {
        lock.withLock { value += 1 }
    }
}

// MARK: - Ordering, retry and read limits

private final class OrderedEvents: @unchecked Sendable {
    private let lock = NSLock()
    private var ids: [String] = []

    func append(_ id: String) {
        lock.lock()
        ids.append(id)
        lock.unlock()
    }

    var sessionIds: [String] {
        lock.lock()
        defer { lock.unlock() }
        return ids
    }
}

extension SocketServerTests {
    private func startServer(
        maxPayloadBytes: Int = SocketServer.defaultMaxPayloadBytes,
        totalReadDeadline: TimeInterval = SocketServer.defaultTotalReadDeadline,
        handler: @escaping AgentHookEnvelopeHandler
    ) async throws -> String {
        let path = "/tmp/lazynotch-tests-\(UUID().uuidString.prefix(8))/lazynotch.sock"
        let server = SocketServer(
            socketPath: path,
            clientReadTimeout: 1.0,
            maxPayloadBytes: maxPayloadBytes,
            totalReadDeadline: totalReadDeadline
        )
        registerForCleanup(server, path)
        server.start(onEvent: handler)
        let didStart = await waitUntil(timeout: 1) { FileManager.default.fileExists(atPath: path) }
        XCTAssertTrue(didStart)
        return path
    }

    func testEventsApplyInAcceptOrderWhenTheFirstClientReadsSlower() async throws {
        let events = OrderedEvents()
        let path = try await startServer { envelope, _ in
            events.append(envelope.sessionId)
            return nil
        }

        let slow = try connectClient(to: path)
        let fast = try connectClient(to: path)
        try fast.send(makeEventPayload(sessionId: "PostToolUse-late"))
        fast.closeConnection()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(events.sessionIds, [], "a later connection must wait for the earlier one")

        try slow.send(makeEventPayload(sessionId: "Stop-early"))
        slow.closeConnection()

        let both = await waitUntil(timeout: 2) { events.sessionIds.count == 2 }
        XCTAssertTrue(both)
        XCTAssertEqual(events.sessionIds, ["Stop-early", "PostToolUse-late"])
    }

    func testBlockingRequestDoesNotStallLaterEvents() async throws {
        let events = OrderedEvents()
        let unblock = DispatchSemaphore(value: 0)
        let path = try await startServer { envelope, releaseTurn in
            events.append(envelope.sessionId)
            guard envelope.sessionId == "permission" else { return nil }
            releaseTurn()
            _ = unblock.wait(timeout: .now() + 10)
            return nil
        }
        defer { unblock.signal() }

        let blocker = try connectClient(to: path)
        try blocker.send(makeEventPayload(sessionId: "permission"))
        blocker.shutdownWriting()
        let later = try connectClient(to: path)
        try later.send(makeEventPayload(sessionId: "after"))
        later.closeConnection()

        let delivered = await waitUntil(timeout: 2) { events.sessionIds == ["permission", "after"] }
        XCTAssertTrue(delivered, "events behind a blocked permission wait must still be delivered")
    }

    func testUnparseableConnectionReleasesItsTurn() async throws {
        let events = OrderedEvents()
        let path = try await startServer { envelope, _ in
            events.append(envelope.sessionId)
            return nil
        }

        let junk = try connectClient(to: path)
        let good = try connectClient(to: path)
        try junk.send(Data("not json".utf8))
        junk.closeConnection()
        try good.send(makeEventPayload(sessionId: "after-junk"))
        good.closeConnection()

        let delivered = await waitUntil(timeout: 1) { events.sessionIds == ["after-junk"] }
        XCTAssertTrue(delivered)
    }

    func testRetryPolicyBacksOffAndCaps() {
        let policy = SocketStartRetryPolicy.standard
        XCTAssertEqual(policy.delay(afterAttempt: 0), 0.25)
        XCTAssertEqual(policy.delay(afterAttempt: 1), 0.5)
        XCTAssertEqual(policy.delay(afterAttempt: 3), 2)
        XCTAssertEqual(policy.delay(afterAttempt: 7), 30)
        XCTAssertEqual(policy.delay(afterAttempt: 500), 30)
    }

    func testListenerKeepsRetryingPastTheOldAttemptLimitUntilItBinds() async throws {
        let recorder = EventRecorder()
        let (original, path) = try await makeServer(clientReadTimeout: 0.5, recorder: EventRecorder())
        let duplicate = SocketServer(
            socketPath: path,
            clientReadTimeout: 0.5,
            retryPolicy: SocketStartRetryPolicy(initialDelay: 0.01, maxDelay: 0.02)
        )
        registerForCleanup(duplicate, path)
        duplicate.start { event, _ in
            Task { await recorder.record(event) }
            return nil
        }

        // Far more than the 8 attempts the listener used to allow.
        try await Task.sleep(for: .milliseconds(600))
        original.stop()

        let tookOver = await waitUntil(timeout: 3) { [self] in
            guard let client = try? UnixSocketClient(path: path),
                  let payload = try? makeEventPayload(sessionId: "late-takeover") else { return false }
            defer { client.closeConnection() }
            try? client.send(payload)
            return await recorder.snapshot().contains { $0.sessionId == "late-takeover" }
        }
        XCTAssertTrue(tookOver)
    }

    func testOversizedPayloadIsDroppedAndLaterEventsStillDeliver() async throws {
        let events = OrderedEvents()
        let path = try await startServer(maxPayloadBytes: 4096) { envelope, _ in
            events.append(envelope.sessionId)
            return nil
        }

        let huge = try connectClient(to: path)
        let object: [String: Any] = [
            "session_id": "huge", "cwd": "/tmp", "event": "SessionStart",
            "status": "waiting_for_input", "pad": String(repeating: "x", count: 64 * 1024),
        ]
        try? huge.send(JSONSerialization.data(withJSONObject: object))
        huge.closeConnection()

        let small = try connectClient(to: path)
        try small.send(makeEventPayload(sessionId: "small"))
        small.closeConnection()

        let delivered = await waitUntil(timeout: 2) { events.sessionIds.contains("small") }
        XCTAssertTrue(delivered)
        XCTAssertEqual(events.sessionIds, ["small"])
    }

    func testTricklingClientIsDroppedAtTheTotalDeadline() async throws {
        let events = OrderedEvents()
        let path = try await startServer(totalReadDeadline: 0.3) { envelope, _ in
            events.append(envelope.sessionId)
            return nil
        }

        let payload = try makeEventPayload(sessionId: "trickle")
        let client = try connectClient(to: path)
        // Each byte arrives well inside the 1s idle timeout, so only a total deadline can stop this.
        for byte in payload.prefix(payload.count - 1) {
            try? client.send(Data([byte]))
            try await Task.sleep(for: .milliseconds(20))
            if (try? client.send(Data())) == nil { break }
        }
        try? client.send(payload.suffix(1))
        client.closeConnection()

        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(events.sessionIds, [])
    }
}
