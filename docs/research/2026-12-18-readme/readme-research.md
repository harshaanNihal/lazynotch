# README research for Notchfly (2026-12-18)

Author: readme-scout. Scope: pick a skill (or combination) to rewrite `README.md`. Nothing was installed or changed except this file. Web research was limited to generic queries (no project or personal details).

## 1. Comparison

| Skill or guide | What it does | Strengths | Gaps | Fit for Notchfly |
|---|---|---|---|---|
| **awesome-readme** (owner's own, `~/.claude-personal/skills/awesome-readme`) | Six staged run: research, demo images, draft, GitHub-style render check, fact-check, PR. Modes `--check` (audit only, edits nothing), `--update` (small diff), `--no-images`, `--offline`. References: skeleton, 14-technique pattern table, 12-area fact-check checklist. | Only option that fact-checks every sentence against the code with a separate agent. Has a no-screen path ("show real output, never mock up"). Explicit "what leaves the machine" table. Hard rules: no real personal data, no fixed counts, stay under 4 MB GIF, wait for owner approval before merge. Stage 4 render check catches wide code lines, broken anchors, Mermaid errors. | Image stage is web-only: it drives Chrome against a loopback demo server (`capture.mjs`, `puppeteer-core`). It cannot photograph a native notch app. Default render check posts README text to GitHub's Markdown API via `gh` (needs consent). Prose rules are light ("plain and sober"), no sentence-level style catalogue. Heavy for a small app (sub-agents per stage). Writes to branch and opens PR (stage 6). | High for process and verification, low for its image tooling. Use with `--no-images` and a substitute image source (section 3). |
| **pstack technical-writing** (`open-pstack/plugins/pstack/skills/technical-writing`) | Four-layer prose standard: Diátaxis mode per document, Google developer style, ASD-STE100 rules, Global English. Review checklist. Names README as a target. | Fixes the structure-of-sentence problems: commands first, condition before instruction, one name per thing, no "simply". Diátaxis split gives a rule for what belongs in README vs docs (tutorial/how-to/reference/explanation). Checklist item 8 demands real symbols and a regenerating command for counts. | No README skeleton, no images, no fact-check against code, no workflow. Rule "indent code with tabs" does not fit shell snippets in a README. | Good as the prose pass over a draft. Not a README tool by itself. |
| **pstack unslop** | 30-ish AI-tell rules (em dashes banned, no "serves as", no rule of three, no abstract metaphor nouns, say mechanism not feeling). Must always apply per its description. | Short, mechanical, easy to run as a final scan. Rule 27 ("if it could appear in another project's docs, it says nothing") targets README marketing filler. | Edits only. No structure, no verification. | Use as the last pass. Mandatory per its own description. |
| **my-writing-style** (several cached copies) | The owner's email voice profile (built from 17 emails, support/complaint tone). | Codifies "no dashes as punctuation", no "leverage/additionally", no vague closers, plain full sentences. Agrees with unslop. | Built from emails to companies. States it applies to prose the user sends as themselves, not to docs for a public product. Its own text says docs should conform to a recorded style guide, and none is recorded. | Do not apply as voice. At most, borrow the "don'ts" list, which unslop already covers. Not needed. |
| **Third-party README skills** (seen in search results only, repos not opened): GLINCKER `readme-generator`, dmccreary `readme-generator`, meirm `generating-readmes`, tommy0103 `better-readme-skill` | Generate a README from codebase structure (GLINCKER, dmccreary), merge into an existing README (meirm), audit and rewrite by Art of README funnel principles (tommy0103). | Cheap and quick. better-readme applies a "let readers bail fast" funnel. GLINCKER backs up before overwrite. | From their listings: generate from file structure, no per-claim verification, no images path, no render check. Code and licence not reviewed. Not installed. | Not recommended. Awesome-readme already covers their ground and adds verification. Re-check only if the owner wants a second opinion. |
| **standard-readme** (RichardLitt spec) | Fixed section order and titles: Title, Banner, Badges, Short description, Long description, TOC (if over 100 lines), Install, Usage, API, Contributing, License. Optional lint preset. | Clear contract, checkable by linter. Good Install/Usage/Contributing/License discipline. | Designed for open-source libraries. Rigid titles ("Usage", "API") fit a GUI app poorly. Banner/badge rules are web-library conventions. Spec text only partly confirmed (search snippets). | Borrow the section hygiene (short description under 120 chars, Install before Usage, License last). Do not adopt wholesale or lint. |
| **Art of README** (noffle/hackergrrl) | Essay and checklist. Principle: as short as possible but complete; "cognitive funneling" (broad first, specialised last); every badge must earn its place; a clear runnable usage example. | Best statement of why a README is shaped as it is. Matches awesome-readme's "depth goes late and collapsed". | No tooling. Library-oriented examples. | Borrow the funnel and the badge test. |
| **makeareadme.com** | Beginner checklist: name, description, badges, visuals, installation, usage, support, roadmap, contributing, authors, license, project status. Not fetched in this research (search did not return it), described from general knowledge. | Familiar checklist, includes "Support" and "Project status". | Generic, no verification, thin on visuals for native apps. | Borrow "project status" (see gaps: unsigned build) and "support". |
| **matiassingers/awesome-readme** (example list) | Curated list of exemplary READMEs. Not opened in this research. | Good for choosing a visual model. | A list, not a method. | Use for picking 2 to 3 native-app READMEs as visual references. |
| **GitHub docs "About READMEs"** | States what a README should hold (what, why useful, how to start, where to get help, who maintains). Notes GitHub surfaces the README from `.github/`, root or `docs/`, and truncates the rendered view past 500 KiB. Recalled from general knowledge, not fetched here. | Authoritative on rendering behaviour, relative links, anchors, image paths. | Minimal guidance on content quality. | Reference for render rules only. |

## 2. Gaps in the current README

Current file: 85 lines, one remote video, one local PNG (`assets/codex-setup.png`), `assets/usage-dashboard.png` is in the repo but not referenced.

**Stale or wrong against the product** (checked against `PRODUCT.md`, project settings, localisation file):

1. Tagline and "What it does" name only Claude Code and Codex. `PRODUCT.md` lists Devin and, via Herdr, Antigravity. The README never mentions Devin except in the credits line. Owner's brief says four agents.
2. Missing whole sections of the product: Day (calendar, reminders, focus timer, notes), Music, Screens, Rewrite/Dispatch, themes (Velvet, Linen, Neo Mirai and others), Herdr awareness, "Never touch" profiles. Memory notes say these stay.
3. "Click to expand and see session time and usage quota" and the pipeline diagram describe the upstream lazyNotch, not the current panel (Fleet, Day, Music tabs).
4. Contradiction in Support: "no signed release yet" (Install) versus "keeps builds signed and notarized" (Support). The sponsor link is `github.com/sponsors/sk-ruban`, the upstream author, not this fork's owner. Needs an owner decision, not a guess.
5. The hero video (`user-attachments/assets/e417bd40...`) was uploaded for upstream lazyNotch. It probably shows the old creature UI and the old name. Unverifiable from the repo, so treat as stale.
6. "Community Ports" lists ports of lazyNotch, not Notchfly, with no note. The original website credit link and the original update domain (in `docs/CNAME`, `docs/appcast.xml`) are upstream leftovers; Sparkle is removed per `PRODUCT.md`.
7. "Formerly NotchDeck (renamed 2026-12-10)" is a changelog line, not README content. Bundle ID, `lazynotch/` folder and socket name stay `lazyNotch`, so a short "naming" note belongs in Contributing, not in the first screen.
8. "Requirements: MacBook with notch" and "macOS 15.0+" are right (deployment target 15.0). Languages claim (English, Japanese, Simplified and Traditional Chinese, Korean, Vietnamese) is right: `Localizable.xcstrings` has en, ja, ko, vi, zh-Hans, zh-Hant.
9. Codex setup says "three Notchfly hooks" and the pipeline says "shell scripts". Not verified here. Fact-check should open the hook installer.
10. Counts and claims such as "last 30 days" and "auto-muted when terminal is focused" are unverified in this pass.

**Structural gaps**

- No plain statement of who it is for or when not to use it. No "Use it when / not when".
- First-run path is broken: Install is one command with no prerequisites (Xcode, build tools, self-signed "Notchfly Local Dev" identity per `PRODUCT.md`), no "what you will see", no way to confirm it works, no Claude Code step. Claude hooks are said (in CONTRIBUTING) to auto-install on launch; the README says only "on launch" mid-document. Codex approval is the only first-run content, and it comes first because it is the only part with an image.
- "Signals from your own scripts" sits after License, which is the wrong place. It is useful content and reads as an appended note. It also uses a socket path under `Application Support/lazyNotch/`, which should be fact-checked.
- No demo that is current, no screenshots of the panel, themes, Day, Music. The only image is a settings screen for Codex.
- No privacy statement, though the product reads hooks, calendar, clipboard (Rewrite runs `claude -p`), and screenshots. Trust claim is missing for a tool with this reach.
- No project status or roadmap line, no troubleshooting (hooks not firing, Needs Approval).
- Credits are long (11 lines) and sit above License; reference-grade material mixed with first-screen material.
- Headings are fine; no TOC needed at this size.

## 3. Fit for this project: images

- Product is native. awesome-readme stage 2 needs a browser against a loopback server, so it cannot produce images here. Use `--no-images` and replace stage 2 with the project's own harness.
- `scripts/theme-previews.sh [label] [output-dir]` renders theme gallery cards, ink sheets and closed-notch previews offscreen through an XCTest (`ThemePreviewRenderTests`) with neutral sample data. No screen capture, nothing of the owner's screen. Existing output: `docs/research/2026-12-18-themes/previews/` (baseline, integration-1..3). These could be the README's theme visuals if the writer picks the final pack previews and copies chosen PNGs into `docs/images/` (or `assets/`). Open each before use, check no personal data (the harness says neutral sample data).
- `scripts/shots.sh` takes over the screen, backs up defaults and drives the real app against a private capture socket. It needs the owner's explicit OK before anyone runs it. Do not run it in the rewrite swarm. The README can ship without it.
- A demo GIF/video of the real panel needs a screen recording, which is also owner-gated. Keep or remove the upstream hero video only after the owner decides.
- Image fallbacks without capture: (a) offscreen ImageRenderer cards from the existing harness; (b) existing `assets/usage-dashboard.png` and `assets/codex-setup.png` (check contents and personal data first); (c) a Mermaid diagram of the real hook-to-notch path, taken from code.
- Single theme caveat: the app has several themes, so no light/dark `<picture>` fakery; ship what the harness renders.

## 4. Recommendation

**Use awesome-readme as the process, with unslop and technical-writing as prose passes.** One skill for process and verification, two for sentences.

Mode and flags:

1. Run `/awesome-readme ../lazynotch --no-images --offline` as a **full run** (shape is wrong: no first-screen pitch, no quick start with a visible result, missing product sections). Do not use `--update`: the diff against upstream is the whole product. `--no-images` because stage 2 is web-only. `--offline` because the owner has been strict about what leaves the machine; it renders the preview locally and skips URL fetches (needs `npm i puppeteer-core marked@18.2.0 github-markdown-css@5.8.1 mermaid@11.4.1` in a scratch folder, and Chrome).
2. Optionally run `--check --offline` first on the current README to get a ready-made list of wrong statements (items 1 to 10 above are a head start). It edits nothing.
3. Writer follows `references/readme-skeleton.md` trimmed for a small native app (hero, use it when/not when, requirements, install and first-run in three commands or fewer, what you see, how it works with a Mermaid hook path, sections list, privacy, reference collapsed, contributing, credits, license). Sections with nothing true get deleted.
4. Fact-check agent (not the writer) uses `references/fact-check-checklist.md`, especially: hooks and socket path, agent list, which sections are on by default, settings names, the three Codex hooks, the language list, signing and notarization claim.
5. Prose pass with **unslop** (always) then **technical-writing** (commands for steps, condition before instruction, one name per thing, Diátaxis: keep the README as the "get started" how-to plus short explanation, push reference into collapsed blocks or docs). Skip tab indentation rule for shell blocks. Do not use my-writing-style.
6. Stage 6 (branch, commit, PR): the repo is currently on branch `planner` with untracked research files. The lead should decide whether the README commit goes on a branch or the working branch; the skill's rule is a branch, PR, and wait for owner approval. Version bump rule from memory (MARKETING_VERSION on approved merges) probably does not apply to a docs-only change, but that is the lead's call.

Borrow:

- From Art of README: funnel order, every badge must earn its place (use at most 2 to 3 static badges: macOS 15+, GPL-3.0, Swift). No stars or version-count badges.
- From standard-readme: short description under 120 characters, Install before Usage, Contributing and License at the end.
- From makeareadme.com: a "Project status" line (no signed release yet, local build only) and "Support".
- From GitHub docs: relative image paths, explicit anchors, files in repo root.

Do not adopt: standard-readme lint, third-party generators, my-writing-style.

## 5. Risks

- **Claims needing the owner, not the checker:** signed and notarized sentence; sponsor link (points to upstream author); whether to keep the hero video; whether to keep the upstream Windows ports and original website credit; whether to name Antigravity and Devin as supported (PRODUCT.md says Antigravity comes through Herdr, so wording must say so).
- **Claims needing code checks:** hook count and mechanism per agent, socket path and permissions for the signals section, defaults (Music on by default, Rewrite off per the 2026-12-17 decision, "Agent tools" setting name), usage and cost behaviour for each provider, "auto-muted when terminal is focused", Herdr and tmux requirement for Dispatch.
- **Counts that go stale:** no number of themes or mascots or languages beyond the checked six. Say the command that prints the count, or leave out.
- **Images:** theme preview PNGs must be opened and checked for personal data (they are meant to use neutral samples). Do not run `scripts/shots.sh` or any screen recording without the owner's OK. The upstream video is not ours to keep silently.
- **Network and data leaving the machine:** awesome-readme default render sends the full README text to GitHub's Markdown API via `gh` and loads CDN assets, so use `--offline`. Fact-check URL fetches (plain GET of README-linked URLs, badge images) are skipped offline and listed as unchecked. Stage 6 pushes a branch and opens a PR on GitHub, so stop before it unless the owner approves. `npm i` in the scratch folder contacts the npm registry, which is the one unavoidable network step. No skill tested here needs any project data in web queries.
- **Licence and attribution:** README credits must stay accurate (GPL-3.0 upstream, mascot licences). Do not drop or shorten attributions during a trim; move them to `CREDITS` or collapsed `<details>` instead.
- **Scratch discipline:** awesome-readme requires helper packages and previews outside the repo. Keep node_modules out of `../lazynotch`.
- **Skill is large and agent-heavy:** the sub-agent per stage pattern may cost tokens. A single Sonnet writer plus a separate Sonnet fact-checker (the skill's minimum separation) is enough. No Opus or Fable needed except for the adviser's approach decision.
- **Unverified research:** makeareadme.com, GitHub README docs and matiassingers/awesome-readme were not fetched. Third-party skill repos were not opened. Treat those rows as background only.
