import AppKit
import Carbon.HIToolbox
import Observation

nonisolated struct MacControlApp: Equatable, Sendable {
    var pid: pid_t
    var bundle: String
    var name: String
}

/// What is about to happen, built by code from the window and never from the model's words.
nonisolated struct MacControlCard: Equatable, Sendable {
    struct Row: Equatable, Sendable {
        var label: String
        var text: String
    }

    var app: String
    var rows: [Row]
    /// The real name of the button, or what the step does when it isn't a press.
    var button: String
    var isSend = false
    /// Set while a Send is counting down.
    var sendsAt: Date?
    var isAutoSendOn = false
}

nonisolated struct MacControlStepLine: Equatable, Sendable {
    var text: String
    var isDone = false
}

nonisolated enum MacControlState: Equatable, Sendable {
    case idle
    case thinking(request: String)
    case working(request: String, lines: [MacControlStepLine])
    case asking(MacControlCard)
    case done(String, canUndo: Bool)
    case message(String)
}

/// One job from the words to the last read-back. Built on the first two-key hold, so a switch that is off costs nothing.
@MainActor
@Observable
final class MacControlStore {
    static let switchKey = "voiceControlsMac"
    static let modeKey = "voiceControlBeforeSending"
    static let limitKey = "voiceControlJobsPerDay"
    static let countKey = "voiceControlJobs"

    static let timeLimit: Duration = .seconds(60)
    static let autoSend: Duration = .seconds(4)
    static let cardExpires: Duration = .seconds(30)
    static let approveHold: Duration = .milliseconds(800)
    /// Long enough to see the frame before the step, and for the app to settle after it.
    static let pace: Duration = .milliseconds(350)
    static let settle: Duration = .milliseconds(300)
    static let messageLingers: Duration = .seconds(4)
    static let undoLingers: Duration = .seconds(8)
    static let framePoll: Duration = .milliseconds(200)

    /// Everything the job reaches outside itself, so tests need no app, key, network or clock.
    struct Environment {
        var access: any MacControlAccessing
        var key: () -> String?
        var ask: (_ key: String, _ system: String, _ user: String) async throws -> String
        var isOn: () -> Bool
        var isSecureInput: () -> Bool
        var frontApp: () -> MacControlApp?
        /// Opens or closes the one app with that name and returns it, or nil when there isn't exactly one.
        var appCommand: (_ isOpen: Bool, _ name: String) -> String?
        var language: (_ bundle: String) -> String
        var secondsSinceOtherInput: () -> TimeInterval
        var isChordDown: () -> Bool
        var defaults: UserDefaults
        var now: () -> Date
        var sleep: (Duration) async throws -> Void
        var setEscape: (Bool) -> Void
        var present: (MacControlState) -> Void
        /// The frame on the item, in Accessibility's screen points; nil hides it.
        var highlight: (CGRect?) -> Void
    }

    static let shared: MacControlStore = {
        isCreated = true
        return MacControlStore(.live)
    }()
    private(set) static var isCreated = false

    private(set) var state = MacControlState.idle {
        didSet { environment.present(state) }
    }

    @ObservationIgnored private let environment: Environment
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    /// Bumped on every reset, so a late reply changes nothing.
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var job = Job()
    @ObservationIgnored private var answer: AsyncStream<Bool>.Continuation?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var holdTimer: Task<Void, Never>?
    @ObservationIgnored private var frameWatch: Task<Void, Never>?

    private struct Job {
        var app: MacControlApp?
        var window: Task<Int?, Never>?
        var id = 0
        var snapshot = MacControlSnapshot()
        var mode = MacControlRisk.Mode.ask
        /// Keys and clicks before this are the user's own; any after it stops the job.
        var inputSince = Date.distantPast
        var deadline = Date.distantFuture
        /// What each field should say now.
        var values: [Int: String] = [:]
        var changes: [(id: Int, before: String, after: String)] = []
        /// Text went into a Mail body that already had some, which code can't prove was only a signature.
        var sendMustAsk = false
        /// Mail's body can't be put back, so a job that typed into it offers no Undo.
        var typedBody = false
    }

