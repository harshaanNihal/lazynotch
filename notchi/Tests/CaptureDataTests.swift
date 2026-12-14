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
}
