import Foundation
import Observation

/// What the phone reaches outside itself, so that a test can stand in for Telegram, the Keychain and the agents.
@MainActor
struct PhoneEnvironment {
    var fetch: TelegramBot.Fetch
    var key: () -> String?
    var saveKey: (String?) -> Bool
    var chat: () -> Int64?
    var saveChat: (Int64?) -> Bool
    var sessions: () -> [SessionData]
    /// Accounts the user keeps out of lazyNotch.
    var excluded: () -> Set<String> = { ClaudeAccountStore.excludedKeys() }
    var name: (SessionData) -> String
    var sendsRequest: () -> Bool
    var tellsFinished: () -> Bool
    var delay: () -> Duration
    var allow: (_ agent: ProviderSessionKey, _ request: String, _ allow: Bool) -> Bool
    var answer: (_ agent: ProviderSessionKey, _ request: String, _ option: Int?, _ text: String?) -> Bool
    /// Nil once the words are in the agent's terminal, or why they are not.
    var type: (_ text: String, _ agent: ProviderSessionKey) async -> String?
    var now: () -> Date = { Date() }
    var sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    var code: () -> String = { String(format: "%06d", Int.random(in: 0..<1_000_000)) }

    static var live: Self {
        let defaults = UserDefaults.standard
        // Tests and captures never use this Mac's own bot.
        let isPretend = NSClassFromString("XCTestCase") != nil || CaptureMode.isOn
        return Self(
            fetch: TelegramBot.live,
            key: { isPretend ? nil : KeychainManager.getTelegramKey() }, saveKey: { KeychainManager.setTelegramKey($0) },
            chat: { KeychainManager.getTelegramChat() }, saveChat: { KeychainManager.setTelegramChat($0) },
            sessions: { SessionStore.shared.sortedSessions },
            name: { SessionStore.shared.displaySessionLabel(for: $0) },
            sendsRequest: { defaults.bool(forKey: PhoneStore.requestKey) },
            tellsFinished: { defaults.bool(forKey: PhoneStore.finishedKey) },
            delay: { .seconds(PhoneStore.delay(in: defaults)) },
            allow: { SessionStore.shared.answerPermissionFromPhone(sessionKey: $0, requestId: $1, allow: $2) },
            answer: { SessionStore.shared.answerQuestionFromPhone(sessionKey: $0, requestId: $1, option: $2, text: $3) },
            type: { await Extensions.type($0, to: $1) }
        )
    }
}

/// Tells one Telegram chat that an agent needs the user, and takes the answer. The chat is the user's: the first that
/// sends the code shown on this Mac, and the only one whose messages are ever read after that.
@MainActor
@Observable
final class PhoneStore {
    private(set) static var isCreated = false
    static let shared: PhoneStore = {
        isCreated = true
        let store = PhoneStore(.live)
        if CaptureMode.isOn { store.showSample(ProcessInfo.processInfo.environment["NOTCHDECK_PHONE"]) }
        return store
    }()

    static let requestKey = "phoneSendsRequest"
    static let finishedKey = "phoneTellsFinished"
    static let delayKey = "phoneDelaySeconds"
    static let delays = [0, 30, 120]
    static func delay(in defaults: UserDefaults) -> Int { defaults.object(forKey: delayKey) as? Int ?? 30 }

    static let codeLasts: TimeInterval = 10 * 60
    static let wrongCodes = 5
    /// Older words were meant for a moment that has passed: the Mac was asleep.
    static let staleAfter: TimeInterval = 10 * 60

    enum Trouble: Equatable { case badKey, usedElsewhere, offline }

    private(set) var hasKey = false
    private(set) var isPaired = false
    private(set) var botName: String?
    private(set) var code: String?
    private(set) var trouble: Trouble?
    private(set) var isChecking = false

    /// One message that is out, and what it may still do.
    private struct Sent {
        let message: Int
        let about: String
        let agent: ProviderSessionKey
        let request: String?
        let words: PhoneMessage
        let answers: [String: PhoneAnswer]
    }

