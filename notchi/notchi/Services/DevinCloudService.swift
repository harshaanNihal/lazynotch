import Foundation

/// Follows the token owner's sessions on Devin's servers by polling Devin's API, and feeds what changes to the
/// same pipeline the local hooks use. Off until the user connects a token under Settings › Providers.
@MainActor
@Observable
final class DevinCloudService {
    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let shared = DevinCloudService()
    nonisolated static let tokenSettingsURL = URL(string: "https://app.devin.ai/settings")!

    enum Connection: Equatable {
        case disconnected
        case connected
        case tokenRejected
    }

    enum ConnectError: Error, Equatable {
        case tokenNotSaved
        case tokenNotRemoved
        /// The caller no longer wanted the token by the time Devin accepted it.
        case tokenReplaced
    }

    private(set) var connection: Connection = .disconnected

    // A working session can turn to the user at any moment; one already waiting only changes when they answer.
    private nonisolated static let workingPollInterval: Duration = .seconds(10)
    private nonisolated static let waitingPollInterval: Duration = .seconds(30)
    private nonisolated static let idlePollInterval: Duration = .seconds(60)
    // Devin documents a 429 but no limits or Retry-After, so back well off.
    private nonisolated static let rateLimitedPollInterval: Duration = .seconds(300)
    // Devin suspends an idle session long before a day passes, so every live one was updated within it.
    nonisolated static let liveSessionWindow: TimeInterval = 86_400

    private let api: DevinCloudAPI
    private let readToken: () -> String?
    private let saveToken: (String?) -> Bool
    private let sessionStore: SessionStore
    private let handleEvent: @MainActor (AgentObservation) -> Void
    private var pollTask: Task<Void, Never>?
    private var tracked: [String: DevinCloudTrackedSession] = [:]

    private struct Conversation {
        var turn = DevinCloudTurn()
        var resumeCursor: String?
        /// The session's `updatedAt` when its messages were last read to the end; nil until then.
        var readAt: Int?
    }

    private var conversations: [String: Conversation] = [:]

    init(
        api: DevinCloudAPI = DevinCloudAPI(),
        readToken: @escaping () -> String? = { KeychainManager.getDevinCloudToken() },
        saveToken: @escaping (String?) -> Bool = { KeychainManager.setDevinCloudToken($0) },
        sessionStore: SessionStore = .shared,
        handleEvent: @escaping @MainActor (AgentObservation) -> Void = { NotchiStateMachine.shared.handleEvent($0) }
    ) {
        self.api = api
        self.readToken = readToken
        self.saveToken = saveToken
        self.sessionStore = sessionStore
        self.handleEvent = handleEvent
    }

