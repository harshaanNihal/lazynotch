import XCTest
@testable import notchi

final class MergeGuardTests: XCTestCase {
    private var tempRoot: URL!

    override func setUpWithError() throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("MergeGuardTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: tempRoot)
    }

    // MARK: - Collision detection

    func testSameFileWithinWindowProducesFileCollision() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let file = "/repo/Sources/App.swift"
        let sessions: [MergeGuard.SessionSnapshot] = [
            (id: "s1", repoRoot: "/repo", worktreeRoot: "/repo", touched: [file: now.addingTimeInterval(-60)]),
            (id: "s2", repoRoot: "/repo", worktreeRoot: "/repo", touched: [file: now.addingTimeInterval(-120)]),
        ]

        let collisions = MergeGuard.collisions(sessions: sessions, now: now)

        XCTAssertEqual(collisions.count, 1)
        XCTAssertEqual(collisions.first?.severity, .file)
        XCTAssertEqual(collisions.first?.sessionIds, ["s1", "s2"])
        XCTAssertEqual(collisions.first?.filePath, file)
        XCTAssertEqual(MergeGuard.bannerTitle(for: collisions[0]), "2 agents editing Sources/App.swift")
    }

    func testSameFileOutsideWindowProducesNoCollision() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let file = "/repo/Sources/App.swift"
        let sessions: [MergeGuard.SessionSnapshot] = [
            (id: "s1", repoRoot: "/repo", worktreeRoot: "/repo", touched: [file: now.addingTimeInterval(-60)]),
            (id: "s2", repoRoot: "/repo", worktreeRoot: "/repo", touched: [file: now.addingTimeInterval(-16 * 60)]),
        ]

        let collisions = MergeGuard.collisions(sessions: sessions, now: now)

        XCTAssertTrue(collisions.isEmpty)
    }

    func testSameWorktreeWithBothActiveProducesTreeCollision() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let sessions: [MergeGuard.SessionSnapshot] = [
            (id: "s1", repoRoot: "/repo", worktreeRoot: "/repo", touched: ["/repo/A.swift": now.addingTimeInterval(-30)]),
            (id: "s2", repoRoot: "/repo", worktreeRoot: "/repo", touched: ["/repo/B.swift": now.addingTimeInterval(-45)]),
        ]

        let collisions = MergeGuard.collisions(sessions: sessions, now: now)

        XCTAssertEqual(collisions.count, 1)
        XCTAssertEqual(collisions.first?.severity, .tree)
        XCTAssertEqual(collisions.first?.sessionIds, ["s1", "s2"])
        XCTAssertEqual(collisions.first?.worktreeRoot, "/repo")
        XCTAssertEqual(MergeGuard.bannerTitle(for: collisions[0]), "2 agents in the same working tree")
    }

    func testSameWorktreeWithOnlyOneActiveSessionProducesNoCollision() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let sessions: [MergeGuard.SessionSnapshot] = [
            (id: "s1", repoRoot: "/repo", worktreeRoot: "/repo", touched: ["/repo/A.swift": now.addingTimeInterval(-30)]),
            (id: "s2", repoRoot: "/repo", worktreeRoot: "/repo", touched: [:]),
        ]

        let collisions = MergeGuard.collisions(sessions: sessions, now: now)

        XCTAssertTrue(collisions.isEmpty)
    }

    func testDifferentWorktreesOfSameRepoTouchingDifferentFilesProduceNoCollision() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let sessions: [MergeGuard.SessionSnapshot] = [
            (id: "s1", repoRoot: "/repo", worktreeRoot: "/repo", touched: ["/repo/A.swift": now.addingTimeInterval(-30)]),
            (id: "s2", repoRoot: "/repo", worktreeRoot: "/repo-wt", touched: ["/repo-wt/B.swift": now.addingTimeInterval(-30)]),
        ]

        let collisions = MergeGuard.collisions(sessions: sessions, now: now)

        XCTAssertTrue(collisions.isEmpty)
    }

    // MARK: - Banner mute filtering

    func testMutedRepoFilteredAtBannerLevel() {
        let muted = MergeGuard.Collision(
            severity: .file,
            sessionIds: ["s1", "s2"],
            repoRoot: "/repo-muted",
            worktreeRoot: "/repo-muted",
            filePath: "/repo-muted/A.swift"
        )
        let unmuted = MergeGuard.Collision(
            severity: .tree,
            sessionIds: ["s3", "s4"],
            repoRoot: "/repo-active",
            worktreeRoot: "/repo-active",
            filePath: nil
        )

        let filtered = MergeGuard.bannerCollisions(from: [muted, unmuted], mutedRepoRoots: ["/repo-muted"])

        XCTAssertEqual(filtered, [unmuted])
    }

    // MARK: - Numstat parsing

    func testParseNumstatCountsAdditionsDeletionsFilesAndBinaryEntries() {
        let sample = """
        120\t30\tSources/App.swift
        22\t8\tSources/View.swift
        -\t-\tAssets/icon.png
        0\t0\tEmpty.swift
        """

        let summary = MergeGuard.parseNumstat(sample)

        XCTAssertEqual(summary, MergeGuard.DiffSummary(added: 142, deleted: 38, fileCount: 4))
        XCTAssertEqual(summary?.badgeText, "+142 \u{2212}38 · 4 files uncommitted")
    }

    func testParseNumstatEmptyOutputReturnsNil() {
        XCTAssertNil(MergeGuard.parseNumstat(""))
        XCTAssertNil(MergeGuard.parseNumstat("\n"))
    }

    func testParseNumstatSingularFileLabel() {
        let summary = MergeGuard.parseNumstat("3\t1\tREADME.md\n")
        XCTAssertEqual(summary?.badgeText, "+3 \u{2212}1 · 1 file uncommitted")
    }

    // MARK: - Slug derivation and validation

    func testWorktreeSlugDerivationAndValidation() {
        let slug = MergeGuard.worktreeSlug(for: "Fix login bug in Auth.swift!")
        XCTAssertEqual(slug, "fix-login-bug-in-auth-swift")
        XCTAssertTrue(MergeGuard.isValidWorktreeSlug(slug))

        let longTask = "Implement a very comprehensive multi worktree collision detector with detailed diagnostics"
        let longSlug = MergeGuard.worktreeSlug(for: longTask)
        XCTAssertLessThanOrEqual(longSlug.count, 40)
        XCTAssertFalse(longSlug.hasSuffix("-"))
        XCTAssertTrue(MergeGuard.isValidWorktreeSlug(longSlug))

        let nonAsciiDate = Date(timeIntervalSince1970: 1_750_000_000)
        let fallback = MergeGuard.worktreeSlug(for: "日本語のタスク 🚀", now: nonAsciiDate)
        XCTAssertEqual(fallback, "task-1750000000")
        XCTAssertTrue(MergeGuard.isValidWorktreeSlug(fallback))

        XCTAssertFalse(MergeGuard.isValidWorktreeSlug(""))
        XCTAssertFalse(MergeGuard.isValidWorktreeSlug("UpperCase"))
        XCTAssertFalse(MergeGuard.isValidWorktreeSlug("has space"))
        XCTAssertFalse(MergeGuard.isValidWorktreeSlug(String(repeating: "a", count: 41)))
    }

    func testWorktreeDestinationRefusesNonRepoAndExistingPath() throws {
        XCTAssertThrowsError(try MergeGuard.worktreeDestination(for: tempRoot, task: "fix bug")) { error in
            XCTAssertEqual(error as? MergeGuard.WorktreeError, .notAGitRepository)
        }

        let repo = tempRoot.appendingPathComponent("myrepo", isDirectory: true)
        try FileManager.default.createDirectory(at: repo.appendingPathComponent(".git"), withIntermediateDirectories: true)
        let existingTarget = tempRoot.appendingPathComponent("myrepo-fix-bug", isDirectory: true)
        try FileManager.default.createDirectory(at: existingTarget, withIntermediateDirectories: true)

        XCTAssertThrowsError(try MergeGuard.worktreeDestination(for: repo, task: "fix bug")) { error in
            XCTAssertEqual(error as? MergeGuard.WorktreeError, .destinationAlreadyExists("myrepo-fix-bug"))
        }
    }

    // MARK: - Touched files & GitRoots & Throttle

    @MainActor
    func testSessionDataNoteTouchedFileResolvesRelativePathsAndCapsAt200() {
        let session = SessionData(sessionId: "s1", provider: .claude, cwd: tempRoot.path)
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        for i in 0..<205 {
            session.noteTouchedFile("file\(i).swift", at: base.addingTimeInterval(Double(i)))
        }

        XCTAssertEqual(session.touchedFiles.count, 200)
        let resolvedFirst = MergeGuard.resolvePath("file0.swift", relativeTo: tempRoot.path)!
        let resolvedLast = MergeGuard.resolvePath("file204.swift", relativeTo: tempRoot.path)!
        XCTAssertNil(session.touchedFiles[resolvedFirst])
        XCTAssertNotNil(session.touchedFiles[resolvedLast])
    }

    func testTouchedFilePathExtractsWriteToolsAndIgnoresReads() {
        let editPath = MergeGuard.touchedFilePath(
            tool: "Edit",
            toolInput: ["file_path": "Sources/App.swift"],
            cwd: tempRoot.path
        )
        let notebookPath = MergeGuard.touchedFilePath(
            tool: "NotebookEdit",
            toolInput: ["notebook_path": "nb.ipynb"],
            cwd: tempRoot.path
        )
        let readPath = MergeGuard.touchedFilePath(
            tool: "Read",
            toolInput: ["file_path": "Sources/App.swift"],
            cwd: tempRoot.path
        )

        XCTAssertEqual(editPath, MergeGuard.resolvePath("Sources/App.swift", relativeTo: tempRoot.path))
        XCTAssertEqual(notebookPath, MergeGuard.resolvePath("nb.ipynb", relativeTo: tempRoot.path))
        XCTAssertNil(readPath)
    }

    func testGitBranchReaderResolvesSharedRepoRootForWorktrees() throws {
        let mainRepo = tempRoot.appendingPathComponent("main-repo", isDirectory: true)
        let commonGitDir = mainRepo.appendingPathComponent(".git", isDirectory: true)
        let worktreeGitDir = commonGitDir.appendingPathComponent("worktrees/feat", isDirectory: true)
        try FileManager.default.createDirectory(at: worktreeGitDir, withIntermediateDirectories: true)
        try "../..\n".write(to: worktreeGitDir.appendingPathComponent("commondir"), atomically: true, encoding: .utf8)

        let worktree = tempRoot.appendingPathComponent("feat-wt", isDirectory: true)
        let nested = worktree.appendingPathComponent("Sources", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try "gitdir: \(worktreeGitDir.path)\n".write(to: worktree.appendingPathComponent(".git"), atomically: true, encoding: .utf8)

        let mainRoots = GitBranchReader.roots(forRepositoryAt: mainRepo.path)
        let wtRoots = GitBranchReader.roots(forRepositoryAt: nested.path)

        XCTAssertEqual(mainRoots?.repoRoot, mainRepo.resolvingSymlinksInPath().standardizedFileURL.path)
        XCTAssertEqual(wtRoots?.repoRoot, mainRoots?.repoRoot)
        XCTAssertEqual(wtRoots?.worktreeRoot, worktree.resolvingSymlinksInPath().standardizedFileURL.path)
    }

    func testDiffThrottleLimitsChecksPerWorktreeToOncePer30Seconds() {
        let throttle = MergeGuard.DiffThrottle(interval: 30)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertTrue(throttle.shouldRun(forWorktree: "/repo-a", now: t0))
        XCTAssertFalse(throttle.shouldRun(forWorktree: "/repo-a", now: t0.addingTimeInterval(29)))
        XCTAssertTrue(throttle.shouldRun(forWorktree: "/repo-b", now: t0.addingTimeInterval(1)))
        XCTAssertTrue(throttle.shouldRun(forWorktree: "/repo-a", now: t0.addingTimeInterval(30)))
    }

    func testMuteRepoPersistsInUserDefaults() throws {
        let suiteName = "MergeGuardTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        MergeGuard.muteRepo("/repo-a", in: defaults)
        MergeGuard.muteRepo("/repo-b", in: defaults)

        XCTAssertEqual(MergeGuard.mutedRepoRoots(in: defaults), ["/repo-a", "/repo-b"])
    }

    func testDiffPathsArgumentFiltersOutsideWorktreePaths() {
        XCTAssertEqual(MergeGuard.diffPathsArgument(touchedPaths: [], worktreeRoot: "/repo"), [])
        XCTAssertEqual(
            MergeGuard.diffPathsArgument(
                touchedPaths: ["/repo/Sources/App.swift", "/Users/dev/.claude/plans/p.md"],
                worktreeRoot: "/repo"
            ),
            ["Sources/App.swift"]
        )
        XCTAssertNil(
            MergeGuard.diffPathsArgument(
                touchedPaths: ["/Users/dev/.claude/plans/p.md"],
                worktreeRoot: "/repo"
            )
        )
    }

    @MainActor
    func testSessionStoreRecordsTouchedFilesForClaudeAndDevinPreToolUse() {
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
        defer {
            for key in Array(SessionStore.shared.sessions.keys) {
                SessionStore.shared.dismissSession(key)
            }
            SessionStore.shared.resetTestingHooks()
        }

        let claudeEvent = HookEvent(
            provider: .claude,
            rawSessionId: "mg-claude-\(UUID().uuidString)",
            transcriptPath: nil,
            cwd: tempRoot.path,
            event: .preToolUse,
            status: "running_tool",
            tool: "Edit",
            toolInput: ["file_path": AnyCodable("Sources/A.swift")],
            toolUseId: "t1"
        )
        let devinEvent = HookEvent(
            provider: .devin,
            rawSessionId: "mg-devin-\(UUID().uuidString)",
            transcriptPath: nil,
            cwd: tempRoot.path,
            event: .preToolUse,
            status: "running_tool",
            tool: "Write",
            toolInput: ["path": AnyCodable("Sources/B.swift")],
            toolUseId: "t2"
        )

        let claudeSession = SessionStore.shared.process(claudeEvent)
        let devinSession = SessionStore.shared.process(devinEvent)

        XCTAssertEqual(
            Set(claudeSession.touchedFiles.keys),
            [MergeGuard.resolvePath("Sources/A.swift", relativeTo: tempRoot.path)!]
        )
        XCTAssertEqual(
            Set(devinSession.touchedFiles.keys),
            [MergeGuard.resolvePath("Sources/B.swift", relativeTo: tempRoot.path)!]
        )
    }
}