    private struct Stopped: Error {}

    init(_ environment: Environment) {
        self.environment = environment
    }

    var isAsking: Bool {
        if case .asking = state { true } else { false }
    }

    private var isRunning: Bool {
        switch state {
        case .thinking, .working, .asking: true
        default: false
        }
    }

    // MARK: - Start and stop

    /// The hold started: the app and its window are fixed now.
    func begin() {
        reset()
        if state != .idle { state = .idle }
        let app = environment.frontApp()
        job.app = app
        job.inputSince = environment.now()
        // Only an app on the list is ever touched.
        guard let app, MacControlCore.apps[app.bundle] != nil else { return }
        let access = environment.access
        job.window = Task {
            guard !Task.isCancelled else { return nil }
            await access.reset()
            return await access.focusedWindow(of: app.pid)
        }
    }

    /// The keys were let go with this request.
    func finish(_ request: String) {
        environment.setEscape(true)
        job.deadline = environment.now().addingTimeInterval(Self.timeLimit / .seconds(1))
        job.mode = mode
        let session = session
        run { store in await store.work(request, session: session) }
        run { store in
            guard (try? await store.environment.sleep(Self.timeLimit)) != nil, session == store.session,
                  store.isRunning else { return }
            store.fail(.tooLong)
        }
    }

    /// Esc.
    func stop() {
        let wasRunning = isRunning
        let ended = job
        reset()
        if wasRunning {
            end(String(localized: "Stopped"), ended)
        } else if state != .idle {
            state = .idle
        }
    }

    /// Something else took over, or the switch went off.
    func drop() {
        reset()
        if state != .idle { state = .idle }
    }

    private func reset() {
        session += 1
        answer?.finish()
        answer = nil
        timer?.cancel()
        holdTimer?.cancel()
        tasks.forEach { $0.cancel() }
        tasks = []
        job.window?.cancel()
        job = Job()
        environment.setEscape(false)
        unframe()
    }

    // MARK: - The card's answers

    var mode: MacControlRisk.Mode {
        MacControlRisk.Mode(rawValue: environment.defaults.string(forKey: Self.modeKey) ?? "") ?? .ask
    }

    /// The card's button.
    func approve() {
        guard isAsking else { return }
        // This click is on lazyNotch's own panel, not in the app.
        job.inputSince = environment.now()
        answer?.yield(true)
    }

    func refuse() {
        guard isAsking else { return }
        answer?.yield(false)
    }

    /// The same two keys, pressed after the card appeared and held.
    func keys(down: Bool) {
        holdTimer?.cancel()
        guard down, isAsking, answer != nil else { return }
        let session = session
        holdTimer = Task { [weak self, environment] in
            guard (try? await environment.sleep(Self.approveHold)) != nil, !Task.isCancelled, let self,
                  session == self.session, isAsking, environment.isChordDown() else { return }
            // Scrolling the card first was for the card, as with a click on its button.
            job.inputSince = environment.now()
            answer?.yield(true)
        }
    }

    /// The switch on the card. Off stops a countdown at once; on counts from the next job.
    func setAutoSend(_ isOn: Bool) {
        environment.defaults.set((isOn ? MacControlRisk.Mode.auto : .ask).rawValue, forKey: Self.modeKey)
        guard case .asking(var card) = state, answer != nil else { return }
        job.inputSince = environment.now()
        card.isAutoSendOn = isOn
        if !isOn, card.sendsAt != nil {
            card.sendsAt = nil
            expire(after: Self.cardExpires, saying: false)
        }
        state = .asking(card)
    }

    private func expire(after delay: Duration, saying yes: Bool) {
        timer?.cancel()
        let session = session
        timer = Task { [weak self, environment] in
            guard (try? await environment.sleep(delay)) != nil, !Task.isCancelled, let self,
                  session == self.session else { return }
            answer?.yield(yes)
        }
    }

    // MARK: - The job

    private func work(_ request: String, session: Int) async {
        do {
            try await perform(request, session: session)
        } catch let problem as MacControlProblem {
            if session == self.session { fail(problem) }
        } catch {
            // Stopped: whoever stopped it has said why.
        }
    }

