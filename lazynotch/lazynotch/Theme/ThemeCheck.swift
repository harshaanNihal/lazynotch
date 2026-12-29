import CryptoKit
import CoreText
import ImageIO
import SwiftUI

/// What a theme must meet before lazyNotch uses it: the store runs the same checks on every theme people send in.
@MainActor
enum ThemeCheck {
    static let maxThemeBytes = 64 * 1024, maxImageBytes = 2 * 1024 * 1024, maxFontBytes = 1024 * 1024, maxFiles = 10

    /// The files a theme folder may hold, by name; nothing else is read or copied.
    static func limit(for name: String) -> Int? {
        guard name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9._-]{0,63}/) != nil, !name.contains("..") else { return nil }
        if name == ThemeFile.fileName { return maxThemeBytes }
        switch (name as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "heic": return maxImageBytes
        case "ttf", "otf": return maxFontBytes
        case "txt": return maxThemeBytes
        default: return nil
        }
    }

    static func isFont(_ name: String) -> Bool { ["ttf", "otf"].contains((name as NSString).pathExtension.lowercased()) }

    static func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    nonisolated static func isUsableId(_ id: String) -> Bool { id.count <= 40 && id.wholeMatch(of: /[a-z][a-z0-9]*(-[a-z0-9]+)*/) != nil }

    /// Never more than 1600 px across. A small file can unpack to gigabytes, so its size is read before it is.
    static func picture(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = facts[kCGImagePropertyPixelWidth] as? Int, let height = facts[kCGImagePropertyPixelHeight] as? Int,
              (1...8192).contains(width), (1...8192).contains(height) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600, kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    }

    /// The theme these files make. Throws what makes it unusable; `problems` says what makes it a poor one.
    static func pack(_ files: [String: Data]) throws -> (file: ThemeFile, pack: ThemePack) {
        guard let data = files[ThemeFile.fileName] else { throw ThemeProblem("There is no theme.json.") }
        guard files.count <= maxFiles else { throw ThemeProblem("A theme can have \(maxFiles) files at most.") }
        for (name, data) in files.sorted(by: { $0.key < $1.key }) {
            guard let limit = limit(for: name) else { throw ThemeProblem("\(name): a theme can't have this file.") }
            guard data.count <= limit else { throw ThemeProblem("\(name) is too large: \(limit / 1024) KB at most.") }
        }
        let file = try ThemeFile.decode(data)
        for id in [file.id] + (file.aliases ?? []) + [file.twin].compactMap(\.self) where !isUsableId(id) {
            throw ThemeProblem("\"\(id)\" isn't a usable id. Use small letters, digits and dashes.")
        }
        if ThemePack.builtIn.contains(where: { pack in ([file.id] + (file.aliases ?? [])).contains { pack.id == $0 || pack.aliases.contains($0) } }) {
            throw ThemeProblem("\"\(file.id)\" is a theme that comes with lazyNotch. Choose another id.")
        }
        guard !file.name.trimmingCharacters(in: .whitespaces).isEmpty, file.name.count <= 30 else { throw ThemeProblem("name: use 1 to 30 characters.") }
        guard file.version.wholeMatch(of: /\d{1,4}\.\d{1,4}\.\d{1,4}/) != nil else { throw ThemeProblem("version: write it like 1.0.0.") }
        var image: CGImage?
        if let name = file.image {
            guard let data = files[name], let read = picture(data) else { throw ThemeProblem("image: \(name) is missing, isn't a picture, or is over 8192 pixels wide or high.") }
            image = read
        }
        for name in file.fonts ?? [] {
            guard isFont(name) else { throw ThemeProblem("fonts: \(name) isn't a .ttf or .otf file.") }
            // Outside the store the file isn't there: it was left out when the theme was added.
            if let data = files[name], ((CTFontManagerCreateFontDescriptorsFromData(data as CFData) as? [CTFontDescriptor]) ?? []).isEmpty {
                throw ThemeProblem("fonts: \(name) isn't a font.")
            }
        }
        let pack = try file.pack(picture: image)
        let p = pack.palette
        for (name, colour) in [("alive", p.aliveFill), ("aliveInk", p.aliveInk), ("bandAlive", p.bandAlive)]
        where ThemePalette.isReservedForNeedsYou(colour, needsYou: p.needsYouFill) {
            throw ThemeProblem("\(name) is too close to amber, which always means an agent needs you.")
        }
        return (file, pack)
    }

    static func problems(_ files: [String: Data]) throws -> [String] {
        let (file, pack) = try pack(files)
        var found: [String] = []
        let p = pack.palette
        let black = Color(red: 0, green: 0, blue: 0), white = Color(red: 1, green: 1, blue: 1)
        if (ThemePalette.contrastRatio(p.ground, black) > ThemePalette.contrastRatio(p.ground, white)) != (file.scheme == .light) {
            found.append("scheme says \(file.scheme.rawValue), but the ground isn't.")
        }
        for (name, ink) in inks(p) {
            let ratio = min(ThemePalette.contrastRatio(ink, p.ground), ThemePalette.contrastRatio(ink, p.well))
            if ratio < ThemePalette.minimumTextContrast { found.append("\(name) is hard to read: \(ratio.formatted(.number.precision(.fractionLength(1)))) to 1 on its background, and 4.5 is the least.") }
        }
        if found.isEmpty, pack.backdrop != nil {
            let worst = worstContrast(.resolve(pack: pack, overrides: ThemeOverrides()))
            if worst.ratio < ThemePalette.minimumTextContrast {
                found.append("\(worst.ink) is hard to read on the background (\(worst.ratio.formatted(.number.precision(.fractionLength(1)))) to 1). Lower backgroundStrength.")
            }
        }
        for name in file.fonts ?? [] where files[name] == nil { found.append("fonts: \(name) is missing.") }
        if file.author.isEmpty { found.append("author is empty.") }
        if file.licence.isEmpty { found.append("licence is empty.") }
        if let link = file.link, URL(string: link)?.scheme != "https" { found.append("link must start with https://.") }
        return found
    }

    private static func inks(_ p: ThemePalette) -> [(String, Color)] {
        [("ink", p.inkPrimary), ("inkSecondary", p.inkSecondary), ("inkDimText", p.inkDimText), ("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault)]
    }

    /// The lowest contrast any text has over any pixel the theme's ground draws below the black band.
    static func worstContrast(_ theme: ResolvedTheme) -> (ratio: Double, ink: String) {
        let width = 320, height = 200, band = 36
        let renderer = ImageRenderer(content: PanelGround(theme: theme, bandHeight: CGFloat(band)).frame(width: 320, height: 200).environment(\.isAnimationPaused, true))
        renderer.scale = 1
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let image = renderer.cgImage, let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return (0, "ink") }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var seen = Set<UInt32>()
        // A photo has tens of thousands of colours: six bits a channel are enough to find the worst.
        let mask: UInt8 = theme.backdrop?.id.hasPrefix("image:") == true ? 0xFC : 0xFF
        for i in ((band + 1) * width)..<(width * height) {
            seen.insert(UInt32(bytes[i * 4] & mask) << 16 | UInt32(bytes[i * 4 + 1] & mask) << 8 | UInt32(bytes[i * 4 + 2] & mask))
        }
        func luminance(_ rgb: UInt32) -> Double {
            func linear(_ byte: UInt32) -> Double { let c = Double(byte) / 255; return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(rgb >> 16) + 0.7152 * linear(rgb >> 8 & 255) + 0.0722 * linear(rgb & 255)
        }
        let grounds = seen.map(luminance)
        var worst = (ratio: Double.infinity, ink: "")
        for (name, ink) in inks(theme.palette) {
            let l = ThemePalette.relativeLuminance(of: ink)
            for g in grounds {
                let ratio = (max(l, g) + 0.05) / (min(l, g) + 0.05)
                if ratio < worst.ratio { worst = (ratio, name) }
            }
        }
        return worst
    }
}
