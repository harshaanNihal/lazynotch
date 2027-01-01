import AppKit
import AVFoundation
import Carbon.HIToolbox
import Observation
import SwiftUI

nonisolated enum VoiceState: Equatable, Sendable {
    case idle, starting
    case listening(text: String, level: Float, startedAt: Date)
    case finishing(text: String)
    case done
    case message(String)
    /// A message or an answer for an agent: counting down, or waiting for Return when `until` is nil (Esc stops
    /// either), being written (nothing can), written.
    case sending(text: String, until: Date?)
    case delivering(text: String)
    case sent(String)
}

/// What a two-key hold reaches in Control the Mac. The defaults do nothing, and nothing is built while it is off.
struct MacControlHooks {
    var isOn: () -> Bool = { false }
    var isAsking: () -> Bool = { false }
    /// The hold started: fix the app and window.
    var begin: () -> Void = {}
    var finish: (String) -> Void = { _ in }
    /// Ends a job quietly.
    var drop: () -> Void = {}
    /// Esc.
    var stop: () -> Void = {}
    /// Both keys went down or came up, for a card's "hold to say yes".
    var keys: (Bool) -> Void = { _ in }

    static var live: Self {
        Self(
            isOn: { UserDefaults.standard.bool(forKey: MacControlStore.switchKey) },
            isAsking: { MacControlStore.isCreated && MacControlStore.shared.isAsking },
            begin: { MacControlStore.shared.begin() },
            finish: { MacControlStore.shared.finish($0) },
            drop: { if MacControlStore.isCreated { MacControlStore.shared.drop() } },
            stop: { if MacControlStore.isCreated { MacControlStore.shared.stop() } },
            keys: { if MacControlStore.isCreated { MacControlStore.shared.keys(down: $0) } }
        )
    }
}

/// One dictation from key down to typed words. Built on first use, so an off extension costs nothing.
@MainActor
@Observable
final class VoiceStore {
    static let languageKey = "voiceLanguage"
    static let tidyKey = "voiceTidyWithClaude"
    static let talkKey = "voiceTalkToAgents"
    static let iTermKey = "voiceTypesIntoITerm"
    static let autoSendKey = "voiceSendsByItself"
    /// Return is taken from every app while words wait for it, so they do not wait forever.
    static let returnLimit: Duration = .seconds(20)
    static let countdown: Duration = .milliseconds(2400)
    static let maximumLength: Duration = .seconds(120)
    static let finishLimit: Duration = .seconds(3)
    static let keyPoll: Duration = .milliseconds(250)
    static let doneLingers: Duration = .seconds(1)
    static let messageLingers: Duration = .milliseconds(2500)

    /// Everything the store reaches outside itself, so tests need no microphone, keyboard or clock.
    struct Environment {
        /// Nil below macOS 26.
        var listener: () -> VoiceListening?
        var inserter: VoiceInserter
        var tidy: (String) async -> String?
        var tidyIsOn: () -> Bool
        /// The message to show instead of listening, or nil when both permissions are granted.
        var missingPermission: () -> String?
        var isSecureInput: () -> Bool
        var frontApp: () -> pid_t?
        var isKeyDown: (VoiceKey) -> Bool
        var talkIsOn: () -> Bool
        var chooseAgent: () -> VoiceAgentChoice
        var checkAgent: (ProviderSessionKey) -> VoiceAgentChoice
        var send: (String, VoiceAgent, @escaping @MainActor () -> VoiceAgent?) async -> VoiceSendResult
        var secondsSinceOtherInput: () -> TimeInterval
        var now: () -> Date
        var setEscape: (Bool) -> Void
        var sleep: (Duration) async throws -> Void
        var present: (VoiceState) -> Void
        var control = MacControlHooks()
        /// Off: the words wait for Return instead of the countdown.
        var sendsByItself: () -> Bool = { true }
        var setReturn: (Bool) -> Void = { _ in }
        /// Names are hidden for a call: the band would show the agent and its question on a shared screen.
        var namesAreHidden: () -> Bool = { false }
        var chooseQuestion: () -> VoiceQuestionChoice = { .none }
        var isStillAsked: (VoiceQuestion) -> Bool = { _ in false }
        var answer: (VoiceQuestion, String) -> Bool = { _, _ in false }
    }