    private func perform(_ request: String, session: Int) async throws {
        if let command = MacControlCore.appCommand(request), let name = environment.appCommand(command.isOpen, command.name) {
            return finished(command.isOpen ? String(localized: "Opened \(name)") : String(localized: "Asked \(name) to close"))
        }
        guard !environment.isSecureInput() else { throw MacControlProblem.secureInput }
        guard let app = job.app else { throw MacControlProblem.noWindow }
        guard MacControlCore.apps[app.bundle] != nil else { throw MacControlProblem.notAllowed(app.name) }
        guard let key = environment.key(), !key.isEmpty else { throw MacControlProblem.noKey }
        state = .thinking(request: request)
        guard let window = await job.window?.value else { throw MacControlProblem.noWindow }
        try alive(session)
        job.id = window
        try await check(session)

        let isMail = app.bundle == MacControlCore.mail
        guard let snapshot = await environment.access.read(window, isMail: isMail) else { throw MacControlProblem.noWindow }
        if isMail, !snapshot.elements.contains(where: { $0.identifier == MacControlCore.mailSubject }) {
            throw MacControlProblem.mailWindow
        }
        guard snapshot.isUsable else { throw MacControlProblem.tooBig }
        job.snapshot = snapshot
        try await check(session)
        guard takeJob() else { throw MacControlProblem.dailyLimit }

        let (list, shown) = MacControlCore.list(snapshot, bundle: app.bundle)
        let reply = try await environment.ask(
            key, MacControlCore.systemPrompt, "Request: \(request)\nWindow \"\(snapshot.title)\":\n\(list)"
        )
        try await check(session)
        let plan = try MacControlCore.plan(from: reply, shown: shown)
        try await carryOut(plan, request: request, shown: shown, app: app, session: session)
    }

    private func carryOut(
        _ plan: MacControlPlan, request: String, shown: [Int: MacControlElement], app: MacControlApp, session: Int
    ) async throws {
        let access = environment.access
        let language = environment.language(app.bundle)
        var lines = plan.steps.map { MacControlStepLine(text: line($0, shown: shown, app: app, language: language)) }
        state = .working(request: request, lines: lines)
        var focusBeforePress: Int?
        var pressed: MacControlElement?

        for (index, planned) in plan.steps.enumerated() {
            try await check(session)
            switch planned.step {
            case .press(let id):
                guard let listed = shown[id] else { throw MacControlProblem.notUnderstood }
                let element = try await same(listed)
                let verdict = MacControlRisk.verdict(
                    element, bundle: app.bundle, language: language, modelSays: planned.isRisky,
                    mode: job.mode, recipientIsReadable: await canSendAlone(app)
                )
                if verdict != .go {
                    try await confirmCard(
                        element, button: element.name,
                        isSend: MacControlRisk.isSend(element, bundle: app.bundle, language: language, modelSays: planned.isRisky),
                        countsDown: verdict == .countdown, app: app, session: session
                    )
                    state = .working(request: request, lines: lines)
                }
                try await show(id, session: session)
                _ = try await same(listed)
                focusBeforePress = await access.focusedElement(of: app.pid, in: job.id)?.id
                try await check(session)
                guard await access.press(id) else { throw MacControlProblem.changed }
                pressed = element
                try await environment.sleep(Self.settle)
            case .fill(let id, let text), .append(let id, let text):
                guard let listed = shown[id] else { throw MacControlProblem.notUnderstood }
                if planned.isRisky { try await confirmEdit(listed, app: app, session: session) }
                if listed.isWebArea {
                    var isAppend = false
                    if case .append = planned.step { isAppend = true }
                    try await typeBody(text, into: listed, isAppend: isAppend, app: app, session: session)
                } else {
                    try await edit(planned.step, listed: listed, session: session)
                }
                if planned.isRisky { state = .working(request: request, lines: lines) }
            case .replace(let id, _, _):
                guard let listed = shown[id] else { throw MacControlProblem.notUnderstood }
                if planned.isRisky { try await confirmEdit(listed, app: app, session: session) }
                try await edit(planned.step, listed: listed, session: session)
                if planned.isRisky { state = .working(request: request, lines: lines) }
            case .type(let text, let confirm):
                try await typeNew(
                    text, confirm: confirm, isRisky: planned.isRisky, after: focusBeforePress, app: app, session: session
                )
                state = .working(request: request, lines: lines)
            }
            try alive(session)
            lines[index].isDone = true
            state = .working(request: request, lines: lines)
        }

        // Read every changed field back. A press may have closed the window, which takes the fields with it.
        for (id, value) in job.values {
            let now = await access.element(id, in: job.id)
            try alive(session)
            if let now {
                // Mail turns a finished address into a token, which reads as a placeholder.
                let isToken = app.bundle == MacControlCore.mail && !now.isWebArea && now.value.contains(Self.token)
                guard isToken || MacControlCore.isSame(now.value, value) else { throw MacControlProblem.notTaken }
            } else if pressed == nil {
                throw MacControlProblem.changed
            }
        }
        let wasSent = pressed.map {
            MacControlRisk.isSend($0, bundle: app.bundle, language: language, modelSays: false)
        } ?? false
        let message = if !plan.isDone {
            String(localized: "Only part of it is done. Check the window.")
        } else if wasSent, let pressed {
            String(localized: "Pressed “\(pressed.name)”")
        } else {
            String(localized: "Done")
        }
        finished(message, canUndo: !wasSent && !job.changes.isEmpty && !job.typedBody)
    }

