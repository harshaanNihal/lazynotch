import Foundation
import os

/// When lazyNotch last reached each host, held in memory since launch so the Privacy ledger can show it.
nonisolated enum NetworkReceipts {
    private static let store = OSAllocatedUnfairLock<[String: Date]>(initialState: [:])

    /// Called as a request is sent, whether or not it succeeds.
    static func note(_ url: URL?, at date: Date = Date()) {
        guard let host = url?.host else { return }
        store.withLock { $0[host] = date }
    }

    static func lastContact(host: String) -> Date? {
        store.withLock { $0[host] }
    }

    /// "4 min. ago", or "not since launch" when nothing was sent this run.
    static func receipt(host: String, now: Date, locale: Locale = .current) -> String {
        guard let date = lastContact(host: host) else { return String(localized: "not since launch") }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: min(date, now), relativeTo: now)
    }
}
