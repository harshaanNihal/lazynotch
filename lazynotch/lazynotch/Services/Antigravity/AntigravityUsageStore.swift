import Foundation
import Observation

/// What the Antigravity CLI last reported on its statusline: plan quota windows and the plan name.
nonisolated struct AntigravityStatus: Equatable, Sendable {
    nonisolated struct QuotaWindow: Equatable, Sendable, Identifiable {
        let name: String
        let period: QuotaPeriod
        var id: String { name }

        var title: String {
            let key = name.hasPrefix("gemini-") ? String(name.dropFirst("gemini-".count)) : name
            if key == "5h" { return String(localized: "Session") }  // same window Claude calls a session
            if let hours = Int(key.dropLast()), key.hasSuffix("h") {
                return String(localized: "\(hours)-hour")
            }
            switch key {
            case "weekly": return String(localized: "Weekly")
            case "daily": return String(localized: "Daily")
            default: return key.prefix(1).uppercased() + key.dropFirst()
            }
        }
    }

    let planTier: String?
    let quotas: [QuotaWindow]

    private init(planTier: String?, quotas: [QuotaWindow]) {
        self.planTier = planTier
        self.quotas = quotas
    }

    /// Without the windows that already reset, which the CLI hasn't reported on since; nil when nothing is left to show.
    func droppingExpiredWindows(now: Date) -> AntigravityStatus? {
        let live = quotas.filter { ($0.period.resetDate ?? .distantFuture) > now }
        return live.isEmpty && planTier == nil ? nil : AntigravityStatus(planTier: planTier, quotas: live)
    }

    /// Quota windows used% = (1 - remaining_fraction) * 100, soonest reset first.
    init?(payload: Data) {
        guard let root = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any] else { return nil }
        let windows = (root["quota"] as? [String: Any] ?? [:]).compactMap { name, value -> QuotaWindow? in
            guard let window = value as? [String: Any],
                  let remaining = (window["remaining_fraction"] as? NSNumber)?.doubleValue else { return nil }
            let used = (1 - min(max(remaining, 0), 1)) * 100
            return QuotaWindow(name: name, period: QuotaPeriod(utilization: used, resetsAt: window["reset_time"] as? String))
        }
        planTier = root["plan_tier"] as? String
        quotas = windows.sorted {
            ($0.period.resetDate ?? .distantFuture, $0.name) < ($1.period.resetDate ?? .distantFuture, $1.name)
        }
    }
}

/// Turns the relay's `samples.jsonl` into the per-day, per-model token buckets the cost charts use.
nonisolated enum AntigravitySamples {
    struct Sample: Equatable {
        let time: TimeInterval
        let session: String
        let model: String
        let input: Int
        let output: Int
    }

    /// The relay's log, the older half of a rotated one first.
    static func read(_ url: URL) -> [Sample] {
        parse([URL(fileURLWithPath: url.path + ".1"), url].compactMap { try? Data(contentsOf: $0) }.reduce(into: Data()) { $0.append($1) })
    }

    static func parse(_ data: Data) -> [Sample] {
        data.split(separator: UInt8(ascii: "\n")).compactMap { line in
            guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
                  let time = (object["t"] as? NSNumber)?.doubleValue,
                  let session = object["session_id"] as? String,
                  let input = (object["in"] as? NSNumber)?.intValue,
                  let output = (object["out"] as? NSNumber)?.intValue else { return nil }
            return Sample(time: time, session: session, model: object["model"] as? String ?? "Gemini", input: input, output: output)
        }
    }

    /// Totals are cumulative per session, so each sample adds what grew since the session's previous one,
    /// on the sample's local day. A session's first sample is its baseline, since tokens from before the
    /// relay was connected can't be dated, and a total that drops means the session restarted: it starts a
    /// new baseline and counts nothing for that sample.
    static func buckets(from samples: [Sample], calendar: Calendar) -> DayModelBuckets {
        var previous: [String: (input: Int, output: Int)] = [:]
        var buckets: DayModelBuckets = [:]
        for sample in samples.sorted(by: { $0.time < $1.time }) {
            defer { previous[sample.session] = (sample.input, sample.output) }
            guard let last = previous[sample.session] else { continue }
            let input = sample.input >= last.input ? sample.input - last.input : 0
            let output = sample.output >= last.output ? sample.output - last.output : 0
            guard input + output > 0 else { continue }
            let day = DailyCostReport.dayKey(Date(timeIntervalSince1970: sample.time), calendar: calendar)
            buckets[day, default: [:]][sample.model, default: ModelTokenTotals()] += ModelTokenTotals(
                input: input, output: output,
                costNanos: apiEquivalentNanos(model: sample.model, input: input, output: output),
                requestCount: 1, pricedCount: 1)
        }
        return buckets
    }

    /// What the same tokens would cost on the Gemini API, so Antigravity can stand beside paid providers in the
    /// All chart. The plan itself has no per-token cost; the UI labels this as an estimate.
    /// ponytail: two list-price tiers (Flash vs everything else, ≤200k-context rates); a per-model table if they drift.
    static func apiEquivalentNanos(model: String, input: Int, output: Int, cacheRead: Int = 0) -> Int {
        let isFlash = model.localizedCaseInsensitiveContains("flash")
        let (inputPerMillion, outputPerMillion) = isFlash ? (0.30, 2.50) : (1.25, 10.0)
        // Gemini bills what it reads from the cache at a tenth of new input.
        let usd = (Double(input) + Double(cacheRead) / 10) / 1e6 * inputPerMillion + Double(output) / 1e6 * outputPerMillion
        return Int((usd * 1e9).rounded())
    }
}