    private func alive(_ session: Int) throws {
        guard session == self.session, !Task.isCancelled else { throw Stopped() }
    }

    /// Before every step: nothing stopped it, and it is still the app and window the hold started in.
    private func check(_ session: Int) async throws {
        try alive(session)
        try await checkTarget(session)
        guard environment.secondsSinceOtherInput() >= environment.now().timeIntervalSince(job.inputSince)
        else { throw MacControlProblem.userActed }
    }

    private func checkTarget(_ session: Int) async throws {
        guard environment.isOn() else { throw MacControlProblem.switchedOff }
        guard !environment.isSecureInput() else { throw MacControlProblem.secureInput }
        guard environment.now() < job.deadline else { throw MacControlProblem.tooLong }
        guard let app = job.app, environment.frontApp()?.pid == app.pid,
              await environment.access.isFocused(job.id, of: app.pid)
        else { throw MacControlProblem.moved }
        try alive(session)
    }

    /// The listed element, read again. Its role, name, row and enabled state must be what the model saw.
    private func same(_ listed: MacControlElement) async throws -> MacControlElement {
        guard let now = await environment.access.element(listed.id, in: job.id), now.role == listed.role,
              now.name == listed.name, now.rowText == listed.rowText
        else { throw MacControlProblem.changed }
        guard now.isEnabled else { throw MacControlProblem.greyedOut }
        return now
    }

    /// The frame goes on the item and stays long enough to be seen.
    private func show(_ id: Int, session: Int) async throws {
        try await frame(id, session: session)
        try await environment.sleep(Self.pace)
        try await check(session)
    }

    /// Frames the item, and takes the frame away if its window moves from under it.
    private func frame(_ id: Int, session: Int) async throws {
        let access = environment.access
        let window = job.id
        let item = await access.frame(of: id)
        let placed = await access.windowFrame(window)
        try alive(session)
        environment.highlight(item)
        frameWatch?.cancel()
        frameWatch = Task { [weak self, environment] in
            while !Task.isCancelled {
                guard (try? await environment.sleep(Self.framePoll)) != nil, !Task.isCancelled else { return }
                let now = await access.windowFrame(window)
                guard let self, session == self.session, !Task.isCancelled else { return }
                if now != placed { return unframe() }
            }
        }
    }

    private func unframe() {
        frameWatch?.cancel()
        environment.highlight(nil)
    }

