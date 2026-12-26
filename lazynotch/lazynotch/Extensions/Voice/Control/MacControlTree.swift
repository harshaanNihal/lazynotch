import Foundation

/// A window's contents as the walk sees them: Accessibility in the app, plain values in tests.
nonisolated protocol MacControlNode {
    var role: String { get }
    var subrole: String { get }
    var name: String { get }
    var value: String { get }
    var identifier: String { get }
    var isEnabled: Bool { get }
    var children: [Self] { get }
}

/// Reads a window into a list, stopping at the limits. No web area is entered but Mail's compose body, password
/// fields are never read,
/// and a list row gives only its buttons and the one line of text that tells same-named buttons apart.
nonisolated enum MacControlTree {
    static let timeLimit: TimeInterval = 1
    private static let rowLimit = 30
    private static let maximumDepth = 25

    struct Reading<Node> {
        var snapshot = MacControlSnapshot()
        /// The node behind each listed element, by its id.
        var nodes: [Int: Node] = [:]
    }

    static func isDialog(role: String, subrole: String) -> Bool {
        role == "AXSheet" || ["AXDialog", "AXSystemDialog"].contains(subrole)
    }

    static func read<Node: MacControlNode>(_ window: Node, isMail: Bool = false, now: () -> Date = Date.init) -> Reading<Node> {
        var reading = Reading<Node>()
        reading.snapshot.title = window.name
        let started = now()
        // Breadth first, so what a limit leaves out is the deepest; the path puts the list back in window order.
        var queue: [(node: Node, path: [Int], inDialog: Bool)] = []
        var found: [(path: [Int], element: MacControlElement, node: Node)] = []
        var seen = 0
        var characters = 0

        func enqueue(_ node: Node, path: [Int], inDialog: Bool) {
            for (index, child) in node.children.enumerated() {
                queue.append((child, path + [index], inDialog))
            }
        }

        func add(_ element: MacControlElement, _ node: Node, _ path: [Int]) {
            characters += element.name.count + element.value.count + element.rowText.count
            found.append((path, element, node))
        }

        enqueue(window, path: [], inDialog: isDialog(role: window.role, subrole: window.subrole))
        var next = 0
        while next < queue.count {
            if seen >= MacControlCore.maximumElements || characters >= MacControlCore.maximumCharacters
                || now().timeIntervalSince(started) >= timeLimit {
                reading.snapshot.hitLimit = true
                break
            }
            let (node, path, parentIsDialog) = queue[next]
            next += 1
            seen += 1
            let role = node.role
            guard node.subrole != "AXSecureTextField" else { continue }
            let inDialog = parentIsDialog || isDialog(role: role, subrole: node.subrole)
            if role == "AXWebArea" {
                add(MacControlElement(id: 0, role: role, name: "Message", inDialog: inDialog), node, path)
                continue
            }
            if role == "AXRow" {
                let row = row(node, path: path, limit: min(rowLimit, max(1, MacControlCore.maximumElements - seen + 1)))
                seen += row.count - 1
                for (button, buttonPath) in row.buttons {
                    var element = element(button, inDialog: inDialog)
                    element.rowText = row.text
                    add(element, button, buttonPath)
                }
                continue
            }
            let listed = element(node, inDialog: inDialog)
            if listed.isTextField || listed.isPressable {
                add(listed, node, path)
            } else if role == "AXStaticText" {
                let text = node.value.isEmpty ? node.name : node.value
                if !text.isEmpty {
                    var element = listed
                    element.name = text
                    element.value = ""
                    add(element, node, path)
                    if inDialog { reading.snapshot.dialogText.append(text) }
                }
            }
            if path.count < maximumDepth, !listed.isTextField { enqueue(node, path: path, inDialog: inDialog) }
        }

        // Only now is it known whether this is a compose window.
        if isMail, found.contains(where: { $0.element.identifier == MacControlCore.mailSubject }) {
            for index in found.indices where found[index].element.isWebArea {
                let body = text(in: found[index].node, elements: MacControlCore.maximumElements - seen,
                                characters: MacControlCore.maximumCharacters - characters, until: started + timeLimit, now: now)
                found[index].element.value = body.text
                found[index].element.isCut = body.isCut
                seen += body.elements
                characters += body.text.count
            }
        }

        for (offset, entry) in found.sorted(by: { $0.path.lexicographicallyPrecedes($1.path) }).enumerated() {
            let element = entry.element.numbered(offset + 1)
            reading.snapshot.elements.append(element)
            reading.nodes[offset + 1] = entry.node
        }
        return reading
    }

    /// A list row's buttons and, only when it has one, the line of text that tells it from the others.
    static func row<Node: MacControlNode>(_ row: Node, path: [Int] = [], limit: Int = rowLimit)
        -> (buttons: [(Node, [Int])], text: String, count: Int) {
        var buttons: [(Node, [Int])] = []
        var texts: [Node] = []
        var inner = [(row, path)]
        var index = 0
        while index < inner.count, index < limit {
            let (item, itemPath) = inner[index]
            index += 1
            if ["AXButton", "AXCheckBox"].contains(item.role) { buttons.append((item, itemPath)) }
            if ["AXStaticText", "AXTextField"].contains(item.role), item.subrole != "AXSecureTextField" { texts.append(item) }
            if item.role != "AXWebArea" {
                inner += item.children.enumerated().map { ($0.element, itemPath + [$0.offset]) }
            }
        }
        let text = buttons.isEmpty ? "" : texts.lazy.map { $0.value.isEmpty ? $0.name : $0.value }.first { !$0.isEmpty } ?? ""
        return (buttons, text, index)
    }

    /// The static texts inside a compose body, a line each, in order.
    static func text<Node: MacControlNode>(
        in body: Node, elements: Int = MacControlCore.maximumElements, characters: Int = MacControlCore.maximumCharacters,
        until end: Date? = nil, now: () -> Date = Date.init
    ) -> (text: String, isCut: Bool, elements: Int) {
        let end = end ?? now() + timeLimit
        var lines: [String] = []
        var count = 0
        var length = 0
        var stack = [(body, 0)]
        while let (node, depth) = stack.popLast() {
            if count >= elements || length >= characters || now() >= end { return (lines.joined(separator: "\n"), true, count) }
            count += 1
            if node.role == "AXStaticText" {
                lines.append(node.value)
                length += node.value.count
            }
            if depth < maximumDepth { stack += node.children.reversed().map { ($0, depth + 1) } }
        }
        return (lines.joined(separator: "\n"), false, count)
    }

    /// The node on its own. Values are read for fields, check boxes and radio buttons only.
    static func element<Node: MacControlNode>(_ node: Node, id: Int = 0, inDialog: Bool) -> MacControlElement {
        var element = MacControlElement(id: id, role: node.role, inDialog: inDialog)
        guard node.subrole != "AXSecureTextField" else { return element }
        element.name = node.name
        element.identifier = node.identifier
        element.isEnabled = node.isEnabled
        element.isSearch = node.subrole == "AXSearchField"
        if element.isTextField || ["AXCheckBox", "AXRadioButton"].contains(element.role) { element.value = node.value }
        return element
    }
}
