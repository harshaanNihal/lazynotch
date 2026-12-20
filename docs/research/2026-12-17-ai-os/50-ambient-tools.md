# Ambient and desktop AI tools on macOS (research, 2026-12-17)

Scope: what ambient AI tools on macOS do, by feature family, then candidate features for Notchfly. Sources are product pages, help centres, changelogs and press coverage found by web search on 2026-12-17. Several vendor pages were only seen as search snippets, not fetched in full. Gaps are listed at the end. Fit ratings are judged against the brief (`BRIEF.md`) and `PRODUCT.md`.

## 1. Product-by-product feature map

Columns: global hotkey entry, screen/context awareness, voice dictation, meeting notes, writing tools, notification summaries, quick actions, app intents. "-" means not found in this round, not necessarily absent.

| Product | Hotkey entry | Screen/context | Dictation | Meeting notes | Writing tools | Notif. summaries | Quick actions | App intents / automation |
|---|---|---|---|---|---|---|---|---|
| Raycast AI | Yes (launcher) | Browser Use (v2.14) | Dictate to AI (v2.11), Dictation in Pro (v2.0) | - | - | - | AI Commands | MCP server; AI Commands exposed to AI and MCP (v2.15) |
| Claude desktop | Quick entry, double-tap Option (macOS) | Screenshot / window share (Screen Recording) | Voice dictation in quick entry (macOS 14+) | - | - | - | Quick entry chat | Computer use (Cowork, Claude Code); Claude in Chrome |
| ChatGPT desktop | - | Work with Apps (status unclear, see gaps) | - | Meetings plugin (Pro/Business beta) replaces old Record | - | - | - | - |
| Apple Intelligence (macOS 27) | - | Siri AI answers questions about on-screen content | - | - | Siri AI rewrite / summarise (MacWorld) | Not confirmed for macOS 27 | - | App Intents: "more systemwide app actions"; standalone Siri app |
| Superwhisper | Hotkey dictation | Super Mode: active app, focused field, selection, clipboard | Yes, on-device Whisper/Parakeet | Meeting imports, chat with agent during/after meeting (v3.3/3.5, Nov 2026) | Modes (Message, Mail, Note, Super) | - | Modes | Voice agent floating window (Grok page, unverified) |
| Wispr Flow | Global hotkey, Flow Bar | Per-app style; voice edit commands | Core product; cloud; developer jargon and camelCase | Notetaker (Mac, Windows; iPhone later) | Voice commands to rewrite, summarise, reformat | - | Tone and language picker | - |
| MacWhisper | - | - | File transcription (system-wide dictation not in App Store build) | - | - | - | - | - |
| Granola | - | - | - | Core product; meeting briefs before meetings (Mac, Windows, iPhone) | Edit notes by prompt | - | Trash, calendar connect | Zapier, APIs |
| Screenpipe | - | 24/7 local screen + audio history; MCP server for assistants | - | Captures meetings as part of history | - | - | - | MCP and REST API to query history |
| Rewind / Limitless | - | Discontinued: screen/audio capture switched off 2025-12-19 | - | - | - | - | - | - |
| Dia (Atlassian) | - | Chat with tabs, Memory | - | - | - | - | Skills (custom shortcuts) | - |
| Comet (Perplexity) | - | Sidecar sees current page | Voice mode (iOS) | - | Page summaries | - | Task automation | Multi-tab agent, asks before acting |
| BoltAI 3.0 | - | - | - | - | - | - | - | Agents in Chrome and Mac apps; Agent Skills |
| Elephas | - | - | - | - | - | - | - | Offline models (11.3) |
| Alter | Hotkey assistant | AppSense: reads app data directly, beyond screenshots | Spoken commands | Meeting-to-action (review claim) | Draft and reply in apps | - | Act in apps | Accessibility-based action |
| Meta AI Mac app (beta, 2026-08-19) | Option-Space composer | Window sharing reads visible text, screenshot | System-wide dictation (hold key) | - | - | - | Composer | Business integrations (Facebook, Instagram, Google Workspace) |
| Highlight AI | not found | | | | | | | |

### Per-product notes and sources

**Raycast AI.** Release notes show a steady cadence of AI features: multi-step chat (v2.3, 2026-09-10/11), extensions supplying their own models (v2.5, 2026-09-24), Dictate to AI and an AI usage menu (v2.11, 2026-11-04), browser pairing with a one-time code (v2.12, 2026-11-13), Raycast MCP so Claude, Codex and Cursor can use Raycast (v2.13, 2026-11-18), Browser Use in Chrome, Firefox and Safari (v2.14, late Nov 2026), and AI Commands exposed to AI and MCP (v2.15, 2026-12-03). Sources: https://www.raycast.com/changelog , https://www.raycast.com/changelog/macos/2-3.md , https://www.raycast.com/changelog/2.14.0 , https://www.raycast.com/changelog/macos
Dates disagree between snippets for v2.3 and v2.14. Treat as approximate.

