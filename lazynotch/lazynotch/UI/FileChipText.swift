import AppKit
import SwiftUI

/// Prompts sit on the panel ground, never on a bubble fill, so chips read in the pack's own ink (white on Daylight is 1.1:1).
enum ChipSurface {
    case panel
    /// The user's own message, on the pack's bubble fill.
    case bubble

    var chipForeground: Color {
        switch self {
        case .panel: NightPalette.ink.opacity(0.92)
        case .bubble: ThemeStore.shared.resolved.palette.promptBubbleInk
        }
    }
}

/// Marks the file-size text `displayAttributed` adds after an image link, so it's drawn as a dim label.
nonisolated enum ImageSizeLabelAttribute: AttributedStringKey {
    typealias Value = Bool
    static let name = "lazynotch.imageSizeLabel"
}

enum FileChipText {
    struct IconStyle: Equatable {
        let assetName: String
        let tint: Color
    }

    private enum TintRole {
        case warm, blue, script, green, cyan

        func color(in palette: ThemePalette) -> Color {
            switch self {
            case .warm: palette.chipWarm
            case .blue: palette.chipBlue
            case .script: palette.chipScript
            case .green: palette.chipGreen
            case .cyan: palette.chipCyan
            }
        }
    }

    private static let iconSpecByExtension: [String: (assetName: String, role: TintRole)] = {
        var map: [String: (assetName: String, role: TintRole)] = [:]
        func add(_ exts: [String], _ asset: String, _ role: TintRole) {
            for ext in exts { map[ext] = ("fileicon_\(asset)", role) }
        }
        add(["swift"], "swift", .warm)
        add(["ts", "tsx"], "typescript", .blue)
        add(["js", "jsx", "mjs", "cjs"], "javascript", .script)
        add(["sh", "bash", "zsh"], "bash", .green)
        add(["py"], "python", .blue)
        add(["rs"], "rust", .warm)
        add(["go"], "go", .cyan)
        return map
    }()

    private static let chippableExtensions: Set<String> = Set(iconSpecByExtension.keys).union([
        "json", "xcstrings", "md", "markdown", "yml", "yaml",
        "html", "htm", "css", "scss", "txt", "log",
    ])

    static func iconStyle(forFilename filename: String) -> IconStyle? {
        let basename = filename.lowercased()
        guard let dot = basename.lastIndex(of: "."), dot != basename.startIndex else {
            return nil
        }
        guard let spec = iconSpecByExtension[String(basename[basename.index(after: dot)...])] else {
            return nil
        }
        return IconStyle(assetName: spec.assetName, tint: spec.role.color(in: ThemeStore.shared.resolved.palette))
    }

    // Hoisted so the regex compiles once rather than on every run of every render.
    private static let filenamePattern = /\.?[A-Za-z0-9_][A-Za-z0-9_.+-]*\.[A-Za-z0-9]{1,12}/

    static func isFilenameShaped(_ text: String) -> Bool {
        text.wholeMatch(of: filenamePattern) != nil
            && !text.hasSuffix(".")
    }

    private static let knownExtensionPattern: Regex<AnyRegexOutput>? = {
        let exts = chippableExtensions.sorted { $0.count > $1.count }.joined(separator: "|")
        return try? Regex("\\b[A-Za-z0-9_][A-Za-z0-9_.+-]*\\.(?:\(exts))\\b")
    }()

    enum Segment: Equatable {
        case plain(AttributedString)
        case code(String)
        case chip(String, link: URL? = nil)
        case image(String, link: URL)
        case imageSize(String)
    }

    // Matches T3 Code's attachment label: "CleanShot 2026-11-16 …9.17 PM@2x.png".
    private static let imageNameHeadLength = 21
    private static let imageNameTailLength = 14

    static func middleTruncatedImageName(_ name: String) -> String {
        guard name.count > imageNameHeadLength + imageNameTailLength + 1 else { return name }
        return name.prefix(imageNameHeadLength) + "…" + name.suffix(imageNameTailLength)
    }

    static func isImageFileLink(_ link: URL) -> Bool {
        link.isFileURL && UserPromptContentParser.imageExtensions.contains(link.pathExtension.lowercased())
    }

    static func inlineAttributed(_ markdown: String) -> AttributedString {
        (try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(markdown)
    }

    private static func localFileLink(_ link: URL) -> URL? {
        if link.isFileURL { return link }
        guard link.scheme == nil, link.path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: link.path)
    }

