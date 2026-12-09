import AppKit
import Observation

/// The last few plain-text clipboard entries. Kept in memory only, never written to disk.
@MainActor
@Observable
final class ClipboardHistory {
    static let shared = ClipboardHistory()

    nonisolated static let limit = 9
    /// Password managers mark copied secrets with these (nspasteboard.org).
    nonisolated static let skippedTypes: Set<String> = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"]

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private(set) var entries: [String] = []

    @ObservationIgnored private var lastChangeCount: Int?
    @ObservationIgnored private var timer: Timer?

    /// Starts polling the clipboard once a second. Safe to call repeatedly.
    func start() {
        guard timer == nil else { return }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer?.tolerance = 0.5
    }

    /// Stops polling and forgets every entry, e.g. when Rewrite is switched off.
    func stop() {
        timer?.invalidate()
        timer = nil
        entries = []
        lastChangeCount = nil
    }

    func record(_ text: String?, types: [String]) {
        guard Self.skippedTypes.isDisjoint(with: types),
              let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        let entry = String(text.prefix(AskStore.maxSourceLength))
        entries.removeAll { $0 == entry }
        entries.insert(entry, at: 0)
        if entries.count > Self.limit { entries.removeLast(entries.count - Self.limit) }
    }

    private func poll() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        record(pasteboard.string(forType: .string), types: (pasteboard.types ?? []).map(\.rawValue))
    }
}
