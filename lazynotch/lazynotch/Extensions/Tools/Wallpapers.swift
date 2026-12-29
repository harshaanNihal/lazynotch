import AppKit
import ImageIO
import SwiftUI

/// Pictures from one folder, to set as the wallpaper, and a theme coloured to match the one that is set.
@MainActor
@Observable
final class Wallpapers {
    static let shared = Wallpapers()
    static let folderKey = "quickToolsWallpaperFolder"
    nonisolated static let maxPictures = 60
    nonisolated private static let types: Set<String> = ["heic", "jpg", "jpeg", "png", "webp", "tiff", "tif"]

    nonisolated deinit {}

    private(set) var pictures: [URL] = []
    private(set) var thumbnails: [URL: NSImage] = [:]
    private(set) var current: URL?
    /// What was set before the last change, for Undo.
    private(set) var before: [(screen: NSScreen, url: URL)] = []
    private(set) var themeBefore: ThemeStore.Snapshot?
    var problem: String?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var folder: URL {
        get { defaults.string(forKey: Self.folderKey).map { URL(fileURLWithPath: $0, isDirectory: true) } ?? URL(fileURLWithPath: "/System/Library/Desktop Pictures", isDirectory: true) }
        set {
            defaults.set(newValue.path, forKey: Self.folderKey)
            pictures = []
            thumbnails = [:]
        }
    }

    func load() async {
        current = NSScreen.main.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
        let folder = folder
        let found = await Self.pictures(in: folder)
        guard folder == self.folder else { return }
        if found != pictures { pictures = found }
        for url in found where thumbnails[url] == nil {
            guard !Task.isCancelled, folder == self.folder else { return }
            if let image = await Self.thumbnail(url, side: 200) { thumbnails[url] = NSImage(cgImage: image, size: .zero) }
        }
    }

    @concurrent nonisolated static func pictures(in folder: URL) async -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return Array(files.filter { types.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }.prefix(maxPictures))
    }

    @concurrent nonisolated static func thumbnail(_ url: URL, side: Int) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary)
    }

    func set(_ url: URL) {
        let old = NSScreen.screens.compactMap { screen in NSWorkspace.shared.desktopImageURL(for: screen).map { (screen, $0) } }
        apply(NSScreen.screens.map { ($0, url) })
        if problem == nil { before = old }
    }

    /// shortcut: macOS names a still picture for its moving wallpapers, so Undo after one of those brings the still back.
    func undo() {
        apply(before)
        before = []
    }

    private func apply(_ changes: [(screen: NSScreen, url: URL)]) {
        problem = nil
        do {
            for (screen, url) in changes { try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]) }
        } catch {
            problem = error.localizedDescription
        }
        current = NSScreen.main.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
    }

    // MARK: Theme

    /// Colours the theme in use after the wallpaper: its ground, its wells and the colour of a busy agent.
    func matchTheme(_ store: ThemeStore = .shared) async {
        guard let url = NSScreen.main.flatMap({ NSWorkspace.shared.desktopImageURL(for: $0) }), let image = await Self.thumbnail(url, side: 64),
              let picture = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]), let vivid = Extensions.vividColour(in: picture) else {
            problem = String(localized: "Couldn't read the wallpaper's colours.")
            return
        }
        problem = nil
        colour(store, after: NSColor(srgbRed: vivid.red, green: vivid.green, blue: vivid.blue, alpha: 1))
    }

    func colour(_ store: ThemeStore, after vivid: NSColor) {
        let old = store.snapshot
        // The theme on screen, which is the pick's twin while it follows the system.
        var overrides = store.overrides
        let isLight = store.resolved.colorScheme == .light
        for (role, hex) in Self.colours(from: vivid, isLight: isLight) { overrides.setColour(role, hex) }
        store.overrides = overrides
        themeBefore = old
    }

    func undoTheme(_ store: ThemeStore = .shared) {
        if let themeBefore { store.restore(themeBefore) }
        themeBefore = nil
    }

    /// A quiet ground in the wallpaper's hue, and its colour, light or deep enough to read, for what is alive.
    nonisolated static func colours(from vivid: NSColor, isLight: Bool) -> [(ThemeColourRole, String)] {
        let hue = vivid.hueComponent, strength = vivid.saturationComponent
        func hex(_ saturation: CGFloat, _ brightness: CGFloat) -> String { ScreenPicker.hex(NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: brightness, alpha: 1)) ?? "#000000" }
        return isLight
            ? [(.ground, hex(min(strength, 0.06), 0.97)), (.well, hex(min(strength, 0.1), 0.91)), (.alive, hex(min(max(strength, 0.45), 0.85), 0.5))]
            : [(.ground, hex(min(strength, 0.45), 0.09)), (.well, hex(min(strength, 0.4), 0.17)), (.alive, hex(min(strength, 0.6), 0.88))]
    }
}
