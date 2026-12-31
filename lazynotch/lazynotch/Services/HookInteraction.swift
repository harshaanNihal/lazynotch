import Foundation

nonisolated enum HookInteractionRequest {
    // Must stay below the read timeout in lazynotch-hook.sh, so the card expires before the hook gives up.
    static let responseWaitTimeout: TimeInterval = 285
    // For an agent that shows no prompt until its hook ends. Must stay below the read timeout in lazynotch-agent-hook.sh.
    static let heldPromptWaitTimeout: TimeInterval = 120

    static func waitTimeout(for provider: AgentProvider) -> TimeInterval {
        provider.capabilities.holdsAgentPrompt ? heldPromptWaitTimeout : responseWaitTimeout
    }

    // PermissionRequest events lack a tool_use_id, so this method may generate
    // a fresh fallback id. Store the result on the observation instead of
    // recomputing it later.
    static func id(for envelope: AgentHookEnvelope) -> String? {
        guard envelope.provider.capabilities.permissionPrompts,
              let event = NormalizedAgentEvent.claudeEvent(named: envelope.event) else {
            return nil
        }

        let toolUseId: String
        switch event {
        case .permissionRequest:
            toolUseId = envelope.toolUseId ?? UUID().uuidString
        default:
            return nil
        }

        return id(
            provider: envelope.provider,
            rawSessionId: envelope.sessionId,
            hookEventName: envelope.event,
            toolUseId: toolUseId
        )
    }

    static func id(
        provider: AgentProvider,
        rawSessionId: String,
        hookEventName: String,
        toolUseId: String
    ) -> String {
        [
            provider.rawValue,
            rawSessionId,
            hookEventName,
            toolUseId,
        ].joined(separator: ":")
    }
}

nonisolated final class HookInteractionResponseBroker: @unchecked Sendable {
    static let shared = HookInteractionResponseBroker()

    private let condition = NSCondition()
    private var pendingRequestIds: Set<String> = []
    private var responsesByRequestId: [String: Data] = [:]
    private var abandonedRequestIds: Set<String> = []

    /// Call before the event reaches the main actor, so an abandon that beats the waiter isn't dropped.
    func registerRequest(_ requestId: String) {
        condition.lock()
        defer { condition.unlock() }
        pendingRequestIds.insert(requestId)
    }

    func waitForResponse(requestId: String, timeout: TimeInterval) -> Data? {
        let deadline = Date().addingTimeInterval(timeout)

        condition.lock()
        pendingRequestIds.insert(requestId)
        defer {
            pendingRequestIds.remove(requestId)
            responsesByRequestId.removeValue(forKey: requestId)
            abandonedRequestIds.remove(requestId)
            condition.unlock()
        }

        while responsesByRequestId[requestId] == nil, !abandonedRequestIds.contains(requestId), Date() < deadline {
            condition.wait(until: deadline)
        }

        return responsesByRequestId[requestId]
    }

    /// Stops waiting on a request the agent resolved without lazynotch. An answer already submitted still
    /// wins, because the waiter returns a stored response before it checks for an abandon.
    func abandonWait(requestId: String) {
        condition.lock()
        defer { condition.unlock() }

        guard pendingRequestIds.contains(requestId) else { return }
        abandonedRequestIds.insert(requestId)
        condition.broadcast()
    }

    @discardableResult
    func submitResponse(_ response: Data, for requestId: String) -> Bool {
        condition.lock()
        defer { condition.unlock() }

        guard pendingRequestIds.contains(requestId), !abandonedRequestIds.contains(requestId) else { return false }
        responsesByRequestId[requestId] = response
        condition.broadcast()
        return true
    }

#if DEBUG
    func isWaitingForResponse(requestId: String) -> Bool {
        condition.lock()
        defer { condition.unlock() }
        return pendingRequestIds.contains(requestId)
    }
#endif
}

nonisolated enum PermissionRequestDecision: Equatable {
    // Display text only. A permission option's decision is carried by `PendingQuestion.decisions`.
    static let allowOnceLabel = String(localized: "Yes", comment: "Allows a tool call once.")
    static let allowAndRememberLabel = String(localized: "Yes, and don't ask again", comment: "Allows a tool call and remembers the choice.")
    static let denyLabel = String(localized: "No", comment: "Denies a tool call.")

    case allowOnce
    case allowAndRemember
    case deny

    var approvalDecision: ApprovalDecision {
        switch self {
        case .allowOnce: .allow
        case .allowAndRemember: .allowRemember
        case .deny: .deny
        }
    }
}

