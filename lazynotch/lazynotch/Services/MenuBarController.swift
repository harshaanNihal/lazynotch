import AppKit

/// The optional menu-bar item (Settings › General, off by default). Template symbol only, so the system tints it.
@MainActor
final class MenuBarController: NSObject {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?

    /// Shows or removes the item to match the saved setting.
    func sync(defaults: UserDefaults = .standard) {
        AppSettings.showMenuBarItem(in: defaults) ? show() : hide()
    }

    private func show() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "bolt.horizontal", accessibilityDescription: String(localized: "lazyNotch"))
            image?.isTemplate = true
            button.image = image
            button.toolTip = String(localized: "lazyNotch")
        }
        item.menu = makeMenu()
        statusItem = item
    }

    private func hide() {
        guard let statusItem else { return }
        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(item(String(localized: "Open lazyNotch"), #selector(openPanel), key: ""))
        menu.addItem(item(String(localized: "Settings…"), #selector(openSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Quit lazyNotch"), #selector(quit), key: "q"))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func openPanel() {
        NotchPanelManager.shared.expand(reason: .user)
    }

    @objc private func openSettings() {
        NotchPanelManager.shared.expand(reason: .user)
        NotificationCenter.default.post(name: .notchDeckOpenPage, object: "settings")
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
