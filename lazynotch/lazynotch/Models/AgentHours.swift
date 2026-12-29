import Foundation

/// One continuous period of agent activity for a single session.
nonisolated struct AgentActivityInterval: Equatable, Sendable {
    let sessionId: String
    let provider: AgentProvider
    let start: Date
    let end: Date
}

/// Hourly agent-hours grid over up to the last 7 local calendar days.
nonisolated struct AgentHoursReport: Equatable, Sendable {
    nonisolated struct HourCell: Equatable, Sendable {
        let dayIndex: Int
        let hour: Int
        let minutes: Double
        let maxAgents: Int

        var hours: Double { minutes / 60.0 }
        var isLit: Bool { minutes > 0 }
    }

    nonisolated struct DayRow: Equatable, Sendable, Identifiable {
        let dayStart: Date
        let cells: [HourCell]
        let totalMinutes: Double

        var totalHours: Double { totalMinutes / 60.0 }
        var id: Date { dayStart }
    }

    nonisolated struct Peak: Equatable, Sendable {
        let dayStart: Date
        let hour: Int
        let minutes: Double
        let agents: Int
    }

    static let maxDays = 7
    static let hoursPerDay = 24

    let days: [DayRow]
    let maxCellMinutes: Double
    let totalMinutes: Double
    let peak: Peak?
    let busiestDay: DayRow?
    let hasMissingTranscriptHistory: Bool

    var dayCount: Int { days.count }
    var totalHours: Double { totalMinutes / 60.0 }
    var isEmpty: Bool { totalMinutes <= 0 }

    /// Normalizes a cell's activity into `0...1` relative to the week's peak hour.
    func intensity(for cell: HourCell) -> Double {
        guard cell.minutes > 0, maxCellMinutes > 0 else { return 0 }
        return min(1, max(0, cell.minutes / maxCellMinutes))
    }

    /// Groups sorted or unsorted per-turn timestamps of one session into active intervals.
    /// Consecutive events within `maxGap` stay part of one run; isolated or short turns receive
    /// at least `minimumTurnDuration` so single-sample turns are represented honestly.
    static func intervals(
        fromTimestamps timestamps: [Date],
        sessionId: String,
        provider: AgentProvider,
        maxGap: TimeInterval = 5 * 60,
        minimumTurnDuration: TimeInterval = 60
    ) -> [AgentActivityInterval] {
        guard !timestamps.isEmpty else { return [] }
        let sorted = timestamps.sorted()
        var result: [AgentActivityInterval] = []
        var runStart = sorted[0]
        var runEnd = sorted[0]

        for timestamp in sorted.dropFirst() {
            if timestamp.timeIntervalSince(runEnd) <= maxGap {
                runEnd = timestamp
            } else {
                let adjustedEnd = max(runEnd, runStart.addingTimeInterval(minimumTurnDuration))
                result.append(AgentActivityInterval(
                    sessionId: sessionId,
                    provider: provider,
                    start: runStart,
                    end: adjustedEnd
                ))
                runStart = timestamp
                runEnd = timestamp
            }
        }

        let finalEnd = max(runEnd, runStart.addingTimeInterval(minimumTurnDuration))
        result.append(AgentActivityInterval(
            sessionId: sessionId,
            provider: provider,
            start: runStart,
            end: finalEnd
        ))
        return result
    }

    /// Buckets `intervals` into local-time hour slots over `dayCount` calendar days ending at `now`.
    /// Overlapping intervals across distinct sessions add together; overlapping intervals within the
    /// same `(provider, sessionId)` are coalesced first so one session cannot double-count itself.
    static func make(
        intervals: [AgentActivityInterval],
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent,
        dayCount: Int = AgentHoursReport.maxDays,
        hasMissingTranscriptHistory: Bool = false
    ) -> AgentHoursReport {
        let clampedDays = max(1, min(maxDays, dayCount))
        let todayStart = calendar.startOfDay(for: now)
        let dayStarts: [Date] = (0..<clampedDays).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: todayStart)
        }
        guard let windowStart = dayStarts.first,
              let windowEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) else {
            return AgentHoursReport(
                days: [],
                maxCellMinutes: 0,
                totalMinutes: 0,
                peak: nil,
                busiestDay: nil,
                hasMissingTranscriptHistory: hasMissingTranscriptHistory
            )
        }

        let coalesced = coalesceBySession(intervals, windowStart: windowStart, windowEnd: windowEnd)

        var minutesGrid = Array(
            repeating: Array(repeating: 0.0, count: hoursPerDay),
            count: dayStarts.count
        )
        var maxAgentsGrid = Array(
            repeating: Array(repeating: 0, count: hoursPerDay),
            count: dayStarts.count
        )
        let dayIndexByStart = Dictionary(
            uniqueKeysWithValues: dayStarts.enumerated().map { ($0.element, $0.offset) }
        )

        var cursor = windowStart
        while cursor < windowEnd {
            guard let hourInterval = calendar.dateInterval(of: .hour, for: cursor),
                  hourInterval.end > cursor else {
                break
            }
            let slotStart = max(hourInterval.start, windowStart)
            let slotEnd = min(hourInterval.end, windowEnd)
            let dayStart = calendar.startOfDay(for: hourInterval.start)
            let hour = calendar.component(.hour, from: hourInterval.start)

            if let dayIndex = dayIndexByStart[dayStart], (0..<hoursPerDay).contains(hour), slotEnd > slotStart {
                var slotMinutes = 0.0
                var events: [(time: Date, delta: Int)] = []

                for interval in coalesced where interval.end > slotStart && interval.start < slotEnd {
                    let overlapStart = max(interval.start, slotStart)
                    let overlapEnd = min(interval.end, slotEnd)
                    let seconds = overlapEnd.timeIntervalSince(overlapStart)
                    guard seconds > 0 else { continue }
                    slotMinutes += seconds / 60.0
                    events.append((overlapStart, 1))
                    events.append((overlapEnd, -1))
                }

                if slotMinutes > 0 {
                    minutesGrid[dayIndex][hour] += slotMinutes
                    let concurrent = maxConcurrentAgents(events: events)
                    maxAgentsGrid[dayIndex][hour] = max(maxAgentsGrid[dayIndex][hour], concurrent)
                }
            }

            cursor = hourInterval.end
        }

        var rows: [DayRow] = []
        var maxCellMinutes = 0.0
        var totalMinutes = 0.0
        var peak: Peak?
        var busiestDay: DayRow?

        for (dayIndex, dayStart) in dayStarts.enumerated() {
            var cells: [HourCell] = []
            var dayTotal = 0.0

            for hour in 0..<hoursPerDay {
                let mins = minutesGrid[dayIndex][hour]
                let agents = maxAgentsGrid[dayIndex][hour]
                let cell = HourCell(dayIndex: dayIndex, hour: hour, minutes: mins, maxAgents: agents)
                cells.append(cell)
                dayTotal += mins

                if mins > 0 {
                    if mins > maxCellMinutes {
                        maxCellMinutes = mins
                    }
                    let replacesPeak: Bool
                    if let currentPeak = peak {
                        if mins != currentPeak.minutes {
                            replacesPeak = mins > currentPeak.minutes
                        } else if agents != currentPeak.agents {
                            replacesPeak = agents > currentPeak.agents
                        } else {
                            replacesPeak = true
                        }
                    } else {
                        replacesPeak = true
                    }
                    if replacesPeak {
                        peak = Peak(dayStart: dayStart, hour: hour, minutes: mins, agents: agents)
                    }
                }
            }

            let row = DayRow(dayStart: dayStart, cells: cells, totalMinutes: dayTotal)
            rows.append(row)
            totalMinutes += dayTotal
            if dayTotal > 0 {
                if let currentBusiest = busiestDay {
                    if dayTotal >= currentBusiest.totalMinutes {
                        busiestDay = row
                    }
                } else {
                    busiestDay = row
                }
            }
        }

        return AgentHoursReport(
            days: rows,
            maxCellMinutes: maxCellMinutes,
            totalMinutes: totalMinutes,
            peak: peak,
            busiestDay: busiestDay,
            hasMissingTranscriptHistory: hasMissingTranscriptHistory
        )
    }

    private struct SessionKey: Hashable {
        let provider: AgentProvider
        let sessionId: String
    }

    private static func coalesceBySession(
        _ intervals: [AgentActivityInterval],
        windowStart: Date,
        windowEnd: Date
    ) -> [AgentActivityInterval] {
        var grouped: [SessionKey: [AgentActivityInterval]] = [:]
        for interval in intervals where interval.end > windowStart && interval.start < windowEnd && interval.end > interval.start {
            let clipped = AgentActivityInterval(
                sessionId: interval.sessionId,
                provider: interval.provider,
                start: max(interval.start, windowStart),
                end: min(interval.end, windowEnd)
            )
            grouped[SessionKey(provider: interval.provider, sessionId: interval.sessionId), default: []].append(clipped)
        }

        var merged: [AgentActivityInterval] = []
        for (key, list) in grouped {
            let sorted = list.sorted { $0.start < $1.start }
            var currentStart = sorted[0].start
            var currentEnd = sorted[0].end
            for item in sorted.dropFirst() {
                if item.start <= currentEnd {
                    currentEnd = max(currentEnd, item.end)
                } else {
                    merged.append(AgentActivityInterval(
                        sessionId: key.sessionId,
                        provider: key.provider,
                        start: currentStart,
                        end: currentEnd
                    ))
                    currentStart = item.start
                    currentEnd = item.end
                }
            }
            merged.append(AgentActivityInterval(
                sessionId: key.sessionId,
                provider: key.provider,
                start: currentStart,
                end: currentEnd
            ))
        }
        return merged
    }

    private static func maxConcurrentAgents(events: [(time: Date, delta: Int)]) -> Int {
        // Process ends (-1) before starts (+1) at identical timestamps so back-to-back runs stay at 1.
        let sorted = events.sorted { lhs, rhs in
            if lhs.time != rhs.time { return lhs.time < rhs.time }
            return lhs.delta < rhs.delta
        }
        var current = 0
        var best = 0
        for event in sorted {
            current += event.delta
            if current > best {
                best = current
            }
        }
        return best
    }
}

