import SwiftUI

/// Why a theme can't be used, in words its maker can act on. Shown by the `lazynotch` command.
struct ThemeProblem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// A theme as a file (`theme.json`): colours and named parts lazyNotch already has. It can't carry code.
struct ThemeFile: Codable, Equatable, Sendable {
    enum Scheme: String, Codable, Sendable { case dark, light }

    struct FontChoice: Codable, Equatable, Sendable {
        var design: ThemeFontDesign?
        var family: String?
        /// A face with even figures for times and costs, when `family` has none.
        var data: String?
        /// Page titles in this face, not New York.
        var titles: Bool?
    }

    struct Frame: Codable, Equatable, Sendable {
        var stroke: Double
        var opacity: Double
        var usesInk: Bool?
        var shadow: Double?
    }

    static let currentFormat = 1
    static let fileName = "theme.json"

    var format = currentFormat
    var id: String
    var name: String
    var version: String
    var author: String
    var licence: String
    /// One line about the theme.
    var about: String?
    var aliases: [String]?
    var scheme: Scheme
    /// The id of its dark or light counterpart, for Match system appearance.
    var twin: String?
    /// `ground`, `ink` and `alive` are needed; the rest are worked out from them.
    var colours: [String: String]
    var accentName: String?
    var font: FontChoice?
    var avatar: AvatarStyle?
    var creature: String?
    var corners: CornerStyle?
    var motion: MotionStyle?
    var glow: GlowStyle?
    var moments: [String]?
    var background: ThemeBackdrop?
    /// A picture beside `theme.json`, instead of `background`.
    var image: String?
    /// How strongly the background shows, 0.05 to 1.
    var backgroundStrength: Double?
    var frame: Frame?
    var cards: CardMaterial?
    var layout: PanelLayout?
    /// Font files beside `theme.json`. Used only when the theme came from the store.
    var fonts: [String]?
    var link: String?

    static func decode(_ data: Data) throws -> ThemeFile {
        let file: ThemeFile
        do { file = try JSONDecoder().decode(ThemeFile.self, from: data) } catch let error as DecodingError {
            throw ThemeProblem("theme.json: \(Self.explain(error))")
        }
        guard file.format >= 1 else { throw ThemeProblem("theme.json: \"format\" must be 1.") }
        guard file.format <= currentFormat else { throw ThemeProblem("\(file.name) needs a newer lazyNotch.") }
        return file
    }

    var encoded: Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { $0 + Data("\n".utf8) } ?? Data()
    }

    private static func explain(_ error: DecodingError) -> String {
        func path(_ c: DecodingError.Context) -> String { c.codingPath.map(\.stringValue).joined(separator: ".") }
        switch error {
        case .keyNotFound(let key, _): return "\"\(key.stringValue)\" is missing."
        case .typeMismatch(_, let c), .valueNotFound(_, let c): return "\"\(path(c))\" has the wrong kind of value."
        case .dataCorrupted(let c): return c.codingPath.isEmpty ? "this isn't valid JSON." : "\"\(path(c))\": \(c.debugDescription)"
        @unknown default: return error.localizedDescription
        }
    }
}

// MARK: - Colours

extension ThemeFile {
    /// Roles a file may set after the palette is worked out. Amber, the black band and the providers' colours aren't here:
    /// amber always means an agent needs you.
    static let fineRoles: [String: WritableKeyPath<ThemePalette, Color>] = [
        "onAccent": \.onAccent, "onBubble": \.onBubble,
        "panelTop": \.panelTop, "panelMid": \.panelMid, "panelBottom": \.panelBottom,
        "bandInk": \.bandInk, "bandInkSecondary": \.bandInkSecondary, "bandWell": \.bandWell, "bandAlive": \.bandAlive,
        "bandSlate": \.bandSlate, "bandSlateDeep": \.bandSlateDeep, "bandOnAccent": \.bandOnAccent, "bandFault": \.bandFault,
        "planMode": \.planMode, "acceptEdits": \.acceptEdits, "autoMode": \.autoMode, "bypassPermissions": \.bypassPermissions,
        "gitBranch": \.gitBranch, "pullRequest": \.pullRequest, "messageBlue": \.iMessageBlue,
        "bubble": \.promptBubbleFill, "bubbleInk": \.promptBubbleInk, "bubbleLink": \.bubbleLink, "green": \.green,
        "chipWarm": \.chipWarm, "chipBlue": \.chipBlue, "chipScript": \.chipScript, "chipGreen": \.chipGreen, "chipCyan": \.chipCyan,
    ]
    static let baseRoles = ["ground", "well", "ink", "inkSecondary", "inkDim", "inkDimText", "slate", "alive", "aliveInk", "needsYouInk", "fault", "avatarRing"]

