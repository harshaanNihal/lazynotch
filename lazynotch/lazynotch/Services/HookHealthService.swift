import Foundation
import Observation

enum HookHealthState: Equatable, Sendable {
    case healthy
    case broken(String)
    case unknown(String)

    var isBroken: Bool {
        if case .broken = self { return true }
        return false
    }

    var reason: String? {
        switch self {
        case .healthy: nil
        case .broken(let reason), .unknown(let reason): reason
        }
    }
}

struct HookHealthItem: Identifiable, Equatable {
    let id: String
    let provider: AgentProvider
    let accountName: String?
    let accountKey: String?
    let state: HookHealthState
    var lastEventAt: Date?
    let isReconnectable: Bool
    /// The python3 probe failed, so Reconnect can't repair this alone: the Command Line Tools are missing.
    let isPythonMissing: Bool
    /// Hooks are meant to be there: the agent or account is switched on.
    let isConnected: Bool

    init(
        id: String,
        provider: AgentProvider,
        accountName: String? = nil,
        accountKey: String? = nil,
        state: HookHealthState,
        lastEventAt: Date? = nil,
        isReconnectable: Bool = false,
        isPythonMissing: Bool = false,
        isConnected: Bool = true
    ) {
        self.id = id
        self.provider = provider
        self.accountName = accountName
        self.accountKey = accountKey
        self.state = state
        self.lastEventAt = lastEventAt
        self.isReconnectable = isReconnectable
        self.isPythonMissing = isPythonMissing
        self.isConnected = isConnected
    }
}

@MainActor @Observable
final class HookHealthService {
    static let shared = HookHealthService()

    private(set) var statuses: [HookHealthItem] = []
    private(set) var pythonOK: Bool?
    private(set) var lastEventAtByProvider: [AgentProvider: Date] = [:]

    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var pythonProbeTask: Task<Void, Never>?
    @ObservationIgnored private var pythonCheckedAt: Date?

    var hasBrokenProvider: Bool {
        statuses.contains { $0.state.isBroken }
    }

    /// The providers whose hooks are installed but not reporting, with the reason.
    var brokenItems: [HookHealthItem] {
        statuses.filter { $0.state.isBroken }
    }

    /// How long a python3 result is trusted. A failure is retried sooner, so installing the
    /// Command Line Tools clears the warning within about a refresh.
    nonisolated static let pythonOKTTL: TimeInterval = 600
    nonisolated static let pythonFailedTTL: TimeInterval = 20

    nonisolated static func shouldProbePython(ok: Bool?, checkedAt: Date?, now: Date, force: Bool = false) -> Bool {
        guard let ok, let checkedAt else { return true }
        if force { return true }
        let ttl = ok ? pythonOKTTL : pythonFailedTTL
        return now.timeIntervalSince(checkedAt) >= ttl
    }

    nonisolated deinit {}

