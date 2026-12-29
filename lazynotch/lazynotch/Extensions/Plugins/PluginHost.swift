import Darwin
import Foundation
import JavaScriptCore

/// The other side of `PluginRunner`: this same program started with `--plugin-host`, inside macOS's sandbox, for one run.
/// It can't open files, reach the network or start programs, so the JavaScript in it can't either. It asks the app over its pipes.
nonisolated enum PluginHost {
    static let argument = "--plugin-host"

    /// Nothing but this app and what macOS needs to start a program.
    static let sandbox = """
        (version 1)
        (deny default)
        (allow process-exec (literal (param "PROGRAM")))
        (allow file-read* (literal "/") (subpath (param "APP")) (subpath "/System") (subpath "/usr/lib") (subpath "/usr/share")
          (subpath "/private/var/db/dyld") (subpath "/private/var/db/timezone") (literal "/private/etc/localtime") (literal "/dev/null") (literal "/dev/urandom") (literal "/dev/random"))
        (allow file-read-metadata)
        (allow sysctl-read)
        """

    static func run() {
        guard let first = readLine(), let start = object(first), let code = start["code"] as? String, let context = JSContext() else { return }
        context.exceptionHandler = { context, error in
            context?.exception = nil
            send(["failed": String((error?.toString() ?? "It stopped with an error.").prefix(300))])
            exit(0)
        }
        // Reads one page through the app, which only allows the sites the plugin was added with.
        let get: @convention(block) (String) -> String? = { address in
            send(["get": address])
            guard let line = readLine(), let answer = object(line) else { exit(0) }
            if let text = answer["text"] as? String { return text }
            JSContext.current()?.exception = JSValue(newErrorFromMessage: answer["error"] as? String ?? "It can't be read.", in: JSContext.current())
            return nil
        }
        context.setObject(get, forKeyedSubscript: "get" as NSString)
        context.evaluateScript(code)
        guard let update = context.objectForKeyedSubscript("update"), update.isObject else {
            return send(["failed": "main.js has no update(event) function."])
        }
        let result = update.call(withArguments: [start["event"] ?? [:]])
        guard let result, result.isObject, let answer = result.toDictionary(), JSONSerialization.isValidJSONObject(answer) else {
            return send(["failed": "update(event) must return an object."])
        }
        send(["done": answer])
    }

    static func object(_ line: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] }

    private static func send(_ message: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: message) else { return }
        FileHandle.standardOutput.write(data + Data("\n".utf8))
    }
}
