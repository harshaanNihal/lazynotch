import XCTest

/// The extension boundary only shrinks. Every type declared at top level under `Extensions/<Name>/` may be
/// named by core code (anything outside `Extensions/`) or by another extension only where
/// `ExtensionBoundaryAllowlist.txt` lists the file. Removing a reference means deleting its line; a line whose
/// reference is gone fails the test, so the list cannot go stale. `Extensions/Host/` is the seam and is exempt.
/// Reads the repo's own sources through `#filePath`, as `ThemePackRegistryTests` does.
final class ExtensionBoundaryTests: XCTestCase {
    private static let testsDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    private static let appDir = testsDir.deletingLastPathComponent().appendingPathComponent("lazynotch")
    private static let allowlistURL = testsDir.appendingPathComponent("ExtensionBoundaryAllowlist.txt")

    private struct Source { let path: String; let identifiers: Set<String>; let text: String }

    /// Every .swift under lazynotch/lazynotch, as a path relative to it.
    private static func sources() throws -> [Source] {
        let root = appDir.resolvingSymlinksInPath().path
        let files = FileManager.default.enumerator(atPath: root)?.compactMap { $0 as? String }.filter { $0.hasSuffix(".swift") }.sorted() ?? []
        let word = try NSRegularExpression(pattern: #"[A-Za-z_][A-Za-z0-9_]*"#)
        return try files.map { path in
            let raw = try String(contentsOfFile: root + "/" + path, encoding: .utf8)
            let text = raw.split(separator: "\n", omittingEmptySubsequences: false)
                .map { line in line.range(of: #"(^|\s)//"#, options: .regularExpression).map { String(line[..<$0.lowerBound]) } ?? String(line) }
                .joined(separator: "\n")
            let ns = text as NSString
            let ids = Set(word.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) })
            return Source(path: path, identifiers: ids, text: text)
        }
    }

    /// The extension folder a path belongs to: "Day" for Extensions/Day/X.swift, nil for core files.
    private static func extensionName(_ path: String) -> String? {
        let parts = path.split(separator: "/")
        guard parts.count > 2, parts[0] == "Extensions" else { return nil }
        return String(parts[1])
    }

    /// Top-level, non-private type names, keyed by the extension that declares them.
    private static func declaredTypes(_ sources: [Source]) throws -> [String: String] {
        let decl = try NSRegularExpression(
            pattern: #"^(?:@\w+(?:\([^)]*\))?\s+|(?:public|internal|final|nonisolated|indirect|open)\s+)*(?:struct|class|enum|actor|protocol|typealias)\s+(\w+)"#,
            options: .anchorsMatchLines
        )
        var owner: [String: String] = [:]
        for source in sources {
            guard let name = extensionName(source.path), name != "Host" else { continue }
            let ns = source.text as NSString
            for match in decl.matches(in: source.text, range: NSRange(location: 0, length: ns.length)) {
                owner[ns.substring(with: match.range(at: 1))] = name
            }
        }
        return owner
    }

    /// Every `path: TypeName` where a file outside its own extension (and outside Host) names an extension's type.
    private static func edges() throws -> Set<String> {
        let sources = try sources()
        let owner = try declaredTypes(sources)
        var found = Set<String>()
        for source in sources {
            let from = extensionName(source.path)
            if from == "Host" { continue }
            for name in source.identifiers.intersection(owner.keys) where owner[name] != from {
                found.insert("\(source.path): \(name)")
            }
        }
        return found
    }

    private static func allowlist() throws -> [String] {
        try String(contentsOf: allowlistURL, encoding: .utf8)
            .split(separator: "\n").map(String.init).filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    func testCoreAndExtensionsOnlyReferenceExtensionTypesTheAllowlistNames() throws {
        let allowed = Set(try Self.allowlist())
        let new = try Self.edges().subtracting(allowed).sorted()
        XCTAssertEqual(new, [], "New references to extension types. Route them through Extensions/Host, or add the line to ExtensionBoundaryAllowlist.txt.")
    }

    func testAllowlistHasNoStaleLines() throws {
        let stale = Set(try Self.allowlist()).subtracting(try Self.edges()).sorted()
        XCTAssertEqual(stale, [], "These references are gone. Delete their lines from ExtensionBoundaryAllowlist.txt.")
    }

    /// Lower this when lines are removed from the allowlist, so growing the list takes a deliberate edit here too.
    private static let allowlistCeiling = 134

    func testAllowlistDoesNotGrow() throws {
        XCTAssertLessThanOrEqual(try Self.allowlist().count, Self.allowlistCeiling, "The allowlist grew. Route the reference through Extensions/Host instead; if you removed lines, lower allowlistCeiling.")
    }

    func testAllowlistIsSortedAndUnique() throws {
        let lines = try Self.allowlist()
        XCTAssertEqual(lines, Array(Set(lines)).sorted())
    }
}
