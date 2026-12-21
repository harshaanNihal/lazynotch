# Token use across the last three UX rounds, and model hierarchy in the swarm

Written 2026-12-13. Data is read from the session transcripts in `~/.claude-personal/projects/-Users-you-workspace-lazynotch/` (every assistant call, de-duplicated by message and request id). Scripts: `docs/audits/token-scripts/` (`tok.py` per session, `sub.py` per subagent, `win.py` orchestrator time windows; run with `python3 -I`).

## How to read the numbers

- **Processed** is every token a model read or wrote: input, cache writes, cache reads and output. Most of it is cache reads, which are cheap.
- **Cost units (cu)** turn that into one comparable figure, in Opus-input-token equivalents:
  - per call: input + 1.25 × cache writes + 0.1 × cache reads + 5 × output;
  - then multiplied by a model weight: Haiku 0.2, Sonnet 0.6, Opus 1, Fable 1. Fable's real price ratio is unknown, so its weight is an assumption.
- Quota on a subscription tracks something close to cu, not the processed total.

## The three rounds

| | R1: polish 12-11 (→ 0.16.0) | R2: polish 0.18.0 | R3: swarm ux-4aab |
|---|---|---|---|
| Shape | Plain subagents: 6 Opus reviewers, then 9 Sonnet builders in waves | Plain subagents: 1 Opus critique, 1 Opus gap audit and 3 Sonnet audits, then 12 Sonnet builders and 1 Opus review | Swarm: 4 reviewers (2 Opus, 2 Fable), Opus lead, Sonnet implementer, Opus verifier |
| Review / critique | 8.75M cu | 6.05M cu | **9.19M cu** (Fable reviewers 5.83M) |
| Build | 6.36M cu | 4.94M cu | 1.52M cu |
| Review of the build | (none separate) | 1.86M cu | 1.77M cu (verifier) |
| Lead / plan | (orchestrator) | (orchestrator) | 1.44M cu |
| Orchestrator (main session) | 6.01M cu (28%) | 3.74M cu (23%) | **2.32M cu (14%)** |
| **Total** | **21.1M cu**, 167M processed | **16.6M cu**, 134M processed | **16.2M cu**, 101M processed |
| Output | about 69 commits, merges included | 78 commits | 27 commits, 26 backlog items + 21 decisions |
| Wall clock | about 5 h | about 1 h 40 build, plus the critique the day before | about 2 h 50 |

## Is the swarm an improvement?

**On cost: no.** It cost about the same as R2, 16.2M cu against 16.6M, and produced fewer commits. Commits are not equal units, though. R3's items were behavioural bugs found in code after two polish rounds had already taken the easy wins.

**On how the work ran: partly yes.**
- **Orchestrator load halved,** from 23–28% to 14%. The main session stays lighter and compacts less often.
- **An independent verifier was built in.** It caught two real bugs that the tests passed: a double click handler on the roll-call dots, and hover sticking when the ears shrank.
- **The decisions file worked.** The owner answered 21 decisions in one message.

**What was wasteful:**
1. **Review was 57% of the spend.** The two Fable reviewers were the most expensive agents in the run, 2.9M cu each.
2. **My budget tracker counted the wrong number.** The completion notice's "tokens" is about the agent's final context size: 107k–267k. The agents actually processed 10–17M tokens each. So the run flagged the Opus reviewers as over budget while the Fable reviewers, which looked cheap, cost the most.
3. **Resuming a big agent rereads its whole context.** The lead's second turn showed 167k and the implementer's fix turn 217k. A fresh worker with a short brief would have been cheaper.
4. **One model graded its own work.** The lead and the verifier were both Opus, which breaks the model-hierarchy rule that a model never grades its own work.

## Model hierarchy, as it is set up

The `model-hierarchy` skill, read-only from the work profile, defines three tiers:

| Tier | Model | Owns |
|---|---|---|
| Orchestrator | Opus (main session) | Plan, briefs, reading every diff, rerunning every gate, the reply |
| Advisor | Fable | Independent review of the plan and of the final diff; never edits |
| Worker | Sonnet (Haiku for mechanical work) | Multi-file edits and their tests |

Its key rules:
- Worker output is a claim, not evidence. Opus reruns the gates.
- Fix rounds go to a fresh worker, not a resumed one.
- Fable gets the sources, never Opus's conclusions.

The project memory adds two rules: route by 5-hour quota, and use agy/Gemini for self-contained units.

## Proposal: a tiered swarm

Add tiers to the `agent-swarm` skill. That skill is in the personal profile, `~/.claude-personal/skills/agent-swarm`. Leave `model-hierarchy` untouched, because it belongs to the work profile.

1. **A `tier` field on every agent** (orchestrator, advisor or worker), with a launch check: the verifier's model must differ from the lead's and the implementer's.
2. **Default models by role:**
   - Reviewers: Sonnet with the impeccable rubric, plus at most one Fable for the cross-surface critique.
   - Lead: Opus.
   - Implementers: Sonnet, in parallel worktrees by area; Haiku for strings, docs and wiring.
   - Verifier: Fable.
   - Harness: Opus, which reruns the tests itself before reporting.
3. **Budgets in cu, read from the transcripts** (the script above), not from the notice's context number. Alerts at 80% and 100% use cu.
4. **Fix rounds spawn a fresh worker with the combined scope** instead of resuming.
5. **Quota gate before launch:** check the 5-hour headroom. Units that suit agy/Gemini go through the neural-swarm CLI backend, the only route that can mix providers.

**Estimated effect on R3:** Sonnet reviewers would cut review from about 9.2M to 4–5M cu, bringing the total to about 11–12M cu, roughly 30% less. Verification stays independent at a similar cost. This is an estimate, not a measurement.

## Already in use

The round now running applies this shape:
- Opus planned and split D1–D21.
- Three Sonnet builders work in parallel in separate worktrees: closed notch, panel, and pages/settings.
- Next: Opus merges and reruns the tests, then Fable reviews the combined diff.

## Done (2026-12-14)

The proposal is now a third skill, `tiered-swarm`, at `~/.claude-personal/skills/tiered-swarm/`. It contains `SKILL.md` and `scripts/swarm_cost.py`.

`agent-swarm` changed in two places:
- its description routes review-build-verify swarms on code to `tiered-swarm`;
- its budget row warns that the completion notice's number is context size, not spend.

`model-hierarchy` is untouched, because it belongs to the work profile.
