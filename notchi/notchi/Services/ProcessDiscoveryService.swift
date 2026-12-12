import Darwin
import Foundation
import AppKit
import Observation

enum ClaudeConfigEnv: Equatable, Sendable {
    case set(String)
    case unset
    case unreadable
}

struct DiscoveredAgent: Identifiable, Equatable, Sendable {
    let pid: pid_t
    let name: String
    let cwd: String
    let mood: PetMood
    var activity: HooklessActivity? = nil
    /// Parent chain, nearest first, up to `maxHookedAncestorDepth` levels: how a hooked ancestor claims this process.
    var ancestors: [pid_t] = []

    var id: pid_t { pid }
}

struct ProcessListEntry: Equatable, Sendable {
    let pid: pid_t
    let ppid: pid_t
    let tty: String
    let comm: String
}

/// Discovers running local coding agents without hooks, read-only (busy/idle mood and jump-to-terminal).
@MainActor
@Observable
final class ProcessDiscoveryService {
    static let shared = ProcessDiscoveryService()

    private(set) var agents: [DiscoveredAgent] = []
    private(set) var herdrActivities: [String: HooklessActivity] = [:]

    nonisolated static let scanInterval: TimeInterval = 10
    nonisolated static let commandTimeout: TimeInterval = 2
    nonisolated static let busyCPUThreshold = 0.02
    nonisolated static let maxHookedAncestorDepth = 6

    nonisolated static let knownAgentNames: Set<String> = [
        "claude",
        "codex",
        "gemini",
        "opencode",
        "aider",
        "cursor-agent",
        "amp",
        "goose",
        "qwen",
    ]

    nonisolated private static let nodeRuntimeNames: Set<String> = ["node", "nodejs"]

