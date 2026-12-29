import AppKit
import SwiftUI
import CoreGraphics
import Vision

/// A colour or some words, taken from anywhere on the screen and put on the clipboard.
@MainActor
@Observable
final class ScreenPicker {
    static let shared = ScreenPicker()
    static let coloursKey = "quickToolsColours"
    static let maxColours = 6

    nonisolated deinit {}

    /// "#7ac74f", newest first.
    private(set) var colours: [String]
    /// What the last tool had to say.
    private(set) var note: String?
    private(set) var isReading = false
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var sampler: NSColorSampler?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        colours = CaptureMode.isOn ? ["#7ac74f", "#2f6fdb", "#f2efe6"] : (defaults.stringArray(forKey: Self.coloursKey) ?? []).filter { Color(hex: $0) != nil }
    }

    func pickColour() {
        let sampler = NSColorSampler()
        self.sampler = sampler
        fold()
        sampler.show { [weak self] colour in
            MainActor.assumeIsolated {
                self?.sampler = nil
                guard let self, let hex = colour.flatMap(Self.hex) else { return }
                self.keep(hex)
                self.copy(hex)
                ToolReadout.show("colour", name: String(localized: "Colour"), String(localized: "\(hex) copied"))
            }
        }
    }

    func keep(_ hex: String) {
        colours = Array(([hex] + colours.filter { $0 != hex }).prefix(Self.maxColours))
        defaults.set(colours, forKey: Self.coloursKey)
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        note = NSPasteboard.general.setString(text, forType: .string) ? String(localized: "Copied \(String(text.prefix(40)))") : String(localized: "Couldn't copy")
    }

    nonisolated static func hex(_ colour: NSColor) -> String? {
        guard let c = colour.usingColorSpace(.sRGB) else { return nil }
        func byte(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }

    /// Drag over some words; they are read on this Mac and the picture is deleted.
    func readText() {
        guard !isReading else { return }
        guard CGPreflightScreenCaptureAccess() else {
            // Asks the first time; after that macOS only shows the switch in System Settings.
            CGRequestScreenCaptureAccess()
            note = String(localized: "Allow lazyNotch under Screen Recording in System Settings, then try again.")
            return
        }
        isReading = true
        note = nil
        fold()
        Task {
            defer { isReading = false }
            let title = String(localized: "Text")
            let result: String
            do {
                guard let text = try await Self.textFromScreen() else { return } // Esc
                result = text
            } catch {
                note = String(localized: "Couldn't read the text")
                ToolReadout.show("text", name: title, String(localized: "Couldn't read the text"))
                return
            }
            if result.isEmpty {
                note = String(localized: "No text there")
                ToolReadout.show("text", name: title, String(localized: "No text there"))
            } else {
                copy(result)
                ToolReadout.show("text", name: title, String(localized: "Copied"))
            }
        }
    }

    /// nil when nothing was marked.
    @concurrent nonisolated private static func textFromScreen() async throws -> String? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        capture.arguments = ["-i", "-x", file.path]
        await withCheckedContinuation { done in
            capture.terminationHandler = { _ in done.resume() }
            do { try capture.run() } catch {
                capture.terminationHandler = nil
                done.resume()
            }
        }
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try text(in: file)
    }

    nonisolated static func text(in file: URL) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.automaticallyDetectsLanguage = true
        try VNImageRequestHandler(url: file).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    /// The open panel would cover what is being picked.
    private func fold() {
        if !NotchPanelManager.shared.isPinned { NotchPanelManager.shared.collapse() }
    }
}