    static let shared: VoiceStore = {
        isCreated = true
        return VoiceStore(.live)
    }()
    private(set) static var isCreated = false

    /// Off: stop the work. Never builds the store to do it.
    static func stopIfCreated() {
        guard isCreated else { return }
        shared.stop()
    }

    static func escapeIfCreated() {
        guard isCreated else { return }
        shared.cancelInProgress()
    }

    static func confirmIfCreated() {
        guard isCreated else { return }
        shared.confirm()
    }

    /// The card or the panel came or went: the same state, drawn again.
    func redraw() {
        environment.present(state)
    }

    private(set) var state = VoiceState.idle {
        didSet { environment.present(state) }
    }
    /// The words so far.
    private(set) var heard = ""
    /// How long the last dictation was, once it is over.
    private(set) var length: TimeInterval = 0

    /// Who the words are for; nil when they are typed at the cursor or answer a question.
    private(set) var agent: VoiceAgent?
    /// The question the words answer. They are never typed anywhere.
    private(set) var question: VoiceQuestion?

    /// Both keys are held: the words are a job for Control the Mac.
    private(set) var isControlling = false

    @ObservationIgnored private var key = VoiceKey.option
    @ObservationIgnored private var heldSince = Date.distantPast
    @ObservationIgnored private let environment: Environment
    @ObservationIgnored private var monitor: VoiceKeyMonitor?
    @ObservationIgnored private var listener: VoiceListening?
    /// The app the words are for: the one in front when the hold began, in case another takes over while speaking.
    @ObservationIgnored private var target: pid_t?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    /// Bumped on every reset, so work left over from an earlier dictation changes nothing.
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var awaitsReturn = false

    /// Who the band names: nobody while names are hidden, when only the user's own words show.
    var shownAgent: VoiceAgent? { environment.namesAreHidden() ? nil : agent }
    var shownQuestion: VoiceQuestion? { environment.namesAreHidden() ? nil : question }

    init(_ environment: Environment) {
        self.environment = environment
    }

    /// Pictures only: the band in one of its states. Nothing listens and nothing is sent.
    func showSample(_ name: String?) {
        let agentKey = ProviderSessionKey(provider: .claude, rawSessionId: "sample")
        switch name {
        case "typing":
            heard = "Move the meeting to Friday"
            state = .listening(text: heard, level: 0.5, startedAt: environment.now().addingTimeInterval(-4))
        case "agent":
            agent = VoiceAgent(key: agentKey, name: "web-app", isFinished: true, target: .appOnly, processId: nil, processStartedAt: nil)
            heard = "Run the tests again"
            state = .sending(text: heard, until: nil)
        case "answer":
            question = VoiceQuestion(key: agentKey, requestId: "sample", name: "web-app", question: "Which form should stay?", options: [])
            heard = "The new one"
            state = .sending(text: heard, until: nil)
        default: break
        }
    }

    // MARK: - Switch

    /// Runs at launch too, so it never prompts.
    func start() {
        guard !CaptureMode.isOn else { return showSample(ProcessInfo.processInfo.environment["NOTCHDECK_VOICE"]) }
        if monitor == nil {
            monitor = VoiceKeyMonitor(
                isCommandOn: environment.talkIsOn, isControlOn: environment.control.isOn,
                onControl: { [weak self] in self?.handleControl($0) }
            ) { [weak self] key, action in
                self?.handle(key, action)
            }
        }
        monitor?.start()
        prepareModel()
    }

    func prepareModel() {
        guard #available(macOS 26, *) else { return }
        let language = UserDefaults.standard.string(forKey: Self.languageKey) ?? ""
        Task { await VoiceListener.prepare(language: language) }
    }

    func stop() {
        monitor?.stop()
        monitor = nil
        environment.control.drop()
        cancel()
    }

    // MARK: - Keys