    static func segments(from attributed: AttributedString) -> [Segment] {
        var result: [Segment] = []

        func appendPlainScanningFilenames(_ sub: AttributedString) {
            guard let pattern = knownExtensionPattern else {
                result.append(.plain(sub))
                return
            }
            let text = String(sub.characters)
            var cursor = text.startIndex
            for match in text.matches(of: pattern) {
                if match.range.lowerBound > cursor {
                    result.append(.plain(slice(sub, in: text, from: cursor, to: match.range.lowerBound)))
                }
                result.append(.chip(String(text[match.range])))
                cursor = match.range.upperBound
            }
            if cursor < text.endIndex {
                result.append(.plain(slice(sub, in: text, from: cursor, to: text.endIndex)))
            }
        }

        for run in attributed.runs {
            let sub = AttributedString(attributed[run.range])
            let text = String(sub.characters)
            let isCode = run.inlinePresentationIntent?.contains(.code) == true

            if run[ImageSizeLabelAttribute.self] == true {
                result.append(.imageSize(text))
            } else if isCode {
                result.append(isFilenameShaped(text) ? .chip(text) : .code(text))
            } else if let link = run.link, isImageFileLink(link) {
                result.append(.image(text, link: link))
            } else if let link = run.link {
                let basename = (text as NSString).lastPathComponent
                if let fileLink = localFileLink(link), isFilenameShaped(basename) {
                    result.append(.chip(basename, link: fileLink))
                } else {
                    result.append(.plain(sub))
                }
            } else {
                appendPlainScanningFilenames(sub)
            }
        }
        return result
    }

    private static func slice(
        _ sub: AttributedString, in text: String,
        from: String.Index, to: String.Index
    ) -> AttributedString {
        let lower = sub.characters.index(sub.startIndex, offsetBy: text.distance(from: text.startIndex, to: from))
        let upper = sub.characters.index(sub.startIndex, offsetBy: text.distance(from: text.startIndex, to: to))
        return AttributedString(sub[lower..<upper])
    }

    /// Rewrites local file links to their basename, and image links to their shortened name and size,
    /// so the string's characters match what is drawn and callers can slice it (e.g. for truncation).
    static func displayAttributed(_ attributed: AttributedString) -> AttributedString {
        var result = AttributedString()
        for run in attributed.runs {
            var piece = AttributedString(attributed[run.range])
            if let link = run.link, run.inlinePresentationIntent?.contains(.code) != true, isImageFileLink(link) {
                result.append(AttributedString(middleTruncatedImageName(String(piece.characters)), attributes: run.attributes))
                if let size = fileSizeLabel(for: link) {
                    var label = AttributedString(" " + size)
                    label[ImageSizeLabelAttribute.self] = true
                    result.append(label)
                }
                continue
            }
            if let link = run.link, run.inlinePresentationIntent?.contains(.code) != true {
                let text = String(piece.characters)
                let basename = (text as NSString).lastPathComponent
                if localFileLink(link) != nil, isFilenameShaped(basename), basename != text {
                    piece = AttributedString(basename, attributes: run.attributes)
                }
            }
            result.append(piece)
        }
        return result
    }

    /// Mirrors the fonts `render` uses so TextKit can lay the text out the way SwiftUI will.
    static func measurementAttributedString(
        from attributed: AttributedString,
        fontSize: CGFloat,
        fontScale: CGFloat = 1,
        typography: ThemeTypography = ThemeStore.shared.resolved.typography
    ) -> NSAttributedString {
        let scaledSize = fontSize * fontScale
        let baseFont = typography.nsFont(size: scaledSize)
        let boldFont = typography.nsFont(size: scaledSize, weight: .bold)
        let chipFont = typography.nsFont(size: scaledSize - 1, weight: .medium, design: .monospaced)
        let imageSizeFont = typography.nsFont(size: scaledSize * imageSizeFontRatio, design: .default)
        let iconAdvance = (scaledSize - 2) + ("\u{202F}" as NSString).size(withAttributes: [.font: baseFont]).width

        let output = NSMutableAttributedString()
        for segment in segments(from: attributed) {
            switch segment {
            case .plain(let sub):
                for run in sub.runs {
                    let isBold = run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true
                    var attributes: [NSAttributedString.Key: Any] = [.font: isBold ? boldFont : baseFont]
                    attributes[.link] = run.link
                    output.append(NSAttributedString(string: String(sub[run.range].characters), attributes: attributes))
                }
            case .code(let code):
                output.append(NSAttributedString(string: code, attributes: [.font: chipFont]))
            case .chip(let name, let link):
                var attributes: [NSAttributedString.Key: Any] = [.font: chipFont]
                attributes[.link] = link
                let chip = NSMutableAttributedString(string: name, attributes: attributes)
                if iconStyle(forFilename: name) != nil, !name.isEmpty {
                    chip.addAttribute(.kern, value: iconAdvance, range: NSRange(location: 0, length: 1))
                }
                output.append(chip)
            case .image(let name, let link):
                output.append(NSAttributedString(string: name, attributes: [.font: baseFont, .link: link]))
            case .imageSize(let size):
                output.append(NSAttributedString(string: size, attributes: [.font: imageSizeFont]))
            }
        }
        return output
    }

