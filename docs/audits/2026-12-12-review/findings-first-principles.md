# First-principles review (independent Opus), condensed. Full text is in the session transcript.
Core purpose: tell a developer running several coding agents which agent needs them right now, and let them answer it from the notch.
F1 About 39% of the app's lines are feature sections outside that job (usage/cost about 19%, Planner, Music, Rewrite/Ask, Screens). PRODUCT.md contradicts itself: it says "not a clipboard utility" but Rewrite ships one, and "Music on by default" conflicts with Principle 3.
F2 The event model is shaped like a hook and typed with strings. The status string is computed in the Python hook. Transcripts get converted into fake HookEvents. The timeout is 290s on one side and 300s on the other.
F3 The "state machine" mostly fires side effects. Transitions live in SessionStore.process, and nothing owns the decision to interrupt the user. The fix: a pure reduce(state, observation) -> (state, effects), plus a single AttentionPolicy.
F4 The provider abstraction stops at install/normalize. There are 54 provider== checks and four separate provider enums, and Antigravity is half a provider.
F5 The three agent sources (hooked, Herdr, process scan) are merged in the view by string-prefixed ids. Sessions are not persisted.
F6 The hooks are bash+python3 and spawn ps. Use `Notchfly --hook <provider>` (the --mcp pattern already exists) and proc_pidinfo instead.
F7 Claude usage relies on a private OAuth endpoint, sends a claude-code/<ver> User-Agent, and its 429 fallback makes real /v1/messages calls every 60s. Music relies on the private MediaRemote framework.
F8 62 singletons, 17 ForTesting setters, three ways to read settings. One socket carries three sniffed protocols with no version. Permission decisions are matched by their localized label text, and PermissionPolicy is a hand-rolled bash safety classifier.
Cut: website/ + appcast (Sparkle is gone), the /v1/messages fallback, Rewrite/Ask, the cost dashboard/AgentHours, Planner except AgendaEar, the LazyNotchState wrapper, and approve-all-safe unless it is rebuilt on the user's permission rules.
Keep: ears, needs-you priority, flock, answering from the notch, jump-to-terminal, Signals/MCP notify, Screens as drag-onto-a-creature, Music (default off), themes (frozen).
