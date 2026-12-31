import Foundation
import os.log

nonisolated enum HookFile {
    static let executablePermissions: Int16 = 0o755
    // Agent configs can hold credentials, so files lazynotch creates are owner-only.
    private static let newConfigPermissions: Int16 = 0o600
    private static let bundledSocketAssignment = #"SOCKET_PATH="$HOME/Library/Application Support/lazyNotch/lazynotch.sock""#

    static func installableScript(
        from bundled: Data, socketPath: String = SocketServer.installedSocketPath, quote: (String) -> String = shellQuote
    ) -> Data {
        guard let script = String(data: bundled, encoding: .utf8), script.contains(bundledSocketAssignment) else {
            return bundled
        }
        return Data(script.replacingOccurrences(of: bundledSocketAssignment, with: "SOCKET_PATH=\(quote(socketPath))").utf8)
    }

    /// The bare path when a shell reads it as one word, else quoted. Plain paths keep the exact string
    /// older installs wrote, which Codex hashes for trust.
    static func shellWord(forPath path: String) -> String {
        path.range(of: #"^[A-Za-z0-9_./-]+$"#, options: .regularExpression) != nil ? path : shellQuote(path)
    }

    static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func javaScriptQuote(_ value: String) -> String {
        (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
    }

    static func writeScriptIfNeeded(
        _ bundledData: Data,
        to url: URL,
        fileManager: FileManager = .default
    ) throws {
        if let existingData = try? Data(contentsOf: url),
           existingData == bundledData,
           hasExecutablePermissions(at: url, fileManager: fileManager) {
            return
        }

        try bundledData.write(to: url, options: .atomic)
        try fileManager.setAttributes(
            [.posixPermissions: executablePermissions],
            ofItemAtPath: url.path
        )
    }

    /// Installs the app's bundled `<resource>.sh` (or `.js`, OpenCode's plugin) at `url`; false, logged, when it can't.
    static func installBundledScript(
        named resource: String, withExtension fileExtension: String = "sh", to url: URL, agentName: String, logger: Logger
    ) -> Bool {
        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        } catch {
            logger.error("Failed to create \(agentName, privacy: .public) hook directory: \(error.localizedDescription)")
            return false
        }

        guard let bundled = Bundle.main.url(forResource: resource, withExtension: fileExtension) else {
            logger.error("\(agentName, privacy: .public) hook script not found in bundle")
            return false
        }

        do {
            let bundledData = try Data(contentsOf: bundled)
            let quote = fileExtension == "js" ? javaScriptQuote : shellQuote
            try writeScriptIfNeeded(installableScript(from: bundledData, quote: quote), to: url, fileManager: fileManager)
            return true
        } catch {
            logger.error("Failed to install \(agentName, privacy: .public) hook script: \(error.localizedDescription)")
            return false
        }
    }

    struct ConfigChangedSinceRead: Error {}

    static let backupSuffix = ".lazynotch-bak"

    /// Writes atomically through symlinks (dotfiles), keeping the file's permissions. The first write over an
    /// existing file keeps its original beside it as `<file>.lazynotch-bak`. When `expecting` is given (the bytes
    /// the new content was built from; `.some(nil)` for a missing file), a file changed since then is left alone.
    /// `keepingBackup: false` for a file that is not the user's original, such as one already holding our entries.
    static func writeConfig(
        _ data: Data,
        to url: URL,
        expecting original: Data?? = nil,
        keepingBackup: Bool = true,
        fileManager: FileManager = .default
    ) throws {
        let target = writeTarget(for: url, fileManager: fileManager)
        let current = try? Data(contentsOf: target)
        if let original, current != original { throw ConfigChangedSinceRead() }
        if current != nil, keepingBackup {
            let backup = URL(fileURLWithPath: target.path + backupSuffix)
            if !fileManager.fileExists(atPath: backup.path) {
                try? fileManager.copyItem(at: target, to: backup)
            }
        }
        let existingPermissions = (try? fileManager.attributesOfItem(atPath: target.path)[.posixPermissions] as? NSNumber)?
            .int16Value
        try data.write(to: target, options: .atomic)
        try fileManager.setAttributes(
            [.posixPermissions: existingPermissions ?? newConfigPermissions],
            ofItemAtPath: target.path
        )
    }

    // Bounds a symlink cycle; real dotfile chains are one or two links deep.
    private static let maxSymlinkHops = 32

    /// Follows every link to the final file, even a missing one, so an atomic write keeps the links.
    /// resolvingSymlinksInPath() stops at a link whose target doesn't exist yet.
    private static func writeTarget(for url: URL, fileManager: FileManager) -> URL {
        var target = url
        for _ in 0..<maxSymlinkHops {
            guard let destination = try? fileManager.destinationOfSymbolicLink(atPath: target.path) else { break }
            // A relative link's ".." is taken from the real directory, which may itself be a symlink.
            let linkDirectory = target.deletingLastPathComponent().resolvingSymlinksInPath()
            target = URL(fileURLWithPath: destination, relativeTo: linkDirectory).standardizedFileURL
        }
        return target
    }

    /// Empty or whitespace-only content, which is safe to treat as a new file.
    static func isBlank(_ data: Data) -> Bool {
        data.allSatisfy { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\n") || $0 == UInt8(ascii: "\r") || $0 == UInt8(ascii: "\t") }
    }

    static func hasExecutablePermissions(at url: URL, fileManager: FileManager = .default) -> Bool {
        guard let permissions = try? fileManager.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber else {
            return false
        }
        return permissions.int16Value == executablePermissions
    }
}