    func palette() throws -> ThemePalette {
        for key in colours.keys.sorted() where !Self.baseRoles.contains(key) && Self.fineRoles[key] == nil {
            throw ThemeProblem("colours: \"\(key)\" isn't a colour a theme can set.")
        }
        func colour(_ key: String) throws -> Color? {
            guard let hex = colours[key] else { return nil }
            guard let colour = Color(hex: hex) else { throw ThemeProblem("colours: \"\(key)\" must look like #1a2b3c.") }
            return colour
        }
        func needed(_ key: String) throws -> Color {
            guard let colour = try colour(key) else { throw ThemeProblem("colours: \"\(key)\" is missing.") }
            return colour
        }
        let isLight = scheme == .light
        let ground = try needed("ground"), ink = try needed("ink"), alive = try needed("alive")
        let well = try colour("well") ?? ThemePalette.mix(ground, ink, 0.08)
        func readable(_ c: Color) -> Color {
            isLight ? ThemePalette.darkened(c, againstAll: [ground, well], targetContrast: 4.6)
                : ThemePalette.lightened(c, againstAll: [ground, well], targetContrast: 4.6)
        }
        let secondary = try colour("inkSecondary") ?? readable(ThemePalette.mix(ink, ground, 0.25))
        let dim = try colour("inkDim") ?? ThemePalette.mix(ink, ground, 0.5)
        let dimText = try colour("inkDimText") ?? readable(ThemePalette.mix(ink, ground, 0.42))
        let slate = try colour("slate") ?? ThemePalette.mix(ground, ink, 0.24)
        let fault = try colour("fault") ?? readable(Color(red: 1, green: 107 / 255, blue: 107 / 255))
        var p: ThemePalette
        if isLight {
            p = .light(
                ground: ground, well: well, inkPrimary: ink, inkSecondary: secondary, inkDim: dim, inkDimText: dimText, slateDeep: slate,
                alive: alive, aliveInk: try colour("aliveInk") ?? readable(alive),
                needsYouInk: try colour("needsYouInk") ?? readable(ThemePalette.needsYouAmber), fault: fault,
                band: ThemePack.night.palette
            )
            p.bandAlive = alive
        } else {
            p = .dark(
                ground: ground, well: well, inkPrimary: ink, inkSecondary: secondary, inkDim: dim, inkDimText: dimText, slateDeep: slate,
                alive: alive, fault: fault
            )
            if let aliveInk = try colour("aliveInk") { p.aliveInk = aliveInk }
        }
        if let ring = try colour("avatarRing") { p.avatarRing = ring }
        for (key, path) in Self.fineRoles { if let c = try colour(key) { p[keyPath: path] = c } }
        return p
    }
}

// MARK: - The theme it makes

extension ThemeFile {
    static let momentNames: [String: ThemeMoments] = ["reveal": .glowReveal, "arcs": .rakedArcs, "rail": .feedRail]

    static let creatures: [String: ThemeCreature] = [
        "triangle": .constellationTriangle, "sprite": .phosphorSprite, "diamond": .prismDiamond,
        "flower": .stickerFlower, "cross": .swissCross, "block": .voltBlock,
    ]

    /// `picture` is the image named by `image`, already read.
    func pack(picture: CGImage? = nil) throws -> ThemePack {
        var played: ThemeMoments = []
        for name in moments ?? [] {
            guard let moment = Self.momentNames[name] else { throw ThemeProblem("moments: there is no \"\(name)\". Use reveal, arcs or rail.") }
            played.insert(moment)
        }
        if let creature, Self.creatures[creature] == nil {
            throw ThemeProblem("creature: there is no \"\(creature)\". Use \(Self.creatures.keys.sorted().joined(separator: ", ")).")
        }
        let strength = min(1, max(0.05, backgroundStrength ?? 1))
        let backdrop: ThemeEffect? = if let picture {
            ThemeEffect(id: "image:\(id)@\(version)") { _ in
                Image(decorative: picture, scale: 1).resizable().scaledToFill().opacity(strength)
            }
        } else {
            background?.drawing?.faded(strength)
        }
        return ThemePack(
            id: id,
            aliases: (aliases ?? []).map { $0.lowercased() },
            displayName: name,
            accentLabel: accentName.map(Self.translated) ?? String(localized: "Its own"),
            momentsLabel: about.map(Self.translated) ?? "",
            palette: try palette(),
            typography: ThemeTypography(
                design: (font?.design ?? .system).fontDesign, customFamily: font?.family, dataFamily: font?.data,
                headlineFollowsPack: font?.titles ?? false
            ),
            avatar: avatar ?? .dot,
            corners: corners ?? .round,
            motion: motion ?? .calm,
            glow: glow ?? .soft,
            colorScheme: scheme == .light ? .light : nil,
            twinId: twin,
            moments: played,
            backdrop: backdrop,
            creature: creature.flatMap { Self.creatures[$0] },
            framing: frame.map {
                ThemeFraming(strokeWidth: min(3, max(0, $0.stroke)), strokeOpacity: min(1, max(0, $0.opacity)), usesPrimaryStroke: $0.usesInk ?? false, shadowOffset: min(4, max(0, $0.shadow ?? 0)))
            } ?? .none,
            layout: layout ?? .focusCard,
            inspiration: link.flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil },
            material: cards ?? .soft
        )
    }

    /// The themes that used to be built in keep their translated labels; any other label is shown as written.
    private static func translated(_ label: String) -> String { Bundle.main.localizedString(forKey: label, value: label, table: nil) }
}
