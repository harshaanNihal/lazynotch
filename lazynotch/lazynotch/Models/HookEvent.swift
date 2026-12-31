import Foundation

enum NormalizedAgentEvent: String, CaseIterable, Codable, Sendable {
    case userPromptSubmitted = "UserPromptSubmit"
    case sessionStarted = "SessionStart"
    case preToolUse = "PreToolUse"
    case postToolUse = "PostToolUse"
    case permissionRequest = "PermissionRequest"
    case preCompact = "PreCompact"
    case stop = "Stop"
    case subagentStarted = "SubagentStart"
    case subagentStop = "SubagentStop"
    case sessionEnded = "SessionEnd"

    /// Whether this event leaves the agent working. This is the one place the old hook `status` strings
    /// (`waiting_for_input`, `ended` = not busy; everything else = busy) are encoded.
    /// `.subagentStop` reads "not busy" but the store never applies it, so a helper stopping cannot idle the parent.
    nonisolated var marksBusy: Bool {
        switch self {
        case .userPromptSubmitted, .preToolUse, .postToolUse, .preCompact, .subagentStarted:
            true
        case .sessionStarted, .permissionRequest, .stop, .subagentStop, .sessionEnded:
            false
        }
    }

    nonisolated static func claudeEvent(named rawValue: String) -> Self? {
        // A failed tool call fires PostToolUseFailure instead of PostToolUse; the turn goes on, so it ends the tool
        // like a normal finish and never reads as a failed turn (that comes from the transcript at Stop).
        if rawValue == "PostToolUseFailure" { return .postToolUse }
        return Self(rawValue: rawValue)
    }

    nonisolated static func codexEvent(named rawValue: String) -> Self? {
        switch rawValue {
        case "SessionStart":
            .sessionStarted
        case "UserPromptSubmit":
            .userPromptSubmitted
        case "Stop":
            .stop
        default:
            nil
        }
    }

    nonisolated static func cursorEvent(named rawValue: String) -> Self? {
        switch rawValue {
        case "sessionStart":
            .sessionStarted
        case "beforeSubmitPrompt":
            .userPromptSubmitted
        // A failed tool call ends the tool, not the turn, as with Claude.
        case "postToolUse", "postToolUseFailure":
            .postToolUse
        case "subagentStop":
            .subagentStop
        case "stop", "stopFailure":
            .stop
        case "sessionEnd":
            .sessionEnded
        default:
            nil
        }
    }

    nonisolated static func devinEvent(named rawValue: String) -> Self? {
        switch rawValue {
        case "SessionStart":
            .sessionStarted
        case "UserPromptSubmit":
            .userPromptSubmitted
        case "PreToolUse":
            .preToolUse
        case "PostToolUse":
            .postToolUse
        case "Stop":
            .stop
        case "SessionEnd":
            .sessionEnded
        default:
            nil
        }
    }
}

enum CodexOrigin: String, Codable, Sendable {
    case cli
    case desktop
}

struct AgentHookEnvelope: Decodable, Sendable {
    let provider: AgentProvider
    let sessionId: String
    let transcriptPath: String?
    let cwd: String
    let event: String
    let tool: String?
    let toolInput: [String: AnyCodable]?
    let toolUseId: String?
    let userPrompt: String?
    let permissionMode: String?
    let permissionSuggestions: [AnyCodable]?
    let interactive: Bool?
    let claudeProcessId: Int?
    let claudeConfigDir: String?
    let herdrPaneId: String?
    let terminal: [String: String]?
    /// A Claude Code background session, which runs without a terminal.
    let background: Bool?
    let codexProcessId: Int?
    let codexOrigin: CodexOrigin?
    let devinProcessId: Int?
    /// OpenCode, Gemini CLI and Copilot CLI.
    let processId: Int?
    let hasAttachments: Bool?
    let lastAssistantMessage: String?
    let agentId: String?
    let agentType: String?
    /// The helper a parent's Agent call started, read from that call's result.
    let spawnedAgentId: String?
    /// Helpers still running when the parent stopped; nil when the provider doesn't report them.
    let runningSubagents: [RunningSubagent]?
    /// The T3 Code thread the session runs in; nil outside T3 Code.
    let t3ThreadId: String?
    /// The thread of the delegate a parent's T3 Code delegate call started, read from that call's result.
    let t3DelegatedThreadId: String?

    enum CodingKeys: String, CodingKey {
        case provider
        case sessionId = "session_id"
        case transcriptPath = "transcript_path"
        case cwd, event, tool
        case toolInput = "tool_input"
        case toolUseId = "tool_use_id"
        case userPrompt = "user_prompt"
        case permissionMode = "permission_mode"
        case permissionSuggestions = "permission_suggestions"
        case interactive
        case claudeProcessId = "claude_process_id"
        case claudeConfigDir = "claude_config_dir"
        case herdrPaneId = "herdr_pane_id"
        case terminal
        case background
        case codexProcessId = "codex_process_id"
        case codexOrigin = "codex_origin"
        case devinProcessId = "devin_process_id"
        case processId = "process_id"
        case hasAttachments = "has_attachments"
        case lastAssistantMessage = "last_assistant_message"
        case agentId = "agent_id"
        case agentType = "agent_type"
        case spawnedAgentId = "spawned_agent_id"
        case runningSubagents = "running_subagents"
        case t3ThreadId = "t3_thread_id"
        case t3DelegatedThreadId = "t3_delegated_thread_id"
    }

