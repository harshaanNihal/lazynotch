import Foundation
@testable import lazynotch

extension SessionData {
    /// Builds fixture state the way the reducer would have left it. Production writes only through `SessionStore.apply`.
    func seed(_ body: (inout SessionLifecycle) -> Void) {
        var next = lifecycle
        body(&next)
        apply(next)
    }

    func seedClaudeAccount(configDir: String?, transcriptPath: String? = nil) {
        seed {
            $0.runtime.claudeConfigDir = configDir
            $0.runtime.claudeConfigDirectory = Self.claudeConfigDirectory(transcriptPath: transcriptPath, rawConfigDir: configDir)
        }
    }
}