**Claude desktop.** Quick entry opens from anywhere by double-tapping Option. It needs Screen Recording to capture screenshots or share windows and Accessibility for the entry itself. Voice dictation needs macOS 14 or later. Quick entry is macOS-only in the support article. Computer use is in early preview for Cowork and Claude Code on macOS and Windows, and needs the Mac awake and the app open. Browser work goes to Claude in Chrome when set up. Sources: https://support.claude.com/en/articles/12626668-use-quick-entry-with-claude-desktop-on-mac , https://support.claude.com/en/articles/14128542-let-claude-use-your-computer , https://code.claude.com/docs/en/computer-use . No 2026 release dates were on these pages.

**ChatGPT desktop.** The old Record feature is not in the new unified ChatGPT and Codex macOS app, per user reports. The old app is called ChatGPT Classic. OpenAI's help centre says Meetings is a plugin in the macOS app, in beta for Pro and Business, requires all participants to consent, and Business admins must enable it. Work with Apps: a community post says it was missing from the new app; no 2026 official statement was found. Sources: https://help.openai.com/en/articles/9703738-macos-app , https://help.openai.com/en/articles/20001546-the-meetings-plugin-in-chatgpt , https://community.openai.com/t/work-with-apps-feature-gone-from-macos-app/1414825 , https://community.openai.com/t/meeting-recording-missing-from-the-new-unified-chatgpt-codex-macos-app/1387258

**Apple Intelligence / macOS 27.** Apple's June 2026 newsroom post says Siri AI can "get things done across apps with even more systemwide app actions," answer questions about on-screen content, and that there is a standalone Siri app with iCloud-synced conversations (MacWorld). The App Intents framework is extended, with an App Intents Testing framework for validation. Writing tools: MacWorld says Siri AI can generate, rewrite, summarise and refine text. Notification summaries and quick actions were NOT found for macOS 27 in Apple's newsroom. Sources: https://apple.com/newsroom/2026/06/apple-unveils-next-generation-of-apple-intelligence-siri-ai-and-more/ , https://www.macworld.com/article/3139330/macos-27-features-siri-apple-intelligence-release-compatibility.html , https://developer.apple.com/wwdc26/guides/macos/ . Siri AI is in developer testing; EU availability is limited.

**Superwhisper.** Core is on-device dictation (local Whisper and Parakeet models). Modes (Voice to Text, Message, Mail, Note, Super, Custom) add AI processing. Super Mode is the only built-in mode with context on by default: active app, focused field, visible names, selected text and clipboard. Context is captured after voice processing, so the active window at that moment is what counts. Recent changelog (3.3.0 and 3.5.0, Nov 2026): meeting imports, chatting with an agent during and after a meeting, a Grok agent, a new Home screen. Sources: https://superwhisper.com/changelog , https://superwhisper.com/docs/modes/super , https://ai.superwhisper.com/docs/common-issues/context . The voice-agent floating window is on a marketing page, not verified.

**Wispr Flow.** Cloud dictation into nearly any Mac app via a global hotkey and floating Flow Bar. Voice commands rewrite, summarise, polish or reformat text. Per-app style, a language picker, a learned vocabulary, and Canto-2 speech model. Notetaker (meeting notes) is on Mac and Windows, with notes syncing automatically. Dark mode for desktop app dated 2026-10-19. Sources: https://wisprflow.ai/features , https://wisprflow.ai/whats-new . Some third-party dates conflict. Cloud processing and no offline mode.