    nonisolated init(
        provider: AgentProvider = .claude,
        sessionId: String,
        transcriptPath: String? = nil,
        cwd: String,
        event: String,
        tool: String? = nil,
        toolInput: [String: AnyCodable]? = nil,
        toolUseId: String? = nil,
        userPrompt: String? = nil,
        permissionMode: String? = nil,
        permissionSuggestions: [AnyCodable]? = nil,
        interactive: Bool? = nil,
        claudeProcessId: Int? = nil,
        claudeConfigDir: String? = nil,
        herdrPaneId: String? = nil,
        terminal: [String: String]? = nil,
        background: Bool? = nil,
        codexProcessId: Int? = nil,
        codexOrigin: CodexOrigin? = nil,
        devinProcessId: Int? = nil,
        processId: Int? = nil,
        hasAttachments: Bool? = nil,
        lastAssistantMessage: String? = nil,
        agentId: String? = nil,
        agentType: String? = nil,
        spawnedAgentId: String? = nil,
        runningSubagents: [RunningSubagent]? = nil,
        t3ThreadId: String? = nil,
        t3DelegatedThreadId: String? = nil
    ) {
        self.provider = provider
        self.sessionId = sessionId
        self.transcriptPath = transcriptPath
        self.cwd = cwd
        self.event = event
        self.tool = tool
        self.toolInput = toolInput
        self.toolUseId = toolUseId
        self.userPrompt = userPrompt
        self.permissionMode = permissionMode
        self.permissionSuggestions = permissionSuggestions
        self.interactive = interactive
        self.claudeProcessId = claudeProcessId
        self.claudeConfigDir = claudeConfigDir
        self.herdrPaneId = herdrPaneId
        self.terminal = terminal
        self.background = background
        self.codexProcessId = codexProcessId
        self.codexOrigin = codexOrigin
        self.devinProcessId = devinProcessId
        self.processId = processId
        self.hasAttachments = hasAttachments
        self.lastAssistantMessage = lastAssistantMessage
        self.agentId = agentId
        self.agentType = agentType
        self.spawnedAgentId = spawnedAgentId
        self.runningSubagents = runningSubagents
        self.t3ThreadId = t3ThreadId
        self.t3DelegatedThreadId = t3DelegatedThreadId
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        provider = try container.decodeIfPresent(AgentProvider.self, forKey: .provider) ?? .claude
        sessionId = try container.decode(String.self, forKey: .sessionId)
        transcriptPath = (try? container.decodeIfPresent(String.self, forKey: .transcriptPath)) ?? nil
        cwd = try container.decode(String.self, forKey: .cwd)
        event = try container.decode(String.self, forKey: .event)
        tool = (try? container.decodeIfPresent(String.self, forKey: .tool)) ?? nil
        toolInput = (try? container.decodeIfPresent([String: AnyCodable].self, forKey: .toolInput)) ?? nil
        toolUseId = (try? container.decodeIfPresent(String.self, forKey: .toolUseId)) ?? nil
        userPrompt = (try? container.decodeIfPresent(String.self, forKey: .userPrompt)) ?? nil
        permissionMode = (try? container.decodeIfPresent(String.self, forKey: .permissionMode)) ?? nil
        permissionSuggestions = (try? container.decodeIfPresent([AnyCodable].self, forKey: .permissionSuggestions)) ?? nil
        interactive = (try? container.decodeIfPresent(Bool.self, forKey: .interactive)) ?? nil
        claudeProcessId = (try? container.decodeIfPresent(Int.self, forKey: .claudeProcessId)) ?? nil
        claudeConfigDir = (try? container.decodeIfPresent(String.self, forKey: .claudeConfigDir)) ?? nil
        herdrPaneId = (try? container.decodeIfPresent(String.self, forKey: .herdrPaneId)) ?? nil
        terminal = (try? container.decodeIfPresent([String: String].self, forKey: .terminal)) ?? nil
        background = (try? container.decodeIfPresent(Bool.self, forKey: .background)) ?? nil
        codexProcessId = (try? container.decodeIfPresent(Int.self, forKey: .codexProcessId)) ?? nil
        codexOrigin = (try? container.decodeIfPresent(CodexOrigin.self, forKey: .codexOrigin)) ?? nil
        devinProcessId = (try? container.decodeIfPresent(Int.self, forKey: .devinProcessId)) ?? nil
        processId = (try? container.decodeIfPresent(Int.self, forKey: .processId)) ?? nil
        hasAttachments = (try? container.decodeIfPresent(Bool.self, forKey: .hasAttachments)) ?? nil
        lastAssistantMessage = (try? container.decodeIfPresent(String.self, forKey: .lastAssistantMessage)) ?? nil
        agentId = (try? container.decodeIfPresent(String.self, forKey: .agentId)) ?? nil
        agentType = (try? container.decodeIfPresent(String.self, forKey: .agentType)) ?? nil
        spawnedAgentId = (try? container.decodeIfPresent(String.self, forKey: .spawnedAgentId)) ?? nil
        runningSubagents = (try? container.decodeIfPresent([RunningSubagent].self, forKey: .runningSubagents)) ?? nil
        t3ThreadId = (try? container.decodeIfPresent(String.self, forKey: .t3ThreadId)) ?? nil
        t3DelegatedThreadId = (try? container.decodeIfPresent(String.self, forKey: .t3DelegatedThreadId)) ?? nil
    }
}

nonisolated struct AnyCodable: Decodable, @unchecked Sendable {
    let value: Any

    init(_ value: Any) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dict = try? container.decode([String: AnyCodable].self) {
            value = dict.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Cannot decode value"
            )
        }
    }
}