@MainActor
@Observable
final class AntigravityUsageStore {
    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    // Tests run inside the app, so the default folders are the user's own and the ring would show their real quota.
    static let shared = AntigravityUsageStore(statusline: testHostStatusline ?? AntigravityStatusline(), transcripts: testHostStatusline == nil ? .shared : nil)

    private static var testHostStatusline: AntigravityStatusline? {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil else { return nil }
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-test-antigravity", isDirectory: true)
        return AntigravityStatusline(home: empty, supportDirectory: empty)
    }

    private(set) var status: AntigravityStatus?
    /// Whether the CLI's statusline currently runs lazyNotch's relay.
    private(set) var isConnected = false
    /// Daily token history, through the same ledger the other providers use.
    /// Built on first use, so a Mac with Spend off never opens a ledger for it.
    var costStore: CostHistoryStore {
        if let built = builtCostStore { return built }
        let made = makeCostStore()
        builtCostStore = made
        return made
    }
    @ObservationIgnored private var builtCostStore: CostHistoryStore?
    @ObservationIgnored private let makeCostStore: () -> CostHistoryStore
    let statusline: AntigravityStatusline
    private var timer: Timer?
    private let pollInterval: TimeInterval = 10
    /// The closed-notch ring's own, slower timer: the usage page stops `timer` whenever it closes.
    private var ringTimer: Timer?
    private let ringInterval: TimeInterval

    init(
        statusline: AntigravityStatusline = AntigravityStatusline(),
        calendar: Calendar = .autoupdatingCurrent,
        ledgerURL: URL? = CostLedger.ledgerURL(forCacheFile: "antigravity.json"),
        ringInterval: TimeInterval = 60,
        transcripts: AntigravityTranscripts? = nil
    ) {
        self.statusline = statusline
        self.ringInterval = ringInterval
        let transcripts = transcripts ?? AntigravityTranscripts(brain: statusline.configDirectory.appendingPathComponent("brain", isDirectory: true))
        makeCostStore = { CostHistoryStore(calendar: calendar, provider: .antigravity, ledgerURL: ledgerURL) { _ in
            // Off the main actor: the log can be several MB. The older half of a rotated log comes first.
            await Task.detached(priority: .utility) {
                let samples = AntigravitySamples.read(statusline.samplesURL)
                // Reading the chats is part of the opt-in in Providers, like the statusline.
                let chats = statusline.isInstalled ? transcripts.replies() : [:]
                // The relay's log only speaks for chats whose transcript is gone.
                return DailyCostReport.merged([
                    AntigravityTranscripts.buckets(from: chats, calendar: calendar),
                    AntigravitySamples.buckets(from: samples.filter { chats[$0.session] == nil }, calendar: calendar),
                ])
            }.value
        } }
        reload()
    }

    var hasData: Bool { status != nil || !(builtCostStore?.buckets.isEmpty ?? true) }

    /// Shown once connected or once there is history to show.
    var isShown: Bool { isConnected || hasData }

    func start() {
        if CaptureMode.isOn { return }
        statusline.refreshRelayIfInstalled()
        if ExtensionID.spend.isOn() { costStore.start() }
        reload()
        guard ringTimer == nil else { return }
        ringTimer = Timer.scheduledTimer(withTimeInterval: ringInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        ringTimer?.tolerance = ringInterval / 6
    }

    func stopCostHistory() { builtCostStore?.stop() }

    func stop() {
        builtCostStore?.stop()
        stopPolling()
        ringTimer?.invalidate()
        ringTimer = nil
    }

    /// Follows the relay's latest status while the usage page is open.
    func startPolling() {
        if CaptureMode.isOn { return }
        reload()
        if ExtensionID.spend.isOn() { Task { await costStore.refresh() } }
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        timer?.tolerance = 2
    }

    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    func reload(now: Date = Date()) {
        if CaptureMode.isOn { return }
        let connected = statusline.isInstalled
        // A disconnected CLI's last status would only go stale, so the quota shows while connected,
        // and a window that has since reset isn't the CLI's current quota.
        let latest = connected
            ? (try? Data(contentsOf: statusline.lastStatusURL)).flatMap { AntigravityStatus(payload: $0) }?.droppingExpiredWindows(now: now)
            : nil
        // Written only when it differs: the closed notch redraws on every write.
        if isConnected != connected { isConnected = connected }
        if status != latest { status = latest }
    }

    func setConnected(_ connected: Bool) throws {
        defer { reload() }
        if connected {
            try statusline.install()
        } else {
            try statusline.disconnect()
        }
    }
}

extension AntigravityUsageStore: ProviderUsage {
    var isEnabled: Bool { isShown }
    var windows: [UsageWindow] { Self.windows(of: status) }

    /// A window whose reset has passed is stale; the CLI hasn't reported on it since.
    static func windows(of status: AntigravityStatus?, now: Date = Date()) -> [UsageWindow] {
        (status?.quotas ?? []).map { window in
            UsageWindow(
                source: .antigravity, title: window.title,
                isWeekly: window.name.contains("weekly") || window.name.contains("7d"),
                period: window.period, isStale: window.period.resetDate.map { $0 <= now } ?? false
            )
        }
    }
}