    private func edit(_ step: MacControlStep, listed: MacControlElement, session: Int) async throws {
        let id = listed.id
        let expected = job.values[id] ?? listed.value
        try await show(id, session: session)
        let now = try await same(listed)
        guard MacControlCore.isSame(now.value, expected) else { throw MacControlProblem.changed }
        let edit = try MacControlCore.edit(step, to: expected)
        let wanted = MacControlCore.applying(edit, to: expected)
        try await check(session)
        // Noted before the write, so a stop in the middle of it can still be undone.
        let earlier = job.changes
        if let index = job.changes.firstIndex(where: { $0.id == id }) {
            job.changes[index].after = wanted
        } else {
            job.changes.append((id, expected, wanted))
        }
        let read = await environment.access.replace(edit.range, of: expected, with: edit.text, in: id)
        try alive(session)
        guard let read, MacControlCore.isSame(read, wanted) else {
            job.changes = earlier
            throw MacControlProblem.notTaken
        }
        job.values[id] = wanted
    }

    /// Mail's compose body takes no Accessibility write, so it is typed into, in Mail's process only, with the
    /// cursor proved to be there before every chunk. A wrong read-back ends the job, so nothing is sent.
    private func typeBody(
        _ text: String, into listed: MacControlElement, isAppend: Bool, app: MacControlApp, session: Int
    ) async throws {
        guard MacControlCore.isMailBody(listed, in: job.snapshot, bundle: app.bundle) else { throw MacControlProblem.notUnderstood }
        let access = environment.access
        let expected = job.values[listed.id] ?? listed.value
        let typed = MacControlCore.typed(text)
        let chunks = try MacControlCore.chunks(typed)
        try await show(listed.id, session: session)
        let now = try await same(listed)
        guard !now.isCut else { throw MacControlProblem.tooBig }
        guard MacControlCore.isSame(now.value, expected) else { throw MacControlProblem.changed }
        try await check(session)
        guard await access.focusBody(listed.id, atEnd: isAppend) else { throw MacControlProblem.notTaken }
        for chunk in chunks {
            try await check(session)
            job.typedBody = true
            switch await access.type(chunk, into: listed.id, of: app.pid) {
            case .typed: break
            case .cursorElsewhere: throw MacControlProblem.moved
            case .failed: throw MacControlProblem.notTaken
            }
        }
        try await check(session)
        try await environment.sleep(Self.settle)
        let read = await access.element(listed.id, in: job.id)
        try alive(session)
        guard let read, !read.isCut,
              MacControlCore.bodyTook(typed, before: expected, after: read.value, isAppend: isAppend)
        else { throw MacControlProblem.notTaken }
        job.values[listed.id] = read.value
        if !isAppend, !expected.allSatisfy(\.isWhitespace) { job.sendMustAsk = true }
    }

    /// The field the last press moved to: empty, in this window, not a search field.
    private func typeNew(
        _ text: String, confirm: Bool, isRisky: Bool, after previous: Int?, app: MacControlApp, session: Int
    ) async throws {
        try await environment.sleep(Self.settle)
        try await check(session)
        let access = environment.access
        guard let field = await access.focusedElement(of: app.pid, in: job.id), field.id != previous,
              field.isTextField, !field.isSearch, field.isEnabled, field.value.isEmpty
        else { throw MacControlProblem.changed }
        // Confirming a typed field creates something; only in a dialog, or when the model warns, is it a question.
        if isRisky || (confirm && field.inDialog) { try await confirmEdit(field, app: app, session: session) }
        try await show(field.id, session: session)
        guard let now = await access.focusedElement(of: app.pid, in: job.id), now.id == field.id, now.value.isEmpty
        else { throw MacControlProblem.changed }
        try await check(session)
        let read = await access.replace(NSRange(location: 0, length: 0), of: "", with: text, in: field.id)
        try alive(session)
        guard let read, MacControlCore.isSame(read, text) else { throw MacControlProblem.notTaken }
        guard confirm else {
            job.values[field.id] = text
            return
        }
        try await check(session)
        guard await access.confirm(field.id) else { throw MacControlProblem.notTaken }
        try await environment.sleep(Self.settle)
    }

    // MARK: - The card

    private func confirmEdit(_ element: MacControlElement, app: MacControlApp, session: Int) async throws {
        try await confirmCard(
            element, button: String(localized: "Change it"), isSend: false, countsDown: false, app: app, session: session
        )
    }

