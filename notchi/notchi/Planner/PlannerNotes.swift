import AppKit
import Observation
import os

private let logger = Logger(subsystem: "com.ruban.notchi", category: "PlannerNotes")

@MainActor
@Observable
final class PlannerNotes {
    static let shared = PlannerNotes()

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

    private let fileURL: URL
    private var hasUnsavedChanges = false
    private var saveTask: Task<Void, Never>?
    private var terminationObserver: NSObjectProtocol?

    init(fileURL: URL = PlannerNotes.defaultFileURL) {
        self.fileURL = fileURL
        do {
            text = try String(contentsOf: fileURL, encoding: .utf8)
        } catch CocoaError.fileReadNoSuchFile {
            text = ""
        } catch {
            logger.error("Failed to read planner notes: \(error.localizedDescription, privacy: .public)")
            text = ""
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

    static var defaultFileURL: URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport.appendingPathComponent("Notchi/planner-notes.md")
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard hasUnsavedChanges else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try text.write(to: fileURL, atomically: true, encoding: .utf8)
            hasUnsavedChanges = false
        } catch {
            logger.error("Failed to save planner notes: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated struct LineTaskExtraction: Equatable, Sendable {
        let newText: String
        let taskTitle: String
        let newCaret: String.Index
    }

    nonisolated static func extractTaskFromLine(
        in text: String,
        at caret: String.Index
    ) -> LineTaskExtraction? {
        let clampedCaret = min(max(caret, text.startIndex), text.endIndex)
        let lineRange = text.lineRange(for: clampedCaret..<clampedCaret)
        let lineContent = String(text[lineRange]).trimmingCharacters(in: .newlines)
        let trimmed = lineContent.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !lineContent.hasPrefix("→ "), !trimmed.hasPrefix("→ ") else {
            return nil
        }

        var updated = text
        let prefix = "→ "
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