    @ObservationIgnored private let world: PhoneEnvironment
    @ObservationIgnored private var bot: TelegramBot?
    @ObservationIgnored private var chat: Int64?
    @ObservationIgnored private var isOn = false
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var codeEnds = Date.distantPast
    @ObservationIgnored private var wrong = 0
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var sent: [String: Sent] = [:]
    /// What has been told, or was already so when this began; a thing is forgotten once it is over.
    @ObservationIgnored private var known: Set<String>?

    init(_ world: PhoneEnvironment) { self.world = world }
    nonisolated deinit {}

    static func syncIfCreated() { if isCreated { shared.sync() } }
    static func stopIfCreated() { if isCreated { shared.stop() } }

    /// Pictures only: a made-up bot at one step of Setup ("key", "code"), or connected. No key and no chat are behind it.
    private func showSample(_ step: String?) {
        hasKey = step != "key"
        isPaired = hasKey && step != "code"
        botName = "sample_lazynotch_bot"
        code = "482913"
    }

    // MARK: On, off, connecting

    func start() {
        guard !isOn else { return }
        isOn = true
        guard let key = world.key(), let bot = TelegramBot(key: key, fetch: world.fetch) else { return }
        hasKey = true
        self.bot = bot
        chat = world.chat()
        isPaired = chat != nil
        listen(bot)
        sync()
    }

    func stop() {
        isOn = false
        loop?.cancel()
        loop = nil
        tasks.values.forEach { $0.cancel() }
        tasks = [:]
        sent = [:]
        known = nil
        bot = nil
        chat = nil
        code = nil
        trouble = nil
        hasKey = false
        isPaired = false
        botName = nil
    }

    /// Checks the key with Telegram before keeping it.
    func connect(_ key: String) async {
        guard isOn, !isChecking else { return }
        guard let bot = TelegramBot(key: key, fetch: world.fetch) else { return trouble = .badKey }
        isChecking = true
        trouble = nil
        defer { isChecking = false }
        do {
            let name = try await bot.name()
            guard isOn else { return }
            guard world.saveChat(nil), world.saveKey(key) else { return trouble = .offline }
            stop()
            start()
            botName = name
            newCode()
        } catch {
            trouble = (error as? TelegramBot.Problem) == .badKey ? .badKey : .offline
        }
    }

    /// Forgets the bot and the chat.
    func disconnect() {
        let wasOn = isOn
        guard world.saveKey(nil), world.saveChat(nil) else { return }
        stop()
        isOn = wasOn
    }

    func newCode() {
        guard hasKey, !isPaired else { return }
        code = world.code()
        codeEnds = world.now().addingTimeInterval(Self.codeLasts)
        wrong = 0
    }

    func sendTest() {
        guard let bot, let chat else { return }
        Task { _ = try? await bot.send(.init(plain: String(localized: "lazyNotch can reach you here.")), to: chat) }
    }

    // MARK: Telling

    /// Looks at every agent again. Called after each change to one.
    func sync() {
        guard isOn, bot != nil, chat != nil else { return }
        let excluded = world.excluded()
        var now: [String: SessionData] = [:]
        var resting: Set<String> = []
        for session in world.sessions() where !Self.isExcluded(session, excluded) {
            if session.isResting { resting.insert(Self.doneId(session)) }
            if let id = Self.waitId(session) {
                now[id] = session
            } else if session.isInteractive, session.unseen != nil {
                now[Self.doneId(session)] = session
            }
        }
        // Words may still be given to a finished agent, but not once it has worked again since.
        sent = sent.filter { !$0.key.hasPrefix("done:") || resting.contains($0.key) }
        // Agents that had finished before this began are old news; one that waits is not.
        let before = known ?? Set(now.keys.filter { $0.hasPrefix("done:") })
        known = Set(now.keys)
        for (id, session) in now where !before.contains(id) && (!id.hasPrefix("done:") || world.tellsFinished()) { tell(id, session) }
        for id in before.subtracting(now.keys) {
            tasks.removeValue(forKey: id)?.cancel()
            // A finished agent that was looked at can still be given work.
            if !id.hasPrefix("done:") { settle(id, String(localized: "No longer waiting.")) }
        }
    }

    private static func doneId(_ session: SessionData) -> String {
        "done:" + session.id + ":" + String(session.lastTurnEndedAt?.timeIntervalSince1970 ?? 0)
    }