    private func handle(_ key: VoiceKey, _ action: VoiceKeyDetector.Action) {
        switch action {
        case .arm: break
        case .start: hold(key)
        case .finish: if key == self.key, !isControlling { release() }
        // Only while still speaking: typing é after letting go must not drop the text being finished.
        case .cancel: if key == self.key, isHeld, !isControlling { cancel() }
        }
    }

    func handleControl(_ action: VoiceKeyDetector.Action) {
        switch action {
        case .arm: environment.control.keys(true)
        // With a card up, the two keys are its yes, not a new job.
        case .start: if !environment.control.isAsking() { holdControl() }
        case .finish:
            environment.control.keys(false)
            if isControlling { release() }
        case .cancel:
            environment.control.keys(false)
            if isControlling, isHeld { cancel() }
        }
    }

    /// The second key came: a dictation already started changes into a job, keeping its words.
    private func holdControl() {
        guard isHeld else { return hold(.option, forControl: true) }
        guard !isControlling else { return }
        isControlling = true
        agent = nil
        question = nil
        environment.setEscape(false)
        environment.control.begin()
    }

    private var isHeld: Bool {
        switch state {
        case .starting, .listening: true
        default: false
        }
    }

    /// A key has been held long enough. A new hold drops a message still counting down.
    func hold(_ key: VoiceKey = .option, forControl: Bool = false) {
        guard forControl || key == .option || environment.talkIsOn() else { return }
        switch state {
        case .idle, .done, .message, .sent, .sending: break
        default: return
        }
        reset()
        environment.control.drop()
        isControlling = false
        self.key = key
        heldSince = environment.now()
        agent = nil
        heard = ""
        length = 0
        guard !environment.isSecureInput() else { return show(Self.secureMessage) }
        if let missing = environment.missingPermission() { return show(missing) }
        var chosen: VoiceAgent?
        var asked: VoiceQuestion?
        if key == .command, !forControl {
            guard !environment.namesAreHidden() else { return show(String(localized: "Names are hidden. Open the panel and click Show.")) }
            switch environment.chooseQuestion() {
            case .question(let found): asked = found
            case .refused(let why): return show(why)
            case .none:
                switch environment.chooseAgent() {
                case .agent(let found): chosen = found
                case .none(let why): return show(why)
                }
            }
        }
        guard let listener = environment.listener() else { return }
        agent = chosen
        question = asked
        self.listener = listener
        target = environment.frontApp()
        isControlling = forControl
        state = .starting
        // Not while the two keys are held: Option-Command-Esc is Force Quit.
        if forControl { environment.control.begin() } else { environment.setEscape(true) }
        let session = session
        run { store in
            do {
                try await listener.start(
                    onText: { [weak store] in store?.hear($0, session: session) },
                    onLevel: { [weak store] in store?.level($0, session: session) },
                    onFailure: { [weak store] in store?.fail(session: session) }
                )
            } catch {
                guard session == store.session else { return }
                store.reset()
                store.show(error.localizedDescription)
                return
            }
            guard session == store.session else { return listener.cancel() }
            store.state = .listening(text: store.heard, level: 0, startedAt: Date())
        }
        run { store in
            // A key-up can be lost; a microphone left on is worse than a dictation cut short.
            while session == store.session, store.isHeld {
                guard (try? await store.environment.sleep(Self.keyPoll)) != nil else { return }
                guard session == store.session else { return }
                if store.wasShortcut { return store.cancel() }
                let isStillDown = store.isControlling
                    ? VoiceKey.allCases.allSatisfy(store.environment.isKeyDown)
                    : store.environment.isKeyDown(store.key)
                if !isStillDown { return store.release() }
            }
        }
        run { store in
            guard (try? await store.environment.sleep(Self.maximumLength)) != nil, session == store.session else { return }
            store.finish(atLimit: true)
        }
    }

    /// The key was let go.
    func release() {
        switch state {
        case .starting: cancel()
        case .listening:
            guard !wasShortcut else { return cancel() }
            if isControlling { environment.setEscape(true) }
            finish(atLimit: false)
        default: break
        }
    }

