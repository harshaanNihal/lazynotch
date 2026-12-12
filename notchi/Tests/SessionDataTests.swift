import CoreGraphics
import XCTest
@testable import notchi

@MainActor
final class SessionDataTests: XCTestCase {
    func testAutoPermissionModeShowsAutoBadge() {
        let session = SessionData(sessionId: "auto-session", provider: .claude, cwd: "/tmp/project")

        session.seed { $0.permissionMode = "auto" }

        XCTAssertEqual(session.currentModeDisplay, "Auto")
    }

    func testRecordUserPromptUnwrapsPastedContentTags() {
        let session = SessionData(sessionId: "pasted-session", provider: .claude, cwd: "/tmp/project")

        let prompt = "look at this <pasted_content id=\"c32b\">\nfix the bubble\n</pasted_content id=\"c32b\"> please"
        session.seed { $0.recordUserPrompt(PromptRecord(text: prompt), provider: .claude, now: Date()) }

        XCTAssertEqual(session.lastUserPrompt, "look at this fix the bubble please")
    }

    func testRecordUserPromptKeepsPromptsWithoutPastedContentTagsUnchanged() {
        let session = SessionData(sessionId: "plain-session", provider: .claude, cwd: "/tmp/project")

        session.seed {
            $0.recordUserPrompt(PromptRecord(text: "what does <pasted_content> mean in <b>this</b> file?"), provider: .claude, now: Date())
        }

        XCTAssertEqual(session.lastUserPrompt, "what does <pasted_content> mean in <b>this</b> file?")
    }

    func testRecordUserPromptLeavesCodexPromptsVerbatim() {
        let session = SessionData(sessionId: "codex-session", provider: .codex, cwd: "/tmp/project")
        let prompt = "why does <pasted_content id=\"x\">text</pasted_content id=\"x\"> show up?"

        session.seed { $0.recordUserPrompt(PromptRecord(text: prompt), provider: .codex, now: Date()) }

        XCTAssertEqual(session.lastUserPrompt, prompt)
    }

    func testDefaultPermissionModeShowsNoBadge() {
        let session = SessionData(sessionId: "default-session", provider: .claude, cwd: "/tmp/project")

        XCTAssertNil(session.currentModeDisplay)
    }

    func testSpinnerVerbOnlyAdvancesWhenReplyCycleAdvances() {
        let session = SessionData(sessionId: "session-1", cwd: "/tmp/project")
        let initialVerb = session.currentSpinnerVerb

        session.seed { $0.recordPreToolUse(tool: "Read", toolInput: ["file_path": "README.md"], toolUseId: "tool-1", now: Date()) }
        session.seed { $0.recordPostToolUse(tool: "Read", toolUseId: "tool-1", success: true, now: Date()) }

        XCTAssertEqual(session.currentSpinnerVerb, initialVerb)

        session.advanceSpinnerVerbForReply()

        XCTAssertNotEqual(session.currentSpinnerVerb, initialVerb)
        XCTAssertTrue(SpinnerVerbs.all.contains(session.currentSpinnerVerb))
    }

    func testSessionStartsWithProviderSpecificSpinnerVerb() {
        let claude = SessionData(sessionId: "claude-session", provider: .claude, cwd: "/tmp/project")
        let codex = SessionData(sessionId: "codex-session", provider: .codex, cwd: "/tmp/project")

        XCTAssertEqual(claude.currentSpinnerVerb, "Clauding")
        XCTAssertEqual(codex.currentSpinnerVerb, "Codexing")
    }

    func testStableIdentifierIncludesProviderWhenRawSessionIdMatches() {
        let claude = SessionData(sessionId: "shared-session", provider: .claude, cwd: "/tmp/project")
        let codex = SessionData(sessionId: "shared-session", provider: .codex, cwd: "/tmp/project")

        XCTAssertNotEqual(claude.id, codex.id)
        XCTAssertEqual(claude.id, "claude:shared-session")
        XCTAssertEqual(codex.id, "codex:shared-session")
    }

    private static let standardContextWindow = 200_000
    private static let extendedContextWindow = 1_000_000

    func testContextWindowIsStandardWhileUsageFitsInIt() {
        let session = SessionData(sessionId: "ctx-standard", provider: .claude, cwd: "/tmp")
        session.updateContextTokens(200_000)

        XCTAssertEqual(session.contextWindowTokens, Self.standardContextWindow)
    }

    func testContextWindowBecomesExtendedOnceUsagePassesTheStandardWindow() {
        let session = SessionData(sessionId: "ctx-extended", provider: .claude, cwd: "/tmp")
        session.updateContextTokens(200_001)

        XCTAssertEqual(session.contextWindowTokens, Self.extendedContextWindow)
    }

    func testContextWindowStaysExtendedAfterCompactionShrinksUsage() {
        let session = SessionData(sessionId: "ctx-compacted", provider: .claude, cwd: "/tmp")
        session.updateContextTokens(232_000)
        session.updateContextTokens(18_000)

        XCTAssertEqual(session.contextWindowTokens, Self.extendedContextWindow)
    }

