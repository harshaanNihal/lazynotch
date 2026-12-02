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
    let lastEventAt: Date?
    let isReconnectable: Bool

    init(
        id: String,
        provider: AgentProvider,
        accountName: String? = nil,
        accountKey: String? = nil,
        state: HookHealthState,
        lastEventAt: Date? = nil,
        isReconnectable: Bool = false
    ) {
        self.id = id
        self.provider = provider
        self.accountName = accountName
        self.accountKey = accountKey
        self.state = state
        self.lastEventAt = lastEventAt
        self.isReconnectable = isReconnectable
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

    var hasBrokenProvider: Bool {
        statuses.contains { $0.state.isBroken }
    }

    nonisolated deinit {}

    func start() {
        refresh()
        if pythonProbeTask == nil && pythonOK == nil {
            pythonProbeTask = Task.detached(priority: .utility) { [weak self] in
                let ok = Self.probePython()
                await MainActor.run {
                    self?.pythonOK = ok
                    self?.refresh()
                }
            }
        }
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { break }
                self?.refresh()
            }
        }
    }

    func refresh() {
        let fileManager = FileManager.default
        let excludedKeys = ClaudeAccountStore.excludedKeys()
        let savedClaudeKeys = Set(ClaudeAccountStore.accountDirectoriesWithNotchi().map(ClaudeAccountStore.key(for:)))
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
                isReconnectable: state.isBroken && !isExcluded
            ))
        }

        if CodexHookInstaller.codexDirectoryExists(fileManager: fileManager) {
            let shouldHaveHooks = AppSettings.areHooksEnabled(for: .codex)
            let configHasHooks = CodexHookInstaller.isInstalled()
            let scriptExecutable = fileManager.isExecutableFile(atPath: CodexHookInstaller.hookScriptURL.path)
            let state = Self.status(
                shouldHaveHooks: shouldHaveHooks,
                isExcluded: false,
                configHasHooks: configHasHooks,
                scriptExecutable: scriptExecutable,
                pythonOK: pythonOK
            )
            items.append(HookHealthItem(
                id: AgentProvider.codex.rawValue,
                provider: .codex,
                state: state,
                lastEventAt: lastEventAtByProvider[.codex],
                isReconnectable: state.isBroken
            ))
        }

        if DevinHookInstaller.devinDirectoryExists(fileManager: fileManager) {
            let shouldHaveHooks = AppSettings.areHooksEnabled(for: .devin)
            let configHasHooks = DevinHookInstaller.isInstalled()
            let scriptExecutable = fileManager.isExecutableFile(atPath: DevinHookInstaller.hookScriptURL.path)
            let state = Self.status(
                shouldHaveHooks: shouldHaveHooks,
                isExcluded: false,
                configHasHooks: configHasHooks,
                scriptExecutable: scriptExecutable,
                pythonOK: pythonOK
            )
            items.append(HookHealthItem(
                id: AgentProvider.devin.rawValue,
                provider: .devin,
                state: state,
                lastEventAt: lastEventAtByProvider[.devin],
                isReconnectable: state.isBroken
            ))
        }

        statuses = items
    }

    func noteEvent(from provider: AgentProvider, at date: Date = Date()) {
        lastEventAtByProvider[provider] = date
        if statuses.contains(where: { $0.provider == provider }) {
            refresh()
        }
    }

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
            _ = ClaudeAccountStore.shared.setNotchiEnabled(true, for: account)
        case .codex:
            _ = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .codex)
        case .devin:
            _ = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .devin)
        }
        refresh()
    }

    func diagnosticsReport() -> String {
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let socketExists = FileManager.default.fileExists(atPath: SocketServer.socketPath)
        return Self.diagnosticsReport(
            items: statuses,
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
            "NotchDeck Hook Diagnostics",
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
