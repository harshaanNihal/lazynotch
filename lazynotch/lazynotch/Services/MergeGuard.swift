import Foundation

nonisolated enum MergeGuard {
    /// Kept from the old product name so existing worktree branches still match.
    static let branchPrefix = "notchdeck/"

    static let defaultCollisionWindow: TimeInterval = 15 * 60
    static let mutedRepoRootsKey = "mergeGuardMutedRepoRoots"

    private static let writeToolNames: Set<String> = [
        "Edit", "Write", "MultiEdit", "NotebookEdit",
        "edit", "write", "apply_patch",
    ]
    private static let pathInputKeys = ["file_path", "path", "notebook_path"]
    private static let gitExecutablePath = "/usr/bin/git"
    private static let maxSlugLength = 40

    // MARK: - Touched files

    static func touchedFilePath(tool: String?, toolInput: [String: Any]?, cwd: String) -> String? {
        guard let tool, writeToolNames.contains(tool), let toolInput else { return nil }
        for key in pathInputKeys {
            if let raw = toolInput[key] as? String,
               let resolved = resolvePath(raw, relativeTo: cwd) {
                return resolved
            }
        }
        return nil
    }

    static func resolvePath(_ raw: String, relativeTo cwd: String) -> String? {
        PermissionRisk.resolvePath(
            raw,
            cwd: cwd,
            home: FileManager.default.homeDirectoryForCurrentUser.path
        )
    }

    // MARK: - Collision detection

    struct Collision: Equatable, Sendable {
        enum Severity: String, Equatable, Sendable {
            case file
            case tree
        }

        let severity: Severity
        let sessionIds: [String]
        let repoRoot: String?
        let worktreeRoot: String?
        let filePath: String?
    }

    typealias SessionSnapshot = (id: String, repoRoot: String?, worktreeRoot: String?, touched: [String: Date])

    static func collisions(
        sessions: [SessionSnapshot],
        now: Date,
        window: TimeInterval = defaultCollisionWindow
    ) -> [Collision] {
        let cutoff = now.addingTimeInterval(-window)

        struct ActiveSession {
            let id: String
            let repoRoot: String?
            let worktreeRoot: String?
            let activeTouched: [String: Date]
        }

        let activeSessions: [ActiveSession] = sessions.map { session in
            let repo = normalizedNonEmpty(session.repoRoot)
            let tree = normalizedNonEmpty(session.worktreeRoot)
            let active = session.touched.filter { _, date in
                date >= cutoff && now.timeIntervalSince(date) >= -5
            }
            return ActiveSession(id: session.id, repoRoot: repo, worktreeRoot: tree, activeTouched: active)
        }

        // Same file: group active touches by absolute path.
        var fileHits: [String: [(session: ActiveSession, touchedAt: Date)]] = [:]
        for session in activeSessions {
            for (path, date) in session.activeTouched {
                fileHits[path, default: []].append((session, date))
            }
        }

        var fileCollisionsWithRecency: [(latest: Date, collision: Collision)] = []
        var fileCollidingSessionPairs: Set<String> = []

        for (filePath, hits) in fileHits {
            var uniqueIds: [String] = []
            var seen: Set<String> = []
            for hit in hits where seen.insert(hit.session.id).inserted {
                uniqueIds.append(hit.session.id)
            }
            guard uniqueIds.count >= 2 else { continue }

            let latest = hits.map(\.touchedAt).max() ?? now
            let repoRoot = hits.compactMap(\.session.repoRoot).first
            let worktreeRoot = hits.compactMap(\.session.worktreeRoot).first
            fileCollisionsWithRecency.append((
                latest: latest,
                collision: Collision(
                    severity: .file,
                    sessionIds: uniqueIds,
                    repoRoot: repoRoot,
                    worktreeRoot: worktreeRoot,
                    filePath: filePath
                )
            ))

            for i in uniqueIds.indices {
                for j in (i + 1)..<uniqueIds.count {
                    fileCollidingSessionPairs.insert(pairKey(uniqueIds[i], uniqueIds[j]))
                }
            }
        }

        let fileCollisions = fileCollisionsWithRecency
            .sorted { lhs, rhs in
                if lhs.latest != rhs.latest { return lhs.latest > rhs.latest }
                return (lhs.collision.filePath ?? "") < (rhs.collision.filePath ?? "")
            }
            .map(\.collision)

        // Same tree: two live sessions in the same worktree root that both touched any file in window,
        // unless every pair among them is already represented by a file collision.
        var treeSessions: [String: [ActiveSession]] = [:]
        for session in activeSessions {
            guard let worktreeRoot = session.worktreeRoot, !session.activeTouched.isEmpty else { continue }
            if !(treeSessions[worktreeRoot]?.contains(where: { $0.id == session.id }) ?? false) {
                treeSessions[worktreeRoot, default: []].append(session)
            }
        }

        var treeCollisions: [Collision] = []
        for worktreeRoot in treeSessions.keys.sorted() {
            guard let group = treeSessions[worktreeRoot], group.count >= 2 else { continue }
            let ids = group.map(\.id)
            let hasUncoveredPair = ids.indices.contains { i in
                ((i + 1)..<ids.count).contains { j in
                    !fileCollidingSessionPairs.contains(pairKey(ids[i], ids[j]))
                }
            }
            guard hasUncoveredPair else { continue }
            treeCollisions.append(
                Collision(
                    severity: .tree,
                    sessionIds: ids,
                    repoRoot: group.compactMap(\.repoRoot).first,
                    worktreeRoot: worktreeRoot,
                    filePath: nil
                )
            )
        }

        return fileCollisions + treeCollisions
    }

    private static func pairKey(_ a: String, _ b: String) -> String {
        a < b ? "\(a)\0\(b)" : "\(b)\0\(a)"
    }

    private static func normalizedNonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    // MARK: - Banner & mute filtering

    static func mutedRepoRoots(in defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: mutedRepoRootsKey) ?? [])
    }

    static func muteRepo(_ repoRoot: String, in defaults: UserDefaults = .standard) {
        guard !repoRoot.isEmpty else { return }
        var muted = mutedRepoRoots(in: defaults)
        muted.insert(repoRoot)
        defaults.set(muted.sorted(), forKey: mutedRepoRootsKey)
    }

    static func bannerCollisions(from collisions: [Collision], mutedRepoRoots: Set<String>) -> [Collision] {
        collisions.filter { collision in
            guard let repoRoot = collision.repoRoot else { return true }
            return !mutedRepoRoots.contains(repoRoot)
        }
    }

    static func displayPath(for filePath: String, relativeTo root: String?) -> String {
        if let root = normalizedNonEmpty(root) {
            let trimmedRoot = root.hasSuffix("/") ? String(root.dropLast()) : root
            if filePath.hasPrefix(trimmedRoot + "/") {
                return String(filePath.dropFirst(trimmedRoot.count + 1))
            }
        }
        return (filePath as NSString).lastPathComponent
    }

    static func bannerTitle(for collision: Collision, fileNameOnly: Bool = false) -> String {
        let count = collision.sessionIds.count
        switch collision.severity {
        case .file:
            let path: String
            if fileNameOnly {
                let raw = collision.filePath ?? ""
                let name = (raw as NSString).lastPathComponent
                path = name.isEmpty ? raw : name
            } else {
                path = displayPath(
                    for: collision.filePath ?? "",
                    relativeTo: collision.worktreeRoot ?? collision.repoRoot
                )
            }
            return String(localized: "\(count) agents editing \(path)")
        case .tree:
            return String(localized: "\(count) agents in the same working tree")
        }
    }

    // MARK: - Diff summary (git diff --numstat)

    struct DiffSummary: Equatable, Sendable {
        let added: Int
        let deleted: Int
        let fileCount: Int

        /// For a header line, where the branch name needs the room more than the words do.
        var shortText: String { "+\(added) \u{2212}\(deleted)" }

        var badgeText: String {
            let fileLabel = fileCount == 1 ? "file" : "files"
            return "+\(added) \u{2212}\(deleted) · \(fileCount) \(fileLabel) uncommitted"
        }
    }

    static func parseNumstat(_ output: String) -> DiffSummary? {
        var added = 0
        var deleted = 0
        var fileCount = 0

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let parts = rawLine.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, !parts[2].isEmpty else { continue }
            if parts[0] == "-" && parts[1] == "-" {
                fileCount += 1
            } else if let lineAdded = Int(parts[0]), let lineDeleted = Int(parts[1]) {
                added += lineAdded
                deleted += lineDeleted
                fileCount += 1
            }
        }

        guard fileCount > 0 else { return nil }
        return DiffSummary(added: added, deleted: deleted, fileCount: fileCount)
    }

    static func diffPathsArgument(touchedPaths: [String], worktreeRoot: String) -> [String]? {
        guard !touchedPaths.isEmpty else { return [] }
        let trimmedRoot = worktreeRoot.hasSuffix("/") ? String(worktreeRoot.dropLast()) : worktreeRoot
        let prefix = trimmedRoot + "/"
        let repoPaths = touchedPaths.compactMap { path -> String? in
            if path.hasPrefix(prefix) {
                return String(path.dropFirst(prefix.count))
            }
            return nil
        }.sorted()
        return repoPaths.isEmpty ? nil : repoPaths
    }

    static func computeDiffSummary(worktreeRoot: String, touchedPaths: [String]) -> DiffSummary? {
        guard let paths = diffPathsArgument(touchedPaths: touchedPaths, worktreeRoot: worktreeRoot) else {
            return nil
        }

        var arguments = [
            "--no-optional-locks",
            "-C", worktreeRoot,
            "diff",
            "--numstat",
            "--no-ext-diff",
            "--no-textconv",
            "HEAD",
        ]
        if !paths.isEmpty {
            arguments.append("--")
            arguments.append(contentsOf: paths)
        }

        let environment = [
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_OPTIONAL_LOCKS": "0",
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "/usr/bin:/bin",
        ]

        guard let data = runProcessWithTimeout(
            executablePath: gitExecutablePath,
            arguments: arguments,
            environment: environment,
            commandTimeout: 5
        ),
        let output = String(data: data, encoding: .utf8) else {
            return nil
        }
        return parseNumstat(output)
    }

    final class DiffThrottle: @unchecked Sendable {
        static let shared = DiffThrottle()

        private let interval: TimeInterval
        private let lock = NSLock()
        private var lastRunByWorktree: [String: Date] = [:]

        init(interval: TimeInterval = 30) {
            self.interval = interval
        }

        func shouldRun(forWorktree worktreeRoot: String, now: Date = Date()) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if let last = lastRunByWorktree[worktreeRoot], now.timeIntervalSince(last) < interval {
                return false
            }
            lastRunByWorktree[worktreeRoot] = now
            return true
        }
    }

    @MainActor
    static func refreshDiffIfNeeded(for session: SessionData) {
        let cwd = session.cwd
        guard let worktreeRoot = GitBranchReader.worktreeRoot(forRepositoryAt: cwd) else { return }
        guard DiffThrottle.shared.shouldRun(forWorktree: worktreeRoot) else { return }
        let touchedPaths = Array(session.touchedFiles.keys)
        Task.detached(priority: .utility) { [weak session] in
            let summary = computeDiffSummary(worktreeRoot: worktreeRoot, touchedPaths: touchedPaths)
            await MainActor.run {
                session?.updateDiffSummary(summary)
            }
        }
    }

    // MARK: - Worktree creation (Dispatch)

    enum WorktreeError: LocalizedError, Equatable {
        case notAGitRepository
        case invalidSlug
        case destinationAlreadyExists(String)
        case creationFailed(String)

        var errorDescription: String? {
            switch self {
            case .notAGitRepository:
                String(localized: "Selected folder is not inside a git repository.")
            case .invalidSlug:
                String(localized: "Could not derive a valid worktree name from the task.")
            case .destinationAlreadyExists(let name):
                String(localized: "Worktree folder already exists: \(name)")
            case .creationFailed(let name):
                String(localized: "Couldn't create git worktree: \(name)")
            }
        }
    }

    static func worktreeSlug(for task: String, now: Date = Date()) -> String {
        var result = ""
        var previousWasHyphen = true

        for scalar in task.lowercased().unicodeScalars {
            if (scalar >= "a" && scalar <= "z") || (scalar >= "0" && scalar <= "9") {
                result.append(Character(scalar))
                previousWasHyphen = false
            } else if !previousWasHyphen {
                result.append("-")
                previousWasHyphen = true
            }
        }

        if result.hasSuffix("-") {
            result.removeLast()
        }

        if result.count > maxSlugLength {
            result = String(result.prefix(maxSlugLength))
            while result.hasSuffix("-") {
                result.removeLast()
            }
        }

        if result.isEmpty {
            return "task-\(Int(now.timeIntervalSince1970))"
        }
        return result
    }

    static func isValidWorktreeSlug(_ slug: String) -> Bool {
        slug.range(of: #"^[a-z0-9-]{1,40}$"#, options: .regularExpression) != nil
    }

    static func worktreeDestination(
        for directory: URL,
        task: String,
        now: Date = Date()
    ) throws -> (repoRoot: String, slug: String, destination: URL) {
        guard let roots = GitBranchReader.roots(forRepositoryAt: directory.path) else {
            throw WorktreeError.notAGitRepository
        }
        let slug = worktreeSlug(for: task, now: now)
        guard isValidWorktreeSlug(slug) else {
            throw WorktreeError.invalidSlug
        }
        let repoURL = URL(fileURLWithPath: roots.repoRoot, isDirectory: true)
        let destination = repoURL
            .deletingLastPathComponent()
            .appendingPathComponent("\(repoURL.lastPathComponent)-\(slug)", isDirectory: true)
            .standardizedFileURL

        if FileManager.default.fileExists(atPath: destination.path) {
            throw WorktreeError.destinationAlreadyExists(destination.lastPathComponent)
        }
        return (roots.repoRoot, slug, destination)
    }

    static func createWorktree(for directory: URL, task: String, now: Date = Date()) throws -> URL {
        let (repoRoot, slug, destination) = try worktreeDestination(for: directory, task: task, now: now)
        let environment = [
            "GIT_TERMINAL_PROMPT": "0",
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "/usr/bin:/bin",
        ]
        _ = runProcessWithTimeout(
            executablePath: gitExecutablePath,
            arguments: ["-C", repoRoot, "worktree", "add", "-b", "\(branchPrefix)\(slug)", destination.path],
            environment: environment,
            commandTimeout: 60
        )

        let gitMarker = destination.appendingPathComponent(".git").path
        guard FileManager.default.fileExists(atPath: destination.path),
              FileManager.default.fileExists(atPath: gitMarker) else {
            throw WorktreeError.creationFailed(destination.lastPathComponent)
        }
        return destination
    }
}