    func testContextTokensTrackTheLatestReply() {
        let session = SessionData(sessionId: "ctx-latest", provider: .claude, cwd: "/tmp")
        session.updateContextTokens(232_000)
        session.updateContextTokens(18_000)

        XCTAssertEqual(session.contextTokens, 18_000)
    }

    func testContextWindowIsExtendedWhenAnEarlierReplyInTheSameReadPassedTheStandardWindow() {
        let session = SessionData(sessionId: "ctx-peak", provider: .claude, cwd: "/tmp")
        session.updateContextTokens(18_000, peak: 232_000)

        XCTAssertEqual(session.contextWindowTokens, Self.extendedContextWindow)
    }

    // MARK: - Claude account

    private static let personalAccountPath = "/Users/someone/.claude-personal"

    func testClaudeAccountDirectoryComesFromTheTranscriptPath() {
        let directory = SessionData.claudeConfigDirectory(
            transcriptPath: "\(Self.personalAccountPath)/projects/-Users-someone-app/1b2c.jsonl",
            rawConfigDir: nil
        )

        XCTAssertEqual(directory?.path, Self.personalAccountPath)
    }

    func testSubagentTranscriptPathPointsAtTheSameAccountDirectory() {
        let directory = SessionData.claudeConfigDirectory(
            transcriptPath: "\(Self.personalAccountPath)/projects/-Users-someone-app/1b2c/subagents/agent-7.jsonl",
            rawConfigDir: nil
        )

        XCTAssertEqual(directory?.path, Self.personalAccountPath)
    }

    func testAccountDirectoryInsideAProjectsFolderIsKeptWhole() {
        let accountInsideProjects = "/Users/someone/projects/claude-work"

        let directory = SessionData.claudeConfigDirectory(
            transcriptPath: "\(accountInsideProjects)/projects/-Users-someone-projects-app/1b2c.jsonl",
            rawConfigDir: nil
        )

        XCTAssertEqual(directory?.path, accountInsideProjects)
    }

    func testAccountDirectoryFallsBackToAnAbsoluteConfigDirWithoutATranscript() {
        let directory = SessionData.claudeConfigDirectory(transcriptPath: nil, rawConfigDir: Self.personalAccountPath)

        XCTAssertEqual(directory?.path, Self.personalAccountPath)
    }

    func testRelativeConfigDirWithoutATranscriptGivesNoAccountDirectory() {
        XCTAssertNil(SessionData.claudeConfigDirectory(transcriptPath: nil, rawConfigDir: "claude-personal"))
    }

    func testT3ScratchFolderShowsItsPromptWords() {
        XCTAssertEqual(
            SessionData.projectName(forDirectory: "/Users/someone/.t3/scratch/2026-11-22-hey-test-2437ec67"),
            "hey test"
        )
    }

    func testT3ScratchFolderWithTheFullThreadIdShowsItsPromptWords() {
        XCTAssertEqual(
            SessionData.projectName(
                forDirectory: "/Users/someone/.t3/scratch/2026-11-22-fix-login-bug-0f3a9c2e7b1d4e5f8a6b9c0d1e2f3a4b"
            ),
            "fix login bug"
        )
    }

    func testT3ScratchFolderWithACollisionSuffixShowsItsPromptWords() {
        XCTAssertEqual(
            SessionData.projectName(
                forDirectory: "/Users/someone/.t3/scratch/2026-11-22-fix-login-bug-0f3a9c2e7b1d4e5f8a6b9c0d1e2f3a4b-9e8d7c6b"
            ),
            "fix login bug"
        )
    }

    func testT3ScratchFolderKeepsALongLastPromptWord() {
        XCTAssertEqual(
            SessionData.projectName(forDirectory: "/Users/someone/.t3/scratch/2026-11-22-fix-authentication-2437ec67"),
            "fix authentication"
        )
    }

    func testT3ScratchFolderKeepsAnEightLetterLastPromptWord() {
        XCTAssertEqual(
            SessionData.projectName(forDirectory: "/Users/someone/.t3/scratch/2026-11-22-fix-database-2437ec67"),
            "fix database"
        )
    }

    func testT3ScratchFolderWithoutPromptWordsKeepsItsFolderName() {
        XCTAssertEqual(
            SessionData.projectName(forDirectory: "/Users/someone/.t3/scratch/2026-11-22-2437ec67"),
            "2026-11-22-2437ec67"
        )
    }

    func testT3ScratchFolderWithoutPromptWordsButWithACollisionSuffixKeepsItsFolderName() {
        let folder = "2026-11-22-0f3a9c2e7b1d4e5f8a6b9c0d1e2f3a4b-9e8d7c6b"

        XCTAssertEqual(SessionData.projectName(forDirectory: "/Users/someone/.t3/scratch/\(folder)"), folder)
    }

    func testDatedFolderOutsideAScratchFolderKeepsItsName() {
        XCTAssertEqual(
            SessionData.projectName(forDirectory: "/Users/someone/notes/2026-11-22-hey-test-2437ec67"),
            "2026-11-22-hey-test-2437ec67"
        )
    }

    func testProjectFolderKeepsItsName() {
        XCTAssertEqual(SessionData.projectName(forDirectory: "/Users/someone/Developer/notchi"), "notchi")
    }
}
