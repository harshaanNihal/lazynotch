import AppKit
import Foundation

struct AttentionEvent: Equatable, Sendable {
    let sessionKey: ProviderSessionKey
    let agentTitle: String
    let toolSummary: String?
    let timestamp: Date
    /// A fresh transition into waiting is never swallowed by the cooldown; reminders and repeats are.
    var isNewWait = false
}

@MainActor
final class AttentionAnnouncer {
    static let shared = AttentionAnnouncer()

    nonisolated static let sessionCooldown: TimeInterval = 10
    nonisolated static let groupWindow: TimeInterval = 2
    nonisolated static let groupThreshold = 3

    private var lastAnnouncedAt: [ProviderSessionKey: Date] = [:]
    private var pendingEvents: [AttentionEvent] = []
    private var flushTask: Task<Void, Never>?

    private init() {}

    func recordWaiting(session: SessionData, isNewWait: Bool = false, now: Date = Date()) {
        let event = AttentionEvent(
            sessionKey: session.sessionKey,
            agentTitle: session.projectName,
            toolSummary: Self.toolSummary(for: session),
            timestamp: now,
            isNewWait: isNewWait
        )
        pendingEvents.append(event)
        scheduleFlushIfNeeded()
    }

    private func scheduleFlushIfNeeded() {
        guard flushTask == nil else { return }
        flushTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.groupWindow))
            self?.flushPendingEvents()
        }
    }

    private func flushPendingEvents() {
        flushTask = nil
        guard !pendingEvents.isEmpty else { return }
        let batch = pendingEvents
        pendingEvents = []

        for message in Self.announcements(events: batch, lastAnnouncedAt: &lastAnnouncedAt, isQuiet: CallQuiet.shared.isQuiet) {
            postAnnouncement(message)
        }
    }

    private func postAnnouncement(_ message: String) {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    nonisolated static func announcements(events: [AttentionEvent], isQuiet: Bool = false) -> [String] {
        var lastAnnouncedAt: [ProviderSessionKey: Date] = [:]
        return announcements(events: events, lastAnnouncedAt: &lastAnnouncedAt, isQuiet: isQuiet)
    }

    nonisolated static func announcements(
        events: [AttentionEvent],
        lastAnnouncedAt: inout [ProviderSessionKey: Date],
        isQuiet: Bool = false
    ) -> [String] {
        let sorted = events.sorted { $0.timestamp < $1.timestamp }
        var eligible: [AttentionEvent] = []

        for event in sorted {
            if !event.isNewWait, let last = lastAnnouncedAt[event.sessionKey],
               event.timestamp.timeIntervalSince(last) < sessionCooldown {
                continue
            }
            lastAnnouncedAt[event.sessionKey] = event.timestamp
            eligible.append(event)
        }

        guard !eligible.isEmpty else { return [] }
        if isQuiet {
            let waiting = Set(eligible.map(\.sessionKey)).count
            return [waiting == 1 ? String(localized: "An agent needs you") : String(localized: "\(waiting) agents need you")]
        }

        var result: [String] = []
        var index = 0

        while index < eligible.count {
            let windowStart = eligible[index].timestamp
            var windowEnd = index + 1
            while windowEnd < eligible.count,
                  eligible[windowEnd].timestamp.timeIntervalSince(windowStart) <= groupWindow {
                windowEnd += 1
            }

            let cluster = eligible[index..<windowEnd]
            if cluster.count >= groupThreshold {
                result.append(String(localized: "\(cluster.count) agents need you"))
            } else {
                for event in cluster {
                    result.append(individualAnnouncement(for: event))
                }
            }
            index = windowEnd
        }

        return result
    }

    nonisolated private static func individualAnnouncement(for event: AttentionEvent) -> String {
        let summary = event.toolSummary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if summary.isEmpty {
            return String(localized: "\(event.agentTitle) needs approval")
        }
        return String(localized: "\(event.agentTitle) needs approval: \(summary)")
    }

    private static func toolSummary(for session: SessionData) -> String? {
        if let question = session.pendingQuestions.first {
            return question.question
        }
        return session.recentEvents.last(where: { $0.tool != nil })?.tool
    }
}
