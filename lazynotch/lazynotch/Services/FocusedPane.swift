import AppKit
import Observation
import SwiftUI

/// Is the user already looking at the pane an agent runs in? Anything uncertain answers `.unknown`, and the alert fires as today.
nonisolated enum FocusedPane {
    enum State: Equatable, Sendable { case focused, notFocused, unknown }

    /// Herdr's `focused` flag from `agent list`; a missing agent or flag is unknown.
    static func herdr(focusedFlag: Bool?) -> State {
        focusedFlag.map { $0 ? .focused : .notFocused } ?? .unknown
    }

    /// tmux `display-message -p -t <pane> '#{pane_active} #{window_active} #{session_attached}'`:
    /// focused only when the pane is its window's active pane, the window is its session's active one, and a client is attached.
    static let tmuxFormat = "#{pane_active} #{window_active} #{session_attached}"

    static func tmux(output: String) -> State {
        let parts = output.split(whereSeparator: \.isWhitespace).compactMap { Int($0) }
        guard parts.count == 3 else { return .unknown }
        return parts[0] == 1 && parts[1] == 1 && parts[2] > 0 ? .focused : .notFocused
    }

    /// `kitty @ ls`: the window must be focused inside a focused OS window.
    static func kitty(lsOutput: Data, windowId: String) -> State {
        guard let id = Int(windowId),
              let osWindows = (try? JSONSerialization.jsonObject(with: lsOutput)) as? [[String: Any]] else { return .unknown }
        for os in osWindows {
            for tab in os["tabs"] as? [[String: Any]] ?? [] {
                for window in tab["windows"] as? [[String: Any]] ?? [] where window["id"] as? Int == id {
                    let focused = window["is_focused"] as? Bool, osFocused = os["is_focused"] as? Bool
                    guard let focused, let osFocused else { return .unknown }
                    return focused && osFocused ? .focused : .notFocused
                }
            }
        }
        return .unknown
    }

    /// `wezterm cli list-clients --format json`: any client whose focused pane is this one.
    static func wezterm(clientsOutput: Data, pane: String) -> State {
        guard let id = Int(pane),
              let clients = (try? JSONSerialization.jsonObject(with: clientsOutput)) as? [[String: Any]],
              !clients.isEmpty else { return .unknown }
        let focusedIds = clients.compactMap { $0["focused_pane_id"] as? Int }
        guard !focusedIds.isEmpty else { return .unknown }
        return focusedIds.contains(id) ? .focused : .notFocused
    }

    /// A terminal in front is necessary; the pane check only runs after it.
    static func decide(terminalInFront: Bool, pane: () -> State) -> State {
        terminalInFront ? pane() : .notFocused
    }

    /// Herdr, tmux and WezTerm report their own active pane, not whether its window is in front. Their answer counts only
    /// when the app in front can be that window; behind an editor it is unknown, so the alert fires.
    static func canTrustPane(_ target: TerminalTarget, frontBundleId: String?) -> Bool {
        switch target {
        case .herdr, .tmux: frontBundleId.map { !TerminalFocusDetector.editorBundleIds.contains($0) } ?? false
        case .wezterm: frontBundleId == "com.github.wez.wezterm"
        default: true
        }
    }

    /// What `check` needs, captured on the main thread so the check itself can run anywhere.
    struct Probe: Sendable {
        let target: TerminalTarget
        let terminalInFront: Bool
        let frontBundleId: String?
        let herdrFlag: Bool?
    }

    /// True when the setting is on and the session's pane is the one in front. Never blocks the main thread;
    /// a slow or failed check answers unknown, which alerts as before.
    @MainActor
    static func shouldStayQuiet(session: SessionData?) async -> Bool {
        guard !CaptureMode.isOn, AppSettings.stayQuietInPane(), let session else { return false }  // capture mode asks no terminal which pane is focused
        return await state(of: session) == .focused
    }

    @MainActor
    static func state(of session: SessionData) async -> State {
        let target = TerminalBackends.target(herdrPaneId: session.herdrPaneId, terminal: session.terminal)
        var flag: Bool?
        if case .herdr(let id) = target { flag = HerdrService.shared.unhookedAgents.first { $0.paneId == id }?.focused }
        let probe = Probe(target: target, terminalInFront: TerminalFocusDetector.isTerminalFocused(),
                          frontBundleId: NSWorkspace.shared.frontmostApplication?.bundleIdentifier, herdrFlag: flag)
        return await bounded(timeout: timeout(for: target)) { check(probe) }
    }

    static func timeout(for target: TerminalTarget) -> TimeInterval {
        switch target {
        case .iterm, .appleTerminal: 1.5
        default: 0.5
        }
    }

    /// Runs the blocking `work` off the main thread and answers `.unknown` if it takes longer than `timeout`.
    static func bounded(timeout: TimeInterval, _ work: @escaping @Sendable () -> State) async -> State {
        await withCheckedContinuation { continuation in
            let once = Once(continuation)
            DispatchQueue.global(qos: .userInitiated).async { once.resume(work()) }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout) { once.resume(.unknown) }
        }
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<State, Never>?
        init(_ continuation: CheckedContinuation<State, Never>) { self.continuation = continuation }
        func resume(_ state: State) {
            lock.lock(); defer { lock.unlock() }
            continuation?.resume(returning: state)
            continuation = nil
        }
    }

    /// Blocking: call off the main thread.
    static func check(_ probe: Probe) -> State {
        decide(terminalInFront: probe.terminalInFront) {
            guard canTrustPane(probe.target, frontBundleId: probe.frontBundleId) else { return .unknown }
            return switch probe.target {
            case .herdr:
                // Reuses the 5 s poll; a flag up to 5 s old can only be wrong right after a pane switch.
                herdr(focusedFlag: probe.herdrFlag)
            case .tmux(let socket, let pane):
                run("tmux", ["-S", socket, "display-message", "-p", "-t", pane, tmuxFormat])
                    .map { tmux(output: String(decoding: $0, as: UTF8.self)) } ?? .unknown
            case .kitty(let listenOn, let windowId):
                run("kitty", ["@", "--to", listenOn, "ls"], extraPaths: ["/Applications/kitty.app/Contents/MacOS/kitty"])
                    .map { kitty(lsOutput: $0, windowId: windowId) } ?? .unknown
            case .wezterm(let socket, let pane):
                run("wezterm", ["cli", "list-clients", "--format", "json"],
                    extraPaths: ["/Applications/WezTerm.app/Contents/MacOS/wezterm"],
                    extra: socket.map { ["WEZTERM_UNIX_SOCKET": $0] } ?? [:])
                    .map { wezterm(clientsOutput: $0, pane: pane) } ?? .unknown
            case .iterm(let sessionId):
                appleScriptState(TerminalBackends.isItermSessionFocused(sessionId: sessionId))
            case .appleTerminal(let tty):
                appleScriptState(TerminalBackends.isAppleTerminalTabFocused(tty: tty))
            case .appOnly:
                .unknown
            }
        }
    }

    /// nil (setting off, app not running, denied, timed out) is unknown.
    static func appleScriptState(_ focused: Bool?) -> State {
        focused.map { $0 ? .focused : .notFocused } ?? .unknown
    }

    private static func run(_ name: String, _ arguments: [String], extraPaths: [String] = [], extra: [String: String] = [:]) -> Data? {
        guard let path = TerminalBackends.resolveExecutable(named: name, extraPaths: extraPaths),
              let result = runProcessWithStatus(
                executablePath: path, arguments: arguments,
                environment: TerminalBackends.cleanEnvironment(extra: extra), commandTimeout: 0.4
              ), result.status == 0 else { return nil }
        return result.stdout
    }
}

/// One quiet beat for the closed-notch creature when an alert was skipped because you are already in that pane.
@MainActor
@Observable
final class QuietDip {
    static let shared = QuietDip()
    private(set) var count = 0
    func fire() { count += 1 }
}

private struct QuietDipModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dipped = false

    func body(content: Content) -> some View {
        content
            .offset(y: dipped ? 1.5 : 0)
            .onChange(of: QuietDip.shared.count) {
                guard let animation = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) else { return }
                withAnimation(animation) { dipped = true }
                Task {
                    try? await Task.sleep(for: .milliseconds(140))
                    withAnimation(animation) { dipped = false }
                }
            }
    }
}

extension View {
    func quietDip() -> some View { modifier(QuietDipModifier()) }
}
