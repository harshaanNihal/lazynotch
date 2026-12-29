import AppKit

/// Pictures pasted into a task. Claude reads a file, not a clipboard, so each one is saved in a folder of its own draft,
/// readable by this user only, and removed after a week.
nonisolated struct DispatchPictures: Sendable {
    static let keptFor: TimeInterval = 7 * 24 * 3600

    var root = Self.defaultRoot

    /// A test that switches Dispatch off must not clear the installed app's pictures.
    private static let defaultRoot = (
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            ? FileManager.default.temporaryDirectory
            : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    ).appendingPathComponent("lazyNotch/Attachments", isDirectory: true)

    func save(_ png: Data, draft: UUID) throws -> URL {
        let folder = root.appendingPathComponent(draft.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var number = 1
        var file: URL { folder.appendingPathComponent("picture-\(number).png") }
        while FileManager.default.fileExists(atPath: file.path) { number += 1 }
        try png.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        return file
    }

    /// Only for a picture saved here; an attached file of the user's own is never touched.
    func remove(_ file: URL) {
        guard file.standardizedFileURL.path.hasPrefix(root.standardizedFileURL.path + "/") else { return }
        try? FileManager.default.removeItem(at: file)
    }

    func removeOld(now: Date = Date()) {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for folder in folders where UUID(uuidString: folder.lastPathComponent) != nil {
            guard let changed = try? folder.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  now.timeIntervalSince(changed) > Self.keptFor else { continue }
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