    /// One id for one wait: the request's own, unless its answer is no longer taken.
    private static func waitId(_ session: SessionData) -> String? {
        guard session.lifecycle.isWaitingOnUser else { return nil }
        // The card stays on the Mac after its hook gave up; the phone has already heard about it.
        guard session.expiredQuestionRequestId == nil else { return nil }
        if let request = session.pendingQuestionResponseContext?.requestId { return "ask:" + request }
        return "wait:" + session.id + ":" + String(session.waitingSince?.timeIntervalSince1970 ?? 0)
    }

    static func isExcluded(_ session: SessionData, _ excluded: Set<String>) -> Bool {
        guard session.capabilities.accounts, !excluded.isEmpty else { return false }
        guard let folder = session.claudeConfigDirectory else { return true }
        return excluded.contains(ClaudeAccountStore.key(for: folder))
    }

    private func tell(_ id: String, _ session: SessionData) {
        let agent = session.sessionKey
        tasks[id] = Task { [weak self, world] in
            var pause = world.delay()
            for _ in 0..<4 {
                if pause > .zero { try? await world.sleep(pause) }
                guard !Task.isCancelled, let self, self.known?.contains(id) == true, let bot = self.bot, let chat = self.chat,
                      let session = world.sessions().first(where: { $0.sessionKey == agent }) else { return }
                let full = world.sendsRequest()
                // A session's name can say what the work is about; its folder only says where.
                let name = full ? world.name(session) : session.projectName
                let words = id.hasPrefix("done:")
                    ? PhoneMessage.finished(name, failed: session.unseen == .failed)
                    : PhoneMessage.request(session, name: name, full: full)
                let request = session.pendingQuestionResponseContext?.requestId
                // The words must be about the request this id names.
                guard !id.hasPrefix("ask:") || id == "ask:" + (request ?? "") else { return }
                let answers = words.answers.map { (button: TelegramBot.Button(label: $0.label, code: UUID().uuidString), answer: $0.answer) }
                do {
                    let message = try await bot.send(words.text, buttons: answers.map(\.button), to: chat)
                    guard self.isOn, self.chat == chat else { return }
                    self.sent = self.sent.filter { $0.value.agent != agent || !$0.key.hasPrefix("done:") }
                    self.sent[id] = Sent(message: message, about: id, agent: agent, request: request, words: words,
                                         answers: Dictionary(uniqueKeysWithValues: answers.map { ($0.button.code, $0.answer) }))
                    // It ended while the message was on its way.
                    if self.known?.contains(id) != true, !id.hasPrefix("done:") { self.settle(id, String(localized: "No longer waiting.")) }
                    return
                } catch TelegramBot.Problem.offline { pause = .seconds(10) } catch TelegramBot.Problem.slowDown(let seconds) { pause = .seconds(seconds) } catch { return }
            }
        }
    }

    /// Takes the buttons away and says how it ended.
    private func settle(_ id: String, _ ending: String) {
        guard let old = sent.removeValue(forKey: id), let bot, let chat else { return }
        var text = old.words.text
        text.plain += "\n\n" + ending
        Task { try? await bot.edit(old.message, to: text, in: chat) }
    }

    // MARK: Listening

    private func listen(_ bot: TelegramBot) {
        loop = Task { [weak self, world] in
            var last: Int?
            var isFirst = true
            var pause = 1
            while !Task.isCancelled {
                do {
                    let updates = try await bot.updates(after: last, hold: isFirst ? 0 : TelegramBot.holdSeconds)
                    guard !Task.isCancelled, let self else { return }
                    self.trouble = nil
                    pause = 1
                    last = updates.last?.id ?? last ?? 0
                    if isFirst { isFirst = false; continue }
                    for update in updates { await self.take(update, from: bot) }
                } catch {
                    guard !Task.isCancelled, let self else { return }
                    switch error as? TelegramBot.Problem {
                    case .badKey: self.trouble = .badKey; return
                    case .usedElsewhere: self.trouble = .usedElsewhere; pause = 30
                    case .slowDown(let seconds): pause = seconds
                    default: self.trouble = .offline; pause = min(pause * 2, 60)
                    }
                }
                // Also after an answer: a server that never holds a question open would otherwise be asked without end.
                try? await world.sleep(.seconds(pause))
            }
        }
        if botName == nil {
            Task { [weak self] in
                guard let name = try? await bot.name(), let self, self.isOn, self.hasKey else { return }
                self.botName = name
            }
        }
    }

