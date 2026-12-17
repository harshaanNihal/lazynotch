import AppKit
import Observation
import os

private let logger = Logger(subsystem: "com.ruban.notchi", category: "PlannerNotes")

@MainActor
@Observable
final class PlannerNotes {
    static let shared = make(captureMode: CaptureMode.isOn)

    /// Capture mode never opens the owner's notes: it gets a fresh temporary file holding neutral sample text.
    static func make(captureMode: Bool, sampleDirectory: URL = FileManager.default.temporaryDirectory) -> PlannerNotes {
        guard captureMode else { return PlannerNotes() }
        let notes = PlannerNotes(fileURL: sampleDirectory.appendingPathComponent("notchfly-capture-\(UUID().uuidString)/planner-notes.md"))
        notes.text = "Plan the week\nReview the draft\n→ Send the weekly update"
        return notes
    }

    static let saveDelay: Duration = .milliseconds(500)

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    var text: String {
        didSet {
            guard text != oldValue else { return }
            hasUnsavedChanges = true
            scheduleSave()
        }
    }

    /// Reminder ids for "→" lines, keyed by the line's text after the arrow; kept beside the notes, not in them.
    private(set) var taskLinks: [String: String]

    private let fileURL: URL
    private var hasUnsavedChanges = false
    /// Set when a file exists but can't be read. Saving then would replace it with what is in memory, so saves are skipped.
    private(set) var notesUnreadable = false
    private var linksUnreadable = false
    private var saveTask: Task<Void, Never>?
    private var terminationObserver: NSObjectProtocol?

    init(fileURL: URL = PlannerNotes.defaultFileURL) {
        self.fileURL = fileURL
        do {
            text = try String(contentsOf: fileURL, encoding: .utf8)
        } catch CocoaError.fileReadNoSuchFile {
            text = ""
        } catch {
            logger.error("Failed to read planner notes, so they won't be saved: \(error.localizedDescription, privacy: .public)")
            text = ""
            notesUnreadable = true
        }
        let linksURL = Self.linksURL(for: fileURL)
        do {
            taskLinks = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: linksURL))
        } catch CocoaError.fileReadNoSuchFile {
            taskLinks = [:]
        } catch {
            logger.error("Failed to read planner note links, so they won't be saved: \(error.localizedDescription, privacy: .public)")
            taskLinks = [:]
            linksUnreadable = true
        }
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.saveNow()
            }
        }
    }

    private static func linksURL(for fileURL: URL) -> URL {
        fileURL.deletingPathExtension().appendingPathExtension("links.json")
    }

    /// False when the notes file exists but couldn't be read: typing would be discarded, so the editor is read-only.
    var isEditable: Bool { !notesUnreadable }

    /// Whitespace-separated words, for the Notes kicker.
    nonisolated static func wordCount(in text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    func link(line: String, toReminder id: String) {
        taskLinks[line] = id
        saveLinks()
    }

    private func saveLinks() {
        guard !linksUnreadable else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(taskLinks).write(to: Self.linksURL(for: fileURL), options: .atomic)
        } catch {
            logger.error("Failed to save planner note links: \(error.localizedDescription, privacy: .public)")
        }
    }

    static var defaultFileURL: URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport.appendingPathComponent("Notchi/planner-notes.md")
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard hasUnsavedChanges, !notesUnreadable else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try text.write(to: fileURL, atomically: true, encoding: .utf8)
            hasUnsavedChanges = false
            let kept = taskLinks.filter { line, _ in text.contains(line) }
            if kept.count != taskLinks.count {
                taskLinks = kept
                saveLinks()
            }
        } catch {
            logger.error("Failed to save planner notes: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated struct LineTaskExtraction: Equatable, Sendable {
        let newText: String
        let taskTitle: String
        let newCaret: String.Index
    }

    nonisolated struct LinkedLine: Equatable, Sendable {
        /// The "→" glyph, as an NSString range for the editor.
        let arrow: NSRange
        /// The line without its line break.
        let line: NSRange
        let title: String
        let reminderId: String
    }

    /// Every "→ " line whose text has a linked reminder.
    nonisolated static func linkedLines(in text: String, links: [String: String]) -> [LinkedLine] {
        guard !links.isEmpty else { return [] }
        let string = text as NSString
        var result: [LinkedLine] = []
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: .byLines) { line, lineRange, _, _ in
            guard let line else { return }
            let indent = line.prefix { $0 == " " || $0 == "\t" }
            let rest = line.dropFirst(indent.count)
            guard rest.hasPrefix("→ ") else { return }
            let title = rest.dropFirst(2).trimmingCharacters(in: .whitespaces)
            guard let id = links[title] else { return }
            let arrow = NSRange(location: lineRange.location + (indent as Substring).utf16.count, length: 1)
            result.append(LinkedLine(arrow: arrow, line: lineRange, title: title, reminderId: id))
        }
        return result
    }

    nonisolated static func extractTaskFromLine(
        in text: String,
        at caret: String.Index,
        marker: String = "→ "
    ) -> LineTaskExtraction? {
        let clampedCaret = min(max(caret, text.startIndex), text.endIndex)
        let lineRange = text.lineRange(for: clampedCaret..<clampedCaret)
        let lineContent = String(text[lineRange]).trimmingCharacters(in: .newlines)
        let trimmed = lineContent.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("→ "), !trimmed.hasPrefix("⇢ ") else {
            return nil
        }

        var updated = text
        let prefix = marker
        updated.insert(contentsOf: prefix, at: lineRange.lowerBound)
        let offset = text.distance(from: text.startIndex, to: clampedCaret) + prefix.count
        let newCaret = updated.index(updated.startIndex, offsetBy: offset)
        return LineTaskExtraction(newText: updated, taskTitle: trimmed, newCaret: newCaret)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.saveDelay)
            } catch {
                return
            }
            self?.saveNow()
        }
    }
}
