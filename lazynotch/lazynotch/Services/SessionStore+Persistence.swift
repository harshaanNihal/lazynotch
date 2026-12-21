import Foundation

/// The save schedule. Nil `url` means persistence is off (the default, so tests never write).
struct SessionPersistenceState {
    var url: URL?
    var debounce: Duration = .seconds(1)
    var lastSaved: [PersistedSession]?
    var pendingSave: Task<Void, Never>?
}

extension SessionStore {
    /// The records as they would be written now: oldest session first, so the order is stable.
    var persistableSessions: [PersistedSession] {
        // A Devin cloud session is followed through Devin's API, which brings it back on the next poll; one restored
        // from disk would never hear that it ended while lazyNotch was quit.
        stableSessions.filter { $0.devinCloudSession == nil }.map(PersistedSession.init)
    }

    /// Call after `restore`. From now on a change to the records is written within `debounce`.
    func startPersisting(to url: URL = SessionPersistence.defaultURL, debounce: Duration = .seconds(1)) {
        persistence.url = url
        persistence.debounce = debounce
    }

    /// Writes 1 s after the first change since the last write, not after the last change: a busy agent would otherwise starve it.
    func scheduleSaveIfChanged() {
        guard persistence.url != nil, persistence.pendingSave == nil, persistableSessions != persistence.lastSaved else { return }
        persistence.pendingSave = Task { [weak self] in
            guard let delay = self?.persistence.debounce else { return }
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.flushPersistence()
        }
    }

    /// Writes now if anything changed. Quit calls this.
    func flushPersistence() {
        persistence.pendingSave?.cancel()
        persistence.pendingSave = nil
        guard let url = persistence.url else { return }
        let records = persistableSessions
        guard records != persistence.lastSaved, SessionPersistence.save(records, to: url) else { return }
        persistence.lastSaved = records
    }

    func stopPersistingForTesting() {
        persistence.pendingSave?.cancel()
        persistence = SessionPersistenceState()
    }
}
