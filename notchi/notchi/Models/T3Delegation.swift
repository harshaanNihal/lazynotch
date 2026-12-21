import Foundation

/// A T3 Code delegate: a child thread one chat started, which runs as an agent session of its own.
/// Like a helper it belongs to that chat: it sits in the chat's feed, not in the flock or on the ears.
nonisolated struct T3Delegation: Equatable, Sendable {
    /// The thread of the chat that started the delegate.
    let parentThreadId: String
    /// The title the parent gave the delegate.
    let title: String?
    /// The parent's delegate call, whose feed row the delegate's own row replaces.
    var spawnToolUseId: String? = nil
}

extension T3Delegation {
    /// Delegates whose chat is among `sessions`, by that chat's session id. A delegate's own delegates
    /// count toward the chat at the top.
    @MainActor static func delegatesByParentSession(
        sessions: [SessionData],
        delegations: [String: T3Delegation]
    ) -> [String: [SessionData]] {
        var sessionsByThread: [String: SessionData] = [:]
        for session in sessions {
            if let threadId = session.t3ThreadId, sessionsByThread[threadId] == nil {
                sessionsByThread[threadId] = session
            }
        }

        func topParent(of session: SessionData) -> SessionData? {
            var visitedThreadIds: Set<String> = []
            var current = session
            while let threadId = current.t3ThreadId,
                  let parentThreadId = delegations[threadId]?.parentThreadId,
                  let parent = sessionsByThread[parentThreadId] {
                // Threads that name each other as parent have no top.
                guard visitedThreadIds.insert(threadId).inserted else { return nil }
                current = parent
            }
            return current === session ? nil : current
        }

        var delegatesByParent: [String: [SessionData]] = [:]
        for session in sessions.sorted(by: { $0.sessionStartTime < $1.sessionStartTime }) {
            if let parent = topParent(of: session) {
                delegatesByParent[parent.id, default: []].append(session)
            }
        }
        return delegatesByParent
    }

    /// Whether a turn ending in the session on `threadId` hands the user a result: not a delegate reporting back to
    /// its chat, and not a chat that stopped to wait for delegates still at work or waiting on the user.
    @MainActor static func stopIsFinalResult(
        ofThread threadId: String?,
        sessions: [SessionData],
        delegations: [String: T3Delegation]
    ) -> Bool {
        guard let chatThreadId = threadId else { return true }
        // The thread id marks a delegate before its parent is known.
        if chatThreadId.hasPrefix(T3ThreadLineageReader.delegatedThreadPrefix) { return false }

        // Follows the recorded links, not the sessions, so a dismissed delegate does not hide its own delegates.
        func descendsFromChat(_ threadId: String) -> Bool {
            var visitedThreadIds: Set<String> = []
            var current = threadId
            while let parentThreadId = delegations[current]?.parentThreadId {
                if parentThreadId == chatThreadId { return true }
                guard visitedThreadIds.insert(current).inserted else { return false }
                current = parentThreadId
            }
            return false
        }

        return !sessions.contains { other in
            // A delegate silent long enough to be marked sleeping mid-turn is still at work.
            let isUnfinished = other.task == .working || other.task == .compacting || other.task == .waiting
                || (other.task == .sleeping && other.isProcessing)
            return isUnfinished && other.t3ThreadId.map(descendsFromChat) == true
        }
    }
}

/// T3 Code's local database records which chat started each delegate. Hooks only say so while lazyNotch is
/// running when the delegation happens, so this covers delegates that were already underway.
nonisolated enum T3ThreadLineageReader {
    static let delegatedThreadPrefix = "thread:delegated-task:"
    private static let fieldCount = 2

    static var databaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".t3/userdata/statev2.sqlite")
    }

    /// The delegation that started `threadId`; nil when it isn't a delegate or the database can't say.
    static func delegation(ofThread threadId: String, databaseURL: URL = databaseURL) -> T3Delegation? {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else { return nil }
        let thread = threadId.replacingOccurrences(of: "'", with: "''")
        // Titles are free text; a line break in one would split the row.
        let query = """
            SELECT json_extract(payload_json, '$.lineage.parentThreadId'),
              replace(title, char(10), ' ')
            FROM orchestration_v2_projection_threads
            WHERE thread_id = '\(thread)'
              AND json_extract(payload_json, '$.lineage.relationshipToParent') = 'subagent'
            LIMIT 1;
            """
        guard let row = CodexFileSystem.runSQLite(query: query, databasePath: databaseURL.path, readOnly: true) else {
            return nil
        }
        let fields = row.split(separator: Character(CodexFileSystem.sqliteSeparator), omittingEmptySubsequences: false)
        guard fields.count == fieldCount, !fields[0].isEmpty else { return nil }
        return T3Delegation(
            parentThreadId: String(fields[0]),
            title: fields[1].isEmpty ? nil : String(fields[1])
        )
    }
}