// MARK: - Formatting

extension AgentHoursReport {
    static func captionTitle(dayCount: Int) -> String {
        if dayCount >= maxDays {
            return String(localized: "Agent hours · last 7 days")
        }
        if dayCount == 1 {
            return String(localized: "Agent hours · last 1 day")
        }
        return String(localized: "Agent hours · last \(dayCount) days")
    }

    static func weekdayLabel(for date: Date, calendar: Calendar = .autoupdatingCurrent, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter.string(from: date)
    }

    static func hourText(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }

    static func formattedHours(_ hours: Double, locale: Locale = .current) -> String {
        let style = FloatingPointFormatStyle<Double>.number
            .precision(.fractionLength(1))
            .locale(locale)
        return hours.formatted(style)
    }

    static func peakText(_ peak: Peak, calendar: Calendar = .autoupdatingCurrent, locale: Locale = .current) -> String {
        let day = weekdayLabel(for: peak.dayStart, calendar: calendar, locale: locale)
        let hour = hourText(peak.hour)
        if peak.agents == 1 {
            return String(localized: "peak \(day) \(hour) · 1 agent")
        }
        return String(localized: "peak \(day) \(hour) · \(peak.agents) agents")
    }

    static func hoverText(
        for cell: HourCell,
        dayStart: Date,
        calendar: Calendar = .autoupdatingCurrent,
        locale: Locale = .current
    ) -> String {
        let day = weekdayLabel(for: dayStart, calendar: calendar, locale: locale)
        let hour = hourText(cell.hour)
        let formatted = formattedHours(cell.hours, locale: locale)
        return String(localized: "\(day) \(hour) · \(formatted) h")
    }

