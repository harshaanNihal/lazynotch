import AppKit
import Observation
import SwiftUI

/// A message any local script can push to the notch over lazyNotch's socket:
/// `printf '{"signal":{"title":"Build done","url":"http://localhost:3000"}}' | nc -U "$HOME/Library/Application Support/lazyNotch/lazynotch.sock"`
struct Signal: Identifiable, Equatable, Sendable {
    enum Level: String, Sendable { case info, alert }

    let id = UUID()
    let title: String
    let detail: String?
    let url: URL?
    let level: Level
    let receivedAt: Date

    private struct Wire: Decodable {
        struct Body: Decodable {
            let title: String
            let detail: String?
            let url: String?
            let level: String?
        }
        let signal: Body
    }

    /// Nil unless `data` is a signal message; hook events fall through to their own decoder.
    nonisolated static func decode(_ data: Data, now: Date = Date()) -> Signal? {
        guard let body = try? JSONDecoder().decode(Wire.self, from: data).signal else { return nil }
        let title = body.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        // Only web links: a signal must never be able to open a file or launch an app.
        let url = body.url.flatMap(URL.init(string:)).flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil }
        return Signal(
            title: String(title.prefix(80)),
            detail: body.detail.map { String($0.prefix(200)) },
            url: url,
            level: Level(rawValue: body.level ?? "") ?? .info,
            receivedAt: now
        )
    }
}

@MainActor
@Observable
final class SignalStore {
    static let shared = SignalStore()

    static let maxKept = 4
    static let lifetime: TimeInterval = 30 * 60

    /// The MCP notify tool's old limit, now shared by the socket path: 10 signals a minute.
    static let rateLimitPerMinute = 10
    static let rateLimitWindow: TimeInterval = 60

    private(set) var signals: [Signal] = []
    private var accepted: [Date] = []
    private let playSound: @MainActor () -> Void

    init(playSound: @escaping @MainActor () -> Void = { AttentionDelivery.signalArrived() }) {
        self.playSound = playSound
    }

    /// Every signal, socket or MCP, arrives here; past the limit it is dropped. Returns whether it was kept.
    @discardableResult
    func receive(_ signal: Signal, now: Date = Date()) -> Bool {
        accepted = accepted.filter { now.timeIntervalSince($0) < Self.rateLimitWindow }
        guard accepted.count < Self.rateLimitPerMinute else { return false }
        accepted.append(now)
        signals = Array(([signal] + signals.filter { now.timeIntervalSince($0.receivedAt) < Self.lifetime }).prefix(Self.maxKept))
        playSound()
        return true
    }

    func dismiss(_ id: UUID) {
        signals.removeAll { $0.id == id }
    }
}

/// Recent signals as small pills; an alert takes the fault colour (amber is only for an agent that needs you), clicking opens its link.
struct SignalPills: View {
    let signals: [Signal]
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(signals) { signal in
                    pill(signal)
                }
            }
        }
    }

    private func pill(_ signal: Signal) -> some View {
        let tint = signal.level == .alert ? TerminalColors.red : NightPalette.glowInk
        let label = HStack(spacing: 6) {
            if signal.url != nil {
                Image(systemName: "link").panelIcon(size: 10, weight: .semibold).foregroundColor(tint)
            } else {
                Circle().fill(tint).frame(width: 6, height: 6)
            }
            Text(signal.title)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
        }
        return HStack(spacing: 2) {
            if let url = signal.url {
                Button(action: { NSWorkspace.shared.open(url) }) { label.widenHitArea(h: 4, v: 5) }
                    .buttonStyle(PressableButtonStyle())
            } else {
                label
            }
            Button(action: { SignalStore.shared.dismiss(signal.id) }) {
                Image(systemName: "xmark")
                    .panelIcon(size: 8, weight: .bold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "Dismiss"))
        }
        .help(signal.detail ?? signal.title)
    }
}
