# W1: Fleet flock overflow (every agent reachable)

Worktree `.claude/worktrees/gem-w1`, branch `gem/w1`. Read `docs/plans/round4/00-rules.md` first.

## Problem
`FlockStrip` (`lazynotch/lazynotch/Views/GlowPetView.swift`, ~L154–255) shows at most `maxVisible = 5` creatures, then a bare `Text("+N")` that does nothing. Agents past the fifth can't be reached. `flockMembers` (`lazynotch/lazynotch/Views/ExpandedPanelView.swift`, ~L537–571) builds `sessions + herdrOnly + discovered`, so a blocked Herdr or discovered agent always lands last and can hide behind "+N".

## Owned files
- `lazynotch/lazynotch/Views/GlowPetView.swift` (FlockStrip only)
- `lazynotch/lazynotch/Views/ExpandedPanelView.swift` (`flockMembers` ordering only)
- new test file `lazynotch/Tests/FlockOrderTests.swift`

## Changes
1. **Ordering** (in `flockMembers`):
   - After building all three sources, stable-sort so every member whose `mood == .needsYou` comes first.
   - All others keep their existing relative order. Don't sort by working or idle: `isProcessing` flaps and would reshuffle creatures under the pointer.
   - Put the ordering in a small pure `static func ordered(_ members: [FlockMember]) -> [FlockMember]` so it can be tested.
2. **Overflow:**
   - Remove `maxVisible` and the "+N" text.
   - Wrap the creature row in `ViewThatFits(in: .horizontal) { centredRow; ScrollView(.horizontal) { LazyHStack { … } } }`, so the look is unchanged when everything fits and the row scrolls when it doesn't.
   - In the scroll case:
     - `.scrollIndicators(.never)`;
     - `.scrollClipDisabled()`, so the glow, raised needs-you creature and badge aren't clipped;
     - creatures keep their current widths;
     - `LazyHStack`, so off-screen creatures (each a 30fps `TimelineView`) don't animate.
3. **Paging control:**
   - When the row overflows, show small chevron buttons at the strip's two ends: SF Symbols `chevron.left` / `chevron.right` via `.panelIcon`, `TerminalColors.secondaryText`, about 20pt tap targets.
   - They scroll one page with `ScrollViewReader` / `scrollTo` (or `.scrollPosition`) over member ids, because a vertical wheel won't scroll a horizontal strip.
   - Hide a chevron at its end of the row.
   - Accessibility labels: "Show earlier agents" / "Show more agents".
   - Use existing localized patterns; if you add the two labels, add translations per rule 7.
4. Selection, clicking, captions and the time capsule all behave exactly as before.

## Acceptance
- With 3 members the strip looks identical to today (centred, no chevrons).
- With 9 members every creature can be reached with the chevrons or a trackpad swipe, and nothing is clipped.
- A needs-you member is always first.
- `FlockOrderTests`: needs-you first, the rest stable, an empty input, all-needs-you stable.
- The build succeeds, `FlockOrderTests` pass, and the full suite has no new failures.
