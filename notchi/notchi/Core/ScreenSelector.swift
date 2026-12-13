import AppKit
import Combine

enum ScreenSelectionMode: String, Codable {
    case automatic
    case specificScreen
    case followActive
}

struct ScreenIdentifier: Codable, Equatable, Hashable {
    let displayID: CGDirectDisplayID?
    let localizedName: String

    private static let screenNumberKey = NSDeviceDescriptionKey("NSScreenNumber")

    init(screen: NSScreen) {
        self.displayID = screen.deviceDescription[Self.screenNumberKey] as? CGDirectDisplayID
        self.localizedName = screen.localizedName
    }

    func matches(_ screen: NSScreen) -> Bool {
        let screenNumber = screen.deviceDescription[Self.screenNumberKey] as? CGDirectDisplayID

        if let savedID = displayID, let screenNumber, savedID == screenNumber {
            return true
        }
        return localizedName == screen.localizedName
    }

    /// The index of the screen this identifier names: the saved display ID first, and the name only when no screen
    /// has that ID. Two identical monitors share a name, so a name match must never beat an ID match.
    func matchIndex(in screens: [(id: CGDirectDisplayID?, name: String)]) -> Int? {
        if let displayID, let exact = screens.firstIndex(where: { $0.id == displayID }) { return exact }
        return screens.firstIndex { $0.name == localizedName }
    }

    func match(in screens: [NSScreen]) -> NSScreen? {
        let entries = screens.map { (id: $0.deviceDescription[Self.screenNumberKey] as? CGDirectDisplayID, name: $0.localizedName) }
        return matchIndex(in: entries).map { screens[$0] }
    }
}

@MainActor
final class ScreenSelector: ObservableObject {
    static let shared = ScreenSelector()

    @Published private(set) var availableScreens: [NSScreen] = []
    @Published private(set) var selectedScreen: NSScreen?
    @Published var selectionMode: ScreenSelectionMode = .automatic
    @Published var isPickerExpanded: Bool = false

    private let modeKey = "screenSelectionMode"
    private let screenIdentifierKey = "selectedScreenIdentifier"
    private var savedIdentifier: ScreenIdentifier?
    private var candidateScreenID: String?
    private var pointerScreenSince: Date?
    private var followWorkspaceObserver: NSObjectProtocol?
    private var followTimer: Timer?

    private let userDefaults: UserDefaults
    private let notificationCenter: NotificationCenter
    private let workspaceNotificationCenter: NotificationCenter
    private let observeExternalState: Bool
    private let availableScreensProvider: @MainActor () -> [NSScreen]
    private let builtInOrMainProvider: @MainActor () -> NSScreen?
    private let mouseLocationProvider: @MainActor () -> CGPoint
    private let isExpandedProvider: @MainActor () -> Bool
    private let isPinnedProvider: @MainActor () -> Bool
    private let nowProvider: @MainActor () -> Date

    init(
        userDefaults: UserDefaults = .standard,
        notificationCenter: NotificationCenter = .default,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        observeExternalState: Bool = true,
        availableScreensProvider: @escaping @MainActor () -> [NSScreen] = { NSScreen.screens },
        builtInOrMainProvider: @escaping @MainActor () -> NSScreen? = { NSScreen.builtInOrMain },
        mouseLocationProvider: @escaping @MainActor () -> CGPoint = { NSEvent.mouseLocation },
        isExpandedProvider: @escaping @MainActor () -> Bool = { NotchPanelManager.shared.isExpanded },
        isPinnedProvider: @escaping @MainActor () -> Bool = { NotchPanelManager.shared.isPinned },
        nowProvider: @escaping @MainActor () -> Date = { Date() }
    ) {
        self.userDefaults = userDefaults
        self.notificationCenter = notificationCenter
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.observeExternalState = observeExternalState
        self.availableScreensProvider = availableScreensProvider
        self.builtInOrMainProvider = builtInOrMainProvider
        self.mouseLocationProvider = mouseLocationProvider
        self.isExpandedProvider = isExpandedProvider
        self.isPinnedProvider = isPinnedProvider
        self.nowProvider = nowProvider
        loadPreferences()
        refreshScreens()
        updateFollowMonitoring()
    }

    deinit {
        MainActor.assumeIsolated {
            stopFollowMonitoring()
        }
    }

    func refreshScreens() {
        availableScreens = availableScreensProvider()
        selectedScreen = resolveSelectedScreen()
    }

    func selectScreen(_ screen: NSScreen) {
        selectionMode = .specificScreen
        savedIdentifier = ScreenIdentifier(screen: screen)
        candidateScreenID = nil
        pointerScreenSince = nil
        selectedScreen = screen
        savePreferences()
        updateFollowMonitoring()
    }

