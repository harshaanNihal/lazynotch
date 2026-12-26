import Foundation
import Observation

/// "Tell me about new versions", off by default: at most one request a day to GitHub's latest release.
/// It only says a newer version exists. Nothing is downloaded or installed.
@MainActor @Observable
final class VersionCheck {
    static let shared = VersionCheck()

    nonisolated static let enabledKey = "tellAboutNewVersions"
    nonisolated static let lastAskedKey = "versionCheckLastAsked"
    nonisolated static let latestKey = "versionCheckLatest"
    nonisolated static let interval: TimeInterval = 86_400
    nonisolated static let endpoint = URL(string: "https://api.github.com/repos/harshaanNihal/lazynotch/releases/latest")!
    nonisolated static let updateCommand = "curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash"

    typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// The latest release, only when it is newer than this app.
    private(set) var newerVersion: String?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let currentVersion: String
    @ObservationIgnored private let fetch: Fetch
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private(set) var timer: Task<Void, Never>?

    init(
        defaults: UserDefaults = .standard,
        currentVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        fetch: @escaping Fetch = { try await VersionCheck.send($0) },
        now: @escaping () -> Date = { Date() }
    ) {
        self.defaults = defaults
        self.currentVersion = currentVersion
        self.fetch = fetch
        self.now = now
    }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private var isOn: Bool { defaults.bool(forKey: Self.enabledKey) }

    /// Starts or stops the daily check to match the setting. Off leaves no timer and no stored result.
    func sync() {
        guard isOn else {
            timer?.cancel()
            timer = nil
            // The time of the last request stays, so switching off and on can't ask twice in a day.
            defaults.removeObject(forKey: Self.latestKey)
            newerVersion = nil
            return
        }
        showStored()
        guard timer == nil else { return }
        timer = Task { [weak self] in
            while !Task.isCancelled {
                // "Uninstall everything" clears the setting without calling `sync()`; a due check would then spin.
                if self?.isOn != true {
                    self?.timer = nil
                    return
                }
                guard let wait = self?.secondsUntilDue() else { return }
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                await self?.checkIfDue()
            }
        }
    }

    func secondsUntilDue() -> TimeInterval {
        guard let last = defaults.object(forKey: Self.lastAskedKey) as? Date else { return 0 }
        // Clamped, so a clock set back can't postpone the check for longer than a day.
        return min(Self.interval, max(0, last.addingTimeInterval(Self.interval).timeIntervalSince(now())))
    }

    /// No release yet, offline and rate limited all stay quiet and wait for the next day.
    func checkIfDue() async {
        guard isOn, secondsUntilDue() == 0 else { return }
        defaults.set(now(), forKey: Self.lastAskedKey)
        let request = Self.request()
        NetworkReceipts.note(request.url, at: now())
        guard let (data, response) = try? await fetch(request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let latest = Self.version(fromRelease: data),
              isOn, !Task.isCancelled else { return }
        defaults.set(latest, forKey: Self.latestKey)
        showStored()
    }

    private func showStored() {
        let latest = defaults.string(forKey: Self.latestKey)
        newerVersion = latest.flatMap { Self.isNewer($0, than: currentVersion) ? $0 : nil }
    }

    /// Nothing that identifies this Mac or its user: a fixed agent and language, and no cookies.
    nonisolated static func request() -> URLRequest {
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        request.setValue("lazyNotch", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        // Left alone, URLSession sends the user's preferred languages.
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        return request
    }

    private nonisolated static func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request)
    }

    /// The tag is untrusted text: only `v1.2.3` passes, and it is rebuilt from the numbers.
    nonisolated static func version(fromRelease data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = object["tag_name"] as? String,
              let match = tag.wholeMatch(of: /v([0-9]{1,5})\.([0-9]{1,5})\.([0-9]{1,5})/),
              let major = Int(match.1), let minor = Int(match.2), let patch = Int(match.3) else { return nil }
        return "\(major).\(minor).\(patch)"
    }

    nonisolated static func isNewer(_ latest: String, than current: String) -> Bool {
        func numbers(_ version: String) -> [Int] { version.split(separator: ".").compactMap { Int($0) } }
        let (new, old) = (numbers(latest), numbers(current))
        guard !old.isEmpty else { return false }
        return old.lexicographicallyPrecedes(new)
    }
}
