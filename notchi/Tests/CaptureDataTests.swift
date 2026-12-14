import XCTest
@testable import notchi

/// Capture mode must show neutral sample data only. Every test passes the mode in, never reading the real environment.
final class CaptureDataTests: XCTestCase {
    func testListeningPortsCaptureModeReturnsSampleWithoutScanning() {
        XCTAssertEqual(ListeningPorts.scan(captureMode: true), ListeningPorts.captureSample)
        XCTAssertEqual(ListeningPorts.captureSample.map(\.port), [3000, 5173, 8080])
    }

    func testScreensStartInCaptureModeEvenWithItsSwitchOff() {
        XCTAssertTrue(SectionServices.startsClips(switchOn: false, captureMode: true))
        XCTAssertFalse(SectionServices.startsClips(switchOn: false, captureMode: false))
        XCTAssertTrue(SectionServices.startsClips(switchOn: true, captureMode: false))
    }

    func testCaptureModeIgnoresRealFocusAndLiveEarsUnlessAskedFor() {
        let real = AttentionContext(focusHoldsFinishes: true, liveEars: true)
        XCTAssertEqual(CaptureMode.neutral(real, captureMode: false, environment: [:]).focusHoldsFinishes, true)
        let off = CaptureMode.neutral(real, captureMode: true, environment: [:])
        XCTAssertFalse(off.focusHoldsFinishes)
        XCTAssertFalse(off.liveEars)
        let on = CaptureMode.neutral(AttentionContext(), captureMode: true, environment: ["NOTCHDECK_FOCUS": "1", "NOTCHDECK_LIVE_EARS": "1"])
        XCTAssertTrue(on.focusHoldsFinishes)
        XCTAssertTrue(on.liveEars)
    }
}