**MacWhisper.** Whisper-based file transcription (podcasts, meetings, interviews). The Mac App Store build has no system-wide dictation. Source: search snippets only (https://www.getvoibe.com/resources/wispr-flow-vs-superwhisper/ is a competitor page; treat as weak).

**Granola.** Meeting notes notepad. Recent Mac-relevant items: meeting briefs before meetings (who you meet and what you discussed last time; Mac, Windows, iPhone), prompt-based edits to notes (July 2025), trash folder and in-app calendar connect (2025-12-19), and Zoom link fixes (2026-01-08). Sources: https://www.granola.ai/docs/changelog , https://www.granola.ai/updates/whats-new-2026-01-08 , https://www.granola.ai/updates/edit-notes-just-by-asking . The changelog has gaps; no full 2026 list was retrieved.

**Screenpipe.** Open source (MIT), local-first screen and audio recording, searchable history, exposed through a desktop UI, a REST API and an MCP server that assistants can query. Around 1 to 3 percent CPU and roughly 2 GB per day. Native macOS installer, macOS 14.4+ system audio via CoreAudio Process Tap. Sources: https://docs.screenpi.pe/changelog , https://github.com/mediar-ai/screenpipe (README). Y Combinator Summer 2026 per company profile.

**Rewind / Limitless.** Meta acquired Limitless (formerly Rewind) on 2025-12-05. Rewind's Mac screen and audio capture was switched off 2025-12-19; the pendant stopped selling and gets one year of support. Sources: https://9to5mac.com/2025/12/05/rewind-limitless-meta-acquisition/ , https://limitless.ai/ . Treat as a cautionary tale for always-on capture.

**Dia (The Browser Company, Atlassian).** AI browser on Mac, generally available 2025-10-08 with Apple silicon and macOS 14+. Free features: chat on any tab, custom Skills, tab mentions, Memory. Atlassian acquired the company. Sources: https://9to5mac.com/2025/10/08/dia-the-browser-companys-ai-powered-browser-is-now-generally-available-on-macos/ , https://www.atlassian.com/blog/announcements/atlassian-acquires-the-browser-company , https://www.diabrowser.com/updates

**Comet (Perplexity).** Chromium browser with a sidecar assistant that sees the current page. Free since 2025-10. Max subscribers get a background assistant for multiple tasks. Multi-tab work asks before acting. Comet for iPhone launched 2026-03-18. Sources: https://techcrunch.com/2025/10/02/perplexitys-comet-ai-browser-now-free-max-users-get-new-background-assistant/ , https://www.macrumors.com/2026/03/18/perplexity-comet-browser-iphone/ . A TechSpot tag page hints at a Mac end-of-life; unverified.

**BoltAI.** Version 3.0 (build 303): local models on the Mac, agents that operate in Chrome and Mac apps, Agent Skills, image creation and editing, web search without an API key. Source: https://boltai.com/changelog . Version numbering is inconsistent across sources; exact 3.0 date not confirmed.

**Elephas.** Mac and Windows AI with file chat. Version 11.3 (2025): offline models, 5x faster file processing. Source: https://elephas.app/blog/elephas-11-3-release-update.md . 2026 changelog not retrieved.

**Alter.** Native macOS assistant combining screen context and spoken commands to draft, answer and act in apps. Its AppSense feature reads data from applications directly rather than relying on screenshots. Needs Accessibility, Screen Recording and Microphone. Sources: https://www.producthunt.com/products/alter , https://afadingthought.substack.com/p/alter-mac-ai-assistance-for-productivity . The "Ghost" link in the brief's list was not confirmed; Ghost OS is a separate open-source Swift MCP server.

**Meta AI Mac app (new, beta).** Launched 2026-08-19 for Apple silicon on macOS 15+. Option-Space summons a compact composer over the front app. System-wide dictation (hold a shortcut, text lands in any app). Attach a window: with Screen Recording and Accessibility, it reads visible text and takes a screenshot. Business integrations added in the same update. Sources: https://macrumors.com/2026/08/19/meta-ai-mac-app , https://9to5mac.com/2026/08/19/meta-ai-is-now-available-as-a-more-capable-desktop-app-for-mac/ , https://www.techrepublic.com/article/news-meta-ai-mac-app-business-integrations/

**Highlight AI.** No 2026 or 2025 results found. A search for a Meta acquisition of Highlight returned only Meta's Manus acquisition (Dec 2025) and the Meta AI Mac app. Not verified; do not rely on it.

## 2. Cross-cutting patterns

- Dictation everywhere is now table stakes: Wispr Flow, Superwhisper, Raycast, Claude quick entry and the Meta app all offer a hotkey that types into the focused app.
- Screen context is mostly opt-in and explicit per capture (Super Mode, Meta window share, Claude screenshot). Screenpipe is the exception: always-on capture, local-first.
- Meeting notes and pre-meeting briefs are moving into dedicated tools (Granola, Wispr Notetaker, ChatGPT Meetings, Superwhisper imports). Consent is required in several.
- App intents and MCP are the new integration surface: Raycast MCP, Screenpipe MCP, Apple App Intents in macOS 27.
- Notification summaries are not confirmed as a macOS 27 feature. Apple faced criticism for fabricated notification summaries on iOS (search snippets, date not confirmed); a risk to plan for.

## 3. Candidate features for Notchfly (ranked)

Format: name; source products; problem solved; fit (H/M/L) with reason; effort (S/M/L); risks.

1. **Hold-to-talk dictation into a focused agent prompt.** Sources: Wispr Flow, Superwhisper, Meta AI Mac app, Raycast Dictate. Problem: typing prompts to several agents from the notch while working elsewhere. Fit H: directly serves agent-heavy devs and the Fleet prompt line; glanceable. Effort M (Apple SFSpeechRecognizer or on-device speech, mic permission, a Dispatch-style prompt target). Risks: microphone permission; cloud speech must be off by default; visible recording indicator; no always-listening.

2. **Agent-targeted summon key with a single prompt line.** Sources: Claude quick entry (double-tap Option), Meta AI Option-Space composer. Problem: reach the notch and send a prompt to a chosen agent without switching apps. Fit M: useful for dispatch; the moment it becomes a chat box it becomes a launcher. Effort S. Risks: global hotkey conflicts; PRODUCT.md memory says hotkeys are off (decision 2026-12-12), so this needs an explicit opt-in and must not be default; keep it "send to agent" only.

3. **Context packet for a screenshot or selection sent to an agent.** Sources: Superwhisper Super Mode (active app, focused field, selection), Meta AI window share. Problem: agents need the on-screen context the user is looking at. Fit H: extends the existing Screens section; a user-initiated snapshot fits "quiet until it matters". Effort M. Risks: Screen Recording and Accessibility permissions; never capture silently; show exactly what is sent; local only.

4. **Shortcuts and App Intents for fleet actions.** Sources: Apple App Intents (macOS 27 developer guides), Raycast AI Commands exposed through MCP. Problem: start an agent, check fleet status or answer a permission request from Shortcuts or Siri without opening the panel. Fit M-H: stays inside the agent surface; no general chat. Effort M. Risks: exposes actions to other apps; confirm destructive ones; keep intents narrow (status, dispatch to known repo, approve or deny).

5. **Local MCP or socket read-only status for agents.** Sources: Screenpipe MCP server, Raycast MCP. Problem: an agent could ask "is my other agent blocked?" without the user relaying it. Fit M: fits the notch as the source of truth for fleet state. Effort M. Risks: exposing project names and prompts; local socket only, read-only by default, per-profile "Never touch" must still apply.

6. **Meeting brief in the Day section.** Sources: Granola meeting briefs. Problem: before a meeting, see who is attending and what was last discussed. Fit M: Day already has EventKit calendar; a brief needs notes data, which is outside Notchfly's data. Effort M-L. Risks: reads meeting content and notes; scope creep into a notes app; consent for others in the meeting.

7. **Voice edit commands inside Rewrite.** Sources: Wispr Flow voice commands, Apple Writing Tools (macOS 27). Problem: speak "make it shorter" to a clipboard rewrite. Fit M: Rewrite exists and is off by default; adds value only with dictation (item 1). Effort S. Risks: drifts into a general writing tool; keep to the existing chips and clipboard.

8. **Fleet digest, not notification summaries.** Sources: Apple notification-summary pattern (not confirmed for macOS 27). Problem: many agents finishing at once; a short "3 done, 1 blocked" line. Fit M: deterministic counts from hook state are better than an LLM summary. Effort S. Risks: LLM summaries can fabricate (criticised on Apple's side); use counts and state, not generated prose, for anything shown as fact.

9. **Consent indicator and recording state for any future meeting capture.** Sources: ChatGPT Meetings (consent required), Granola. Problem: none yet; only needed if item 6 proceeds. Fit L for now. Effort S. Risks: legal consent in multi-party meetings.

10. **Always-on screen and audio memory.** Sources: Screenpipe, Rewind (discontinued). Problem: searchable history of what was on screen. Fit L: out of scope for Notchfly; battery, storage and privacy costs; Rewind's shutdown shows the risk. Do not build.

## 4. Flags: would turn Notchfly into a general AI launcher (out of scope)

- Raycast AI chat, AI Commands store, extensions and browser use: general launcher behaviour.
- Alter-style acting in arbitrary apps (AppSense or computer use): general automation, outside the agent surface.
- Meta AI and ChatGPT-style composers used as a general chat box (Option-Space chat): item 2 must stay limited to sending to a chosen agent.
- Dia, Comet and Claude in Chrome: browsers and browser agents; not a notch feature.
- Always-on recording (Screenpipe, Rewind): privacy and scope problem; see item 10.
- Meeting notes as a product (Granola, Wispr Notetaker, Superwhisper meetings): item 6 only as a brief from Day data.

## 5. Gaps and unverified points

- Highlight AI: nothing found for 2026 or 2025; no evidence of a Meta acquisition in these results.
- Alter: the "Ghost" tie-in is not confirmed; feature detail is from a Product Hunt and Substack listing, not a vendor changelog.
- BoltAI and Elephas: 2026 changelogs not fully retrieved; version numbers conflict.
- macOS 27 notification summaries and quick actions: not found in Apple's newsroom.
- ChatGPT Work with Apps: status in the new macOS app unverified.
- Granola and Superwhisper 2026 changelogs: partial snippets only.
- Dates on Raycast v2.3 and v2.14 differ between sources.
- Most dictation comparison sources are competitor blogs; features and pricing change often. Verify on vendor sites before any decision.