    /// Esc, or another key while speaking.
    func cancelInProgress() {
        environment.control.stop()
        switch state {
        case .starting, .listening, .finishing, .sending: cancel()
        default: break
        }
    }

    /// Right ⌘ was part of a shortcut the monitors may not have seen: another app came forward, or a key or click
    /// arrived since it went down.
    private var wasShortcut: Bool {
        guard key == .command || isControlling else { return false }
        let held = environment.now().timeIntervalSince(heldSince) + VoiceKeyDetector.holdDelay / .seconds(1)
        return environment.frontApp() != target || environment.secondsSinceOtherInput() < held
    }

    // MARK: - Steps

    private func hear(_ text: String, session: Int) {
        guard session == self.session else { return }
        heard = text
        switch state {
        case .listening(_, let level, let startedAt): state = .listening(text: text, level: level, startedAt: startedAt)
        case .finishing: state = .finishing(text: text)
        default: break
        }
    }

    private func level(_ level: Float, session: Int) {
        guard session == self.session, case .listening(let text, _, let startedAt) = state else { return }
        state = .listening(text: text, level: level, startedAt: startedAt)
    }

    private func fail(session: Int) {
        // After letting go the microphone is already closed: finishing keeps the words it has.
        guard session == self.session, isHeld else { return }
        reset()
        show(String(localized: "The microphone stopped. Try again."))
    }

    private func finish(atLimit: Bool) {
        guard case .listening(_, _, let startedAt) = state, let listener else { return }
        length = Date().timeIntervalSince(startedAt)
        state = .finishing(text: heard)
        let session = session
        run { store in
            let final = await store.within(Self.finishLimit) { await listener.finish() }
            guard session == store.session else { return }
            if final == nil { listener.cancel() }
            store.listener = nil
            var text = Self.oneLine(final ?? store.heard)
            if store.isControlling {
                if atLimit { return store.show(String(localized: "Stopped at 2 minutes")) }
                store.reset()
                store.isControlling = false
                store.state = .idle
                if text.isEmpty { store.environment.control.drop() } else { store.environment.control.finish(text) }
                return
            }
            guard !text.isEmpty else {
                store.reset()
                store.state = .idle
                return
            }
            // Before tidying and typing: an answer is word for word, and only ever goes to its card.
            if store.question != nil {
                guard !atLimit else { return store.keepAtLimit(text) }
                return store.countDown(text)
            }
            if store.agent == nil, store.environment.tidyIsOn(), VoiceTidy.isWorthIt(text) {
                let spoken = text
                let reply = await store.within(VoiceTidy.timeLimit) { [environment = store.environment] in
                    await environment.tidy(spoken)
                }
                guard session == store.session else { return }
                text = VoiceTidy.accept(reply.map(Self.oneLine), for: spoken) ?? spoken
            }
            if store.agent != nil, !atLimit {
                store.countDown(text)
            } else {
                store.deliver(text, atLimit: atLimit)
            }
        }
    }

    private func deliver(_ text: String, atLimit: Bool) {
        environment.setEscape(false)
        if atLimit {
            keepAtLimit(text)
        } else if environment.isSecureInput() || environment.frontApp() != target {
            environment.inserter.copy(text)
            show(String(localized: "Copied"))
        } else {
            // The space keeps the next dictation from running into this one.
            environment.inserter.paste(text + " ")
            heard = text
            state = .done
            close(after: Self.doneLingers)
        }
    }

    private func keepAtLimit(_ text: String) {
        environment.setEscape(false)
        environment.inserter.copy(text)
        show(String(localized: "Stopped at 2 minutes. Copied to the clipboard."))
    }

    private func countDown(_ text: String) {
        heard = text
        let session = session
        guard environment.sendsByItself() else { return waitForReturn(text) }
        state = .sending(text: text, until: environment.now().addingTimeInterval(Self.countdown / .seconds(1)))
        run { store in
            guard (try? await store.environment.sleep(Self.countdown)) != nil, session == store.session else { return }
            await store.submit(text, session: session)
        }
    }

