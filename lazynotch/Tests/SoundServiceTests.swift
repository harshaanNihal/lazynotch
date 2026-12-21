import XCTest
@testable import lazynotch

/// Which selection a moment plays. Pure: the selection function and the stored value, never real audio.
/// Whether a sound plays at all (mute, Focus, terminal focus) is `AttentionPolicy`'s call and is tested there.
@MainActor
final class SoundServiceTests: XCTestCase {
    private let main = NotificationSoundSelection.system(.pop)
    private let finishedChoice = NotificationSoundSelection.system(.glass)

    // MARK: Finished turns

    func testFinishedTurnUsesItsOwnSelection() {
        XCTAssertEqual(SoundService.selection(finished: true, main: main, finishedChoice: finishedChoice), finishedChoice)
    }

    func testFinishedTurnFallsBackToMainWhenUnset() {
        XCTAssertEqual(SoundService.selection(finished: true, main: main, finishedChoice: nil), main)
    }

    func testFinishedTurnCanUseACustomSound() {
        let id = UUID()
        XCTAssertEqual(SoundService.selection(finished: true, main: main, finishedChoice: .custom(id)), .custom(id))
    }

    // MARK: Other moments keep the main selection

    func testPermissionRequestStillUsesMainEvenWhenFinishedIsSet() {
        XCTAssertEqual(SoundService.selection(finished: false, main: main, finishedChoice: finishedChoice), main)
    }

    func testPermissionRequestUsesMainWhenFinishedIsUnset() {
        XCTAssertEqual(SoundService.selection(finished: false, main: main, finishedChoice: nil), main)
    }

    // MARK: Stored value

    /// "Same sound" is stored as an absent key, so clearing the choice must remove the key rather than keep a value.
    func testFinishedChoiceRoundTripsAndClearingRemovesTheKey() throws {
        let suiteName = "SoundServiceTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let key = "finishedNotificationSoundSelection"

        defaults.setEncoded(finishedChoice, forKey: key)
        XCTAssertEqual(defaults.decoded(NotificationSoundSelection.self, forKey: key), finishedChoice)

        defaults.setEncoded(nil as NotificationSoundSelection?, forKey: key)
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertNil(defaults.decoded(NotificationSoundSelection.self, forKey: key))
    }
}
