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
| 0 | FEEDBACK, PLAN, PROGRESS | dc5a4266 |
| 1, 1b, 1c | The Siege Engine fights one beat at a time (Cart first in phase 2); cover is checked across the hero's body; boulders stay through a blast; the cart has an arrow, glow and fuse loop | 7548e2c5, 316945db (merge af3e8995) |
| 2 | The Big Lance crosses obstacles and ends at its room's walls (native mode 2) | 68698e79 |
| 3 | The Glaive bounces off walls once; Ricochet adds two | 08a011a7 |
| 4 | The Blade's spin is a true circle | 0cd25b82 |
| 5 | Needle shots read on every floor; the Dim Needle's glowing underside fixed (role_glow skips cast greys) | 3493f04f |
| 6 | Blizzard and Venom calmer (`PackFx.set_glow`) | 543e234e |
| 7 | The shop heal glows green | aaeedf5e |
| 8 | A red edge flash on every hit; the hero blinks through i-frames | bd43d305 |
| 9 | Fault Line removed | b41ea0e8 |
| 10 | "New: enemy" once per profile | 406475ac |
| 11 | A last hidden Rock Lurker walks out after 7 s | b57ba0d3 |
| 12 | The Gatekeeper in an open room, spikes within 6 m | c4d6c092 |
| 13 | Only the tent stall (cause: no stall spot cleared the item spots, 1 floor in 60) | c89bb836 |
| 14 | Floor 1 gentler | 0418a90b |
| 15, 15b | Proximity loops (placeholder sounds), quiet on pause | bacc9707, 5d3d0fd2 |
| 16 | The corner minimap without frame or wash | 4291731e |
| 26 | Heat above 90 %: glow and hiss | 93597f59 |
| 27 | The danger bar's skull and tier pulse | 61e244f5 |
| 24 | The bottom-right item row wears the new icons; taken stat cards get a HUD row and a pause panel | 56513a13 |
| 25, 25b | Wordless vent and dash cues (3 times per profile); a restart from pause no longer floods errors; `FloorHud` builds the floor HUD | 2ef4bc09, b2a40567 |
| 20 | Every boss room heals 30 % when its door seals | c6af5ac5 |
| 23, 23b | Door runes; the floor's devices in `floor_devices.gd`; runes stay dim on resume | 474e6fc6, 7b098637 |
| 17 | Aegis is a bubble (1.5 s, absorbs 30–70, 10 s cooldown, a 20-dmg pulse); the hold guard and Bulwark retired | faa4c280, f9be6c38 |
| 19 | The Blade's finisher throws a 6 m slash wave along the facing | a8142637 |
| 21 | Wave wears the pack's magic wave along its crest, with spray at its foot and sparks at its ends | fa4a1d95 |

## Goldens changed on purpose
- Native fixtures (step 19, the horde fixture is a Blade run): `native_horde_hash` 6dcfd08c → 04c7e283, kernel shots 71c72598 → c8725946, `shots_modes` 8f2bc5ce → 89effe8b. The gcc build checks them on GitHub only. Sim state hashes of the Siege fight (step 1) changed. No other golden moved.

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
- 2026-11-23: steps 1–16, 26 and 27 were merged on `claude/v0125` at `af3e8995`. The merges had two conflicts:
  `locale/*.translation` (taken from one side, to be rebuilt from `strings.csv` at the next import) and
  `audio_director.gd` (both loops kept). The Siege bot rule, "ignoring costs ≥30 % more HP", is now `NOT MET`:
  - Gun: 140 when the bot ignores the mechanic, 230 when it plays it.
  - Blade: 116 ignoring, 120 playing.

  The playing bot breaks the cart near the Engine, and the Doom Shell missed the ignoring bot in 4 of 6 fights.
  Nothing was retuned; it is reported in `evidence/SIEGE_BEATS.md`, and the step-30 audit looks at it. Seams have
  not been run on the merge yet. At work:
  - step 17 + 19 (Aegis Bubble, Blade slash);
  - steps 20 + 23 (boss heal, door runes);
  - step 24 (stat cards);
  - step 25 (dash and vent cues);
  - the G2 mockups (steps 18, 22);
  - the step-30 G1 audit.
- 2026-11-24: merged steps 17, 19, 20, 23, 23b, 24, 25, 25b and the two G2 mockup sets. Rebuilt the credits list for the
  new placeholder sounds (`5c23ba1e`). Step 29 (boss HP −12 %) is built on `v0125-short` (`80f9782c`, `ae58f501`) and
  held there until step 30. In shorter fights the Warlord's duel and the Siege Engine's Lock can be missed; R26 of the
  rhythm audit fixes that. The fight lengths are in `evidence/BOSS_LENGTH.md`: five bosses are outside 10–15 %, and
  none was retuned. Blade survival, before → after the slash: boss HP lost F4 1389 → 1141, F5 1351 → 1057. Waiting
  on the owner:
  - the card-role variant;
  - Fire vs Boost colour;
  - the minimap variant and its edge fade;
  - the R1–R31 rhythm rows.
