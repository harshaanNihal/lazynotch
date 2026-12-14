import Foundation

/// DEBUG-ONLY screenshot capture mode (`NOTCHDECK_CAPTURE=1`, set by scripts/shots.sh): the app shows sample data
/// only and never reads or writes the owner's saved sessions, approvals log or now-playing. Always false in Release.
enum CaptureMode {
    static var isOn: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["NOTCHDECK_CAPTURE"] == "1"
        #else
        false
        #endif
    }
}