    /// Starts only with a saved token: without one nothing is sent.
    func startPolling() {
        guard pollTask == nil, let token = readToken() else { return }
        startPolling(token: token, identity: nil)
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Checks the token with Devin before saving it; throws `DevinCloudAPIError` when Devin refuses it or can't be reached.
    /// `isStillWanted` is asked once Devin accepts it, so a token replaced while Devin checked it isn't saved.
    func connect(token: String, isStillWanted: () -> Bool = { true }) async throws {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let identity = try await api.identity(token: token)
        guard isStillWanted() else { throw ConnectError.tokenReplaced }
        guard saveToken(token) else { throw ConnectError.tokenNotSaved }
        stopPolling()
        startPolling(token: token, identity: identity)
    }

    /// Throws, and stays connected, when the Keychain keeps the token: the next launch would reconnect with it.
    func disconnect() throws {
        guard saveToken(nil) else { throw ConnectError.tokenNotRemoved }
        stopPolling()
        apply([], isFirstPoll: false)
        conversations = [:]
        connection = .disconnected
    }

    private func startPolling(token: String, identity: DevinCloudIdentity?) {
        connection = .connected
        pollTask = Task { await poll(token: token, identity: identity) }
    }

    private func poll(token: String, identity knownIdentity: DevinCloudIdentity?) async {
        var identity = knownIdentity
        var isFirstPoll = true
        while !Task.isCancelled {
            var interval = Self.idlePollInterval
            do {
                let owner: DevinCloudIdentity
                if let identity {
                    owner = identity
                } else {
                    owner = try await api.identity(token: token)
                    identity = owner
                }
                let sessions = try await api.sessions(
                    token: token,
                    identity: owner,
                    updatedAfter: Date().addingTimeInterval(-Self.liveSessionWindow)
                )
                guard !Task.isCancelled else { return }
                apply(sessions, isFirstPoll: isFirstPoll)
                isFirstPoll = false
                interval = Self.pollInterval(following: tracked)
                try await refreshConversations(token: token, identity: owner)
            } catch DevinCloudAPIError.tokenRejected {
                guard !Task.isCancelled else { return }
                apply([], isFirstPoll: false)
                connection = .tokenRejected
                pollTask = nil
                return
            } catch DevinCloudAPIError.rateLimited {
                interval = Self.rateLimitedPollInterval
            } catch {
                // Offline or a server error: keep what's shown and ask again next time.
            }
            try? await Task.sleep(for: interval)
        }
    }

    nonisolated static func pollInterval(following tracked: [String: DevinCloudTrackedSession]) -> Duration {
        if tracked.values.contains(where: { $0.activity == .working }) {
            return workingPollInterval
        }
        return tracked.isEmpty ? idlePollInterval : waitingPollInterval
    }

    func apply(_ sessions: [DevinCloudSession], isFirstPoll: Bool) {
        let result = DevinCloudSessionDiff.changes(from: tracked, to: sessions, isFirstPoll: isFirstPoll)
        tracked = result.tracked
        for change in result.changes {
            deliver(change)
        }
        for (id, entry) in tracked.sorted(by: { $0.key < $1.key }) {
            let sessionId = entry.parentId ?? id
            guard shownCloudSession(id: sessionId) != nil else { continue }
            if entry.parentId == nil {
                // A title or pull request can change without the session's activity changing.
                send(.stillWorking, to: entry.session, onlyIf: entry.activity == .working)
                sessionStore.updateDevinCloudSession(entry.session.info, for: Self.sessionKey(id: id))
            } else if let parent = tracked[sessionId]?.session {
                // A working helper keeps its parent awake: an unchanged poll sends no other event.
                send(.stillWorking, to: parent)
            }
        }
    }

    /// Reads the messages of each shown session Devin has updated since the last read, then shows its newest exchange.
    func refreshConversations(token: String, identity: DevinCloudIdentity) async throws {
        conversations = conversations.filter { tracked[$0.key]?.parentId == nil && tracked[$0.key] != nil }
        for (id, entry) in tracked.sorted(by: { $0.key < $1.key }) where entry.parentId == nil {
            // Reading a conversation nothing shows (a dismissed session, one the local hooks follow, one
            // waiting since launch) would only spend requests and hold up the next poll.
            guard shownCloudSession(id: id) != nil else { continue }
            try await readConversation(ofSession: id, updatedAt: entry.session.updatedAt, token: token, identity: identity)
            show(conversations[id]?.turn ?? DevinCloudTurn(), ofSession: id)
        }
    }

    private func readConversation(ofSession id: String, updatedAt: Int?, token: String, identity: DevinCloudIdentity) async throws {
        var conversation = conversations[id] ?? Conversation()
        guard conversation.readAt == nil || conversation.readAt != updatedAt else { return }
        let read: DevinCloudMessagesRead
        do {
            read = try await api.messages(token: token, identity: identity, sessionId: id, after: conversation.resumeCursor)
        } catch DevinCloudAPIError.rateLimited {
            throw DevinCloudAPIError.rateLimited
        } catch {
            // One unreadable conversation, even a forbidden one, doesn't stop the session being followed.
            return
        }
        try Task.checkCancellation()
        conversation.turn = .latest(in: read.messages, continuing: conversation.turn, keeping: Self.maxReplies)
        conversation.resumeCursor = read.resumeCursor
        conversation.readAt = read.reachedEnd ? updatedAt : nil
        conversations[id] = conversation
    }

    private static let maxReplies = 10

    func show(_ turn: DevinCloudTurn, ofSession id: String) {
        guard shownCloudSession(id: id) != nil else { return }
        let replies = turn.replies.map { reply in
            AssistantMessage(id: reply.id, text: reply.text, timestamp: Date(timeIntervalSince1970: TimeInterval(reply.createdAt)))
        }
        handleEvent(AgentObservation(
            sessionKey: Self.sessionKey(id: id),
            context: nil,
            kind: .conversationRead(prompt: turn.prompt?.text, replies: replies)
        ))
    }

    private func deliver(_ change: DevinCloudChange) {
        switch change {
        case .working(let session):
            send(.promptSubmitted(PromptRecord()), to: session, withContext: true)
        case .waitingForUser(let session):
            send(.turnEnded(reply: nil), to: session, withContext: true)
        case .ended(let sessionId):
            // Ending a session the user already dismissed would bring it back for a moment.
            guard shownCloudSession(id: sessionId) != nil else { return }
            conversations[sessionId] = nil
            handleEvent(AgentObservation(sessionKey: Self.sessionKey(id: sessionId), context: nil, kind: .ended))
        case .subagentStarted(let subagent, let parent):
            send(.helperStarted(id: subagent.id), to: parent, withContext: true,
                 helper: HelperRef(id: subagent.id, type: nil, description: subagent.title))
        case .subagentStopped(let subagentId, let parent):
            guard shownCloudSession(id: parent.id) != nil else { return }
            send(.helperStopped(id: subagentId), to: parent, withContext: true, helper: HelperRef(id: subagentId, type: nil))
        }
    }

    private func send(
        _ kind: AgentObservation.Kind,
        to session: DevinCloudSession,
        withContext: Bool = false,
        helper: HelperRef? = nil,
        onlyIf condition: Bool = true
    ) {
        guard condition else { return }
        let sessionKey = Self.sessionKey(id: session.id)
        // A session the local hooks already follow stays theirs.
        if let shown = sessionStore.sessions[sessionKey], shown.devinCloudSession == nil { return }
        // Only a change with context can bring a session in; a heartbeat for one that isn't shown does nothing.
        let context = withContext
            ? ObservedContext(cwd: "", isInteractive: true, devinCloud: session.info)
            : nil
        handleEvent(AgentObservation(sessionKey: sessionKey, context: context, kind: kind, helper: helper))
    }

    private func shownCloudSession(id: String) -> SessionData? {
        guard let session = sessionStore.sessions[Self.sessionKey(id: id)], session.devinCloudSession != nil else {
            return nil
        }
        return session
    }

    nonisolated static func sessionKey(id: String) -> ProviderSessionKey {
        ProviderSessionKey(provider: .devin, rawSessionId: id)
    }
}
