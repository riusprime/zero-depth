# v0.12.5 — Progress

Plan: [`PLAN.md`](PLAN.md). The owner's lines: [`FEEDBACK.md`](FEEDBACK.md).

## Where we are
(The lead keeps this block current at every push. Updated 2026-11-23.)
- The owner's v0.12.0 feedback (36 lines, theirs and their friends') is recorded and traced to code. The PLAN is
  written: 16 direct-fix steps and 12 steps waiting on design questions DQ1–DQ11 and G2 mockups.
- Branch `claude/v0125` from `origin/main` `0cf0b2f4`, lead worktree `Desktop/zerodepth/wt-v0125`.
- Next: agents build the direct fixes, at most 3 Opus and 3 Sonnet, one Godot process each. The owner
  answers the design questions.

## Done
| Step | Outcome | SHA |
|---|---|---|
| 0 | FEEDBACK, PLAN, PROGRESS | (this commit) |

## Goldens changed on purpose
- None yet.

## Gates
| Gate | Blocks | Status |
|---|---|---|
| DQ1 Aegis | 17 | answered 2026-11-23 (PLAN 17–28) |
| DQ2 card roles and names (+ G2) | 18 | answered 2026-11-23 (PLAN 17–28) |
| DQ3 the Blade | 19 | answered 2026-11-23 (PLAN 17–28) |
| DQ4 boss-entry heal | 20 | answered 2026-11-23 (PLAN 17–28) |
| DQ5 Wave | 21 | answered 2026-11-23 (PLAN 17–28) |
| G2 minimap icons and size | 22 | mockups to make (owner: "Mockups first") |
| DQ6 room signposts | 23 | answered 2026-11-23 (PLAN 17–28) |
| DQ7 taken stat cards (+ G2) | 24 | answered 2026-11-23 (PLAN 17–28) |
| DQ8 teaching dash and vent | 25 | answered 2026-11-23 (PLAN 17–28) |
| DQ9 heat near the cap | 26 | answered 2026-11-23 (PLAN 17–28) |
| DQ10 the difficulty bar | 27 | answered 2026-11-23 (PLAN 17–28) |
| DQ11 floor time bonus | 28 | declined ("Don’t like this one tho"); nothing built |

## Open
- F12 Blade vs bosses: the owner's notes will follow.
- The eight `NOT MET` bot lines from v0.12.0.

## Blockers
- None.

## History
- 2026-11-23: the owner sent the v0.12.0 feedback. Six read-only traces ran (3 Opus, 3 Sonnet). FEEDBACK, PLAN
  and PROGRESS were written.
- 2026-11-23: the owner answered DQ1–DQ11 (PLAN steps 17–28). Aegis becomes a Bubble; the card roles are renamed
  and tinted (mockups first); the Blade throws a ranged slash; every boss room heals 30 % (blueprint D9 amended);
  Wave gets the pack wave and spray; door runes; the existing bottom-right stat display is made clearer, with the new
  icons and a pause panel; dash and vent get wordless cues; heat above 90 % glows, with a subtle hiss; the danger bar
  gets a skull and tier pulses; the floor time bonus is declined. The minimap and card roles get mockups first.
  Sixteen direct-fix steps are with six agents.
- 2026-11-23: the owner: "Lock boulders I know that mechanic but I was behind one and still took damage" (PLAN 1b,
  passed to the step 1 agent). They asked for every boss fight to be 10–15 % shorter (PLAN 29) and for every boss to
  have a clear rhythm, "not everything happening at the same time" (PLAN 30, after a G1 audit of each boss's clocks).