    func selectAutomatic() {
        selectionMode = .automatic
        savedIdentifier = nil
        candidateScreenID = nil
        pointerScreenSince = nil
        selectedScreen = resolveSelectedScreen()
        savePreferences()
        updateFollowMonitoring()
    }

    func selectFollowActive() {
        selectionMode = .followActive
        savedIdentifier = nil
        candidateScreenID = nil
        pointerScreenSince = nil
        selectedScreen = resolveSelectedScreen()
        savePreferences()
        updateFollowMonitoring()
    }

    func evaluateFollowActive() {
        guard selectionMode == .followActive else { return }
        let previousID = selectedScreen.map(Self.screenID(for:))
        availableScreens = availableScreensProvider()
        let resolved = resolveSelectedScreen()
        let nextID = resolved.map(Self.screenID(for:))
        selectedScreen = resolved

        if nextID != previousID {
            candidateScreenID = nil
            pointerScreenSince = nil
            notificationCenter.post(
                name: NSApplication.didChangeScreenParametersNotification,
                object: nil
            )
        }
    }

    func isSelected(_ screen: NSScreen) -> Bool {
        guard let selected = selectedScreen else { return false }
        return ScreenIdentifier(screen: screen) == ScreenIdentifier(screen: selected)
    }

    static func screenID(for screen: NSScreen) -> String {
        if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
            return String(number)
        }
        return screen.localizedName
    }

    private func resolveSelectedScreen() -> NSScreen? {
        switch selectionMode {
        case .automatic:
            return builtInOrMainProvider()

        case .specificScreen:
            if let identifier = savedIdentifier,
               let match = identifier.match(in: availableScreens) {
                return match
            }
            return builtInOrMainProvider()

        case .followActive:
            let currentScreen = selectedScreen.flatMap { current in
                let currentID = Self.screenID(for: current)
                return availableScreens.first { Self.screenID(for: $0) == currentID }
            }
            let currentID = currentScreen.map(Self.screenID(for:))
            let pointerLocation = mouseLocationProvider()
            let pointerScreen = availableScreens.first { $0.frame.contains(pointerLocation) }
                ?? availableScreens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(pointerLocation) }
            let pointerID = pointerScreen.map(Self.screenID(for:))
            let now = nowProvider()
            let isExpanded = isExpandedProvider()
            let isPinned = isPinnedProvider()

            if isExpanded || isPinned || pointerID == nil || pointerID == currentID {
                candidateScreenID = nil
                pointerScreenSince = nil
            } else if pointerID != candidateScreenID {
                candidateScreenID = pointerID
                pointerScreenSince = now
            }

            let nextID = DisplayPolicy.nextScreenID(
                current: currentID,
                pointerScreen: pointerID,
                pointerScreenSince: pointerScreenSince,
                now: now,
                isExpanded: isExpanded,
                isPinned: isPinned
            )

            if let nextID,
               let match = availableScreens.first(where: { Self.screenID(for: $0) == nextID }) {
                return match
            }
            return currentScreen ?? builtInOrMainProvider()
        }
    }

    private func updateFollowMonitoring() {
        guard observeExternalState, selectionMode == .followActive else {
            stopFollowMonitoring()
            return
        }
        guard followWorkspaceObserver == nil && followTimer == nil else { return }

        followWorkspaceObserver = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateFollowActive()
            }
        }

        followTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateFollowActive()
            }
        }
    }

    private func stopFollowMonitoring() {
        followTimer?.invalidate()
        followTimer = nil
        if let followWorkspaceObserver {
            workspaceNotificationCenter.removeObserver(followWorkspaceObserver)
            self.followWorkspaceObserver = nil
        }
    }

    private func loadPreferences() {
        if let modeString = userDefaults.string(forKey: modeKey),
           let mode = ScreenSelectionMode(rawValue: modeString) {
            selectionMode = mode
        }

        if let data = userDefaults.data(forKey: screenIdentifierKey),
           let identifier = try? JSONDecoder().decode(ScreenIdentifier.self, from: data) {
            savedIdentifier = identifier
        }
    }

    private func savePreferences() {
        userDefaults.set(selectionMode.rawValue, forKey: modeKey)

        if let identifier = savedIdentifier,
           let data = try? JSONEncoder().encode(identifier) {
            userDefaults.set(data, forKey: screenIdentifierKey)
        } else {
            userDefaults.removeObject(forKey: screenIdentifierKey)
        }
    }
}
