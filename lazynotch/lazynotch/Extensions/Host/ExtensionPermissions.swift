import EventKit
import Foundation

/// The permissions that switched-on features use, for "Check my setup". Only silent reads: status calls and
/// what a running feature already recorded. Nothing here asks, lists a folder or sends an Apple event.
@MainActor
enum ExtensionPermissions {
    static func current(in defaults: UserDefaults = .standard) -> [SetupCheck.Permission] {
        guard !CaptureMode.isOn else { return [] }
        var result: [SetupCheck.Permission] = []
        if ExtensionID.day.isOn(in: defaults) {
            result.append(.calendar(access(.event)))
            result.append(.reminders(access(.reminder)))
        }
        if ExtensionID.music.isOn(in: defaults) {
            result.append(.musicAutomation(refused: NowPlayingService.shared.needsAutomationPermission))
        }
        if ExtensionID.screens.isOn(in: defaults) {
            let store = ClipStore.shared
            let folder: SetupCheck.Folder = switch store.folderProblem {
            case .unreadable?: .refused
            case .missing?: .missing
            case nil: store.watchedFolder == nil ? .notTried : .opened
            }
            result.append(.screenshotFolder(folder))
        }
        if AppSettings.doubleTapOpenEnabled(in: defaults) {
            result.append(.accessibility(trusted: ModifierDoubleTapService.isTrusted()))
        }
        if defaults.object(forKey: AppSettings.controlTerminalTabsKey) as? Bool ?? true {
            result.append(.terminalAutomation(refused: !TerminalJumpService.automationDenied.isEmpty))
        }
        return result
    }

    private static func access(_ type: EKEntityType) -> SetupCheck.Access {
        switch EKEventStore.authorizationStatus(for: type) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }
}
