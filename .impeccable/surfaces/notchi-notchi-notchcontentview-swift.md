---
version: 1
slug: "notchi-notchi-notchcontentview-swift"
primary_target: "notchi/notchi/NotchContentView.swift"
related_targets: ["notchi/notchi/Views/ExpandedPanelView.swift"]
---

# Surface: NotchDeck notch (closed ears + expanded panel)

Mode: Operate. Native macOS SwiftUI. Audience: the owner, glancing at the notch all day while agents run.
Job: know at a glance which agent needs you; act on it; see the day; rewrite text.
Constraints: 185pt notch, ~45pt ears, 450pt panel; top band must stay pure black to continue the hardware notch.
Chosen: user merged two cards, "Pocket Pet" (roll) + "Firefly Jar" (pick), 2026-12-02, after asking for dark & calm but playful.

## Direction contract

THESIS: Your agents are a small glowing flock of your own creatures living in the notch at night. Refuses the category's grey-card-plus-status-dot list: state is carried by a creature's glow, posture and eyes.

OWN-WORLD: Pure black band into a night field (#0a0d1a, faint radial lift under the notch). Creatures are soft rounded blobs with two eyes. Lime glow #e9f7a1 for alive/working, amber #ffb454 reserved strictly for "needs you", slate #3a4266/#6d7499 for idle, done, and secondary ink. Text ink #e6e8f2. SF Pro Rounded throughout, tabular numerals for times/costs. Glow = offset soft shadow, never a halo ring.

STORY: Glance at the closed notch: the ear creature is asleep, glowing, or amber with "!". Open: the flock strip shows every agent by name; the amber one has risen and its Allow/Deny/Open pane sits right there. Day and Rewrite are optional tabs.

FIRST VIEWPORT: Header (pin, bell | notch | gear, close). Tab pills Fleet / Day / Rewrite with guide words at right ("1 needs you · 2 busy"). The flock strip: one creature per session on a faint baseline, names under each, needs-you creature larger and raised. Below: the existing activity feed / permission prompt for the selected agent.

FORM: merge of grounded candidates #4 (Pocket Pet, assigned) and #1 (Firefly Jar, pick), re-roll round 2; seed:df9f05230788a366.

Signature interaction: creatures breathe slowly while working, nap (closed eyes, dim) when idle, and the needs-you creature floats up and bobs; reduce-motion holds still poses. Clicking a creature selects its session and jumps to its terminal.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
