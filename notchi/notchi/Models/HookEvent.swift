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
        Self(rawValue: rawValue)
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
    let codexProcessId: Int?
    let codexOrigin: CodexOrigin?
    let devinProcessId: Int?
    let hasAttachments: Bool?
    let lastAssistantMessage: String?
    let agentId: String?
    let agentType: String?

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
        case codexProcessId = "codex_process_id"
        case codexOrigin = "codex_origin"
        case devinProcessId = "devin_process_id"
        case hasAttachments = "has_attachments"
        case lastAssistantMessage = "last_assistant_message"
        case agentId = "agent_id"
        case agentType = "agent_type"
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
        codexProcessId = (try? container.decodeIfPresent(Int.self, forKey: .codexProcessId)) ?? nil
        codexOrigin = (try? container.decodeIfPresent(CodexOrigin.self, forKey: .codexOrigin)) ?? nil
        devinProcessId = (try? container.decodeIfPresent(Int.self, forKey: .devinProcessId)) ?? nil
        hasAttachments = (try? container.decodeIfPresent(Bool.self, forKey: .hasAttachments)) ?? nil
        lastAssistantMessage = (try? container.decodeIfPresent(String.self, forKey: .lastAssistantMessage)) ?? nil
        agentId = (try? container.decodeIfPresent(String.self, forKey: .agentId)) ?? nil
        agentType = (try? container.decodeIfPresent(String.self, forKey: .agentType)) ?? nil
    }
}

extension HookEvent {
    /// The `.sessionEnded` event raised when a tracked session's process or thread is gone.
    static func syntheticEnd(for session: SessionData) -> HookEvent {
        HookEvent(
            provider: session.provider,
            rawSessionId: session.rawSessionId,
            transcriptPath: nil,
            cwd: session.cwd,
            event: .sessionEnded,
            interactive: session.isInteractive,
            codexProcessId: session.codexProcessId,
            codexOrigin: session.codexOrigin
        )
    }
}

struct HookEvent: Sendable {
    let provider: AgentProvider
    let sessionKey: ProviderSessionKey
    let transcriptPath: String?
    let cwd: String
    let event: NormalizedAgentEvent
    /// False only for a failed PostToolUse (Codex transcripts); every other event is a success.
    let toolSucceeded: Bool
    let tool: String?
    let toolInput: [String: AnyCodable]?
    let toolUseId: String?
    let userPrompt: String?
    let userPromptHasAttachments: Bool
    let userPromptImageAttachments: [UserPromptImageAttachment]
    let userPromptHasOtherAttachments: Bool
    let permissionMode: String?
    let permissionSuggestions: [AnyCodable]?
    let interactive: Bool?
    let claudeProcessId: Int?
    /// Raw `CLAUDE_CONFIG_DIR` the Claude session ran with; nil for the default account.
    let claudeConfigDir: String?
    let herdrPaneId: String?
    let terminal: [String: String]?
    let codexProcessId: Int?
    let codexOrigin: CodexOrigin?
    let devinProcessId: Int?
    let lastAssistantMessage: String?
    let agentId: String?
    let agentType: String?
    let interactionRequestId: String?

    nonisolated var sessionId: String {
        sessionKey.stableId
    }

    nonisolated var rawSessionId: String {
        sessionKey.rawSessionId
    }

    nonisolated init(
        provider: AgentProvider = .claude,
        rawSessionId: String,
        transcriptPath: String?,
        cwd: String,
        event: NormalizedAgentEvent,
        toolSucceeded: Bool = true,
        tool: String? = nil,
        toolInput: [String: AnyCodable]? = nil,
        toolUseId: String? = nil,
        userPrompt: String? = nil,
        userPromptHasAttachments: Bool = false,
        userPromptImageAttachments: [UserPromptImageAttachment] = [],
        userPromptHasOtherAttachments: Bool = false,
        permissionMode: String? = nil,
        permissionSuggestions: [AnyCodable]? = nil,
        interactive: Bool? = nil,
        claudeProcessId: Int? = nil,
        claudeConfigDir: String? = nil,
        herdrPaneId: String? = nil,
        terminal: [String: String]? = nil,
        codexProcessId: Int? = nil,
        codexOrigin: CodexOrigin? = nil,
        devinProcessId: Int? = nil,
        lastAssistantMessage: String? = nil,
        agentId: String? = nil,
        agentType: String? = nil,
        interactionRequestId: String? = nil
    ) {
        self.provider = provider
        self.sessionKey = ProviderSessionKey(provider: provider, rawSessionId: rawSessionId)
        self.transcriptPath = transcriptPath
        self.cwd = cwd
        self.event = event
        self.toolSucceeded = toolSucceeded
        self.tool = tool
        self.toolInput = toolInput
        self.toolUseId = toolUseId
        self.userPrompt = userPrompt
        self.userPromptHasAttachments = userPromptHasAttachments
        self.userPromptImageAttachments = userPromptImageAttachments
        self.userPromptHasOtherAttachments = userPromptHasOtherAttachments
        self.permissionMode = permissionMode
        self.permissionSuggestions = permissionSuggestions
        self.interactive = interactive
        self.claudeProcessId = claudeProcessId
        self.claudeConfigDir = claudeConfigDir
        self.herdrPaneId = herdrPaneId
        self.terminal = terminal
        self.codexProcessId = codexProcessId
        self.codexOrigin = codexOrigin
        self.devinProcessId = devinProcessId
        self.lastAssistantMessage = lastAssistantMessage
        self.agentId = agentId
        self.agentType = agentType
        self.interactionRequestId = interactionRequestId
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