    /// Asks, and returns only for a yes. What the card showed must still be true afterwards.
    private func confirmCard(
        _ element: MacControlElement, button: String, isSend: Bool, countsDown: Bool, app: MacControlApp, session: Int
    ) async throws {
        var card = MacControlCard(app: app.name, rows: await rows(element, app: app), button: button, isSend: isSend)
        try alive(session)
        card.isAutoSendOn = mode == .auto
        try await frame(element.id, session: session)
        let (answers, continuation) = AsyncStream.makeStream(of: Bool.self)
        answer = continuation
        if countsDown, card.isAutoSendOn {
            card.sendsAt = environment.now().addingTimeInterval(Self.autoSend / .seconds(1))
            expire(after: Self.autoSend, saying: true)
        } else {
            expire(after: Self.cardExpires, saying: false)
        }
        state = .asking(card)
        var isYes = false
        for await reply in answers {
            isYes = reply
            break
        }
        try alive(session)
        timer?.cancel()
        holdTimer?.cancel()
        answer = nil
        guard isYes else { return try stopBefore(button, isSend: isSend) }
        try await check(session)
        guard await rows(element, app: app) == card.rows else { throw MacControlProblem.changed }
        try await check(session)
    }

    /// "No", or nobody answered.
    private func stopBefore(_ button: String, isSend: Bool) throws {
        let ended = job
        reset()
        end(isSend ? String(localized: "Not sent") : String(localized: "Stopped before “\(button)”"), ended)
        throw Stopped()
    }

    private func rows(_ element: MacControlElement, app: MacControlApp) async -> [MacControlCard.Row] {
        var rows: [MacControlCard.Row] = []
        func add(_ label: String, _ text: String) {
            rows.append(.init(label: label, text: text))
        }
        if !job.snapshot.title.isEmpty { add(String(localized: "Window"), job.snapshot.title) }
        if element.inDialog, !job.snapshot.dialogText.isEmpty {
            add(String(localized: "Dialog"), job.snapshot.dialogText.joined(separator: "\n"))
        }
        if !element.rowText.isEmpty { add(String(localized: "Item"), element.rowText) }
        let isMail = app.bundle == MacControlCore.mail
        // Mail's card shows everything in the message; elsewhere it shows what this job wrote.
        for listed in job.snapshot.elements where isMail ? (listed.isTextField && !listed.isSearch) || listed.isWebArea : job.values[listed.id] != nil {
            guard let now = await environment.access.element(listed.id, in: job.id) else { continue }
            if listed.isWebArea {
                let text = now.value.isEmpty ? String(localized: "(empty)") : now.value
                add(String(localized: "Message"), now.isCut ? text + " " + String(localized: "(too long to show all of it)") : text)
            } else if isMail, now.value.contains(Self.token) || (listed.identifier == MacControlCore.mailTo && !Self.isReadable(now.value)) {
                add(now.name, String(localized: "Can't be read here. Look in Mail."))
            } else if !now.value.isEmpty {
                add(now.name, now.value)
            }
        }
        return rows
    }

    private static let token = "\u{FFFC}"

    /// An address Mail has turned into a token reads as a placeholder character.
    private static func isReadable(_ recipient: String) -> Bool {
        !recipient.trimmingCharacters(in: .whitespaces).isEmpty && !recipient.contains(token)
    }

    /// Whether a Send's card would show everyone it goes to and all it says, so it may go by itself.
    private func canSendAlone(_ app: MacControlApp) async -> Bool {
        guard app.bundle == MacControlCore.mail, !job.sendMustAsk, !job.snapshot.hitLimit,
              job.snapshot.elements.contains(where: \.isWebArea),
              let to = job.snapshot.elements.first(where: { $0.identifier == MacControlCore.mailTo }),
              let now = await environment.access.element(to.id, in: job.id), Self.isReadable(now.value)
        else { return false }
        for listed in job.snapshot.elements where listed.isWebArea || (listed.isTextField && !listed.isSearch) {
            guard let now = await environment.access.element(listed.id, in: job.id), !now.isCut,
                  listed.isWebArea || !now.value.contains(Self.token) else { return false }
        }
        return true
    }

