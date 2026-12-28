import Foundation
import os.log

nonisolated private let logger = Logger(subsystem: "com.lazynotch.app", category: "SocketServer")

/// Called in the order connections were accepted. `releaseTurn` lets the next event be delivered; call it as soon
/// as this event has been handed on, before any long wait for a response. It is also released when the handler returns.
typealias AgentHookEnvelopeHandler = @Sendable (AgentHookEnvelope, _ releaseTurn: @escaping @Sendable () -> Void) -> Data?
typealias MCPRequestDispatchHandler = @Sendable (MCPRequest) async -> Data

nonisolated protocol AgentHookEventSource: AnyObject, Sendable {
    nonisolated func start(onEvent: @escaping AgentHookEnvelopeHandler)
    nonisolated func stop()
}

// WHY: SocketServer owns its synchronization via serverQueue/clientQueue rather
// than the main actor, so it should not inherit the project's default UI
// isolation.
nonisolated final class SocketServer: AgentHookEventSource, @unchecked Sendable {
    /// The path installed hook scripts must use. Never the capture socket.
    static let installedSocketPath = resolvedSocketPath(home: FileManager.default.homeDirectoryForCurrentUser.path)
    /// The path this process listens on (and MCPBridge dials): `capture.sock` in DEBUG with NOTCHDECK_CAPTURE=1.
    static let socketPath = resolvedSocketPath(
        home: FileManager.default.homeDirectoryForCurrentUser.path,
        name: socketFileName(environment: ProcessInfo.processInfo.environment)
    )
    static let shared = SocketServer(socketPath: socketPath, clientReadTimeout: 0.5)
    private static let socketDirectoryPermissions: mode_t = 0o700
    private static let groupAndOtherPermissions: mode_t = 0o077
    private static let maxSocketPathLength = MemoryLayout.size(ofValue: sockaddr_un().sun_path) - 1

    static func resolvedSocketPath(home: String, name: String = "lazynotch.sock") -> String {
        let preferred = (home as NSString).appendingPathComponent("Library/Application Support/lazyNotch/\(name)")
        return fitsInSocketAddress(preferred)
            ? preferred
            : (home as NSString).appendingPathComponent(".lazynotch/\(name)")
    }

    /// DEBUG-ONLY capture mode (`NOTCHDECK_CAPTURE=1`, see scripts/shots.sh): a private socket, so the owner's
    /// running agents never reach the app being photographed. Release builds always use `lazynotch.sock`.
    static func socketFileName(environment: [String: String]) -> String {
        #if DEBUG
        if environment["NOTCHDECK_CAPTURE"] == "1" { return "capture.sock" }
        #endif
        return "lazynotch.sock"
    }

    private static func fitsInSocketAddress(_ path: String) -> Bool {
        path.utf8.count <= maxSocketPathLength
    }
    // Hooks send whole prompts; tool_input is already cut to short fields by the hook script. 8 MB is far above
    // any real prompt and still bounds what one client can make the app hold in memory.
    static let defaultMaxPayloadBytes = 8 * 1024 * 1024
    // Hooks write the whole payload at once; this bounds a client that trickles bytes to dodge the idle timeout.
    static let defaultTotalReadDeadline: TimeInterval = 3
    // Parallel tool calls can fire dozens of hooks at once; a full queue refuses them and the event is lost.
    private static let listenBacklog = SOMAXCONN

    private let socketPath: String
    private let clientReadTimeout: TimeInterval
    private let maxPayloadBytes: Int
    private let totalReadDeadline: TimeInterval
    private let retryPolicy: SocketStartRetryPolicy
    private let deliveryGate = ArrivalOrderGate()
    private var serverSocket: Int32 = -1
    private var ownsSocketPath = false
    private var acceptSource: DispatchSourceRead?
    private var eventHandler: AgentHookEnvelopeHandler?
    private let mcpHandler: MCPRequestDispatchHandler?
    private let agentToolsEnabled: @Sendable () -> Bool
    private var pendingStartRetry: DispatchWorkItem?
    private let serverQueue = DispatchQueue(label: "com.lazynotch.app.socket.server", qos: .userInitiated)
    private let clientQueue = DispatchQueue(label: "com.lazynotch.app.socket.client", qos: .userInitiated, attributes: .concurrent)

    init(
        socketPath: String = SocketServer.socketPath,
        clientReadTimeout: TimeInterval = 0.5,
        maxPayloadBytes: Int = SocketServer.defaultMaxPayloadBytes,
        totalReadDeadline: TimeInterval = SocketServer.defaultTotalReadDeadline,
        retryPolicy: SocketStartRetryPolicy = .standard,
        mcpHandler: MCPRequestDispatchHandler? = nil,
        agentToolsEnabled: @escaping @Sendable () -> Bool = { AppSettings.agentToolsEnabled() }
    ) {
        self.socketPath = socketPath
        self.clientReadTimeout = clientReadTimeout
        self.maxPayloadBytes = maxPayloadBytes
        self.totalReadDeadline = totalReadDeadline
        self.retryPolicy = retryPolicy
        self.mcpHandler = mcpHandler
        self.agentToolsEnabled = agentToolsEnabled
    }

    /// True only while this process is the one listening: a second copy sees the socket file but hears nothing.
    var isListening: Bool { serverQueue.sync { ownsSocketPath && FileManager.default.fileExists(atPath: socketPath) } }

    func start(onEvent: @escaping AgentHookEnvelopeHandler) {
        serverQueue.async { [weak self] in
            self?.startServer(onEvent: onEvent, attempt: 0)
        }
    }

    private func startServer(
        onEvent: @escaping AgentHookEnvelopeHandler,
        attempt: Int
    ) {
        guard serverSocket < 0 else { return }

        guard Self.fitsInSocketAddress(socketPath) else {
            logger.error("Socket path is \(self.socketPath.utf8.count) bytes, longer than a Unix socket address allows")
            return
        }

        guard prepareSocketDirectory() else { return }

        switch prepareSocketPathForBinding() {
        case .ready:
            // WHY: a previous retry may already be queued when the old listener
            // finally disappears; cancel it once we successfully own the path.
            pendingStartRetry?.cancel()
            pendingStartRetry = nil
            break
        case .alreadyActive:
            scheduleStartRetry(onEvent: onEvent, attempt: attempt, reason: "listener already active")
            return
        case .failed(let errorCode):
            logger.error("Failed to prepare socket path: \(errorCode)")
            scheduleStartRetry(onEvent: onEvent, attempt: attempt, reason: "socket path not ready")
            return
        }

        eventHandler = onEvent

        serverSocket = socket(AF_UNIX, SOCK_STREAM, 0)
        guard serverSocket >= 0 else {
            logger.error("Failed to create socket: \(errno)")
            serverSocket = -1
            scheduleStartRetry(onEvent: onEvent, attempt: attempt, reason: "socket creation failed")
            return
        }

        let flags = fcntl(serverSocket, F_GETFL)
        _ = fcntl(serverSocket, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        socketPath.withCString { ptr in
            withUnsafeMutablePointer(to: &addr.sun_path) { pathPtr in
                let pathBufferPtr = UnsafeMutableRawPointer(pathPtr)
                    .assumingMemoryBound(to: CChar.self)
                strcpy(pathBufferPtr, ptr)
            }
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                bind(serverSocket, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard bindResult == 0 else {
            logger.error("Failed to bind socket: \(errno)")
            close(serverSocket)
            serverSocket = -1
            scheduleStartRetry(onEvent: onEvent, attempt: attempt, reason: "bind failed")
            return
        }
        ownsSocketPath = true

        if chmod(socketPath, 0o600) != 0 {
            logger.warning("Failed to restrict socket permissions: \(errno)")
        }

        // Set on the listener so accepted sockets inherit it: setting it per client fails once a hook
        // has already hung up, and answering that hook would then kill the app with SIGPIPE.
        var suppressSigPipe: Int32 = 1
        let suppressResult = setsockopt(
            serverSocket,
            SOL_SOCKET,
            SO_NOSIGPIPE,
            &suppressSigPipe,
            socklen_t(MemoryLayout.size(ofValue: suppressSigPipe))
        )
        if suppressResult != 0 {
            logger.warning("Failed to suppress SIGPIPE on the server socket: \(errno)")
        }

        guard listen(serverSocket, Self.listenBacklog) == 0 else {
            logger.error("Failed to listen: \(errno)")
            close(serverSocket)
            serverSocket = -1
            if ownsSocketPath {
                ownsSocketPath = false
                unlink(socketPath)
            }
            scheduleStartRetry(onEvent: onEvent, attempt: attempt, reason: "listen failed")
            return
        }

        logger.info("Listening on \(self.socketPath, privacy: .public)")

        acceptSource = DispatchSource.makeReadSource(fileDescriptor: serverSocket, queue: serverQueue)
        acceptSource?.setEventHandler { [weak self] in
            self?.acceptConnections()
        }
        acceptSource?.setCancelHandler { [weak self] in
            if let fd = self?.serverSocket, fd >= 0 {
                close(fd)
                self?.serverSocket = -1
            }
        }
        acceptSource?.resume()
    }

    func stop() {
        serverQueue.async { [weak self] in
            self?.stopServer()
        }
    }

    private func prepareSocketDirectory() -> Bool {
        let directory = (socketPath as NSString).deletingLastPathComponent
        do {
            try FileManager.default.createDirectory(
                atPath: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: Self.socketDirectoryPermissions]
            )
        } catch {
            logger.error("Failed to create socket directory: \(error.localizedDescription)")
            return false
        }

        var info = stat()
        guard lstat(directory, &info) == 0 else {
            logger.error("Failed to inspect socket directory: \(errno)")
            return false
        }
        guard info.st_mode & S_IFMT == S_IFDIR, info.st_uid == getuid() else {
            logger.error("Refusing a socket directory that is not a directory owned by this user")
            return false
        }
        if info.st_mode & Self.groupAndOtherPermissions != 0, chmod(directory, Self.socketDirectoryPermissions) != 0 {
            logger.error("Failed to restrict socket directory permissions: \(errno)")
            return false
        }
        return true
    }

    private func prepareSocketPathForBinding() -> SocketPathPreparation {
        guard FileManager.default.fileExists(atPath: socketPath) else {
            return .ready
        }

        switch existingSocketState(at: socketPath) {
        case .activeListener:
            return .alreadyActive
        case .stale, .missing:
            let unlinkResult = unlink(socketPath)
            if unlinkResult == 0 || errno == ENOENT {
                return .ready
            }
            return .failed(errno)
        case .failed(let errorCode):
            return .failed(errorCode)
        }
    }

    private func existingSocketState(at path: String) -> ExistingSocketState {
        let probeSocket = socket(AF_UNIX, SOCK_STREAM, 0)
        guard probeSocket >= 0 else {
            return .failed(errno)
        }
        defer { close(probeSocket) }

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
                connect(probeSocket, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        if connectResult == 0 {
            return .activeListener
        }

        switch errno {
        case ENOENT:
            return .missing
        case ECONNREFUSED:
            return .stale
        default:
            return .failed(errno)
        }
    }

    private func stopServer() {
        pendingStartRetry?.cancel()
        pendingStartRetry = nil

        if let acceptSource {
            acceptSource.cancel()
            self.acceptSource = nil
        } else if serverSocket >= 0 {
            close(serverSocket)
            serverSocket = -1
        }

        // A copy that never bound must not delete the path another lazynotch is listening on.
        guard ownsSocketPath else { return }
        ownsSocketPath = false
        unlink(socketPath)
    }

    private func acceptConnections() {
        while true {
            let clientSocket = accept(serverSocket, nil, nil)
            guard clientSocket >= 0 else {
                let acceptError = errno

                if acceptError == EINTR {
                    continue
                }

                if acceptError == EAGAIN || acceptError == EWOULDBLOCK {
                    return
                }

                logger.error("Failed to accept connection: \(acceptError)")
                return
            }

            configureClientSocket(clientSocket)
            let eventHandler = self.eventHandler
            let turn = deliveryGate.issueTurn()
            clientQueue.async { [weak self] in
                guard let self else {
                    close(clientSocket)
                    return
                }

                self.handleClient(clientSocket, turn: turn, eventHandler: eventHandler)
            }
        }
    }

    private func configureClientSocket(_ clientSocket: Int32) {
        let clientFlags = fcntl(clientSocket, F_GETFL)
        if clientFlags >= 0, fcntl(clientSocket, F_SETFL, clientFlags & ~O_NONBLOCK) != 0 {
            logger.warning("Failed to clear O_NONBLOCK on client socket: \(errno)")
        }
    }

    private func handleClient(_ clientSocket: Int32, turn: Int, eventHandler: AgentHookEnvelopeHandler?) {
        let gate = deliveryGate
        // Every path gives the turn back, so a dropped or failed connection never stalls the ones behind it.
        defer {
            gate.release(turn)
            close(clientSocket)
        }

        guard let allData = readClientPayload(from: clientSocket), !allData.isEmpty else { return }

        if let signal = Signal.decode(allData) {
            gate.release(turn)
            // Same "Agent tools" switch as the MCP path: any local program can send a signal, so it is refused while off.
            guard agentToolsEnabled() else {
                writeResponse(MCPRequestHandler.errorData("Agent tools are disabled in lazyNotch Settings > Extensions"), to: clientSocket)
                return
            }
            Task { @MainActor in SignalStore.shared.receive(signal) }
            return
        }

        switch MCPRequest.classify(allData) {
        case .notMCP:
            break
        case .invalid:
            writeResponse(MCPRequestHandler.errorData("Invalid MCP request"), to: clientSocket)
            return
        case .valid(let mcpRequest):
            gate.release(turn)
            let semaphore = DispatchSemaphore(value: 0)
            let box = MCPResponseBox()
            let handler = self.mcpHandler
            Task { @MainActor in
                let response = if let handler {
                    await handler(mcpRequest)
                } else {
                    await MCPRequestHandler.shared.handle(mcpRequest)
                }
                box.set(response)
                semaphore.signal()
            }
            let waitResult = semaphore.wait(timeout: .now() + 5)
            let response = waitResult == .success
                ? (box.get() ?? MCPRequestHandler.errorData("No response from lazyNotch"))
                : MCPRequestHandler.errorData("Timed out waiting for lazyNotch")
            writeResponse(response, to: clientSocket)
            return
        }

        guard let event = try? JSONDecoder().decode(AgentHookEnvelope.self, from: allData) else {
            logger.warning("Failed to parse event")
            return
        }

        // Events apply in accept order even when this connection was read faster than an earlier one.
        gate.waitForTurn(turn)
        guard let response = eventHandler?(event, { gate.release(turn) }), !response.isEmpty else { return }
        writeResponse(response, to: clientSocket)
    }

    private func readClientPayload(from clientSocket: Int32) -> Data? {
        var allData = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        let deadline = Date().addingTimeInterval(totalReadDeadline)

        while true {
            let remaining = deadline.timeIntervalSinceNow
            guard remaining > 0 else {
                logger.warning("Dropped client connection that did not finish within \(self.totalReadDeadline)s")
                return nil
            }
            let timeoutMilliseconds = Self.timeoutMilliseconds(for: min(clientReadTimeout, remaining))
            switch waitForReadableClientSocket(clientSocket, timeoutMilliseconds: timeoutMilliseconds) {
            case .ready:
                break
            case .timedOut:
                logger.warning("Dropped idle client connection after read timeout")
                return nil
            case .failed(let errorCode):
                logger.warning("Failed waiting for client socket readability: \(errorCode)")
                return nil
            }

            let bytesRead = read(clientSocket, &buffer, buffer.count)

            if bytesRead > 0 {
                allData.append(contentsOf: buffer[0..<bytesRead])
                if allData.count > maxPayloadBytes {
                    logger.warning("Dropped client connection that exceeded \(self.maxPayloadBytes) bytes")
                    return nil
                }
                continue
            }

            if bytesRead == 0 {
                return allData
            }

            let readError = errno
            if readError == EINTR {
                continue
            }

            logger.warning("Failed to read client socket: \(readError)")
            return nil
        }
    }

    private func waitForReadableClientSocket(_ clientSocket: Int32, timeoutMilliseconds: Int32) -> SocketReadiness {
        var descriptor = pollfd(fd: clientSocket, events: Int16(POLLIN), revents: 0)

        while true {
            let pollResult = poll(&descriptor, 1, timeoutMilliseconds)

            if pollResult > 0 {
                if descriptor.revents & Int16(POLLNVAL) != 0 {
                    return .failed(EBADF)
                }

                if descriptor.revents & Int16(POLLERR) != 0 {
                    return .failed(EIO)
                }

                return .ready
            }

            if pollResult == 0 {
                return .timedOut
            }

            let pollError = errno
            if pollError == EINTR {
                continue
            }

            return .failed(pollError)
        }
    }

    private static func timeoutMilliseconds(for timeout: TimeInterval) -> Int32 {
        let clampedTimeout = max(timeout, 0)
        let milliseconds = Int((clampedTimeout * 1000).rounded(.up))
        return Int32(min(milliseconds, Int(Int32.max)))
    }

    private func writeResponse(_ response: Data, to clientSocket: Int32) {
        response.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.bindMemory(to: UInt8.self).baseAddress else {
                return
            }

            var totalBytesWritten = 0
            while totalBytesWritten < response.count {
                let bytesWritten = write(
                    clientSocket,
                    baseAddress.advanced(by: totalBytesWritten),
                    response.count - totalBytesWritten
                )

                if bytesWritten > 0 {
                    totalBytesWritten += bytesWritten
                    continue
                }

                if bytesWritten < 0, errno == EINTR {
                    continue
                }

                logger.warning("Failed to write client response: \(errno)")
                return
            }
        }
    }

    // Keeps trying until it binds: a hook-less app is worse than a few quiet retries, and the backoff is capped.
    private func scheduleStartRetry(
        onEvent: @escaping AgentHookEnvelopeHandler,
        attempt: Int,
        reason: String
    ) {
        let delay = retryPolicy.delay(afterAttempt: attempt)
        logger.warning(
            "Socket listener not started at \(self.socketPath, privacy: .public) (\(reason, privacy: .public)); retrying in \(delay)s (attempt \(attempt + 1))"
        )

        pendingStartRetry?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.startServer(onEvent: onEvent, attempt: attempt + 1)
        }
        pendingStartRetry = workItem
        serverQueue.asyncAfter(deadline: .now() + delay, execute: workItem)
    }
}

/// Exponential backoff for rebinding the listener, capped so a long-held socket is retried at a steady, cheap rate.
nonisolated struct SocketStartRetryPolicy: Sendable {
    let initialDelay: TimeInterval
    let maxDelay: TimeInterval

    static let standard = SocketStartRetryPolicy(initialDelay: 0.25, maxDelay: 30)

    func delay(afterAttempt attempt: Int) -> TimeInterval {
        let exponent = Double(min(max(attempt, 0), 30))
        return min(initialDelay * pow(2, exponent), maxDelay)
    }
}

/// Hands out turns in accept order. A turn is released when its event is delivered or dropped, so a connection that
/// then blocks (a permission wait) or never delivers does not hold back later ones.
nonisolated final class ArrivalOrderGate: @unchecked Sendable {
    private let condition = NSCondition()
    private var nextToIssue = 0
    private var nextToServe = 0
    private var released = Set<Int>()

    func issueTurn() -> Int {
        condition.lock()
        defer { condition.unlock() }
        defer { nextToIssue += 1 }
        return nextToIssue
    }

    func waitForTurn(_ turn: Int) {
        condition.lock()
        while nextToServe < turn { condition.wait() }
        condition.unlock()
    }

    func release(_ turn: Int) {
        condition.lock()
        defer { condition.unlock() }
        guard turn >= nextToServe else { return }
        released.insert(turn)
        while released.remove(nextToServe) != nil { nextToServe += 1 }
        condition.broadcast()
    }
}

private enum SocketReadiness {
    case ready
    case timedOut
    case failed(Int32)
}

private enum SocketPathPreparation {
    case ready
    case alreadyActive
    case failed(Int32)
}

private enum ExistingSocketState {
    case activeListener
    case stale
    case missing
    case failed(Int32)
}

nonisolated private final class MCPResponseBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Data?

    func set(_ data: Data) {
        lock.lock()
        storage = data
        lock.unlock()
    }

    func get() -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}
