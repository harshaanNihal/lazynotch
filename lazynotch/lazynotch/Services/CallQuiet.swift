import CoreAudio
import Foundation
import Observation

/// Whether lazyNotch keeps names and sounds to itself: a call is on, or the user said so.
@MainActor
@Observable
final class CallQuiet {
    static let shared = CallQuiet()
    /// A mute can drop the microphone stream; quiet outlasts that.
    static let endDelay: TimeInterval = 10
    /// The listeners should report every change, but that is unproven for the input flag, and a missed call shows
    /// names on a shared screen. One flag read per audio process is cheap enough to repeat.
    private static let pollInterval: Duration = .seconds(5)
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var duringCalls: Bool {
        didSet {
            defaults.set(duringCalls, forKey: AppSettings.quietDuringCallsKey)
            if duringCalls {
                startWatching()
            } else {
                stopWatching()
                endCall()
                callUsers = []
                dismissed = []
                unusedSince = nil
            }
        }
    }
    /// "Quiet now". Not saved: a relaunch turns it off.
    var quietNow = false { didSet { revealed = false } }
    /// "Show" was pressed; lasts until the panel closes.
    var revealed = false
    private(set) var inCall = false

    var isQuiet: Bool { quietNow || (duringCalls && inCall) }
    /// The panel's content is replaced.
    var isHidden: Bool { isQuiet && !revealed }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let micUsers: @Sendable () -> [MicUser]
    /// The call processes in the last reading.
    @ObservationIgnored private var callUsers: Set<MicUser> = []
    /// Those the user said were "Not in a call": ignored until no call app has used the microphone for `endDelay`.
    @ObservationIgnored private var dismissed: Set<MicUser> = []
    /// Since when no call that counts, and no call app at all, has used the microphone.
    @ObservationIgnored private var silentSince: Date?
    @ObservationIgnored private var unusedSince: Date?
    /// The reading under way; there is never more than one.
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored private var readAgain = false
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var listened: Set<AudioObjectID> = []

    init(defaults: UserDefaults = .standard, micUsers: @escaping @Sendable () -> [MicUser] = { MicUse.users() }) {
        self.defaults = defaults
        self.micUsers = micUsers
        duringCalls = defaults.object(forKey: AppSettings.quietDuringCallsKey) as? Bool ?? true
    }

    /// Applies to the processes using the microphone now; a new call process starts quiet again.
    func notInACall() {
        dismissed = callUsers
        inCall = false
        silentSince = nil
    }

    /// One reading of the microphone, taken off the main thread: CoreAudio takes tens of milliseconds to answer.
    /// A request made while one is under way reads once more after it, so no change is missed.
    @discardableResult
    func refresh(now: Date? = nil) -> Task<Void, Never> {
        if let reading {
            readAgain = true
            return reading
        }
        let task = Task {
            repeat {
                readAgain = false
                guard duringCalls else { break }
                let isWatching = pollTask != nil
                let read = micUsers
                let (processes, users) = await Task.detached(priority: .utility) {
                    (isWatching ? MicUse.processes() : [], read())
                }.value
                // A result that arrives after the switch went off changes nothing.
                guard duringCalls else { break }
                if isWatching, pollTask != nil { listen(to: Set(processes)) }
                apply(users, now: now ?? Date())
            } while readAgain
            reading = nil
        }
        reading = task
        return task
    }

    /// Quiet starts at once and ends `endDelay` after the last call that counts lets go.
    private func apply(_ users: [MicUser], now: Date) {
        callUsers = Set(CallApps.callUsers(users, ownPID: ProcessInfo.processInfo.processIdentifier))
        if callUsers.isEmpty {
            let since = unusedSince ?? now
            unusedSince = since
            if now.timeIntervalSince(since) >= Self.endDelay { dismissed = [] }
        } else {
            unusedSince = nil
        }
        if !callUsers.isSubset(of: dismissed) {
            silentSince = nil
            if !inCall {
                revealed = false
                inCall = true
            }
        } else if inCall {
            let since = silentSince ?? now
            silentSince = since
            if now.timeIntervalSince(since) >= Self.endDelay { endCall() }
        }
    }

    private func endCall() {
        silentSince = nil
        inCall = false
        if !quietNow { revealed = false }
    }

    /// Only the shared instance may watch: CoreAudio's callback reports to it.
    func startWatching() {
        guard self === Self.shared, duringCalls, pollTask == nil, !CaptureMode.isOn, !Self.isRunningTests else { return }
        MicUse.listen(true, to: AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh()
                try? await Task.sleep(for: Self.pollInterval, tolerance: .seconds(1))
            }
        }
    }

    private func stopWatching() {
        guard pollTask != nil else { return }
        pollTask?.cancel()
        pollTask = nil
        MicUse.listen(false, to: AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
        listen(to: [])
    }

    private func listen(to processes: Set<AudioObjectID>) {
        for gone in listened.subtracting(processes) { MicUse.listen(false, to: gone, kAudioProcessPropertyIsRunningInput) }
        for new in processes.subtracting(listened) { MicUse.listen(true, to: new, kAudioProcessPropertyIsRunningInput) }
        listened = processes
    }
}