    private func take(_ update: TelegramBot.Update, from bot: TelegramBot) async {
        guard isOn else { return }
        if let message = update.message {
            // A private chat has its person's own number; a group or a channel never has.
            guard message.chat.type == "private", message.from?.id == message.chat.id, let text = message.text else { return }
            guard let chat else { return pair(text, message.chat.id, bot) }
            guard message.chat.id == chat else { return }
            let result = await read(text, message)
            // Typing takes a moment, and Phone may have been switched off meanwhile.
            guard isOn, self.chat == chat else { return }
            _ = try? await bot.send(.init(plain: result), to: chat)
        } else if let press = update.press {
            guard let chat, press.from.id == chat, press.message?.chat.id == chat else { return }
            try? await bot.answer(press.id, take(press.data ?? "", in: press.message?.message_id))
        }
    }

    private func pair(_ text: String, _ person: Int64, _ bot: TelegramBot) {
        guard let code, let guess = text.wholeMatch(of: /\s*([0-9]{3})\s?([0-9]{3})\s*/) else { return }
        guard world.now() < codeEnds else { return self.code = nil }
        guard guess.1 + guess.2 == code else {
            wrong += 1
            // Guessing has to start over with the user at the Mac.
            if wrong >= Self.wrongCodes { self.code = nil }
            return
        }
        self.code = nil
        guard world.saveChat(person) else { return trouble = .offline }
        chat = person
        isPaired = true
        Task { _ = try? await bot.send(.init(plain: String(localized: "Connected. lazyNotch will tell you here when an agent needs you.")), to: person) }
        sync()
    }

    /// A button: good once, for the request its message showed.
    private func take(_ code: String, in message: Int?) -> String {
        let gone = String(localized: "This is no longer open.")
        guard let entry = sent.first(where: { $0.value.answers[code] != nil })?.value, entry.message == message,
              let answer = entry.answers[code], let request = entry.request else { return gone }
        let ending: String
        let worked: Bool
        // The answer settles the wait at once, so its message must be out of `sent` before that.
        sent[entry.about] = nil
        switch answer {
        case .allow, .deny:
            ending = answer == .allow ? String(localized: "Allowed from here.") : String(localized: "Denied from here.")
            worked = world.allow(entry.agent, request, answer == .allow)
        case .option(let index):
            ending = String(localized: "Answered from here.")
            worked = world.answer(entry.agent, request, index, nil)
        }
        sent[entry.about] = entry
        settle(entry.about, worked ? ending : gone)
        return worked ? ending : gone
    }

    /// Words count only as a reply to a message about one agent: guessing which agent is meant could be wrong.
    private func read(_ text: String, _ message: TelegramBot.Message) async -> String {
        guard world.now().timeIntervalSince1970 - message.date < Self.staleAfter else {
            return String(localized: "That arrived too late, so nothing was done.")
        }
        guard let replied = message.reply_to_message?.message_id else {
            return String(localized: "Reply to one of my messages, so I know which agent you mean.")
        }
        guard let entry = sent.values.first(where: { $0.message == replied }) else { return String(localized: "This is no longer open.") }
        guard entry.words.takesText else { return String(localized: "This one takes no words. Answer it on your Mac.") }
        guard let request = entry.request else {
            // Out while it is typed, so that a second reply can't be typed too.
            sent[entry.about] = nil
            guard let problem = await world.type(text, entry.agent) else { return String(localized: "Sent to the agent.") }
            if isOn { sent[entry.about] = entry }
            return problem
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return String(localized: "That was empty, so nothing was done.") }
        sent[entry.about] = nil
        let ending = world.answer(entry.agent, request, nil, text) ? String(localized: "Answered from here.") : String(localized: "This is no longer open.")
        sent[entry.about] = entry
        settle(entry.about, ending)
        return ending
    }
}