    nonisolated private static let machTimebaseSecondsPerTick: Double = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        let denom = info.denom == 0 ? 1 : UInt64(info.denom)
        return Double(info.numer) / Double(denom) / 1_000_000_000.0
    }()

    private var pollTask: Task<Void, Never>?
    private var displaySleepObservers: [NSObjectProtocol] = []
    /// True between screensDidSleep and screensDidWake; the poll loop skips scans meanwhile.
    private(set) var isPausedForDisplaySleep = false
    private(set) var isScanning = false
    private(set) var scansStarted = 0
    private var previousCPUTimes: [pid_t: Double] = [:]
    private var lastScanDate: Date?
    private var transcriptCache: [String: CachedTranscriptTail] = [:]
    private var transcriptPathCache: [TranscriptPathCacheKey: URL] = [:]

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    var isPolling: Bool { pollTask != nil }

    func start(defaults: UserDefaults = .standard) {
        guard defaults.bool(forKey: AppSettings.setupCompletedKey),
              defaults.object(forKey: AppSettings.showHooklessAgentsKey) as? Bool ?? true else {
            return
        }
        guard pollTask == nil else { return }

        let center = NSWorkspace.shared.notificationCenter
        displaySleepObservers = [
            (NSWorkspace.screensDidSleepNotification, true),
            (NSWorkspace.screensDidWakeNotification, false),
        ].map { name, asleep in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.isPausedForDisplaySleep = asleep }
            }
        }

        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                if self?.isPausedForDisplaySleep == false { await self?.scanOnce() }
                try? await Task.sleep(for: .seconds(Self.scanInterval))
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
        displaySleepObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        displaySleepObservers = []
        isPausedForDisplaySleep = false
        previousCPUTimes = [:]
        lastScanDate = nil
        transcriptCache = [:]
        transcriptPathCache = [:]
        herdrActivities = [:]
        agents = []
    }

    func activity(for herdrAgent: HerdrAgent) -> HooklessActivity? {
        guard let sessionId = herdrAgent.sessionId else { return nil }
        return herdrActivities[sessionId]
    }

    func refreshForActivityOptInChange(enabled: Bool) {
        if !enabled {
            transcriptCache = [:]
            transcriptPathCache = [:]
            herdrActivities = [:]
            agents = agents.map {
                DiscoveredAgent(pid: $0.pid, name: $0.name, cwd: $0.cwd, mood: $0.mood, activity: nil)
            }
        }
        guard pollTask != nil else { return }
        Task { [weak self] in
            await self?.scanOnce()
        }
    }

    private func scanOnce() async {
        // A scan already in flight owns previousCPUTimes/lastScanDate; the next poll picks up any change.
        guard !isScanning else { return }
        isScanning = true
        scansStarted += 1
        defer { isScanning = false }
        let now = Date()
        let interval = lastScanDate.map { now.timeIntervalSince($0) } ?? Self.scanInterval
        let prevCPU = previousCPUTimes

        let hooked = SessionStore.shared.sortedSessions.map {
            AgentRoster.HookedClaim(
                provider: $0.provider,
                cwd: $0.cwd,
                pid: $0.hostProcessId.flatMap { pid_t(exactly: $0) },
                herdrPaneId: $0.herdrPaneId
            )
        }
        let herdr = HerdrService.shared.unhookedAgents
        let excludedKeys = ClaudeAccountStore.excludedKeys()
        let readHooklessActivity = AppSettings.readHooklessAgentActivity()
        let existingCache = readHooklessActivity ? transcriptCache : [:]
        let existingPathCache = readHooklessActivity ? transcriptPathCache : [:]

        let result = await Task.detached(priority: .utility) {
            Self.performScan(
                previousCPUTimes: prevCPU,
                interval: interval,
                hooked: hooked,
                herdr: herdr,
                excludedKeys: excludedKeys,
                readHooklessActivity: readHooklessActivity,
                previousTranscriptCache: existingCache,
                previousPathCache: existingPathCache
            )
        }.value

        guard pollTask != nil else { return }
        previousCPUTimes = result.cpuTimes
        lastScanDate = now
        let published = Self.publishedState(from: result, optInEnabled: AppSettings.readHooklessAgentActivity())
        if transcriptCache != published.transcriptCache { transcriptCache = published.transcriptCache }
        if transcriptPathCache != published.transcriptPathCache { transcriptPathCache = published.transcriptPathCache }
        if herdrActivities != published.herdrActivities { herdrActivities = published.herdrActivities }
        if agents != published.agents { agents = published.agents }
    }

    // MARK: - Pure Helpers (nonisolated)

    nonisolated static func isAgentExecutable(_ comm: String, args: [String]) -> String? {
        let base = (comm as NSString).lastPathComponent
        if knownAgentNames.contains(base) {
            return base
        }
        guard nodeRuntimeNames.contains(base) else {
            return nil
        }
        for arg in args.dropFirst() {
            if arg == "--" { continue }
            if arg.hasPrefix("-") { continue }
            let scriptBase = (arg as NSString).lastPathComponent
            if knownAgentNames.contains(scriptBase) {
                return scriptBase
            }
            let withoutExt = Self.strippingScriptExtension(scriptBase)
            if knownAgentNames.contains(withoutExt) {
                return withoutExt
            }
            // Only inspect the first positional argument (the script path).
            break
        }
        return nil
    }

    nonisolated private static func strippingScriptExtension(_ name: String) -> String {
        for ext in [".js", ".mjs", ".cjs"] where name.hasSuffix(ext) {
            return String(name.dropLast(ext.count))
        }
        return name
    }

    /// Parents that may host a tty-less `claude`. Orca's launcher runs its chats this way.
    nonisolated static let ttylessAgentHosts: Set<String> = ["orca-provider-exec"]

    /// Agents need a tty, except `claude` under an Orca launcher. That covers Orca chats started while Notchfly
    /// was down, and users with Claude hooks off. Headless and SDK `claude` have no tty and no Orca parent, so they stay out.
    nonisolated static func hasAgentTty(_ entry: ProcessListEntry, parentComm: String?) -> Bool {
        let hasTty = !(entry.tty == "??" || entry.tty == "?" || entry.tty.isEmpty)
        if hasTty { return true }
        guard let parentComm, (entry.comm as NSString).lastPathComponent == "claude" else { return false }
        return ttylessAgentHosts.contains((parentComm as NSString).lastPathComponent)
    }

    nonisolated static func mood(cpuDelta: Double, interval: Double) -> PetMood {
        guard interval > 0 else { return .idle }
        return (cpuDelta / interval) > busyCPUThreshold ? .working : .idle
    }

    nonisolated static func resolvedConfigDirectory(
        for configDir: ClaudeConfigEnv,
        processCwd: String
    ) -> String? {
        switch configDir {
        case .unreadable, .unset:
            return nil
        case .set(let rawPath):
            guard !rawPath.isEmpty else { return nil }
            if rawPath.hasPrefix("/") {
                return URL(fileURLWithPath: rawPath, isDirectory: true).standardizedFileURL.path
            }
            guard !processCwd.isEmpty else { return nil }
            let baseURL = URL(fileURLWithPath: processCwd, isDirectory: true)
            return URL(fileURLWithPath: rawPath, isDirectory: true, relativeTo: baseURL).standardizedFileURL.path
        }
    }

    nonisolated static func shouldSkipClaude(
        configDir: ClaudeConfigEnv,
        processCwd: String,
        excludedKeys: Set<String>,
        defaultClaudeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true)
    ) -> Bool {
        switch configDir {
        case .unreadable:
            return true
        case .unset:
            return excludedKeys.contains(ClaudeAccountStore.key(for: defaultClaudeDirectory))
        case .set(let rawPath):
            if rawPath.isEmpty {
                return excludedKeys.contains(ClaudeAccountStore.key(for: defaultClaudeDirectory))
            }
            let targetURL: URL
            if rawPath.hasPrefix("/") {
                targetURL = URL(fileURLWithPath: rawPath, isDirectory: true)
            } else {
                guard !processCwd.isEmpty else { return true }
                let baseURL = URL(fileURLWithPath: processCwd, isDirectory: true)
                targetURL = URL(fileURLWithPath: rawPath, isDirectory: true, relativeTo: baseURL)
            }
            return excludedKeys.contains(ClaudeAccountStore.key(for: targetURL))
        }
    }

    /// Parses a `sysctl` `KERN_PROCARGS2` buffer into `args` and ONLY the `CLAUDE_CONFIG_DIR` tri-state.
    /// No other environment variables are returned or stored.
    nonisolated static func parseProcArgs2(_ data: Data) -> (args: [String], claudeConfigDir: ClaudeConfigEnv) {
        guard data.count >= MemoryLayout<Int32>.size else {
            return ([], .unreadable)
        }
        let argc = data.withUnsafeBytes { raw -> Int32 in
            raw.loadUnaligned(as: Int32.self)
        }
        guard argc >= 0, argc <= 4096 else {
            return ([], .unreadable)
        }

        var offset = MemoryLayout<Int32>.size
        // Skip exec_path C string.
        guard let execEnd = data[offset...].firstIndex(of: 0) else {
            return ([], .unreadable)
        }
        offset = execEnd + 1

        // Skip NUL padding between exec_path and argv[0].
        while offset < data.count && data[offset] == 0 {
            offset += 1
        }

        var args: [String] = []
        args.reserveCapacity(Int(argc))
        for _ in 0..<argc {
            guard offset < data.count, let nul = data[offset...].firstIndex(of: 0) else {
                return (args, .unreadable)
            }
            let arg = String(decoding: data[offset..<nul], as: UTF8.self)
            args.append(arg)
            offset = nul + 1
        }

        var claudeConfigDir: ClaudeConfigEnv = .unset
        while offset < data.count {
            let nul = data[offset...].firstIndex(of: 0) ?? data.count
            if nul > offset {
                let entry = String(decoding: data[offset..<nul], as: UTF8.self)
                if entry.hasPrefix("CLAUDE_CONFIG_DIR=") {
                    let value = String(entry.dropFirst("CLAUDE_CONFIG_DIR=".count))
                    claudeConfigDir = value.isEmpty ? .unset : .set(value)
                }
            }
            offset = nul + 1
        }

        return (args, claudeConfigDir)
    }

    nonisolated static func parseProcessList(_ output: String) -> [ProcessListEntry] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return nil }
            let parts = trimmed.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            guard parts.count == 4,
                  let pid = pid_t(parts[0]),
                  let ppid = pid_t(parts[1]) else {
                return nil
            }
            return ProcessListEntry(
                pid: pid,
                ppid: ppid,
                tty: String(parts[2]),
                comm: String(parts[3]).trimmingCharacters(in: .whitespaces)
            )
        }
    }

    // MARK: - Private Scanning

    struct ScanResult: Sendable {
        let agents: [DiscoveredAgent]
        let cpuTimes: [pid_t: Double]
        let cpuMoods: [pid_t: PetMood]
        let herdrActivities: [String: HooklessActivity]
        let transcriptCache: [String: CachedTranscriptTail]
        let transcriptPathCache: [TranscriptPathCacheKey: URL]
    }

    nonisolated static func publishedState(
        from result: ScanResult,
        optInEnabled: Bool
    ) -> (
        agents: [DiscoveredAgent],
        herdrActivities: [String: HooklessActivity],
        transcriptCache: [String: CachedTranscriptTail],
        transcriptPathCache: [TranscriptPathCacheKey: URL]
    ) {
        guard optInEnabled else {
            let strippedAgents = result.agents.map {
                DiscoveredAgent(pid: $0.pid, name: $0.name, cwd: $0.cwd, mood: result.cpuMoods[$0.pid] ?? $0.mood, activity: nil)
            }
            return (strippedAgents, [:], [:], [:])
        }
        return (result.agents, result.herdrActivities, result.transcriptCache, result.transcriptPathCache)
    }

    nonisolated static func performScan(
        previousCPUTimes: [pid_t: Double],
        interval: TimeInterval,
        hooked: [AgentRoster.HookedClaim],
        herdr: [HerdrAgent],
        excludedKeys: Set<String>,
        readHooklessActivity: Bool = false,
        previousTranscriptCache: [String: CachedTranscriptTail] = [:],
        previousPathCache: [TranscriptPathCacheKey: URL] = [:]
    ) -> ScanResult {
        guard let psData = runProcessWithTimeout(
            executablePath: "/bin/ps",
            arguments: ["-axo", "pid=,ppid=,tty=,comm="],
            commandTimeout: commandTimeout
        ),
              let psOutput = String(data: psData, encoding: .utf8) else {
            return ScanResult(agents: [], cpuTimes: [:], cpuMoods: [:], herdrActivities: [:], transcriptCache: [:], transcriptPathCache: [:])
        }

        let entries = parseProcessList(psOutput)
        var parentByPid: [pid_t: pid_t] = [:]
        parentByPid.reserveCapacity(entries.count)
        for entry in entries {
            parentByPid[entry.pid] = entry.ppid
        }

        let ownPid = getpid()
        let commByPid = Dictionary(entries.map { ($0.pid, $0.comm) }, uniquingKeysWith: { first, _ in first })

        struct Candidate {
            let entry: ProcessListEntry
            let agentName: String
            let claudeConfigDir: ClaudeConfigEnv
        }

        var candidates: [Candidate] = []
        for entry in entries {
            guard entry.pid != ownPid,
                  !isDescendant(entry.pid, of: ownPid, parentByPid: parentByPid),
                  hasAgentTty(entry, parentComm: commByPid[entry.ppid]) else {
                continue
            }

            let base = (entry.comm as NSString).lastPathComponent
            let isDirectAgent = knownAgentNames.contains(base)
            let isNode = nodeRuntimeNames.contains(base)
            guard isDirectAgent || isNode else { continue }

            let procArgs: (args: [String], claudeConfigDir: ClaudeConfigEnv)
            if isNode || base == "claude" {
                procArgs = readProcArgs2Data(pid: entry.pid).map(parseProcArgs2) ?? ([], .unreadable)
            } else {
                procArgs = ([], .unset)
            }

            guard let agentName = isAgentExecutable(entry.comm, args: procArgs.args) else {
                continue
            }

            let configDir: ClaudeConfigEnv = agentName == "claude" ? procArgs.claudeConfigDir : .unset

            candidates.append(Candidate(entry: entry, agentName: agentName, claudeConfigDir: configDir))
        }

        let candidateNameByPid = Dictionary(uniqueKeysWithValues: candidates.map { ($0.entry.pid, $0.agentName) })
        var skippedClaudePids: Set<pid_t> = []
        var discovered: [DiscoveredAgent] = []
        var nextCPUTimes: [pid_t: Double] = [:]
        var cpuMoods: [pid_t: PetMood] = [:]
        var herdrActivities: [String: HooklessActivity] = [:]
        var nextTranscriptCache: [String: CachedTranscriptTail] = [:]
        var nextPathCache: [TranscriptPathCacheKey: URL] = [:]

        for candidate in candidates {
            let pid = candidate.entry.pid
            let ppid = candidate.entry.ppid
            let cwd = processWorkingDirectory(pid: pid) ?? ""

            if candidate.agentName == "claude",
               shouldSkipClaude(configDir: candidate.claudeConfigDir, processCwd: cwd, excludedKeys: excludedKeys) {
                skippedClaudePids.insert(pid)
                continue
            }

            if hasAncestor(in: skippedClaudePids, startingFrom: ppid, parentByPid: parentByPid, maxDepth: 12) {
                continue
            }

            if candidateNameByPid[ppid] == candidate.agentName {
                continue
            }

            let ancestors = ancestorChain(startingFrom: ppid, parentByPid: parentByPid, maxDepth: maxHookedAncestorDepth)
            let probe = DiscoveredAgent(pid: pid, name: candidate.agentName, cwd: cwd, mood: .idle, ancestors: ancestors)
            if AgentRoster.claimedWithoutActivity(probe, hooked: hooked, herdr: herdr, hookedKinds: HerdrService.hookedKinds) {
                continue
            }

            let activity: HooklessActivity? = if readHooklessActivity && candidate.agentName == "claude" {
                HooklessAgentActivityReader.readActivity(
                    pid: pid,
                    agentName: candidate.agentName,
                    configDirEnv: candidate.claudeConfigDir,
                    processCwd: cwd,
                    processStart: ClaudeProcessSessionReader.processStart(pid: pid),
                    excludedKeys: excludedKeys,
                    optInEnabled: readHooklessActivity,
                    previousTranscriptCache: previousTranscriptCache,
                    nextTranscriptCache: &nextTranscriptCache,
                    previousPathCache: previousPathCache,
                    nextPathCache: &nextPathCache
                )
            } else {
                nil
            }

            let cpuSeconds = processCPUTimeSeconds(pid: pid)
            if let cpuSeconds {
                nextCPUTimes[pid] = cpuSeconds
            }
            let cpuDelta: Double
            if let current = cpuSeconds, let previous = previousCPUTimes[pid] {
                cpuDelta = max(0, current - previous)
            } else {
                cpuDelta = 0
            }

            let cpuMood = mood(cpuDelta: cpuDelta, interval: interval)
            cpuMoods[pid] = cpuMood

            discovered.append(DiscoveredAgent(
                pid: pid,
                name: candidate.agentName,
                cwd: cwd,
                mood: activity?.mood ?? cpuMood,
                activity: activity,
                ancestors: ancestors
            ))
        }

        // Activity of agents that sit in an unhooked Herdr pane is published by session id, not as a process.
        let hookedPanes = Set(hooked.compactMap(\.herdrPaneId))
        let herdrSessionIds = Set(herdr.filter { !hookedPanes.contains($0.paneId) }.compactMap(\.sessionId))
        for agent in discovered {
            if let activity = agent.activity, let sessionId = activity.sessionId, herdrSessionIds.contains(sessionId) {
                herdrActivities[sessionId] = activity
            }
        }

        let claimed = AgentRoster.claim(
            hooked: hooked,
            herdr: herdr,
            herdrActivity: { _ in nil },
            discovered: discovered,
            hookedKinds: HerdrService.hookedKinds,
            livePids: Set(parentByPid.keys)
        )
        return ScanResult(
            agents: claimed.processes,
            cpuTimes: nextCPUTimes,
            cpuMoods: cpuMoods,
            herdrActivities: herdrActivities,
            transcriptCache: nextTranscriptCache,
            transcriptPathCache: nextPathCache
        )
    }

    nonisolated private static func ancestorChain(startingFrom firstParent: pid_t, parentByPid: [pid_t: pid_t], maxDepth: Int) -> [pid_t] {
        var chain: [pid_t] = []
        var current = firstParent
        for _ in 0..<maxDepth {
            guard current > 1, !chain.contains(current) else { break }
            chain.append(current)
            guard let next = parentByPid[current] else { break }
            current = next
        }
        return chain
    }

    nonisolated private static func isDescendant(_ pid: pid_t, of ancestorPid: pid_t, parentByPid: [pid_t: pid_t]) -> Bool {
        hasAncestor(in: [ancestorPid], startingFrom: parentByPid[pid] ?? 0, parentByPid: parentByPid, maxDepth: 64)
    }

    nonisolated private static func hasAncestor(
        in targets: Set<pid_t>,
        startingFrom firstParent: pid_t,
        parentByPid: [pid_t: pid_t],
        maxDepth: Int
    ) -> Bool {
        guard !targets.isEmpty else { return false }
        var current = firstParent
        var visited: Set<pid_t> = []
        for _ in 0..<maxDepth {
            guard current > 1, visited.insert(current).inserted else { return false }
            if targets.contains(current) { return true }
            guard let next = parentByPid[current] else { return false }
            current = next
        }
        return false
    }

    nonisolated private static func readProcArgs2Data(pid: pid_t) -> Data? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size: size_t = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        return Data(buffer.prefix(size))
    }

    nonisolated private static func processWorkingDirectory(pid: pid_t) -> String? {
        var vnodeInfo = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        let result = proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &vnodeInfo, size)
        guard result == size else { return nil }
        return withUnsafePointer(to: vnodeInfo.pvi_cdir.vip_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { cStr in
                String(cString: cStr)
            }
        }
    }

    nonisolated private static func processCPUTimeSeconds(pid: pid_t) -> Double? {
        var taskInfo = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.size)
        let result = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, size)
        guard result == size else { return nil }
        let totalTicks = Double(taskInfo.pti_total_user) + Double(taskInfo.pti_total_system)
        return totalTicks * machTimebaseSecondsPerTick
    }
}