nonisolated enum HookInteractionResponse {
    private static let userCanceledQuestionReason = "Question canceled by user."

    static func makeAskUserQuestionResponse(
        hookEventName: String,
        toolInput: [String: AnyCodable]?,
        answers: [String: String]
    ) -> Data? {
        var updatedInput = recursivelyUnwrapped(toolInput) as? [String: Any] ?? [:]
        var updatedAnswers = updatedInput["answers"] as? [String: Any] ?? [:]
        for (question, answer) in answers {
            updatedAnswers[question] = answer
        }
        updatedInput["answers"] = updatedAnswers

        let output: [String: Any]
        if hookEventName == NormalizedAgentEvent.permissionRequest.rawValue {
            // Claude versions observed in the wild can surface AskUserQuestion
            // through PermissionRequest; keep the matching response shape.
            output = [
                "hookSpecificOutput": [
                    "hookEventName": hookEventName,
                    "decision": [
                        "behavior": "allow",
                        "updatedInput": updatedInput,
                    ],
                ],
            ]
        } else {
            output = [
                "hookSpecificOutput": [
                    "hookEventName": hookEventName,
                    "permissionDecision": "allow",
                    "updatedInput": updatedInput,
                ],
            ]
        }

        return try? JSONSerialization.data(withJSONObject: output)
    }

    static func makeAskUserQuestionCancellationResponse(hookEventName: String) -> Data? {
        let output: [String: Any]
        if hookEventName == NormalizedAgentEvent.permissionRequest.rawValue {
            // PermissionRequest has a distinct deny shape from PreToolUse.
            output = [
                "hookSpecificOutput": [
                    "hookEventName": hookEventName,
                    "decision": [
                        "behavior": "deny",
                        "message": userCanceledQuestionReason,
                        "interrupt": false,
                    ],
                ],
            ]
        } else {
            output = [
                "hookSpecificOutput": [
                    "hookEventName": hookEventName,
                    "permissionDecision": "deny",
                    "permissionDecisionReason": userCanceledQuestionReason,
                ],
            ]
        }

        return try? JSONSerialization.data(withJSONObject: output)
    }

    static func makePermissionRequestResponse(
        decision: PermissionRequestDecision,
        hookEventName: String,
        toolInput: [String: AnyCodable]?,
        permissionSuggestions: [AnyCodable]?,
        denyReason: String? = nil
    ) -> Data? {
        let hookDecision: [String: Any]
        switch decision {
        case .allowOnce:
            hookDecision = [
                "behavior": "allow",
                "updatedInput": recursivelyUnwrapped(toolInput) as? [String: Any] ?? [:],
            ]
        case .allowAndRemember:
            guard let permissionUpdate = preferredPermissionUpdate(from: permissionSuggestions) else {
                return nil
            }
            hookDecision = [
                "behavior": "allow",
                "updatedInput": recursivelyUnwrapped(toolInput) as? [String: Any] ?? [:],
                "updatedPermissions": [permissionUpdate],
            ]
        case .deny:
            hookDecision = [
                "behavior": "deny",
                "message": denyMessage(reason: denyReason),
                "interrupt": false,
            ]
        }

        let output: [String: Any] = [
            "hookSpecificOutput": [
                "hookEventName": hookEventName,
                "decision": hookDecision,
            ],
        ]

        return try? JSONSerialization.data(withJSONObject: output)
    }

    static let maxDenyReasonLength = 500

    /// Trimmed, whitespace and newlines collapsed to single spaces, capped; nil when nothing is left.
    static func sanitizedDenyReason(_ reason: String?) -> String? {
        guard let reason else { return nil }
        let collapsed = reason.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let capped = String(collapsed.prefix(maxDenyReasonLength))
        return capped.isEmpty ? nil : capped
    }

    static func denyMessage(reason: String?) -> String {
        guard let reason = sanitizedDenyReason(reason) else { return "User denied this action." }
        return "User denied this action: \(reason)"
    }

    static func hasRememberablePermissionSuggestion(_ suggestions: [AnyCodable]?) -> Bool {
        preferredPermissionUpdate(from: suggestions) != nil
    }

    /// The rule "don't ask again" would save, in Claude Code's own text (`Bash(npm test:*)`), and where it is saved.
    static func rememberedRule(_ suggestions: [AnyCodable]?) -> (key: String, destination: String?)? {
        guard let update = preferredPermissionUpdate(from: suggestions) else { return nil }
        let rules = (update["rules"] as? [[String: Any]] ?? []).compactMap { rule -> String? in
            guard let tool = rule["toolName"] as? String else { return nil }
            guard let content = rule["ruleContent"] as? String, !content.isEmpty else { return tool }
            return "\(tool)(\(content))"
        }.joined(separator: ", ")
        guard !rules.isEmpty else { return nil }
        return (rules, update["destination"] as? String)
    }

    /// What "don't ask again" will remember, for the option's secondary line.
    static func rememberedRuleDescription(_ suggestions: [AnyCodable]?) -> String? {
        guard let (rules, destination) = rememberedRule(suggestions) else { return nil }
        switch destination {
        case "localSettings": return String(localized: "Allows \(rules) in this project, for you only", comment: "What a remembered permission covers; the argument is the rule, for example Bash(npm test:*).")
        case "projectSettings": return String(localized: "Allows \(rules) in this project, for everyone", comment: "What a remembered permission covers; the argument is the rule, for example Bash(npm test:*).")
        case "userSettings": return String(localized: "Allows \(rules) in every project", comment: "What a remembered permission covers; the argument is the rule, for example Bash(npm test:*).")
        default: return String(localized: "Allows \(rules) for this session", comment: "What a remembered permission covers; the argument is the rule, for example Bash(npm test:*).")
        }
    }

    private static func preferredPermissionUpdate(from suggestions: [AnyCodable]?) -> [String: Any]? {
        guard let suggestions = recursivelyUnwrapped(suggestions) as? [[String: Any]] else { return nil }

        return suggestions.first { suggestion in
            suggestion["behavior"] as? String == "allow"
                && suggestion["destination"] as? String == "localSettings"
        } ?? suggestions.first { suggestion in
            suggestion["behavior"] as? String == "allow"
        }
    }

    private static func recursivelyUnwrapped(_ value: Any?) -> Any {
        switch value {
        case nil:
            return NSNull()
        case let value as AnyCodable:
            return recursivelyUnwrapped(value.value)
        case let dict as [String: AnyCodable]:
            return dict.mapValues { recursivelyUnwrapped($0) }
        case let dict as [String: Any]:
            return dict.mapValues { recursivelyUnwrapped($0) }
        case let array as [AnyCodable]:
            return array.map { recursivelyUnwrapped($0) }
        case let array as [Any]:
            return array.map { recursivelyUnwrapped($0) }
        default:
            return value ?? NSNull()
        }
    }
}
