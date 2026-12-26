import AppKit
import ApplicationServices

/// Everything the job does to another app. Elements are opaque ids: a step acts on the element the model saw,
/// re-read, and never searches for it by name again. Nonisolated: Accessibility blocks, so it stays off the main thread.
nonisolated protocol MacControlAccessing: Sendable {
    /// The app's focused window.
    func focusedWindow(of pid: pid_t) async -> Int?
    func isFocused(_ window: Int, of pid: pid_t) async -> Bool
    func read(_ window: Int, isMail: Bool) async -> MacControlSnapshot?
    /// The same element as it is now, or nil once it is gone or no longer in that window.
    func element(_ id: Int, in window: Int) async -> MacControlElement?
    /// The field or control with the cursor, when it is in that window. The same id for the same element.
    func focusedElement(of pid: pid_t, in window: Int) async -> MacControlElement?
    func press(_ id: Int) async -> Bool
    /// Changes one range of a field that still says `expected` and returns what it says afterwards. Nil: nothing was written.
    func replace(_ range: NSRange, of expected: String, with text: String, in id: Int) async -> String?
    func confirm(_ id: Int) async -> Bool
    /// Screen points, from the top left of the main display.
    func frame(of id: Int) async -> CGRect?
    func windowFrame(_ window: Int) async -> CGRect?

    /// Mail's compose body only: put the cursor in it, at its end or its top.
    func focusBody(_ id: Int, atEnd: Bool) async -> Bool
    /// Types characters into Mail, and nothing but Mail, and only while the cursor is in that web area.
    func type(_ chunk: String, into id: Int, of pid: pid_t) async -> MacControlTyping

    /// Forgets every element.
    func reset() async
}

nonisolated enum MacControlTyping: Sendable { case typed, cursorElsewhere, failed }