    // MARK: - Undo

    /// The text this job changed, put back, once, and only where nothing else has touched it.
    func undo() {
        guard case .done(_, true) = state, let app = job.app else { return }
        let changes = job.changes
        job.changes = []
        tasks.forEach { $0.cancel() }
        tasks = []
        // A timer of the finished job may already be on its way.
        session += 1
        job.deadline = environment.now().addingTimeInterval(Self.timeLimit / .seconds(1))
        job.inputSince = environment.now()
        state = .working(request: String(localized: "Undo"), lines: [])
        environment.setEscape(true)
        let session = session
        run { store in
            do {
                for change in changes {
                    try await store.check(session)
                    let access = store.environment.access
                    guard app == store.job.app, let now = await access.element(change.id, in: store.job.id)
                    else { throw MacControlProblem.changed }
                    // The job was stopped before this one was written.
                    if MacControlCore.isSame(now.value, change.before) { continue }
                    guard MacControlCore.isSame(now.value, change.after) else { throw MacControlProblem.changed }
                    let edit = MacControlCore.reverting(change.after, to: change.before)
                    let read = await access.replace(edit.range, of: now.value, with: edit.text, in: change.id)
                    try store.alive(session)
                    guard let read, MacControlCore.isSame(read, change.before) else { throw MacControlProblem.notTaken }
                }
                store.finished(String(localized: "Undone"))
            } catch let problem as MacControlProblem {
                if session == store.session { store.fail(problem) }
            } catch {}
        }
    }

    // MARK: - Ends

    private func finished(_ message: String, canUndo: Bool = false) {
        environment.setEscape(false)
        unframe()
        state = .done(message, canUndo: canUndo)
        close(after: canUndo ? Self.undoLingers : Self.messageLingers)
    }

    private func fail(_ problem: MacControlProblem) {
        let ended = job
        reset()
        end(problem.message, ended)
    }

    /// A job that stopped early. Text it had already changed can still be put back.
    private func end(_ message: String, _ ended: Job) {
        guard !ended.changes.isEmpty, !ended.typedBody else {
            state = .message(message)
            return close(after: Self.messageLingers)
        }
        job.app = ended.app
        job.id = ended.id
        job.changes = ended.changes
        finished(message, canUndo: true)
    }

    private func close(after delay: Duration) {
        let session = session
        run { store in
            guard (try? await store.environment.sleep(delay)) != nil, session == store.session else { return }
            store.state = .idle
        }
    }

    private func run(_ work: @escaping @MainActor (MacControlStore) async -> Void) {
        tasks.append(Task { [weak self] in
            guard let self else { return }
            await work(self)
        })
    }

    // MARK: - Words and limits

    /// The list's lines are written here, from the real action and the item's real name.
    private func line(_ planned: MacControlPlan.Step, shown: [Int: MacControlElement], app: MacControlApp, language: String) -> String {
        let element = planned.step.item.flatMap { shown[$0] }
        let name = element.flatMap { $0.name.isEmpty ? nil : $0.name } ?? String(localized: "(no name)")
        switch planned.step {
        case .press:
            guard let element, MacControlRisk.isRisky(element, language: language, modelSays: planned.isRisky)
            else { return String(localized: "Press “\(name)”") }
            return String(localized: "Ask you, then press “\(name)”")
        case .fill: return String(localized: "Write in “\(name)”")
        case .append: return String(localized: "Add to “\(name)”")
        case .replace: return String(localized: "Change text in “\(name)”")
        case .type(_, let confirm):
            return confirm ? String(localized: "Type in the new field and confirm") : String(localized: "Type in the new field")
        }
    }

    private func takeJob() -> Bool {
        let limit = environment.defaults.object(forKey: Self.limitKey) as? Int ?? MacControlCore.defaultJobsPerDay
        let day = environment.now().formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let stored = environment.defaults.dictionary(forKey: Self.countKey)
        let used = stored?["day"] as? String == day ? stored?["count"] as? Int ?? 0 : 0
        guard used < limit else { return false }
        environment.defaults.set(["day": day, "count": used + 1], forKey: Self.countKey)
        return true
    }
}