    private func waitForReturn(_ text: String) {
        // Return is never taken while names are hidden: the card it would answer can't be seen.
        guard !environment.namesAreHidden() else { return giveUp(text, String(localized: "Not sent. Copied.")) }
        awaitsReturn = true
        environment.setReturn(true)
        state = .sending(text: text, until: nil)
        let session = session
        run { store in
            guard (try? await store.environment.sleep(Self.returnLimit)) != nil, session == store.session,
                  store.awaitsReturn else { return }
            store.giveUp(text, String(localized: "Not sent. Copied."))
        }
        run { store in
            // Return goes back at once when the words can't be sent from here anymore.
            while session == store.session, store.awaitsReturn {
                guard (try? await store.environment.sleep(Self.keyPoll)) != nil, session == store.session,
                      store.awaitsReturn else { return }
                if store.environment.namesAreHidden() || !store.environment.talkIsOn() {
                    return store.giveUp(text, String(localized: "Not sent. Copied."))
                }
                if let question = store.question, !store.environment.isStillAsked(question) {
                    return store.giveUp(text, String(localized: "That question isn't waiting anymore. Copied."))
                }
            }
        }
    }

    private func giveUp(_ text: String, _ message: String) {
        reset()
        environment.inserter.copy(text)
        show(message)
    }

    /// Return, while words wait for it.
    func confirm() {
        guard awaitsReturn, case .sending(let text, _) = state else { return }
        awaitsReturn = false
        environment.setReturn(false)
        let session = session
        run { await $0.submit(text, session: session) }
    }

    private func submit(_ text: String, session: Int) async {
        guard session == self.session else { return }
        guard !environment.namesAreHidden() else { return giveUp(text, String(localized: "Not sent. Copied.")) }
        if let question {
            answer(question, with: text)
        } else if let agent {
            await send(text, to: agent, session: session)
        }
    }

    private func answer(_ question: VoiceQuestion, with text: String) {
        guard environment.talkIsOn() else { return cancel() }
        environment.setEscape(false)
        guard environment.answer(question, text) else {
            environment.inserter.copy(text)
            return show(String(localized: "Couldn't answer. The question may be gone. Copied."))
        }
        state = .sent(question.name)
        close(after: Self.doneLingers)
    }

    private func send(_ text: String, to agent: VoiceAgent, session: Int) async {
        // Read again before every write: the agent, the switches, and that nothing has stopped this.
        let stillThere: @MainActor () -> VoiceAgent? = { [weak self] in
            guard let self, session == self.session, environment.talkIsOn(),
                  case .agent(let now) = environment.checkAgent(agent.key), now.target == agent.target else { return nil }
            return now
        }
        var result = VoiceSendResult.notAttempted
        if stillThere() != nil {
            state = .delivering(text: text)
            environment.setEscape(false)
            result = await environment.send(text, agent, stillThere)
        }
        guard session == self.session else { return }
        environment.setEscape(false)
        guard result != .sent else {
            state = .sent(agent.name)
            return close(after: Self.doneLingers)
        }
        environment.inserter.copy(text)
        let message = switch result {
        case .uncertain where environment.namesAreHidden(): String(localized: "Check the agent. Copied.")
        case .uncertain: String(localized: "Check \(agent.name). Copied.")
        case .denied: String(localized: "Allow iTerm2 under Automation in System Settings. Copied.")
        default: String(localized: "Couldn't send. Copied.")
        }
        show(message)
    }

    private func cancel() {
        dropControl()
        reset()
        if state != .idle { state = .idle }
    }

    /// Ends whatever is running and releases the microphone; the caller sets the next state.
    private func reset() {
        session += 1
        tasks.forEach { $0.cancel() }
        tasks = []
        listener?.cancel()
        listener = nil
        question = nil
        awaitsReturn = false
        environment.setReturn(false)
        environment.setEscape(false)
    }

    private func dropControl() {
        guard isControlling else { return }
        isControlling = false
        environment.control.drop()
    }

    private func show(_ message: String) {
        dropControl()
        agent = nil
        question = nil
        state = .message(message)
        close(after: Self.messageLingers)
    }

