import Foundation

/// Follows a redirect only to another https address.
private nonisolated final class SecureRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(request.url?.scheme?.lowercased() == "https" ? request : nil)
    }
}

/// Reads the store on GitHub. Only called when someone browses, adds or updates, from the app or the command.
@MainActor
struct ThemeStoreClient {
    static let host = "raw.githubusercontent.com"
    static let home = URL(string: "https://\(host)/harshaanNihal/lazynotch-store/main/")!
    static let maxIndexBytes = 4 * 1024 * 1024

    var base: URL

    /// `defaults write com.lazynotch.app themeStoreURL` points it at another list: https, or a folder on this Mac.
    init(defaults: UserDefaults = .standard) {
        let other = defaults.string(forKey: AppSettings.themeStoreURLKey).flatMap(URL.init(string:))
        base = other.flatMap { ["https", "file"].contains($0.scheme) ? $0 : nil } ?? Self.home
        if !base.absoluteString.hasSuffix("/") { base.appendPathComponent("", isDirectory: true) }
    }

    func index() async throws -> StoreIndex {
        let data = try await Self.fetch(base.appendingPathComponent("index.json"), limit: Self.maxIndexBytes)
        guard let index = try? JSONDecoder().decode(StoreIndex.self, from: data) else { throw ThemeProblem("The store's list can't be read. It may need a newer lazyNotch.") }
        // The id becomes part of an address and of a row's identity.
        var seen = Set<String>()
        return StoreIndex(format: index.format, themes: index.themes.filter { ThemeCheck.isUsableId($0.id) && seen.insert($0.id).inserted })
    }

    func files(of entry: StoreIndex.Entry) async throws -> [String: Data] {
        var files: [String: Data] = [:]
        guard entry.files.count <= ThemeCheck.maxFiles else { throw ThemeProblem("\(entry.theme.name) has too many files.") }
        for name in entry.files.keys.sorted() {
            guard let limit = ThemeCheck.limit(for: name) else { throw ThemeProblem("\(name): a theme can't have this file.") }
            files[name] = try await Self.fetch(base.appendingPathComponent("themes/\(entry.id)/\(name)"), limit: limit)
        }
        return files
    }

    /// A theme from outside the store: its `theme.json` and picture. Its fonts are never fetched.
    static func files(from link: URL) async throws -> [String: Data] {
        let folder = try folder(for: link)
        let data = try await fetch(folder.appendingPathComponent(ThemeFile.fileName), limit: ThemeCheck.maxThemeBytes)
        var files = [ThemeFile.fileName: data]
        if let image = try ThemeFile.decode(data).image {
            guard let limit = ThemeCheck.limit(for: image) else { throw ThemeProblem("\(image): a theme can't have this file.") }
            files[image] = try await fetch(folder.appendingPathComponent(image), limit: limit)
        }
        return files
    }

    /// The folder a link means: a GitHub page of one, or any https folder or `theme.json`.
    static func folder(for link: URL) throws -> URL {
        guard link.scheme == "https", let host = link.host else { throw ThemeProblem("A link must start with https://.") }
        if host == "github.com" || host == "www.github.com" {
            var parts = link.pathComponents.filter { $0 != "/" }
            guard parts.count >= 2 else { throw ThemeProblem("That GitHub link isn't a repository.") }
            let repo = parts.prefix(2).map { $0.hasSuffix(".git") ? String($0.dropLast(4)) : $0 }
            parts.removeFirst(2)
            var branch = "HEAD"
            if let kind = parts.first, kind == "tree" || kind == "blob", parts.count >= 2 { branch = parts[1]; parts.removeFirst(2) }
            if parts.last == ThemeFile.fileName { parts.removeLast() }
            var url = URL(string: "https://\(self.host)")!
            for part in repo + [branch] + parts { url.appendPathComponent(part, isDirectory: true) }
            return url
        }
        return link.lastPathComponent == ThemeFile.fileName ? link.deletingLastPathComponent() : link.appendingPathComponent("", isDirectory: true)
    }

    private nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 60
        configuration.httpCookieStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    /// Off the main actor: it can be megabytes.
    @concurrent
    nonisolated static func fetch(_ url: URL, limit: Int) async throws -> Data {
        if url.isFileURL {
            guard let handle = try? FileHandle(forReadingFrom: url), let data = try handle.read(upToCount: limit + 1) else { throw ThemeProblem("\(url.lastPathComponent) isn't there.") }
            guard data.count <= limit else { throw ThemeProblem("\(url.lastPathComponent) is too large.") }
            return data
        }
        NetworkReceipts.note(url)
        let (bytes, response) = try await session.bytes(from: url, delegate: SecureRedirects())
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https" else { throw ThemeProblem("The answer didn't come over https.") }
        guard http.statusCode == 200 else { throw ThemeProblem("\(url.lastPathComponent) isn't there (\(http.statusCode)).") }
        guard http.expectedContentLength <= Int64(limit) else { throw ThemeProblem("\(url.lastPathComponent) is too large.") }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count > limit { throw ThemeProblem("\(url.lastPathComponent) is too large.") }
        }
        return data
    }
}