    /// The link drawn under `point` (in the text's own coordinates), laid out as `render` draws it.
    static func link(
        at point: CGPoint,
        in attributed: AttributedString,
        width: CGFloat,
        fontSize: CGFloat,
        fontScale: CGFloat = 1
    ) -> URL? {
        guard width > 0 else { return nil }
        let storage = NSTextStorage(
            attributedString: measurementAttributedString(from: attributed, fontSize: fontSize, fontScale: fontScale)
        )
        let layoutManager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        layoutManager.ensureLayout(for: container)
        guard layoutManager.numberOfGlyphs > 0 else { return nil }

        // glyphIndex(for:) snaps to the nearest glyph, so confirm the point is actually on it.
        let glyphIndex = layoutManager.glyphIndex(for: point, in: container)
        let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: container)
        guard glyphRect.contains(point) else { return nil }
        let characterIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
        return storage.attribute(.link, at: characterIndex, effectiveRange: nil) as? URL
    }

    static func render(
        markdown: String,
        surface: ChipSurface,
        baseColor: Color,
        fontSize: CGFloat,
        fontScale: CGFloat = 1
    ) -> Text {
        render(
            attributed: inlineAttributed(markdown),
            surface: surface,
            baseColor: baseColor,
            fontSize: fontSize,
            fontScale: fontScale
        )
    }

    static func render(
        attributed: AttributedString,
        surface: ChipSurface,
        baseColor: Color,
        fontSize: CGFloat,
        fontScale: CGFloat = 1,
        hoveredLink: URL? = nil
    ) -> Text {
        let scaledSize = fontSize * fontScale
        let chipFont = PanelTypography.font(size: scaledSize - 1, weight: .medium, design: .monospaced)

        var output = Text(verbatim: "")
        for segment in segments(from: attributed) {
            switch segment {
            case .plain(var sub):
                sub.foregroundColor = nil
                // A link in the bubble shares the text's ink, so its underline is what marks it.
                for run in sub.runs where run.link != nil && (surface == .bubble || run.link == hoveredLink) {
                    sub[run.range].underlineStyle = .single
                }
                output = output + SwiftUI.Text(sub).foregroundColor(baseColor)
            case .code(let code):
                output = output + SwiftUI.Text(styled(code, surface: surface)).font(chipFont)
            case .chip(let name, let link):
                if let icon = iconStyle(forFilename: name),
                   let image = sizedIcon(icon.assetName, pointSize: scaledSize - 2) {
                    output = output
                        + SwiftUI.Text(image)
                            .foregroundColor(surface == .bubble ? surface.chipForeground : icon.tint)
                            .baselineOffset(-scaledSize * 0.1)
                        + SwiftUI.Text(verbatim: "\u{202F}")
                }
                output = output + SwiftUI.Text(styled(name, surface: surface, link: link)).font(chipFont)
            case .image(let name, let link):
                var label = AttributedString(name)
                label.link = link
                if surface == .bubble || link == hoveredLink { label.underlineStyle = .single }
                output = output + SwiftUI.Text(label)
            case .imageSize(let size):
                output = output + SwiftUI.Text(verbatim: size)
                    .font(PanelTypography.font(size: scaledSize * imageSizeFontRatio, design: .default))
                    .foregroundColor(surface == .bubble ? surface.chipForeground : TerminalColors.dimmedText)
            }
        }
        return output
    }

    private static let imageSizeFontRatio: CGFloat = 0.8

    // Read on every display rather than cached, so an image overwritten at the same path shows its new size.
    private static func fileSizeLabel(for link: URL) -> String? {
        guard let bytes = (try? FileManager.default.attributesOfItem(atPath: link.path))?[.size] as? NSNumber else {
            return nil
        }
        return ByteCountFormatter.string(fromByteCount: bytes.int64Value, countStyle: .file)
    }

    private static func styled(_ text: String, surface: ChipSurface, link: URL? = nil) -> AttributedString {
        var styled = AttributedString(text)
        styled.foregroundColor = surface.chipForeground
        styled.link = link
        return styled
    }

    private static var sizedIconCache: [String: Image] = [:]

    private static func sizedIcon(_ assetName: String, pointSize: CGFloat) -> Image? {
        let key = "\(assetName)@\(pointSize)"
        if let cached = sizedIconCache[key] { return cached }
        guard let resized = NSImage(named: assetName)?.copy() as? NSImage else { return nil }
        resized.size = NSSize(width: pointSize, height: pointSize)
        let image = Image(nsImage: resized)
        // Icons are few; clearing past the cap keeps a long session from growing the dictionary forever.
        if sizedIconCache.count >= 64 { sizedIconCache.removeAll() }
        sizedIconCache[key] = image
        return image
    }
}