    private func close(after delay: Duration) {
        let session = session
        run { store in
            guard (try? await store.environment.sleep(delay)) != nil, session == store.session else { return }
            store.state = .idle
        }
    }

    private func run(_ work: @escaping @MainActor (VoiceStore) async -> Void) {
        tasks.append(Task { [weak self] in
            guard let self else { return }
            await work(self)
        })
    }

    /// The work's result, or nil after `limit`. Neither is waited for once the other wins, so a slow wind-down
    /// costs the user nothing.
    private func within(_ limit: Duration, _ work: @escaping @MainActor () async -> String?) async -> String? {
        let (stream, first) = AsyncStream.makeStream(of: String?.self)
        let job = Task { first.yield(await work()) }
        let timer = Task { [sleep = environment.sleep] in
            guard (try? await sleep(limit)) != nil else { return }
            first.yield(nil)
        }
        defer {
            job.cancel()
            timer.cancel()
        }
        for await result in stream { return result }
        return nil
    }

    /// No newline ever reaches the paste: in a terminal it would submit.
    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static var secureMessage: String {
        String(localized: "Secure typing is on, so voice typing can't type here")
    }
}

extension VoiceStore.Environment {
    static var live: Self {
        let band = VoiceBandPanel()
        CardVoice.shared.onCardsChange = { if VoiceStore.isCreated { VoiceStore.shared.redraw() } }
        return Self(
            listener: {
                guard #available(macOS 26, *) else { return nil }
                return VoiceListener(language: UserDefaults.standard.string(forKey: VoiceStore.languageKey) ?? "")
            },
            inserter: VoiceInserter(
                pasteboard: .general,
                sendPaste: VoiceInserter.sendCommandV,
                sleep: { try await Task.sleep(for: $0) }
            ),
            tidy: { try? await Extensions.askClaude(system: VoiceTidy.systemPrompt, user: $0) },
            tidyIsOn: { UserDefaults.standard.bool(forKey: VoiceStore.tidyKey) },
            missingPermission: {
                if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
                    return String(localized: "Allow the microphone in Voice typing settings")
                }
                if !ModifierDoubleTapService.isTrusted() {
                    return String(localized: "Allow Accessibility in Voice typing settings")
                }
                return nil
            },
            isSecureInput: { IsSecureEventInputEnabled() },
            frontApp: { NSWorkspace.shared.frontmostApplication?.processIdentifier },
            isKeyDown: VoiceKeyMonitor.isDown,
            talkIsOn: { UserDefaults.standard.bool(forKey: VoiceStore.talkKey) },
            chooseAgent: { VoiceAgents.live.choose() },
            checkAgent: { VoiceAgents.live.check(key: $0) },
            send: { await VoiceSender.live.send($0, to: $1, stillThere: $2) },
            secondsSinceOtherInput: { VoiceKeyMonitor.secondsSinceOtherInput() },
            now: { Date() },
            setEscape: { VoiceEscapeKey.shared.set($0) },
            sleep: { try await Task.sleep(for: $0) },
            present: { state in
                let question = VoiceStore.shared.question
                CardVoice.shared.answer = VoiceQuestions.cardAnswer(question, state)
                // The card shows the words itself, and its "You answered" line once it is gone.
                var isOnCard = false
                if let question, NotchPanelManager.shared.isExpanded {
                    if case .sent = state {
                        isOnCard = true
                    } else {
                        isOnCard = CardVoice.shared.openCard?.requestId == question.requestId
                    }
                }
                band.present(state, isHidden: isOnCard)
            },
            control: .live,
            sendsByItself: { UserDefaults.standard.object(forKey: VoiceStore.autoSendKey) as? Bool ?? true },
            setReturn: { VoiceEscapeKey.returnKey.set($0) },
            namesAreHidden: { CallQuiet.shared.isHidden },
            chooseQuestion: { VoiceQuestions.live.choose() },
            isStillAsked: { VoiceQuestions.live.isStillAsked($0) },
            answer: {
                SessionStore.shared.answerQuestionByVoice(sessionKey: $0.key, requestId: $0.requestId, text: $1)
            }
        )
    }
}
