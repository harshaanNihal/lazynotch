import Foundation

/// A local URL on the watch list, such as a dev server or a dashboard.
struct LocalService: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var url: URL

    static func isWatchable(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased()) && url.host?.isEmpty == false
    }

    /// Accepts "localhost:3000" as well as full http(s) URLs; anything else is nil.
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let withScheme = trimmed.contains("://") ? trimmed : "http://" + trimmed
        guard let url = URL(string: withScheme), isWatchable(url) else { return nil }
        return url
    }
}

enum LocalServiceStatus {
    case unknown, up, down
}

/// Polls each watched URL every 30s while the list is non-empty.
@Observable
final class LocalServiceMonitor {
    /// The URL's response, or nil on a connection error or timeout.
    typealias Fetch = (URL) async -> URLResponse?

    static let shared = LocalServiceMonitor(services: AppSettings.localServices)

    private static let pollInterval: Duration = .seconds(30)

    var services: [LocalService] {
        didSet {
            guard services != oldValue else { return }
            AppSettings.localServices = services
            let ids = Set(services.map(\.id))
            statuses = statuses.filter { ids.contains($0.key) }
            if ids != Set(oldValue.map(\.id)) { start() }
        }
    }

    private(set) var statuses: [UUID: LocalServiceStatus] = [:]

    @ObservationIgnored private let fetch: Fetch
    @ObservationIgnored private let onWentDown: () -> Void
    @ObservationIgnored private var pollTask: Task<Void, Never>?

    init(
        services: [LocalService],
        fetch: @escaping Fetch = LocalServiceMonitor.liveFetch,
        onWentDown: @escaping () -> Void = { SoundService.shared.playAlertSound() }
    ) {
        self.services = services
        self.fetch = fetch
        self.onWentDown = onWentDown
    }

    func status(of service: LocalService) -> LocalServiceStatus {
        statuses[service.id] ?? .unknown
    }

    /// Restarts polling with an immediate check; stops it when nothing is watched.
    func start() {
        pollTask?.cancel()
        pollTask = nil
        guard !services.isEmpty, !CaptureMode.isOn else { return }  // capture mode never calls a watched URL
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollOnce()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    // ponytail: probes run one after another, so a full poll takes up to 2s per down service; fine for a short list.
    func pollOnce() async {
        var anyWentDown = false
        for service in services {
            // Any HTTP response counts as up, even a 4xx or 5xx: something is listening.
            let isUp = await fetch(service.url) is HTTPURLResponse
            // A cancelled request reads as an error, and the service may have been removed meanwhile.
            guard !Task.isCancelled else { return }
            guard services.contains(where: { $0.id == service.id }) else { continue }
            let next: LocalServiceStatus = isUp ? .up : .down
            if Self.wentDown(from: statuses[service.id], to: next) { anyWentDown = true }
            statuses[service.id] = next
        }
        if anyWentDown { onWentDown() }
    }

    /// Only an up-to-down change alerts, so the first poll and never-up services stay quiet.
    static func wentDown(from previous: LocalServiceStatus?, to next: LocalServiceStatus) -> Bool {
        previous == .up && next == .down
    }

    nonisolated static func liveFetch(_ url: URL) async -> URLResponse? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
        // Headers are enough, so a streaming endpoint (SSE, long-poll) still answers within the timeout.
        guard let (body, response) = try? await URLSession.shared.bytes(for: request) else { return nil }
        body.task.cancel()
        return response
    }
}
