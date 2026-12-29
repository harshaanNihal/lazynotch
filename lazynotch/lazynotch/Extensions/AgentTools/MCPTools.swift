import Foundation

nonisolated enum MCPTools {
    static let supportedProtocolVersions = [
        "2024-11-05",
        "2025-03-26",
        "2025-06-18",
    ]
    static let defaultProtocolVersion = "2025-06-18"
    static let knownToolNames: Set<String> = [
        "notify",
        "add_task",
        "today",
        "focus_status",
        "fleet_status",
    ]

    /// What `lazynotch ask` uses. Not offered to agents: they have their own way to ask.
    static let scriptToolNames: Set<String> = ["ask", "ask_answer"]

    static let definitions: [[String: Any]] = [
        [
            "name": "notify",
            "description": "Show a short message pill in lazyNotch's notch.",
            "inputSchema": [
                "type": "object",
                "properties": [
                    "title": [
                        "type": "string",
                        "description": "Short message title (max 80 chars).",
                        "maxLength": 80,
                    ],
                    "detail": [
                        "type": "string",
                        "description": "Optional longer text shown on hover (max 200 chars).",
                        "maxLength": 200,
                    ],
                    "url": [
                        "type": "string",
                        "description": "Optional http or https URL to open when clicked.",
                    ],
                    "level": [
                        "type": "string",
                        "enum": ["info", "alert"],
                        "description": "Optional level: info (default) or alert.",
                    ],
                ],
                "required": ["title"],
                "additionalProperties": false,
            ],
        ],
        [
            "name": "add_task",
            "description": "Add a task to Apple Reminders with natural-language date parsing.",
            "inputSchema": [
                "type": "object",
                "properties": [
                    "title": [
                        "type": "string",
                        "description": "Task title, optionally including a due date or time (max 200 chars).",
                        "maxLength": 200,
                    ],
                ],
                "required": ["title"],
                "additionalProperties": false,
            ],
        ],
        [
            "name": "today",
            "description": "Read upcoming calendar events today and open tasks due today or overdue.",
            "inputSchema": [
                "type": "object",
                "properties": [String: Any](),
                "additionalProperties": false,
            ],
        ],
        [
            "name": "focus_status",
            "description": "Check whether the user is currently in a focus session and how many minutes remain.",
            "inputSchema": [
                "type": "object",
                "properties": [String: Any](),
                "additionalProperties": false,
            ],
        ],
        [
            "name": "fleet_status",
            "description": "List the agents lazyNotch tracks: project folder name, provider, state (needs-you, working, idle, sleeping) and minutes waiting on you when it needs you. Read-only; never prompts, commands or paths.",
            "inputSchema": [
                "type": "object",
                "properties": [String: Any](),
                "additionalProperties": false,
            ],
        ],
    ]
}
