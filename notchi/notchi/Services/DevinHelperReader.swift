import Foundation

/// A Devin session's helper (subagent), as Devin's local database records it.
nonisolated struct DevinHelper: Equatable, Sendable {
    let id: String
    let isFinished: Bool
    let toolUseIds: Set<String>
}

/// Devin has no helper hooks, and a helper's tool calls look like its parent's, but its database keeps each
/// helper's own chain of messages. Read only while a Devin session has a helper call in flight.
nonisolated enum DevinHelperReader {
    static var databaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/devin/cli/sessions.db")
    }

    /// The helpers of a session that started or did something since `date`.
    static func helpers(ofSession sessionId: String, activeSince date: Date, databaseURL: URL = databaseURL) -> [DevinHelper] {
        let session = sessionId.replacingOccurrences(of: "'", with: "''")
        // A helper is finished once its last message is a reply that calls no tools.
        let query = """
            WITH RECURSIVE chain(agent_id, parent_node_id, message, is_last) AS (
              SELECT head.agent_id, node.parent_node_id, node.chat_message, 1
              FROM subagent_heads head
              JOIN message_nodes node ON node.session_id = head.session_id AND node.node_id = head.chain_node_id
              WHERE head.session_id = '\(session)' AND head.updated_at >= \(Int(date.timeIntervalSince1970))
              UNION ALL
              SELECT chain.agent_id, node.parent_node_id, node.chat_message, 0
              FROM chain
              JOIN message_nodes node ON node.session_id = '\(session)' AND node.node_id = chain.parent_node_id
            )
            SELECT agent_id,
              max(is_last AND json_extract(message, '$.role') = 'assistant'
                AND coalesce(json_array_length(message, '$.tool_calls'), 0) = 0),
              coalesce(group_concat((
                SELECT group_concat(json_extract(value, '$.id')) FROM json_each(message, '$.tool_calls')
              )), '')
            FROM chain GROUP BY agent_id ORDER BY agent_id;
            """

        guard FileManager.default.fileExists(atPath: databaseURL.path) else { return [] }
        let output = CodexFileSystem.runSQLite(query: query, databasePath: databaseURL.path, readOnly: true) ?? ""
        return output.split(separator: "\n").compactMap { row in
            let fields = row.split(separator: Character(CodexFileSystem.sqliteSeparator), omittingEmptySubsequences: false)
            guard fields.count == 3 else { return nil }
            return DevinHelper(
                id: String(fields[0]),
                isFinished: fields[1] == "1",
                toolUseIds: Set(fields[2].split(separator: ",").map(String.init))
            )
        }
    }
}
