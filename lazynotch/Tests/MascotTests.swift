import AppKit
import XCTest
@testable import lazynotch

@MainActor
final class MascotTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func fails(_ secondsAgo: [TimeInterval]) -> [Date] { secondsAgo.map { now.addingTimeInterval(-$0) } }

    // MARK: Emotion

    func testQuietSessionIsNeutral() {
        XCTAssertEqual(MascotEmotion.derive(.init(), now: now), .neutral)
    }

    func testOneRecentFailureIsSad() {
        XCTAssertEqual(MascotEmotion.derive(.init(failureTimes: fails([120])), now: now), .sad)
        XCTAssertEqual(MascotEmotion.derive(.init(failureTimes: fails([400])), now: now), .neutral)
    }

    func testThreeFailuresInTenMinutesIsSob() {
        XCTAssertEqual(MascotEmotion.derive(.init(failureTimes: fails([60, 300, 590])), now: now), .sob)
        XCTAssertEqual(MascotEmotion.derive(.init(failureTimes: fails([60, 300, 700])), now: now), .sad)
    }

    func testBlockedOverTenMinutesIsSob() {
        XCTAssertEqual(MascotEmotion.derive(.init(blockedSince: now.addingTimeInterval(-601)), now: now), .sob)
        XCTAssertEqual(MascotEmotion.derive(.init(blockedSince: now.addingTimeInterval(-500)), now: now), .neutral)
    }

    func testCleanTurnIsHappyAndAStreakJustEndedIsElated() {
        let ended = now.addingTimeInterval(-30)
        XCTAssertEqual(MascotEmotion.derive(.init(lastTurnEndedAt: ended, lastTurnWasClean: true, cleanTurnStreak: 1), now: now), .happy)
        XCTAssertEqual(MascotEmotion.derive(.init(lastTurnEndedAt: ended, lastTurnWasClean: true, cleanTurnStreak: 3), now: now), .elated)
        let old = now.addingTimeInterval(-600)
        XCTAssertEqual(MascotEmotion.derive(.init(lastTurnEndedAt: old, lastTurnWasClean: true, cleanTurnStreak: 5), now: now), .happy)
    }

    func testFailureOutranksAHappyTurn() {
        let signals = MascotEmotion.Signals(failureTimes: fails([30]), lastTurnEndedAt: now.addingTimeInterval(-10), lastTurnWasClean: true, cleanTurnStreak: 4)
        XCTAssertEqual(MascotEmotion.derive(signals, now: now), .sad)
    }

    func testSessionTracksCleanTurns() {
        let session = SessionData(sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s"), cwd: "/tmp")
        for _ in 0..<3 {
            session.seed { $0.updateProcessingState(isProcessing: true, now: Date()) }
            session.seed { $0.updateProcessingState(isProcessing: false, now: Date()) }
        }
        XCTAssertEqual(session.cleanTurnStreak, 3)
        XCTAssertEqual(session.mascotEmotion, .elated)
        session.seed { $0.updateProcessingState(isProcessing: true, now: Date()) }
        session.seed { $0.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t1", now: Date()) }
        session.seed { $0.recordPostToolUse(tool: "Bash", toolUseId: "t1", success: false, now: Date()) }
        session.seed { $0.updateProcessingState(isProcessing: false, now: Date()) }
        XCTAssertEqual(session.cleanTurnStreak, 0)
        XCTAssertEqual(session.mascotEmotion, .sad)
    }

    // MARK: Sheet lookup

    func testFallbackChain() {
        let present: Set<String> = ["devin_working_neutral", "devin_idle_neutral", "devin_idle_sad", "devin_idle_happy"]
        let lookup = { (emotion: MascotEmotion.Kind, task: MascotSheets.Task) in
            MascotSheets.upstreamKey(family: "devin", task: task, emotion: emotion, exists: present.contains)
        }
        XCTAssertEqual(lookup(.sob, .working), "devin_working_neutral")
        XCTAssertEqual(lookup(.sob, .idle), "devin_idle_sad")
        XCTAssertEqual(lookup(.elated, .idle), "devin_idle_happy")
        XCTAssertEqual(lookup(.happy, .waiting), "devin_idle_happy")
        XCTAssertEqual(lookup(.happy, .sleeping), "devin_idle_neutral")
    }

    func testWaitingUsesTheAmberSheet() {
        XCTAssertEqual(MascotSheets.assetName(forKey: "claude_waiting_sad"), "claude_waiting_sad_amber")
        XCTAssertEqual(MascotSheets.upstreamKey(family: "codex", task: .waiting, emotion: .sob), "codex_waiting_sob")
        XCTAssertEqual(MascotSheets.upstreamKey(family: "devin", task: .waiting, emotion: .sob), "devin_waiting_neutral")
        XCTAssertEqual(MascotSheets.upstreamKey(family: "claude", task: .compacting, emotion: .sad), "claude_compacting_neutral")
    }

    func testFrameRates() {
        XCTAssertEqual(MascotSheets.fps(key: "claude_working_neutral", task: .working), 4)
        XCTAssertEqual(MascotSheets.fps(key: "claude_waiting_neutral", task: .waiting), 3)
        XCTAssertEqual(MascotSheets.fps(key: "claude_idle_neutral", task: .idle), 3)
        XCTAssertEqual(MascotSheets.fps(key: "claude_sleeping_neutral", task: .sleeping), 2)
        XCTAssertEqual(MascotSheets.fps(key: "claude_compacting_neutral", task: .compacting), 6)
        XCTAssertEqual(MascotSheets.fps(key: "claude_idle_elated", task: .idle), 7)
        XCTAssertEqual(MascotSheets.fps(key: "codex_working_happy", task: .working), 7)
    }

    func testEveryReferencedAssetLoadsFromTheBundle() throws {
        let bundle = Bundle(for: MascotSettings.self)
        for name in MascotSheets.all.keys.sorted() {
            let image = try XCTUnwrap(bundle.image(forResource: name), "missing asset \(name)")
            if let sheet = MascotSheets.all[name], sheet.frames > 1 || sheet.width <= 64 {
                XCTAssertEqual(Int(image.size.width), sheet.width * sheet.frames, name)
                XCTAssertEqual(Int(image.size.height), sheet.height, name)
            }
        }
        for kind in MascotKind.allCases {
            XCTAssertEqual(kind.drawsOwnAlert, kind.upstreamFamily != nil)
            if let family = kind.upstreamFamily {
                XCTAssertNotNil(MascotSheets.upstreamKey(family: family, task: .working, emotion: .neutral))
                XCTAssertNotNil(MascotSheets.sheet(forKey: "\(family)_idle_neutral"))
            }
        }
    }

    // MARK: Settings

    /// Mascots are an extension and start off, so these suites switch them on first.
    private func mascotsOn(_ prefix: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: "\(prefix)\(UUID())")!
        defaults.set(true, forKey: AppSettings.mascotsEnabledKey)
        return defaults
    }

    func testMascotsAreOffUntilTheExtensionIsTurnedOn() {
        let defaults = UserDefaults(suiteName: "mascot-off-\(UUID())")!
        XCTAssertFalse(MascotSettings.isEnabled(in: defaults))
        XCTAssertEqual(MascotSettings(defaults: defaults).choice(for: .claude), .theme)
    }

    func testDefaultsMapEachProviderToItsOwnMascot() {
        let settings = MascotSettings(defaults: mascotsOn("mascot-defaults-"))
        XCTAssertTrue(settings.enabled)
        XCTAssertEqual(settings.choice(for: .claude), .mascot(.claude))
        XCTAssertEqual(settings.choice(for: .codex), .mascot(.codex))
        XCTAssertEqual(settings.choice(for: .devin), .mascot(.devin))
        XCTAssertEqual(settings.choice(for: .antigravity), .mascot(.gopherPixel))
        XCTAssertEqual(settings.choice(for: nil), .theme)
    }

    func testTheNotchEarDrawsTheThemeCreatureUnlessUseInNotchIsOn() {
        let defaults = mascotsOn("mascot-notch-")
        let settings = MascotSettings(defaults: defaults)
        XCTAssertFalse(settings.inNotch)
        XCTAssertEqual(settings.choice(for: .claude, inNotch: true), .theme)
        XCTAssertEqual(settings.choice(for: .claude), .mascot(.claude))
        settings.setInNotch(true)
        XCTAssertEqual(settings.choice(for: .claude, inNotch: true), .mascot(.claude))
        XCTAssertTrue(MascotSettings(defaults: defaults).inNotch)
        settings.setChoice(.avatar(.dot), for: .codex)
        settings.setInNotch(false)
        XCTAssertEqual(settings.choice(for: .codex, inNotch: true), .avatar(.dot))
    }

    func testSlotMapsAgentNamesCaseInsensitively() {
        XCTAssertEqual(MascotSlot(agentName: "Claude"), .claude)
        XCTAssertEqual(MascotSlot(agentName: "claude-code"), .claude)
        XCTAssertEqual(MascotSlot(agentName: "codex"), .codex)
        XCTAssertEqual(MascotSlot(agentName: "devin"), .devin)
        XCTAssertEqual(MascotSlot(agentName: "agy"), .antigravity)
        XCTAssertEqual(MascotSlot(agentName: "gemini"), .antigravity)
        XCTAssertEqual(MascotSlot(agentName: "opencode"), .opencode)
        XCTAssertEqual(MascotSlot(agentName: "copilot"), .copilot)
        XCTAssertNil(MascotSlot(agentName: "aider"))
        XCTAssertEqual(MascotSlot(.devin), .devin)
    }

    // MARK: A part of the theme

    func testTheFirstPickLeavesTheOtherAgentsWhereTheyWere() {
        let settings = MascotSettings(defaults: UserDefaults(suiteName: "mascot-pick-\(UUID())")!)
        settings.pick(.mascot(.faceCat), for: .codex)
        XCTAssertTrue(settings.enabled)
        XCTAssertTrue(settings.inNotch, "a pick shows in the closed notch too, until someone turns that off")
        XCTAssertEqual(settings.choice(for: .codex), .mascot(.faceCat))
        XCTAssertEqual(settings.choice(for: .claude), .theme)
        XCTAssertNil(settings.everyone)
    }

    func testEveryoneAndEachItsOwn() {
        let settings = MascotSettings(defaults: UserDefaults(suiteName: "mascot-everyone-\(UUID())")!)
        XCTAssertEqual(settings.everyone, .theme)
        settings.pickForEveryone(.mascot(.owl))
        XCTAssertEqual(settings.everyone, .mascot(.owl))
        settings.pickEachItsOwn()
        XCTAssertTrue(settings.isEachItsOwn)
        settings.setAccessory(.crown)
        settings.pickForEveryone(.theme)
        XCTAssertFalse(settings.enabled)
        XCTAssertEqual(settings.snapshot, ThemeMascots(accessory: "crown"), "a hat stays on the theme's own face")
    }

    func testASavedThemeBringsItsMascotsBack() {
        let defaults = UserDefaults(suiteName: "mascot-saved-\(UUID())")!
        let settings = MascotSettings(defaults: defaults)
        settings.pickForEveryone(.mascot(.owl))
        settings.pick(.avatar(.dot), for: .devin)
        let saved = settings.snapshot
        settings.restore(ThemeMascots())
        XCTAssertEqual(settings.everyone, .theme)
        settings.restore(saved)
        XCTAssertEqual(settings.snapshot, saved)
        XCTAssertEqual(MascotSettings(defaults: defaults).snapshot, saved, "and after a restart")
        XCTAssertEqual(settings.choice(for: .devin), .avatar(.dot))
    }

    /// Mascots switched on before they were a part of the theme, with nothing picked, must survive a save and an Undo.
    func testMascotsFromAnOlderVersionComeBackAsTheyWere() {
        let settings = MascotSettings(defaults: mascotsOn("mascot-old-"))
        let before = settings.snapshot
        XCTAssertNotEqual(before, ThemeMascots())
        settings.restore(ThemeMascots())
        XCTAssertFalse(settings.enabled)
        settings.restore(before)
        XCTAssertEqual(settings.choice(for: .claude), .mascot(.claude))
        XCTAssertEqual(settings.choice(for: .claude, themeMascot: .crab), .theme, "a theme with its own mascot still keeps it")
    }

    func testAPresetKeepsTheMascotsUnlessToldNotTo() {
        let defaults = UserDefaults(suiteName: "mascot-keep-\(UUID())")!
        XCTAssertTrue(MascotSettings(defaults: defaults).keepsOnPreset)
        MascotSettings(defaults: defaults).keepsOnPreset = false
        XCTAssertFalse(MascotSettings(defaults: defaults).keepsOnPreset)
    }

    func testStoredKeysAreUnchanged() {
        let defaults = mascotsOn("mascot-keys-")
        defaults.set("owl", forKey: "mascot.claude")
        defaults.set("bot", forKey: "mascot.antigravity")
        let settings = MascotSettings(defaults: defaults)
        XCTAssertEqual(settings.choice(for: .claude, themeMascot: .crab), .mascot(.owl), "a picked mascot beats the theme's")
        XCTAssertEqual(settings.choice(for: .devin, themeMascot: .crab), .theme, "an unpicked slot leaves the theme its own")
        XCTAssertEqual(settings.choice(for: .claude), .mascot(.owl))
        XCTAssertEqual(settings.choice(for: .antigravity), .mascot(.bot))
    }

    func testChoicePersistsAndThemeCreatureTurnsTheMascotOff() {
        let defaults = mascotsOn("mascot-choice-")
        let settings = MascotSettings(defaults: defaults)
        settings.setChoice(.mascot(.ferris), for: .codex)
        settings.setChoice(.theme, for: .devin)
        XCTAssertEqual(MascotSettings(defaults: defaults).choice(for: .codex), .mascot(.ferris))
        XCTAssertEqual(MascotSettings(defaults: defaults).choice(for: .devin), .theme)
        settings.setEnabled(false)
        XCTAssertEqual(MascotSettings(defaults: defaults).choice(for: .codex), .theme)
        XCTAssertFalse(MascotSettings.isEnabled(in: defaults))
    }

    func testChoiceRawValuesRoundTripIncludingLegacy() {
        for kind in MascotKind.allCases { XCTAssertEqual(MascotChoice(rawValue: kind.rawValue), .mascot(kind)) }
        for style in AvatarStyle.allCases {
            XCTAssertEqual(MascotChoice(rawValue: "avatar.\(style.rawValue)"), .avatar(style))
            XCTAssertEqual(MascotChoice.avatar(style).rawValue, "avatar.\(style.rawValue)")
        }
        XCTAssertEqual(MascotChoice(rawValue: "theme"), .theme)
        XCTAssertEqual(MascotChoice.theme.rawValue, "theme")
        XCTAssertNil(MascotChoice(rawValue: "avatar.nope"))
        XCTAssertEqual(MascotSettings.resolve(choice: "nope", slot: .codex), .theme)
        XCTAssertEqual(MascotSettings.resolve(choice: nil, slot: .codex), .mascot(.codex))
    }

    func testAvatarChoiceResolvesToAStyleNotAMascot() {
        let defaults = mascotsOn("mascot-avatar-")
        let settings = MascotSettings(defaults: defaults)
        settings.setChoice(.avatar(.dot), for: .claude)
        settings.setChoice(.theme, for: .codex)
        XCTAssertEqual(defaults.string(forKey: "mascot.claude"), "avatar.dot")
        let reloaded = MascotSettings(defaults: defaults)
        XCTAssertEqual(reloaded.choice(for: .claude), .avatar(.dot))
        XCTAssertEqual(reloaded.choice(for: .codex), .theme)
        XCTAssertEqual(reloaded.choice(for: .devin), .mascot(.devin))
        settings.setEnabled(false)
        XCTAssertEqual(settings.choice(for: .claude), .theme)
    }

    func testWideArtSpreadsPastItsSquareAndTheRollCallClearsIt() {
        // Claude's art fills its 64pt frame: 12pt a side at size 15, so 4.5pt past the 7.5pt square.
        XCTAssertEqual(MascotView.spread(kind: .claude, size: 15), 4.5, accuracy: 0.01)
        XCTAssertEqual(MascotView.spread(kind: .bot, size: 15), 0)
        XCTAssertGreaterThan(MascotView.spread(kind: .ferris, size: 15), 4)
        for kind in MascotKind.allCases { XCTAssertGreaterThanOrEqual(MascotView.spread(kind: kind, size: 15), 0) }
        let spread = MascotView.spread(kind: .claude, size: 15)
        XCTAssertEqual(RollCallDots.reach(others: 2, extraOffset: spread), RollCallDots.reach(others: 2) + spread)
        XCTAssertEqual(RollCallDots.reach(others: 0, extraOffset: spread), 0)
    }
}