extension SessionStore {
    /// T3 Code delegates of a live chat, by that chat's session id.
    var t3DelegatesByParentSession: [String: [SessionData]] {
        // Read on every Fleet render; most people never use T3 Code.
        guard !t3Delegations.isEmpty else { return [:] }
        return T3Delegation.delegatesByParentSession(sessions: Array(sessions.values), delegations: t3Delegations)
    }

    /// Delegates that sit in their chat's feed instead of the flock and the ears. One that needs the user stays out
    /// in the open, so a blocked agent is never hidden.
    var groupedT3DelegateIds: Set<String> {
        Set(t3DelegatesByParentSession.values.joined()
            .filter { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) != .needsYou }
            .map(\.id))
    }

    /// `sortedSessions` without the delegates that sit in their chat's feed: what the ears and the default feed pick from.
    var fleetSessions: [SessionData] {
        let grouped = groupedT3DelegateIds
        return grouped.isEmpty ? sortedSessions : sortedSessions.filter { !grouped.contains($0.id) }
    }

    /// The parent's delegates as helper rows for its feed.
    func t3DelegateHelpers(of session: SessionData) -> [Subagent] {
        (t3DelegatesByParentSession[session.id] ?? []).map { delegate in
            let delegation = delegate.t3ThreadId.flatMap { t3Delegations[$0] }
            // Done is the delegate's own turn ending; silence marks it sleeping while it is still processing.
            let isDone = (delegate.task == .idle || delegate.task == .sleeping) && !delegate.isProcessing
            var helper = Subagent(
                id: delegate.id,
                description: delegation?.title ?? shortLabel(for: delegate),
                task: isDone ? .idle : delegate.task,
                now: delegate.sessionStartTime
            )
            helper.lastSeen = delegate.lastActivity
            helper.finishedAt = isDone ? delegate.lastActivity : nil
            helper.spawnToolUseId = delegation?.spawnToolUseId
            helper.events = delegate.recentEvents
            return helper
        }
    }

    func t3DelegateTitle(of session: SessionData) -> String? {
        session.t3ThreadId.flatMap { t3Delegations[$0]?.title }
    }

    /// False for a T3 Code delegate's stop, or its chat stopping to wait on delegates: neither is the reply the user waits on.
    func finishIsFinal(_ observation: AgentObservation, session: SessionData) -> Bool {
        guard case .turnEnded = observation.kind else { return true }
        return T3Delegation.stopIsFinalResult(
            ofThread: observation.context?.t3ThreadId ?? session.t3ThreadId,
            sessions: Array(sessions.values),
            delegations: t3Delegations
        )
    }

    /// Records the delegate a parent's delegate call started, and looks up a delegate whose start lazyNotch missed.
    func noteT3Delegation(from observation: AgentObservation, parent session: SessionData) {
        if case .toolFinished(let call, _) = observation.kind, observation.helper == nil,
           let delegateThreadId = call.t3DelegatedThreadId, let parentThreadId = session.t3ThreadId {
            let title = (call.input?["title"]?.value as? String).flatMap { $0.isEmpty ? nil : $0 }
            t3Delegations[delegateThreadId] = T3Delegation(
                parentThreadId: parentThreadId, title: title, spawnToolUseId: call.id
            )
            if t3Delegations.count > Self.maxT3Delegations {
                let tracked = Set(sessions.values.compactMap(\.t3ThreadId))
                t3Delegations = t3Delegations.filter { $0.key == delegateThreadId || tracked.contains($0.key) }
            }
        }

        guard let threadId = session.t3ThreadId,
              threadId.hasPrefix(T3ThreadLineageReader.delegatedThreadPrefix),
              t3Delegations[threadId] == nil,
              t3ThreadsLookedUp.insert(threadId).inserted else { return }
        let resolve = dependencies.resolveT3Delegation
        Task.detached(priority: .utility) {
            let delegation = resolve(threadId)
            await MainActor.run {
                // The parent's own hook may have named the delegate meanwhile.
                guard let delegation, self.t3Delegations[threadId] == nil else { return }
                self.t3Delegations[threadId] = delegation
            }
        }
    }

    /// A delegation outlives its delegate's session so a resumed delegate is grouped again; past this many,
    /// those without a session are dropped.
    static let maxT3Delegations = 128
}
