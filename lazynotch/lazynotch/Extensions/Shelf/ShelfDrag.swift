import AppKit

/// Where a dragged file can be let go.
enum ShelfPlace: Equatable, Identifiable {
    case keep, airDrop
    case agent(id: String, name: String)

    var id: String {
        switch self {
        case .keep: "keep"
        case .airDrop: "airdrop"
        case .agent(let id, _): "agent-" + id
        }
    }

    static let agentLimit = 3

    /// An open band that names an agent closes once names are hidden.
    static func mustClose(_ places: [ShelfPlace], namesAreHidden: Bool) -> Bool {
        namesAreHidden && places.contains { if case .agent = $0 { true } else { false } }
    }

    /// Keep, AirDrop and the most recently active agents. An agent takes one path, so several files get none;
    /// nor does a call, where a shared screen would show the names.
    static func offered(agents: [(id: String, name: String, lastActive: Date)], fileCount: Int, namesAreHidden: Bool = false) -> [ShelfPlace] {
        guard fileCount == 1, !namesAreHidden else { return [.keep, .airDrop] }
        let recent = agents.sorted { $0.lastActive > $1.lastActive }.prefix(agentLimit)
        return [.keep, .airDrop] + recent.map { .agent(id: $0.id, name: $0.name) }
    }
}

/// The closed notch and the band that grows from it, in screen coordinates (y up).
struct ShelfBandGeometry: Equatable {
    /// The black the closed notch draws.
    let notch: CGRect

    static let width: CGFloat = 440
    static let placesHeight: CGFloat = 96
    /// How far below the notch a drag is noticed: a few points, as anything further hides what is under the notch.
    /// Never sideways: that is the menu bar.
    static let reach: CGFloat = 6
    /// The notch shape's sides stand this far in from the band's edges; the columns sit between them.
    static let side = NotchConstants.openedCornerRadii.top

    var band: CGRect {
        let width = max(Self.width, notch.width)
        return CGRect(x: notch.midX - width / 2, y: notch.minY - Self.placesHeight, width: width, height: notch.height + Self.placesHeight)
    }

    // The +1 on each top edge: a pointer against the top of the screen sits exactly on maxY, which `contains` excludes.
    func opens(at point: CGPoint) -> Bool {
        !notch.isEmpty && CGRect(x: notch.minX, y: notch.minY - Self.reach, width: notch.width, height: notch.height + Self.reach + 1).contains(point)
    }

    /// Whether an open band stays open: inside it, but not out in the menu bar beside the notch.
    func holds(_ point: CGPoint) -> Bool {
        let inBand = point.x >= band.minX && point.x < band.maxX && point.y >= band.minY && point.y <= band.maxY
        return inBand && (point.y < notch.minY || (point.x >= notch.minX && point.x <= notch.maxX))
    }

    /// The place under the pointer: equal columns below the notch row.
    func place(at point: CGPoint, count: Int) -> Int? {
        guard count > 0, holds(point), point.y < notch.minY else { return nil }
        let column = (band.width - 2 * Self.side) / CGFloat(count)
        return max(0, min(count - 1, Int((point.x - band.minX - Self.side) / column)))
    }
}

/// What is known about the drag under way. No AppKit state, so the rules are tested without a real drag.
struct ShelfDrag: Equatable {
    enum Phase: Equatable {
        case idle
        /// Files are being dragged, away from the notch.
        case carrying(files: Int)
        case open(files: Int)
    }

    private(set) var phase = Phase.idle
    /// The drag pasteboard's change count when the button went down. It keeps the last drag's files, so only
    /// a count that has moved since then is a drag now.
    private var countAtDown: Int?

    mutating func mouseDown(changeCount: Int) {
        countAtDown = changeCount
        phase = .idle
    }

    mutating func moved(to point: CGPoint, changeCount: Int, fileCount: () -> Int, geometry: ShelfBandGeometry, allowed: Bool) {
        if phase == .idle {
            guard let countAtDown, changeCount != countAtDown else { return }
            let files = fileCount()
            guard files > 0 else {
                // Some other kind of drag: not asked again until the next mouse-down.
                self.countAtDown = nil
                return
            }
            phase = .carrying(files: files)
        }
        switch phase {
        case .carrying(let files) where allowed && geometry.opens(at: point): phase = .open(files: files)
        case .open(let files) where !allowed || !geometry.holds(point): phase = .carrying(files: files)
        default: break
        }
    }

    /// The button came up, or the drop landed.
    mutating func ended() {
        countAtDown = nil
        phase = .idle
    }

    /// How many files a drag carries. Files and folders only: a web page's image or link also offers HTML.
    static func fileCount(on pasteboard: NSPasteboard) -> Int {
        guard let types = pasteboard.types, types.contains(.fileURL), !types.contains(.html) else { return 0 }
        return pasteboard.pasteboardItems?.filter { $0.types.contains(.fileURL) }.count ?? 0
    }
}