/// One element of another app. Every read is its own Accessibility call, under the app's 1 s timeout.
nonisolated struct MacControlAXNode: MacControlNode {
    let element: AXUIElement

    static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    static func elementValue(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = value(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private func string(_ attribute: String) -> String { Self.value(element, attribute) as? String ?? "" }

    var role: String { string(kAXRoleAttribute) }
    var subrole: String { string(kAXSubroleAttribute) }
    var identifier: String { string(kAXIdentifierAttribute) }
    var isEnabled: Bool { Self.value(element, kAXEnabledAttribute) as? Bool ?? true }

    var name: String {
        for attribute in [kAXTitleAttribute, kAXDescriptionAttribute] {
            let name = string(attribute)
            if !name.isEmpty { return name }
        }
        if let title = Self.elementValue(element, kAXTitleUIElementAttribute),
           let name = Self.value(title, kAXValueAttribute) as? String, !name.isEmpty { return name }
        return string(kAXPlaceholderValueAttribute)
    }

    var value: String {
        let value = Self.value(element, kAXValueAttribute)
        return value as? String ?? (value as? NSNumber)?.stringValue ?? ""
    }

    var children: [Self] {
        (Self.value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []).map(Self.init)
    }
}

/// The real thing. Only the two-key job builds it, and only while the switch is on.
actor MacControlAccessibility: MacControlAccessing {
    /// Set on the system-wide element, because on any other it covers that one element only.
    private static let timeout: Float = 1
    private static let settle: Duration = .milliseconds(300)

    private var elements: [Int: AXUIElement] = [:]
    /// What a listed element was found with: its row's text and whether it sits in a dialog.
    private var listed: [Int: MacControlElement] = [:]
    private var next = 0

    private func keep(_ element: AXUIElement) -> Int {
        next += 1
        elements[next] = element
        return next
    }

    init() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), Self.timeout)
    }

    private func application(_ pid: pid_t) -> AXUIElement { AXUIElementCreateApplication(pid) }

    /// `AXWindows` leaves out windows on other desktops; the focused window is there.
    func focusedWindow(of pid: pid_t) async -> Int? {
        MacControlAXNode.elementValue(application(pid), kAXFocusedWindowAttribute).map(keep)
    }

    func isFocused(_ window: Int, of pid: pid_t) async -> Bool {
        guard let held = elements[window],
              let now = MacControlAXNode.elementValue(application(pid), kAXFocusedWindowAttribute)
        else { return false }
        return CFEqual(held, now)
    }

    /// Element ids from the walk start at 1, so they are moved past the window ids already handed out.
    func read(_ window: Int, isMail: Bool) async -> MacControlSnapshot? {
        guard let held = elements[window] else { return nil }
        // Mail's main window is left unread: a compose window has its subject field right under the window.
        if isMail, !MacControlAXNode(element: held).children.contains(where: { $0.identifier == MacControlCore.mailSubject }) {
            return MacControlSnapshot()
        }
        var reading = MacControlTree.read(MacControlAXNode(element: held), isMail: isMail)
        reading.snapshot.elements = reading.snapshot.elements.map { element in
            guard let node = reading.nodes[element.id] else { return element }
            let id = keep(node.element)
            listed[id] = element.numbered(id)
            return element.numbered(id)
        }
        return reading.snapshot
    }

    private func isIn(_ window: Int, _ element: AXUIElement) -> Bool {
        guard let held = elements[window] else { return false }
        if let own = MacControlAXNode.elementValue(element, kAXWindowAttribute), CFEqual(own, held) { return true }
        // A sheet's buttons name the sheet as their window.
        var current = element
        for _ in 0..<12 {
            guard let parent = MacControlAXNode.elementValue(current, kAXParentAttribute) else { return false }
            if CFEqual(parent, held) { return true }
            current = parent
        }
        return false
    }

    func element(_ id: Int, in window: Int) async -> MacControlElement? {
        guard let held = elements[id], isIn(window, held) else { return nil }
        let node = MacControlAXNode(element: held)
        // A password field is never handed out.
        guard !node.role.isEmpty, node.subrole != "AXSecureTextField" else { return nil }
        let before = listed[id]
        var element = MacControlTree.element(node, id: id, inDialog: before?.inDialog ?? isInDialog(held))
        if element.isWebArea {
            let body = MacControlTree.text(in: node)
            element.name = before?.name ?? element.name
            element.value = body.text
            element.isCut = body.isCut
        }
        // Tables reuse their rows: the same button may now sit beside other text.
        if let before, !before.rowText.isEmpty { element.rowText = rowText(around: held) }
        if let before, before.role == "AXStaticText" { element.name = node.value.isEmpty ? node.name : node.value }
        return element
    }

    /// For a field that was not in the list. Cut off by the depth limit counts as a dialog, so it asks.
    private func isInDialog(_ element: AXUIElement) -> Bool {
        var current = element
        for _ in 0..<25 {
            let node = MacControlAXNode(element: current)
            if MacControlTree.isDialog(role: node.role, subrole: node.subrole) { return true }
            guard let parent = MacControlAXNode.elementValue(current, kAXParentAttribute) else { return false }
            current = parent
        }
        return true
    }

    private func rowText(around element: AXUIElement) -> String {
        var current = element
        for _ in 0..<8 {
            guard let parent = MacControlAXNode.elementValue(current, kAXParentAttribute) else { break }
            let node = MacControlAXNode(element: parent)
            if node.role == "AXRow" {
                return MacControlTree.row(node).text
            }
            current = parent
        }
        return ""
    }

    func focusedElement(of pid: pid_t, in window: Int) async -> MacControlElement? {
        guard let focused = MacControlAXNode.elementValue(application(pid), kAXFocusedUIElementAttribute),
              isIn(window, focused)
        else { return nil }
        let id = elements.first { CFEqual($0.value, focused) }?.key ?? keep(focused)
        return await element(id, in: window)
    }

    func press(_ id: Int) async -> Bool {
        guard let element = elements[id] else { return false }
        return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    }

    /// A write can report success and change nothing, so the field is focused first and read back after.
    func replace(_ range: NSRange, of expected: String, with text: String, in id: Int) async -> String? {
        guard let element = elements[id] else { return nil }
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        // A stop during the wait throws, and then nothing is written.
        guard (try? await Task.sleep(for: Self.settle)) != nil,
              MacControlCore.isSame(MacControlAXNode(element: element).value, expected) else { return nil }
        var cf = CFRange(location: range.location, length: range.length)
        guard let value = AXValueCreate(.cfRange, &cf),
              AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value) == .success
        else { return nil }
        AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString)
        try? await Task.sleep(for: Self.settle)
        // Calendar's new-event field was only seen to take a whole value. Empty before, so nothing can be lost.
        if expected.isEmpty, !Task.isCancelled, MacControlAXNode(element: element).value.isEmpty {
            AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, text as CFString)
            try? await Task.sleep(for: Self.settle)
        }
        return MacControlAXNode.value(element, kAXValueAttribute) as? String
    }

    func confirm(_ id: Int) async -> Bool {
        guard let element = elements[id] else { return false }
        return AXUIElementPerformAction(element, kAXConfirmAction as CFString) == .success
    }

    func frame(of id: Int) async -> CGRect? { elements[id].flatMap(Self.frame) }
    func windowFrame(_ window: Int) async -> CGRect? { elements[window].flatMap(Self.frame) }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero, size = CGSize.zero
        guard let position = MacControlAXNode.value(element, kAXPositionAttribute),
              let extent = MacControlAXNode.value(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(extent) == AXValueGetTypeID(),
              AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
              AXValueGetValue(unsafeDowncast(extent, to: AXValue.self), .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    func focusBody(_ id: Int, atEnd: Bool) async -> Bool {
        guard let body = elements[id] else { return false }
        AXUIElementSetAttributeValue(body, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        guard (try? await Task.sleep(for: Self.settle)) != nil else { return false }
        // Best effort: move the cursor with WebKit's text markers, so no key is pressed. The read-back decides.
        var marker: CFTypeRef?
        let edge = atEnd ? "AXEndTextMarker" : "AXStartTextMarker"
        if AXUIElementCopyAttributeValue(body, edge as CFString, &marker) == .success, let marker {
            var range: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                body, "AXTextMarkerRangeForUnorderedTextMarkers" as CFString, [marker, marker] as CFArray, &range
            ) == .success, let range {
                AXUIElementSetAttributeValue(body, "AXSelectedTextMarkerRange" as CFString, range)
            }
        }
        // Typing over a selection would take text away.
        return (MacControlAXNode.value(body, kAXSelectedTextAttribute) as? String ?? "").isEmpty
    }

    private func bodyHasFocus(_ id: Int, of pid: pid_t) -> Bool {
        guard let body = elements[id],
              var current = MacControlAXNode.elementValue(application(pid), kAXFocusedUIElementAttribute)
        else { return false }
        for _ in 0..<12 {
            if CFEqual(current, body) { return true }
            guard let parent = MacControlAXNode.elementValue(current, kAXParentAttribute) else { return false }
            current = parent
        }
        return false
    }

    /// To Mail's process alone, never a global post, with no modifier and no key code that means anything.
    func type(_ chunk: String, into id: Int, of pid: pid_t) async -> MacControlTyping {
        guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == MacControlCore.mail else { return .failed }
        guard bodyHasFocus(id, of: pid), !Task.isCancelled else { return .cursorElsewhere }
        let units = Array(chunk.utf16)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: isDown) else { return .failed }
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            event.postToPid(pid)
        }
        try? await Task.sleep(for: .milliseconds(30))
        return .typed
    }

    func reset() async {
        elements = [:]
        listed = [:]
    }
}