    func accessibilitySummary(calendar: Calendar = .autoupdatingCurrent, locale: Locale = .current) -> String {
        let scope = Self.captionTitle(dayCount: dayCount)
        guard !isEmpty, let peak, let busiestDay else {
            return String(localized: "\(scope): no activity recorded")
        }
        let totalText = Self.formattedHours(totalHours, locale: locale)
        let busiestName = Self.weekdayLabel(for: busiestDay.dayStart, calendar: calendar, locale: locale)
        let busiestHours = Self.formattedHours(busiestDay.totalHours, locale: locale)
        let peakLabel = Self.peakText(peak, calendar: calendar, locale: locale)
        return String(localized: "\(scope): \(totalText) hours total, busiest day \(busiestName) with \(busiestHours) hours, \(peakLabel)")
    }
}

// MARK: - Real Log Scanner

/// What the scanner remembers between runs: per log, the timestamps found so far and the offset to resume from.
nonisolated final class AgentHoursScanCache: @unchecked Sendable {
    struct FileState: Sendable {
        var size: Int64 = 0
        var mtime: Double = 0
        var offset: Int64 = 0
        var timestamps: [Date] = []
        var earliest: Date?
        var sawBeforeWindow = false
    }

    static let shared = AgentHoursScanCache()

    let scanLock = NSLock()
    // Guarded by scanLock, except lastReport.
    var windowStart: Date?
    var files: [String: FileState] = [:]

    private let reportLock = NSLock()
    private var report: AgentHoursReport?
    var lastReport: AgentHoursReport? {
        get { reportLock.withLock { report } }
        set { reportLock.withLock { report = newValue } }
    }
}

