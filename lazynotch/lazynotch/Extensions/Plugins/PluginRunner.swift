import Darwin
import Foundation

/// Runs a plugin once in its own locked process and reads what it wants shown. The process is gone afterwards,
/// so a plugin costs nothing between runs, and one that crashes or never ends takes nothing with it.
nonisolated enum PluginRunner {
    struct Event: Sendable {
        /// open, timer, press or enter.
        var kind: String
        var id = ""
        var value = ""
    }

    struct Limits: Sendable {
        var seconds = 20.0
        var processorSeconds = 3.0
        var bytes: UInt64 = 200 * 1024 * 1024
        var pages = 8
        var pageBytes = 1024 * 1024
    }

    typealias Fetch = @Sendable (URL, Set<String>, Int) async throws -> String

    static func run(code: String, needs: PluginFile.Needs, event: Event, state: String, now: Date = Date(), limits: Limits = Limits(),
                    fetch: @escaping Fetch = PluginRunner.fetch) async throws -> PluginAnswer {
        try await withCheckedThrowingContinuation { done in
            // Its own thread: it waits on pipes, which must not hold up Swift's shared ones.
            Thread.detachNewThread {
                done.resume(with: Result { try talk(code: code, needs: needs, event: event, state: state, now: now, limits: limits, fetch: fetch) })
            }
        }
    }

    private static func talk(code: String, needs: PluginFile.Needs, event: Event, state: String, now: Date, limits: Limits, fetch: @escaping Fetch) throws -> PluginAnswer {
        guard let program = Bundle.main.executableURL?.resolvingSymlinksInPath() else { throw ThemeProblem("The app's program wasn't found.") }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
        process.arguments = ["-D", "PROGRAM=\(program.path)", "-D", "APP=\(Bundle.main.bundleURL.resolvingSymlinksInPath().path)", "-p", PluginHost.sandbox, program.path, PluginHost.argument]
        process.environment = [:]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        // A write to a plugin that just died must fail, not end the app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()

        let watch = Watch(process: process, limits: limits)
        watch.start()
        defer {
            watch.stop()
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
        }

        func send(_ message: [String: Any]) throws {
            try input.fileHandleForWriting.write(contentsOf: JSONSerialization.data(withJSONObject: message) + Data("\n".utf8))
        }
        let memory = (try? JSONSerialization.jsonObject(with: Data(state.utf8))) ?? [String: Any]()
        try? send(["code": code, "event": [
            "kind": event.kind, "id": event.id, "value": event.value, "state": memory, "now": now.timeIntervalSince1970 * 1000,
            "locale": Locale.current.identifier(.bcp47), "metric": Locale.current.measurementSystem == .metric,
        ]])

        var buffer = Data(), pages = 0
        while true {
            while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let line = Data(buffer[buffer.startIndex..<end])
                buffer.removeSubrange(buffer.startIndex...end)
                guard let message = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { throw ThemeProblem("It gave back something lazyNotch can't read.") }
                if let answer = message["done"] {
                    var result = try PluginAnswer(json: JSONSerialization.data(withJSONObject: answer))
                    if !needs.reminders { result.say = nil }
                    return result
                }
                if let reason = message["failed"] as? String { throw ThemeProblem(reason) }
                guard let address = message["get"] as? String else { continue }
                pages += 1
                let limit = limits.pageBytes, allowed = needs.sites, isTooMany = pages > limits.pages
                let answer = wait { () async -> [String: String] in
                    do {
                        guard !isTooMany else { throw ThemeProblem("It asked for too many pages.") }
                        guard let url = URL(string: address), isAllowed(url, sites: allowed) else { throw ThemeProblem("This plugin wasn't added with that site.") }
                        return ["text": try await fetch(url, allowed, limit)]
                    } catch { return ["error": error.localizedDescription] }
                }
                try? send(answer)
            }
            let more = output.fileHandleForReading.availableData
            if more.isEmpty { throw ThemeProblem(watch.reason ?? "It stopped without an answer.") }
            buffer.append(more)
            guard buffer.count <= 2 * 1024 * 1024 else { throw ThemeProblem("It gave back too much.") }
        }
    }

    private static func wait<T: Sendable>(_ work: @escaping @Sendable () async -> T) -> T {
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var result: T?
        Task.detached { result = await work(); done.signal() }
        done.wait()
        return result!
    }

    static func isAllowed(_ url: URL, sites: Set<String>) -> Bool {
        url.scheme?.lowercased() == "https" && url.user == nil && url.password == nil && (url.port ?? 443) == 443
            && url.host.map { sites.contains($0.lowercased()) } == true
    }

    private final class Redirects: NSObject, URLSessionTaskDelegate {
        let sites: Set<String>
        init(sites: Set<String>) { self.sites = sites }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            guard let url = request.url, PluginRunner.isAllowed(url, sites: sites) else { return completionHandler(nil) }
            NetworkReceipts.note(url)
            completionHandler(request)
        }
    }

    /// No cookies, no cache, and a redirect only to a site the plugin may read.
    static func fetch(_ url: URL, sites: Set<String>, limit: Int) async throws -> String {
        NetworkReceipts.note(url)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 10
        configuration.httpCookieStorage = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url, delegate: Redirects(sites: sites))
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw ThemeProblem("\(url.host ?? "") answered with an error.") }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            guard data.count <= limit else { throw ThemeProblem("\(url.host ?? "") sent too much.") }
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Ends a run that takes too long, too much processor time or too much memory.
    private final class Watch: @unchecked Sendable {
        private let process: Process, limits: Limits, timer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        private let started = Date(), lock = NSLock()
        private var why: String?
        private var isStopped = false
        var reason: String? { lock.withLock { why } }

        init(process: Process, limits: Limits) {
            self.process = process
            self.limits = limits
        }

        func start() {
            timer.schedule(deadline: .now() + 0.1, repeating: 0.1)
            timer.setEventHandler { [self] in check() }
            timer.resume()
        }

        /// After this it never signals again: the number may soon belong to another program.
        func stop() {
            timer.cancel()
            lock.withLock { isStopped = true }
        }

        private func check() {
            guard process.isRunning else { return }
            var usage = rusage_info_v4()
            let isRead = withUnsafeMutablePointer(to: &usage) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(process.processIdentifier, RUSAGE_INFO_V4, $0) } } == 0
            var base = mach_timebase_info_data_t()
            mach_timebase_info(&base)
            let used = Double(usage.ri_user_time + usage.ri_system_time) * Double(base.numer) / Double(base.denom) / 1e9
            let problem = Date().timeIntervalSince(started) > limits.seconds ? "It took too long, so it was stopped."
                : isRead && used > limits.processorSeconds ? "It never finished, so it was stopped."
                : isRead && usage.ri_phys_footprint > limits.bytes ? "It used too much memory, so it was stopped." : nil
            guard let problem else { return }
            lock.withLock {
                guard !isStopped else { return }
                why = problem
                kill(process.processIdentifier, SIGKILL)
            }
        }
    }
}