    func start() {
        refresh()
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { break }
                self?.refresh()
            }
        }
    }

    /// Runs the python3 probe off the main thread when the last result is old enough (or `force`).
    /// Cheap to call often: it does nothing while a probe is running or the cached result is fresh.
    func recheckPythonIfNeeded(
        force: Bool = false,
        now: Date = Date(),
        refreshAfter: Bool = true,
        probe: @escaping @Sendable () -> Bool = { HookHealthService.probePython() }
    ) {
        guard !CaptureMode.isOn, pythonProbeTask == nil,
              Self.shouldProbePython(ok: pythonOK, checkedAt: pythonCheckedAt, now: now, force: force) else { return }
        pythonProbeTask = Task.detached(priority: .utility) { [weak self] in
            let ok = probe()
            await MainActor.run {
                guard let self else { return }
                self.pythonOK = ok
                self.pythonCheckedAt = Date()
                self.pythonProbeTask = nil
                if refreshAfter { self.refresh(probingPython: false) }
            }
        }
    }

    /// The python3 probe's answer, waiting for one if needed; nil when nothing was probed.
    func pythonAvailable(force: Bool = false) async -> Bool? {
        recheckPythonIfNeeded(force: force)
        await pythonProbeTask?.value
        return pythonOK
    }

    func refresh(probingPython: Bool = true) {
        // Capture mode probes no hook files and spawns no python3 or xcode-select: no hook health rows at all.
        if CaptureMode.isOn { statuses = []; return }
        if probingPython { recheckPythonIfNeeded() }
        let fileManager = FileManager.default
        let excludedKeys = ClaudeAccountStore.excludedKeys()
        let savedClaudeKeys = Set(ClaudeAccountStore.accountDirectoriesWithLazyNotch().map(ClaudeAccountStore.key(for:)))
        let claudeScriptExecutable = fileManager.isExecutableFile(atPath: HookInstaller.sharedHookScriptURL().path)

        var items: [HookHealthItem] = []

        for account in ClaudeAccountStore.shared.accounts {
            let isExcluded = excludedKeys.contains(account.key)
            let isAvailable = fileManager.fileExists(atPath: account.directory.path)
            let shouldHaveHooks = isAvailable && !isExcluded && savedClaudeKeys.contains(account.key)
            let configHasHooks = isExcluded ? false : HookInstaller.isHookInstalled(inAccount: account.directory)
            let state = Self.status(
                shouldHaveHooks: shouldHaveHooks,
                isExcluded: isExcluded,
                configHasHooks: configHasHooks,
                scriptExecutable: claudeScriptExecutable,
                pythonOK: pythonOK
            )
            items.append(HookHealthItem(
                id: "claude:\(account.key)",
                provider: .claude,
                accountName: account.name,
                accountKey: account.key,
                state: state,
                lastEventAt: lastEventAtByProvider[.claude],
                isReconnectable: state.isBroken && !isExcluded,
                isPythonMissing: state.isBroken && pythonOK == false,
                isConnected: shouldHaveHooks
            ))
        }

        let coordinator = IntegrationCoordinator.shared
        for provider in AgentProvider.hooked where provider != .claude && coordinator.isProviderAvailable(for: provider) {
            let scriptExecutable = coordinator.hookScriptURL(for: provider)
                .map { fileManager.isExecutableFile(atPath: $0.path) } ?? false
            let isOn = AppSettings.areHooksEnabled(for: provider)
            let state = Self.status(
                shouldHaveHooks: isOn,
                isExcluded: false,
                configHasHooks: coordinator.isInstalled(for: provider),
                scriptExecutable: scriptExecutable,
                // OpenCode's plugin runs without python3.
                pythonOK: provider == .opencode ? true : pythonOK
            )
            items.append(HookHealthItem(
                id: provider.rawValue,
                provider: provider,
                state: state,
                lastEventAt: lastEventAtByProvider[provider],
                isReconnectable: state.isBroken,
                isPythonMissing: state.isBroken && pythonOK == false,
                isConnected: isOn
            ))
        }

        statuses = items
    }

    func noteEvent(from provider: AgentProvider, rawSessionId: String = "", at date: Date = Date()) {
        // Setup fires its own test event; it must not count as the agent being heard from.
        if !SetupHookTest.isTestSession(rawSessionId) { lastEventAtByProvider[provider] = date }
        // Recording the time is enough for a healthy row (the 30 s timer in `start()` and the panel/settings
        // refreshes catch it breaking); only a row that is broken now re-reads settings so it can recover.
        if statuses.contains(where: { $0.provider == provider && $0.state.isBroken }) {
            (refreshOverride ?? { self.refresh() })()
        }
    }

    @ObservationIgnored var refreshOverride: (() -> Void)?

    func setStatusesForTesting(_ items: [HookHealthItem]) { statuses = items }

    func item(forClaudeAccountKey key: String) -> HookHealthItem? {
        statuses.first { $0.provider == .claude && $0.accountKey == key }
    }

    func item(for provider: AgentProvider) -> HookHealthItem? {
        statuses.first { $0.provider == provider && $0.accountKey == nil }
    }

    func reconnect(_ item: HookHealthItem) {
        switch item.provider {
        case .claude:
            guard let accountKey = item.accountKey,
                  !ClaudeAccountStore.excludedKeys().contains(accountKey),
                  let account = ClaudeAccountStore.shared.accounts.first(where: { $0.key == accountKey }) else {
                return
            }
            _ = ClaudeAccountStore.shared.setLazyNotchEnabled(true, for: account)
        case .codex, .devin, .cursor, .opencode, .gemini, .copilot:
            _ = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: item.provider)
        case .antigravity:
            break // no hooks, so never a health row
        }
        // Reinstalling hooks can't fix a missing python3, so look again, since the user may just have installed it.
        recheckPythonIfNeeded(force: true)
        refresh(probingPython: false)
    }

    func diagnosticsReport() -> String {
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let socketExists = FileManager.default.fileExists(atPath: SocketServer.socketPath)
        return Self.diagnosticsReport(
            items: statuses.map { var item = $0; item.lastEventAt = lastEventAtByProvider[item.provider]; return item },
            appVersion: appVersion,
            osVersion: osVersion,
            socketExists: socketExists,
            pythonOK: pythonOK
        )
    }

    nonisolated static func status(
        shouldHaveHooks: Bool,
        isExcluded: Bool,
        configHasHooks: Bool,
        scriptExecutable: Bool,
        pythonOK: Bool?
    ) -> HookHealthState {
        if isExcluded {
            return .unknown(String(localized: "Never touch"))
        }
        guard shouldHaveHooks else {
            return .unknown(String(localized: "Off"))
        }
        if pythonOK == false {
            return .broken(String(localized: "python3 unavailable: install Command Line Tools with xcode-select --install"))
        }
        if !configHasHooks {
            return .broken(String(localized: "Hooks missing from settings.json"))
        }
        if !scriptExecutable {
            return .broken(String(localized: "Hook script missing or not executable"))
        }
        if pythonOK == nil {
            return .unknown(String(localized: "Checking python3…"))
        }
        return .healthy
    }

    nonisolated static func probePython(
        runProcess: (_ executablePath: String, _ arguments: [String], _ timeout: TimeInterval) -> Data? = {
            runProcessWithTimeout(executablePath: $0, arguments: $1, commandTimeout: $2)
        }
    ) -> Bool {
        guard let xcodeSelectData = runProcess("/usr/bin/xcode-select", ["-p"], 3),
              let developerDir = String(data: xcodeSelectData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !developerDir.isEmpty else {
            return false
        }
        return runProcess("/usr/bin/python3", ["-c", "pass"], 3) != nil
    }

    nonisolated static func diagnosticsReport(
        items: [HookHealthItem],
        appVersion: String,
        osVersion: String,
        socketExists: Bool,
        pythonOK: Bool?,
        homePath: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> String {
        let pythonText = switch pythonOK {
        case true?: "yes"
        case false?: "no"
        case nil: "unknown"
        }
        let formatter = ISO8601Timestamps.plain
        var lines: [String] = [
            "lazyNotch Hook Diagnostics",
            "App version: \(appVersion)",
            "macOS version: \(osVersion)",
            "Socket exists: \(socketExists ? "yes" : "no")",
            "python3 ok: \(pythonText)",
            "Providers:",
        ]

        if items.isEmpty {
            lines.append("- none")
        } else {
            for item in items {
                let name = if let accountName = item.accountName {
                    "\(item.provider.displayName) (\(accountName))"
                } else {
                    item.provider.displayName
                }
                let statusText: String
                let reasonText: String
                switch item.state {
                case .healthy:
                    statusText = "healthy"
                    reasonText = "ok"
                case .broken(let reason):
                    statusText = "broken"
                    reasonText = reason
                case .unknown(let reason):
                    statusText = "unknown"
                    reasonText = reason
                }
                let lastEvent = item.lastEventAt.map { formatter.string(from: $0) } ?? "never"
                lines.append("- \(name): \(statusText) (\(reasonText)), last event: \(lastEvent)")
            }
        }

        let joined = lines.joined(separator: "\n")
        if homePath.isEmpty { return joined }
        return joined.replacingOccurrences(of: homePath, with: "~")
    }
}