nonisolated enum AgentHoursScanner {
    struct Sources: Sendable {
        let claudeProjectsRoots: [URL]
        let codexRoots: [URL]
        let devinDatabaseURL: URL?
        let antigravitySamplesURL: URL?
        var antigravityTranscripts: AntigravityTranscripts?
        let approvalLogURL: URL?

        static func live(claudeProjectsRoots: [URL] = defaultClaudeProjectsRoots()) -> Sources {
            let home = FileManager.default.homeDirectoryForCurrentUser
            return Sources(
                claudeProjectsRoots: claudeProjectsRoots,
                codexRoots: [
                    home.appendingPathComponent(".codex/sessions", isDirectory: true),
                    home.appendingPathComponent(".codex/archived_sessions", isDirectory: true),
                ],
                devinDatabaseURL: home.appendingPathComponent(".local/share/devin/cli/sessions.db"),
                antigravitySamplesURL: AntigravityStatusline().samplesURL,
                antigravityTranscripts: AntigravityStatusline().isInstalled ? .shared : nil,
                approvalLogURL: ApprovalLog.defaultFileURL(home: home)
            )
        }

        static func defaultClaudeProjectsRoots() -> [URL] {
            let home = FileManager.default.homeDirectoryForCurrentUser
            let candidates = [
                ClaudeConfigDirectoryResolver.resolveWithoutProbing().appendingPathComponent("projects", isDirectory: true),
                home.appendingPathComponent(".claude/projects", isDirectory: true),
            ]
            return deduplicatedURLs(candidates)
        }

        static func deduplicatedURLs(_ urls: [URL]) -> [URL] {
            var seen = Set<String>()
            var unique: [URL] = []
            for url in urls {
                let path = url.standardizedFileURL.path
                if seen.insert(path).inserted {
                    unique.append(url)
                }
            }
            return unique
        }
    }

    private static let timestampMarker = LogLineMarker(#""timestamp""#)
    private static let claudeAssistantMarker = LogLineMarker(#""assistant""#)
    private static let claudeUserMarker = LogLineMarker(#""user""#)
    private static let codexEventMarker = LogLineMarker(#""event_msg""#)
    private static let codexResponseMarker = LogLineMarker(#""response_item""#)
    private static let codexTurnMarker = LogLineMarker(#""turn_context""#)

    /// Scans real transcripts, Antigravity samples, Devin messages, and approval logs (fallback only)
    /// for the last 7 local calendar days. Never invents values; if real timestamps start later than
    /// 6 days ago and no older logs exist, narrows `dayCount` to the days with real coverage.
    static func scan(
        sources: Sources,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent,
        earliestLedgerDayInWindow: Date? = nil,
        cache: AgentHoursScanCache = AgentHoursScanCache()
    ) -> AgentHoursReport {
        // One scan at a time: a rerun waits for the one in flight (cancelled or not) and then reuses its cache.
        cache.scanLock.lock()
        defer { cache.scanLock.unlock() }
        let report = scanLocked(sources: sources, now: now, calendar: calendar,
                                earliestLedgerDayInWindow: earliestLedgerDayInWindow, cache: cache)
        // A cancelled scan stopped early, so its report is partial and must not be shown again later.
        if !Task.isCancelled { cache.lastReport = report }
        return report
    }

    private static func scanLocked(
        sources: Sources,
        now: Date,
        calendar: Calendar,
        earliestLedgerDayInWindow: Date?,
        cache: AgentHoursScanCache
    ) -> AgentHoursReport {
        let todayStart = calendar.startOfDay(for: now)
        let sevenDayStart = calendar.date(byAdding: .day, value: -(AgentHoursReport.maxDays - 1), to: todayStart) ?? todayStart
        let windowEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? now
        let cutoffDay = CostLogLine.cutoffDay(forWindowStart: sevenDayStart, timeZone: calendar.timeZone)

        var intervals: [AgentActivityInterval] = []
        var sawHistoryBeforeWindow = false
        var earliestTimestamp: Date?
        var sessionsWithTranscripts = Set<String>()

        func noteTimestamp(_ date: Date) {
            if date < sevenDayStart {
                sawHistoryBeforeWindow = true
            }
            if let existing = earliestTimestamp {
                if date < existing { earliestTimestamp = date }
            } else {
                earliestTimestamp = date
            }
        }

        if cache.windowStart != sevenDayStart {
            cache.files = [:]
            cache.windowStart = sevenDayStart
        }
        var seenFiles = Set<String>()
        var keptStates: [String: AgentHoursScanCache.FileState] = [:]

        func scanLogs(
            in roots: [URL],
            provider: AgentProvider,
            prefilter: (UnsafeRawBufferPointer) -> Bool,
            validate: ([String: Any]) -> Date?
        ) {
            for log in CostLogFiles.list(in: roots) {
                if Task.isCancelled { return }
                let sessionKey = log.url.standardizedFileURL.path
                guard seenFiles.insert(sessionKey).inserted else { continue }
                if log.mtime < sevenDayStart.timeIntervalSince1970 {
                    sawHistoryBeforeWindow = true
                    continue
                }
                guard let state = fileState(
                    for: log, cache: cache, cutoffDay: cutoffDay, sevenDayStart: sevenDayStart,
                    prefilter: prefilter, validate: validate
                ) else { return }
                keptStates[sessionKey] = state
                if state.sawBeforeWindow { sawHistoryBeforeWindow = true }
                if let earliest = state.earliest { noteTimestamp(earliest) }
                if !state.timestamps.isEmpty {
                    sessionsWithTranscripts.insert(log.url.deletingPathExtension().lastPathComponent)
                    intervals.append(contentsOf: AgentHoursReport.intervals(
                        fromTimestamps: state.timestamps,
                        sessionId: sessionKey,
                        provider: provider
                    ))
                }
            }
        }

        // 1. Claude transcripts
        scanLogs(in: sources.claudeProjectsRoots, provider: .claude) { line in
            timestampMarker.occurs(in: line)
                && (claudeAssistantMarker.occurs(in: line) || claudeUserMarker.occurs(in: line))
        } validate: { obj in
            guard let type = obj["type"] as? String,
                  type == "assistant" || type == "user",
                  obj["isMeta"] as? Bool != true else { return nil }
            return (obj["timestamp"] as? String).flatMap(CostLogLine.date(fromTimestamp:))
        }

        // 2. Codex transcripts
        scanLogs(in: sources.codexRoots, provider: .codex) { line in
            timestampMarker.occurs(in: line)
                && (codexEventMarker.occurs(in: line) || codexResponseMarker.occurs(in: line) || codexTurnMarker.occurs(in: line))
        } validate: { obj in
            guard let type = obj["type"] as? String,
                  type == "event_msg" || type == "response_item" || type == "turn_context" else { return nil }
            return (obj["timestamp"] as? String).flatMap(CostLogLine.date(fromTimestamp:))
        }
        if Task.isCancelled {
            return AgentHoursReport.make(intervals: [], now: now, calendar: calendar)
        }
        cache.files = keptStates

        // 3. Devin SQLite database
        if let devinURL = sources.devinDatabaseURL, FileManager.default.fileExists(atPath: devinURL.path) {
            let devin = scanDevin(databaseURL: devinURL, windowStart: sevenDayStart, windowEnd: windowEnd)
            if devin.sawBeforeWindow { sawHistoryBeforeWindow = true }
            if let devinEarliest = devin.earliest { noteTimestamp(devinEarliest) }
            for (sessionId, times) in devin.bySession {
                sessionsWithTranscripts.insert(sessionId)
                intervals.append(contentsOf: AgentHoursReport.intervals(
                    fromTimestamps: times,
                    sessionId: sessionId,
                    provider: .devin
                ))
            }
        }

        // 4. Antigravity: its transcripts, then the statusline relay's samples for chats without one
        let chats = sources.antigravityTranscripts?.replies() ?? [:]
        for (chat, replies) in chats {
            sessionsWithTranscripts.insert(chat)
            for reply in replies { noteTimestamp(reply.time) }
            let times = replies.map(\.time).filter { $0 >= sevenDayStart && $0 < windowEnd }
            guard !times.isEmpty else { continue }
            intervals.append(contentsOf: AgentHoursReport.intervals(fromTimestamps: times, sessionId: chat, provider: .antigravity))
        }
        if let samplesURL = sources.antigravitySamplesURL {
            let samples = AntigravitySamples.read(samplesURL).filter { chats[$0.session] == nil }
            if !samples.isEmpty {
                var bySession: [String: [Date]] = [:]
                for sample in samples {
                    let date = Date(timeIntervalSince1970: sample.time)
                    noteTimestamp(date)
                    if date >= sevenDayStart && date < windowEnd {
                        bySession[sample.session, default: []].append(date)
                    }
                }
                for (sessionId, times) in bySession {
                    sessionsWithTranscripts.insert(sessionId)
                    intervals.append(contentsOf: AgentHoursReport.intervals(
                        fromTimestamps: times,
                        sessionId: sessionId,
                        provider: .antigravity
                    ))
                }
            }
        }

        // 5. ApprovalLog fallback for sessions lacking transcript timestamps
        if let approvalURL = sources.approvalLogURL {
            let log = ApprovalLog(fileURL: approvalURL)
            let records = log.recent(limit: 2000)
            var bySession: [SessionPair: [Date]] = [:]
            for record in records {
                noteTimestamp(record.time)
                guard record.time >= sevenDayStart && record.time < windowEnd else { continue }
                guard !sessionsWithTranscripts.contains(record.sessionId) else { continue }
                let costProvider = record.provider
                bySession[SessionPair(provider: costProvider, sessionId: record.sessionId), default: []].append(record.time)
            }
            for (pair, times) in bySession {
                intervals.append(contentsOf: AgentHoursReport.intervals(
                    fromTimestamps: times,
                    sessionId: pair.sessionId,
                    provider: pair.provider
                ))
            }
        }

        let resolvedDayCount: Int
        if sawHistoryBeforeWindow {
            resolvedDayCount = AgentHoursReport.maxDays
        } else if let earliestTimestamp {
            let earliestDay = calendar.startOfDay(for: earliestTimestamp)
            let delta = calendar.dateComponents([.day], from: earliestDay, to: todayStart).day ?? 0
            resolvedDayCount = max(1, min(AgentHoursReport.maxDays, delta + 1))
        } else {
            resolvedDayCount = AgentHoursReport.maxDays
        }

        let hasMissingTranscriptHistory: Bool
        if let earliestLedgerDayInWindow, let earliestTimestamp {
            let earliestTimestampDay = calendar.startOfDay(for: earliestTimestamp)
            hasMissingTranscriptHistory = earliestLedgerDayInWindow < earliestTimestampDay
        } else {
            hasMissingTranscriptHistory = earliestLedgerDayInWindow != nil && earliestTimestamp == nil
        }

        return AgentHoursReport.make(
            intervals: intervals,
            now: now,
            calendar: calendar,
            dayCount: resolvedDayCount,
            hasMissingTranscriptHistory: hasMissingTranscriptHistory
        )
    }

    private struct SessionPair: Hashable {
        let provider: AgentProvider
        let sessionId: String
    }

    /// The log's timestamps in the window. Unchanged logs come from the cache; a grown one reads only the new
    /// lines. Nil when cancelled. ponytail: assumes logs only grow, so a same-length rewrite is not noticed.
    private static func fileState(
        for log: CostLogFile,
        cache: AgentHoursScanCache,
        cutoffDay: [UInt8],
        sevenDayStart: Date,
        prefilter: (UnsafeRawBufferPointer) -> Bool,
        validate: ([String: Any]) -> Date?
    ) -> AgentHoursScanCache.FileState? {
        let path = log.url.standardizedFileURL.path
        var state = AgentHoursScanCache.FileState()
        if let cached = cache.files[path], cached.size <= log.size {
            if cached.size == log.size, cached.mtime == log.mtime { return cached }
            state = cached
        }
        if Task.isCancelled { return nil }
        state.offset = CostLogFiles.forEachLine(in: log.url, from: state.offset) { line in
            guard prefilter(line) else { return }
            if CostLogLine.isDated(line, before: cutoffDay) {
                state.sawBeforeWindow = true
                return
            }
            guard let obj = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any],
                  let date = validate(obj) else { return }
            if date < sevenDayStart {
                state.sawBeforeWindow = true
                return
            }
            if let existing = state.earliest {
                if date < existing { state.earliest = date }
            } else {
                state.earliest = date
            }
            state.timestamps.append(date)
        }
        state.size = log.size
        state.mtime = log.mtime
        return state
    }

    private static func scanDevin(
        databaseURL: URL,
        windowStart: Date,
        windowEnd: Date
    ) -> (bySession: [String: [Date]], earliest: Date?, sawBeforeWindow: Bool) {
        let countBeforeQuery = "SELECT EXISTS(SELECT 1 FROM message_nodes WHERE created_at < \(Int64(windowStart.timeIntervalSince1970)));"
        let sawBefore = CodexFileSystem.runSQLite(query: countBeforeQuery, databasePath: databaseURL.path) == "1"

        let marker = "lazynotch-devin-hours-end"
        let query = """
            SELECT COALESCE(json_extract(chat_message, '$.session_id'),
                            json_extract(chat_message, '$.thread_id'),
                            'devin'),
                   json_extract(chat_message, '$.metadata.created_at'),
                   created_at
            FROM message_nodes
            WHERE created_at >= \(Int64(windowStart.timeIntervalSince1970))
              AND created_at < \(Int64(windowEnd.timeIntervalSince1970))
              AND json_valid(chat_message)
              AND json_extract(chat_message, '$.role') IN ('user', 'assistant');
            SELECT '\(marker)';
            """
        guard let output = CodexFileSystem.runSQLite(query: query, databasePath: databaseURL.path) else {
            return ([:], nil, sawBefore)
        }
        var rows = output.split(separator: "\n")
        guard rows.last == marker[...] else { return ([:], nil, sawBefore) }
        rows.removeLast()

        var bySession: [String: [Date]] = [:]
        var earliest: Date?
        for row in rows {
            let fields = row.split(separator: Character(CodexFileSystem.sqliteSeparator), omittingEmptySubsequences: false)
                .map(String.init)
            guard fields.count == 3 else { continue }
            let generatedAt = ISO8601Timestamps.date(from: fields[1])
            guard let date = generatedAt ?? TimeInterval(fields[2]).map(Date.init(timeIntervalSince1970:)) else { continue }
            if let existing = earliest {
                if date < existing { earliest = date }
            } else {
                earliest = date
            }
            bySession[fields[0], default: []].append(date)
        }
        return (bySession, earliest, sawBefore)
    }
}
