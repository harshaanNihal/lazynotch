import SwiftUI

/// Whether the Tools tab shows: while a tool or a plugin is on.
@propertyWrapper
struct ToolsShown: DynamicProperty {
    static let ids = ExtensionID.allCases.filter { $0.group == .tools }

    @AppStorage(ExtensionID.search.key) private var search = false
    @AppStorage(ExtensionID.controls.key) private var controls = false
    @AppStorage(ExtensionID.timers.key) private var timers = false
    @AppStorage(ExtensionID.clipboard.key) private var clipboard = false
    @AppStorage(ExtensionID.system.key) private var system = false
    @AppStorage(ExtensionID.quickTools.key) private var quickTools = false
    @AppStorage(Extensions.pluginsOnKey) private var plugins = ""

    var wrappedValue: Bool { search || controls || timers || clipboard || system || quickTools || !plugins.isEmpty }

    static func current(in defaults: UserDefaults = .standard) -> Bool {
        ids.contains { $0.isOn(in: defaults) } || defaults.string(forKey: Extensions.pluginsOnKey)?.isEmpty == false
    }
}

/// Screens and Shelf both hold files on their way somewhere, so with both on they share the Shelf tab.
enum ShelfSection: String, CaseIterable {
    case files, screens

    static let key = "shelfSection"

    var title: String {
        switch self {
        case .files: String(localized: "Files")
        case .screens: String(localized: "Screenshots")
        }
    }

    static func isShared(in defaults: UserDefaults = .standard) -> Bool {
        ExtensionID.shelf.isOn(in: defaults) && ExtensionID.screens.isOn(in: defaults)
    }

    /// The page to open for `page`: Screens is a part of Shelf while they share its tab.
    static func opening(_ page: AuxPage?, in defaults: UserDefaults = .standard) -> AuxPage? {
        guard page == .clips, isShared(in: defaults) else { return page }
        defaults.set(screens.rawValue, forKey: key)
        return .shelf
    }
}
