# v0.12.5 — Progress

Plan: [`PLAN.md`](PLAN.md). The owner's lines: [`FEEDBACK.md`](FEEDBACK.md).

## Where we are
(The lead keeps this block current at every push. Updated 2026-12-16.)
- [PR #14](https://github.com/riusprime/zero-depth/pull/14) brings the playable build into v0.12.5.
  The performance and presentation work originally tracked under [v0.12.6](../v0.12.6/PROGRESS.md)
  ships here, including floor transitions, boss rooms, music and attack audio through `8a84a387`.
- [The first test cleanup](PERFORMANCE_REVIEW.md) is included. The CI audit below supersedes its
  recommendation on shards and seeds. See the PR for the latest Linux results.
- The second playtest sheet and release text for steps 31 to 47 remain separate follow-ups.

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
| 21b | Wave as wide as its 3 m hit band again: the full crest sheet, the pack wave as foam edge to edge | 0b33e6b6 |
| 19b, 19c | The slash wave and the ghost slashes are drawn (their triangles were wound the wrong way) | 4292561a, 0a83bcc4 |
| 22 | Minimap C: 380 px, the silhouette icons, a 40 % fade in fights, a soft edge; the door runes share the icons | ec08e54b |
| 18 | Card roles B: a corner gem and a coloured role word; "Modifier" gone; Boost in rose | 9b0135f7 |
| 29, 29b | Every boss 12 % less HP (final bodies: pace 105.6/52.8/158.4 s); the pace tests follow | 80f9782c, ae58f501 |
| 30a, 30b | The shared beat scheduler (`BossBeats`); Siege and Tide on it unchanged; R25–R28, R30, R31; Gatekeeper, Warlord, Brood Mother rhythms | 2d7f36aa, 3a38b453 |
| 30c | Clockwork Judge, Twin Wardens and Foundry rhythms | 6ced8a3d |
| 30d | Hive Lens's Lattice as a beat; The Fallen's windows never meet a mechanic (hit-stop cause) | 766fbd46 |
| 30e | Gatekeeper and Brood Mother bots; the rhythm e2e | 9fe2cb6c |
| 30f | Every boss's rhythm tested together; Prism and pace tests after step 29 | 530ab261 |
| 30g | Brood Mother: Brood second in every order, no swarm cap, Leap Chain and Burrow 36 (was 50); Twin Wardens: the waits between them removed, big beats still apart | 72605b8f |
| 40 | The boss door's impact plays 6 dB louder (the timed door unchanged; no existing swell sound fits, none added) | e7a7741e |
| 41 | At 90 %+ heat the hero model blinks warm orange (0.25 s every 1.2 s) instead of a steady glow; the hiss stays; the portal's coloured screen tint 18 % softer | e7a7741e |
| 41b | The heat teach cue's ring around the hero is gone (the glint to the Vent plate stays; the hero's blink is the heat cue in the world) | 4c7a24a9 |
| 31 | Effects never hide what they hit: burning and frozen enemies take a light, capped tint (burn 0.15 + 0.03 a stack up to 0.3, was 0.4 + 0.15 a stack uncapped; frozen 0.35, was 1.1); the burn's flames and light stop growing past 3 stacks (flame scale at most 1.1, was 1.8); the hero's shots trail half as far (pulse 0.3 m, was 0.55; the pack shot's own trail cut to half), the Wisps' orbit trail 2 ghosts (was 4), the Siege Engine's cannon embers half their flame lifetime. Shots: `build/shots/s31/` | 1632e7e8 |
| 36 | The bottom-right HUD is one column from the bottom up: stat cards, buffs, combos, items, ability squares, spell squares, each above the one under it by its real height; the ability squares draw the new card icons | 8605e308 |
| R | Version 0.12.5, patch notes en and es, What's New, ROADMAP row, PLAYTEST.md | 0a879bb3 |
| 35 | Every boss arrow sits on one inner ring round the screen's centre (32 % of half-size), 1.6x larger and pulsing | 6a005e65 |
| 43 | Siege Engine: a boulder covers from the phase-2 Shockwave (the punish) too, and the boulder that saved the hero shatters | 671b17a1 |
| 39 | The top-left threat window is gone: a red "Threat N" and one small icon per curse on one line (`ThreatLine`); the big map (Select) has no backdrop or panel, like the corner map, only larger; the pause menu keeps its threat list | 9698f071 |
| 39b | The big map has no icon legend: no rows, no title, no room count, no strip kept beside it; the floor is centred and sized by the screen share alone (owner P25) | 7aa103d0 |
| 42 | Siege cart: starts slowly (2 s at 35 %, then a ramp); breaking it costs the Engine 30 % of its max HP and never hurts the hero; one that arrives enrages it 10 s (30 % faster wind-ups and cooldowns, light attacks with no gap, its movement and the beats unchanged; the pack's fire on it) | 344afc15 |
| 44 | The Wardrobe is a character select: the hero stands large beside the list wearing the focused robe, slowly turning; Left / Right only preview, Enter (pad A, a click on the middle) equips an owned robe; a robe not owned previews with a padlock under it (it flashes on a try) and can't be equipped; the two epic robes not owned show as black silhouettes named "???". Shots: `build/shots/v0125_wardrobe_preview/` | c7bc50f0 |
| 32 | Every boss room is empty (Brood Mother, Foundry, Hive Lens, Siege Engine lose their template pieces); validation rejects any other arena; the kept mechanic pieces are named in `BossSchemas.ARENA_MECHANIC_PIECES` (Q4a: both stay) | 2d86fab4 |
| 33 (D) | The Tidecaller's High Tide cast is 4 s (was 2.5 s) to reach the dry circle; its signal comes in 33b | 6677205c |
| 46 | Options stage their changes and apply together on an Apply button; leaving with changes waiting asks keep or discard; FSR 2 no longer runs with TAA or MSAA; the display and graphics settings apply in one pass | 8cdbccf9 |
| 34 | Clockwork Judge's Bell (the throw back to the pale copy; Q7 (a)): the landing is fixed when the 2 s cast begins (where the copy will stand at the toll, as before) and shown the whole cast: a ring round the hero closes to the toll, a pale marker with the pack's rim (`cj_land`, rim_area_vfx_03) lies on the landing. A spot a live shot will cross in the 0.5 s after the toll is passed over for the nearest free one; shots fired during the cast that would cross it go at the toll. Cast length unchanged | 213fe622 |
| 42b | Owner D71: a cart that reaches the Siege Engine only enrages him; the Doom Shell that fired 1 s after an arrival is gone (sim, data fields `doom_delay_seconds` / `doom_permille`, its cast and blast on the Engine, its cover read); the armour strip stays | 89a55035 |
| 44 | The Wardrobe is a character select: the hero stands large beside the list wearing the focused robe, slowly turning; Left / Right only preview, Enter (pad A, a click on the middle) equips an owned robe; a robe not owned previews with a padlock under it (it flashes on a try) and can't be equipped; the two epic robes not owned show as black silhouettes named "???". Shots: `build/shots/v0125_wardrobe_preview/` | (this commit) |
| 33b | A light pillar (the pack's `pillar_area_vfx_01`, held at full strength) rises from the Tidecaller's dry circle through every High Tide cast (gold) and from each safe Foundry slab through Overpressure's cast (cool blue), seen from anywhere on screen; it fades in with the sim's cast progress and is gone when the water lands / the floor burns; the arrow stays; reduced motion stills it. Shots: `build/shots/v0.12.5/safe_spot_pillar/` | a720c0e1 |
| 37 | Element pairs wear the picked look (Q10 C2, `PairMedallion`): the two elements' new card icons side by side in one ring split in their colours, on the HUD's pair badge, the ticker line when a pair turns on, and in the corner gem's place on a pick card that would make a pair (its own element left); the "Pair: X" line stays. Named item combos keep their icons. Shots: `build/shots/0.12.5/pair_cards/` | 05a1bdbf |
| 38b | Owner D72: Void hits twice as big, half as often (damage ×2 → ×4, one aura tick every 0.4 s instead of 0.2 s); Wave reaches twice as far (10.8 m, as far as an orb) and hits a little harder (×6 → ×7.5). At 3 power cards Void goes from 1.72 to 2.12 (top of S) and Wave from ~0.92 (C) to 1.38 (A), behind Void in every column. Wave clears the small loop-1 pack faster than Void at 0 and 6 cards (owner D72b): [ATTACK_FORMS_DPS](evidence/ATTACK_FORMS_DPS.md) §Step 38b | afd4db75 |
| 45 | Start-up and boss entry (P22, P23, Q45a): a title splash (the menu logo on the cover's ink, no Godot logo) while main.tscn loads on a thread, so the window answers through the 8 s of script compiling (was 8 s not answering); the worker pool capped at 4 threads (cold start-up CPU peak 74–90 % → 26–27 % of 16 threads; the cold menu warm-up now settles 14–15 s after the menu instead of 8–9 s); effect scenes read two at a time; the floor's boss drawn behind the loading cover (its first frame cold 139 → 34 ms). Evidence `evidence/STARTUP_FREEZE.md`; the friend's PC `OWNER ONLY` | 83fb0fd8 |
| 45b | Load screen (P26): the title stays up, with a thin wordless bar, while Main loads under it and the warm-up runs (the effect pack paced by frame time, 2 scene reads at once on 2 low-priority threads, the run's model files on one worker), then fades into a menu smooth from its first frame (worst frame of its first 5 s 9–16 ms, was 333–351 ms cold). CPU level at 14–21 % a second over the load (peak 27–29 %, the 4-thread cap kept). The menu comes at 21 s cold (was 10 s, settled at 24 s) and 18 s warm (was 9.2 s): warm NOT MET, D45b. Evidence `evidence/STARTUP_FREEZE.md` §Step 45b, `startup_cpu_45b.png` | 28f7b5a9 |
| 45c | Hold only on a first launch (D45b, P26): a marker of the build and GPU in `user://` (written after a complete warm-up; an update or a new export is cold again). Cold: 45b's hold, the menu at 21.1-21.7 s, smooth (worst 10 ms). Warm: the title lifts once the menu is ready, at 9.2-9.3 s (was 18 s), the rest loading behind it until ~18 s, CPU level (peak 21-22 %); a run started meanwhile waits behind its cover for the model job. Warm menu smoothness NOT MET: worst frame of its first 5 s 49-111 ms, 3-7 frames over 33 ms (the effect warm-up's spawns; without them 22 ms), D45c. Evidence `evidence/STARTUP_FREEZE.md` §Step 45c | 95babc55 |
| 45d | Warm launches draw the effects under the first floor's cover (D45c): behind a warm menu the effect scenes are only read; the first floor's load draws all 242 under its cover, paced (1-2 a quick frame, none after a slow one), before it lifts. Cold unchanged. Exported, 3 warm launches: menu worst frame of its first 5 s 25-30 ms, none over 33 ms (target MET; before 72-151 ms, 4-9 frames); menu at 11.4-11.5 s; first floor's load 10.55-11.39 s (before 9.78-11.50 s, not measurably longer). A 3.0-3.2 s frame under that cover is there before and after (not this step's). Evidence `evidence/STARTUP_FREEZE.md` §Step 45d | c4534be6 |
| 47 | The Laser (owner P27): its hit is 0.18 m each side of the line (was 0.15, +20 %), and the drawn lance's glow reaches exactly that, so an enemy the lance touches is hit. Its cooldown shows, wordless: the HUD's attack square wears the Laser's card icon and fills over the 3 s (the cooling wedge and arc, then the ready flash), and the hero's hand sparks (the pack's muzzle flash) the moment it is ready when SHOOT is not held. Laser at 3 cards: L1 packs 19 → 20/20, L2 1 → 2/20, boss DPS unchanged, still C ([ATTACK_FORMS_DPS](evidence/ATTACK_FORMS_DPS.md) §Step 47). Shot: `build/shots/v0125_laser_cooldown/cooldown.png` | dcb4d8f0 |
| 45e | A first launch's title lifts when a warm-up job has already freed itself (in a debug build it could stay up for ever) | 38d3de9f |

## Goldens changed on purpose
- Step 32: `native_horde_hash` 04c7e283 → 23238586. The horde scene's floor has the Foundry's boss room, which lost its
  bunker pieces, so the floor's walls differ; no kernel hash moved. Step 33 moves the Tidecaller's fight state (a
  longer High Tide cast); no recorded golden holds it.
- Step 34: the sim state hash of a Clockwork Judge fight while a Bell toll is awaited (`BossFightStore.hash_into` adds the fixed landing then), and any Judge fight in which a shot is passed over or cleared. No golden file covers a Judge fight; none moved.
- Native fixtures (step 19, the horde fixture is a Blade run): `native_horde_hash` 6dcfd08c → 04c7e283, kernel shots 71c72598 → c8725946, `shots_modes` 8f2bc5ce → 89effe8b. The gcc build checks them on GitHub only. Sim state hashes of the Siege fight (step 1) changed. No other golden moved. Step 42: every Siege fight's state hash after a cart moves on purpose (the cart's slow start and arrival tick, the break's 30 % on the Engine, the rage fields `sg_rage_from`/`sg_rage_until` in the siege hash); no stored golden file holds them (the bots' and tests' hashes are compared run against run). Step 42b: every Siege fight's state hash after a cart arrives moves on purpose (no Doom Shell fires; `sg_doom_at` leaves the siege hash fields); no stored golden file holds them.
- Step 38b: Void and Wave hit harder (data only). Every sim state hash of a fight with a Void or a Wave moves on purpose. No stored golden holds one: `tests/golden` (native fixtures included) passed unchanged.
- Step 47: the Laser's `radius_m` 0.15 → 0.18 (data). Every sim state hash of a run or fight with the Laser moves on purpose (its lances hit enemies 0.15–0.18 m off the line). No stored golden holds one: `tests/golden` (native fixtures included) passed unchanged, 5/5.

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
- 2026-11-24: **Seams on `1d917247`** (lead worktree, owner's PC; it holds steps 1–27 but not 18, 19b, 19c, 21b, 22,
  29 or 30): **756 of 762, 1,432 s, exit 1.** The failures:
  - three tests still expecting the removed cards and the old floor-1 cap: the dev-panel retired-card record,
    `test_dev_tuning`, and `test_modifier_smoke`;
  - `test_e2e_pad_menus` ("standing still, you die");
  - `test_e2e_bosses_2` (the Warlord's cage is not drawn);
  - `test_final_pace` without an assert line.

  An agent is fixing them on `v0125-fix`. Then merged steps 18, 19b, 19c, 21b and 22 (`a5a68038`); the
  `.translation` files were rebuilt from the merged csv. The first seams run stopped at format (four files) and a
  long comment line, fixed in `18573196`. `seams.sh` calls `godot` by name; on this PC a wrapper in the
  session's scratchpad puts it on PATH.
- 2026-11-24: merged steps 29 and 30a–b (`5c94fbd9`). Over 200 seeds the beats test found 0 overlaps. The Warlord's
  duel and the Siege's Lock are now seen in the shorter fights. Siege Shockwaves rose from 75 to 100. Plays vs
  ignores:
  - Siege: Gun `NOT MET` (225 vs 225), Blade met.
  - Tide: Gun met, Blade `NOT MET`.
  - Warlord: Gun `NOT MET`, Blade met.

  Nothing was retuned. Part one's defaults are OQB1–OQB7. Steps 30c (Judge, Wardens, Foundry) and 30d (Lens,
  Crown, Fallen) are with two agents. Not done from part one: new Gatekeeper and Brood Mother bots, and the e2e of
  the beat order.
- 2026-11-24: merged 30c, 30d, 30e, 30f and the release step (`b3ce679b`). The owner answered every away question;
  OQB4, OQE1 and OQC3 became step 30g, which is being built. The owner: "Wait until it's done" before their folder
  moves to this branch. Still to do: 30g, seams on the whole branch, the shot tour, the push, the PR's full suite,
  `MIN_TEST_COUNT` from it, and the Windows export.
- 2026-11-24: **Seams on `daa8953a`** (the whole branch, lead worktree, owner's PC): **757 of 762, 1,436 s, exit 1.**
  The four failures:
  - `test_world_snapshot`: `BossBeatTable` was missing from the snapshot's loadout classes. A real bug, now fixed.
  - `test_boss_pace`: the expected count of big attacks went 17 → 14, since the Brood's three attacks are medium
    on purpose (OQG1).
  - `test_e2e_codex`: the role word now precedes the tier.
  - `test_training_room`: the known headless "Parameter t is null" flake.

  The fix (this commit's parent) re-ran those four files: **32 of 32, exit 0**, and the flake did not repeat.
- 2026-11-24: the owner's folder is on `claude/v0125` at `cf1aebda`. The native library is built and the project
  imported (`ensure.sh` exit 0); their `docs/audio/README.md` change is untouched. The lead now works on
  `lead-v0125` in `wt-v0125` and fast-forwards `claude/v0125`. Push and PR: the owner said "After my playtest".
  Next: the owner's playtest (`PLAYTEST.md`), then the push, the PR's full suite, `MIN_TEST_COUNT`, the shot tour
  and the Windows export.
- 2026-11-24: the owner's first playtest, one run of about an hour. Frames held, apart from a moment or two. Their
  21 lines are in `PLAYTEST1_FEEDBACK.md` as steps 31–43, with 7 questions. A new session builds them. The push
  and the PR wait until these steps are done.
- 2026-11-24: step 35 (agent `s35`, branch `v0125-s35`): all boss hint arrows (`ObjectiveHints`, the one shared view: Judge orbs, Tidecaller spot, Siege cart and boulders, Twins' ward, Forge slab, Gatekeeper pillar, Lantern) now sit on an inner ellipse (`RING_FRAC` 0.32 of half-width and half-height) instead of the screen edge, are 1.6x larger and pulse in size and opacity. Unit test of the placement passes; the Judge e2e passes. `test_e2e_boss_hints.gd` did not finish in 20 min on a busy machine (not run to a result).
- 2026-11-24: step 43. The phase-2 ground slam was the Engine's punish Shockwave (the hero far away for 4 s), which kept
  its old ring and ignored boulders (cover held only from phase 3). Cover now holds against every Shockwave.
- 2026-11-24: steps 40 and 41 (the boss door's impact +6 dB; the heat blink; the portal tint at 0.82). Presentation
  only. The unit tests for the touched files and the heat, portal, purple-portal, timed-door and door-rune e2e ran;
  see the report. Shot: `build/shots/v0.12.5/heat_blink/a_blink.png`.
- 2026-11-24: step 31 (P1–P3), presentation only: the status tint, burn flames and light capped; the Gun's, the
  Wisps' and the Siege cannon embers' trails about halved (pack parameters only). Before/after shots of a crowded
  fight and the Turret Cross by `scripts/shots/status_fx_fight.gd`. The owner judges them in the next playtest.
- 2026-11-24: step 36 (P9, P15): CornerStack stacks the bottom-right rows by their real heights; the ability squares use the new card icon set (the Gun's Scatter Blast shows icon_unknown until drawn).
- 2026-11-24: step 39 (owner P12, P13; Q12a: small icons). The HUD's threat window is a `ThreatLine`: "Threat N" in red,
  then one card icon per curse held (all seven curses have one). The big map's backdrop and panel are gone; its
  legend text gets a dark outline to read over the game. Presentation only.
- 2026-11-24: step 39b (agent `s39b`, owner P25). `MinimapView.LEGEND`, `_draw_legend`, `MinimapStyle.LEGEND_WIDTH` and all `MAP_*` strings (legend rows, title, room count) are gone; the full map is centred and fits `FULL_SHARE` of the screen. Presentation only; no golden moves.
- 2026-11-24: step 42 (agent `s42`, branch `v0125-s42`). The cart starts slowly and ramps up (it now arrives in 11.5 s,
  was 10 s); its break costs the Engine 30 % (`Damage.share`, the phase gate cuts it) and never the hero; an arrival
  enrages it 10 s (`BossSiegeRage`). Kept, for the owner (OWNER_TODO D71): the Doom Shell after an arrival and the
  armour strip near the Engine. PD-05 clarified in LOCKED_DECISIONS. Bots: [SIEGE_CART](evidence/SIEGE_CART.md).
- 2026-11-24: step 44 (P21, agent `s44`): `Wardrobe.showcase` (application, unit-tested) decides each robe's preview, equip and silhouette; `RobePreview` (a SubViewport with a real PlayerAvatar) draws it in `WardrobePanel`. The Divine Hollow Crown is not `hidden` in its data, so the "???" and the silhouette key off `epic` and not owned, in the Wardrobe only; the Progression Station still lists the Crown by name (unchanged). The old "· locked" word on the robe row is gone (dimmed row + padlock); the shop note stays. Equipping now needs a confirm, so the Wardrobe, Rune Fragments and Runic stone e2e press Enter after moving.
- 2026-11-24: steps 32 and 33 (direct part). Every boss room is empty; the kept mechanic pieces (Siege boulders,
  Gatekeeper spikes, and also the Judge's gears and the Nemesis's pillars) are listed in
  `BossSchemas.ARENA_MECHANIC_PIECES` until the owner answers Q4a. The High Tide's cast is 4 s; its signal waits on Q6.
  The bot targets already NOT MET before (Tide, Brood, Foundry, Lens, Siege) are still NOT MET, none newly.
- 2026-11-24: step 46 (agent `s46`, branch `v0125-s46`): Options. Every option changed one at a time (menu only, and in a live run, windowed off screen, this PC): no crash. Changed in bursts, a whole group at once on every frame, in a live run: the graphics group (upscaler, render scale, anti-aliasing, texture filtering, shadows) stalled the process (the unbatched probe never finished its 150 bursts in 200 s; the same group applied in one pass finished 151 bursts at about 60 ms each). The engine also warned "FSR 2 ... is not compatible with TAA" on every flip into FSR 2 with TAA on. Cause: each change applied straight away, so a quick run of changes rebuilt the 3D render buffers (scale, mode, TAA/MSAA, shadow atlases) once per change in between states. Fix: the menu stages changes and `GameSettings.apply_many` applies them together once on Apply (the window mode first, then the size and the 3D view once); FSR 2 takes TAA and MSAA as off and the mode is set in the order that avoids the warning. The export's own crash was not seen here; the owner's PC should confirm.
- 2026-11-24: step 34 (P7, Q7 (a)): the Judge's Bell (its throw back to the pale copy, the owner's "echo that
  teleports you") fixes its landing when the cast begins and shows it (a ring closing on the hero, a marker on the
  landing); no live shot crosses it in the 0.5 s after the toll. 200 seeds: 300 tolls, 47 landings moved off the
  copy's spot for a shot, 6 shots cleared at the toll, 0 crossed. The landing test, the Judge's time, echo, bot and
  beat tests, the time views, arch and pack-fx tests and the new Bell e2e plus the Judge e2e ran green. Shot:
  `build/shots/v0.12.5/judge_time/b_phase_2.png`.
- 2026-11-24: step 42b (agent `s42b`, branch `v0125-s42b`), owner D71. The Doom Shell an arriving cart fired is
  removed: an arriving cart only starts the rage. The armour strip stays. Bots: [SIEGE_CART](evidence/SIEGE_CART.md).
- 2026-11-24: step 33b (P6, owner Q6 = B, agent `s33b`): `SafeSpotPillars` (presentation) holds its own instances of the pack scene at its RESET pose (through PackFx its "main" starts at alpha 0 and a held loop would flicker), owned materials, faded by the cast's per mille, so a longer wind-up (step 33) fades in longer. TideDanceViews and ForgeSlagViews each own one. Siege boulders and the Twins' ward line are not single spots and get none.
- 2026-11-24: step 38, measured only (agent `s38`): `scripts/sims/attack_forms_dps.gd` measures every Gun form and the Blade, at 0/3/6 Damage cards, on loops 1 and 2, with 20 seeds, against an ideal dummy, the Gatekeeper and a mixed pack. At 3 cards: S Seekers, Glaive, Void; A Wisps, Rune; B Lance, Orbs; C Wave, Laser. Void is already S (its hits read small); Wave is C (5.4 m range). Proposals W1/W2/V1/P1 are dry-run and wait for the owner (OWNER_TODO D72). Nothing in data/ changed: [ATTACK_FORMS_DPS](evidence/ATTACK_FORMS_DPS.md).
- 2026-11-24: step 37 (agent `s37`, branch `v0125-s37`), P10 / Q10 C2. `PairMedallion` replaces `ComboIconView` on the pair
  badge and the pair's ticker line; `RoleMark` draws it in the gem's place when the face has `pair_ids`
  (`PickPanel.pair_face`). `ComboIconView` stays: the named item combos' badges and ticker lines still use it. Tests:
  `test_pair_medallion.gd` (new), the HUD/card presentation files (298/300: `test_boss_challenge_views` and
  `test_rarity_views` fail on a boss bar fill and the rarity line's role word, files this step does not touch), the
  element-pairs e2e (1/1).
- 2026-11-24: step 38b (agent `s38b`), owner D72. Void gets V1 (damage 4000, tick 0.4 s). Wave gets 1.8 s of flight and damage 7500, the highest of 6500/7000/7500 that stays behind Void with V1 in every column at 3 cards (8000 passes it on the loop-1 pack). Full 0/3/6 table rerun: only the Void and Wave rows moved. Open for the owner: Wave is ahead of Void on the loop-1 pack at 0 and 6 cards (the reach causes it), and the Void Ring doubles (D72b). Pins updated in test_void, test_void_mods, test_wave, test_wave_mods.
- 2026-11-24 (lead): steps 31–44, 46 and their follow-ups merged; four presentation tests that earlier steps of this
  version left behind fixed (`c05b3ea3`, `4cd49c7d`: the boss bar's max HP, the role word, the Prism crack's half, the
  burn light's cap). The whole `tests/unit/presentation` folder before those fixes: 2,048/2,050. Seams on `815120d4`
  (`ZD_NATIVE_PREBUILT=1`: no native source changed since the library's build): 764 passing, 1 pending NOT MET (the
  final pace, carried from step 29), exit 0, 1,636 s, i7-10700K.
- 2026-11-24 (s45): step 45 measured on the owner's go (quiet machine, i7-10700K): the owner's export, re-exported
  packs on its own `game.exe` and release library (no templates or scons here; the library predates `68698e79`), and
  the editor binary. Causes: 8 s of script compiling on the main thread before the first frame (window not
  answering, Godot logo), every core taken by shader/pipeline compiles at the menu on a cold cache, effect scenes
  requested all at once, boss pipelines compiled on the room's entry. Not fixed: the 8 s itself (one core, behind the
  title now). Tests: the touched presentation/sim files, the boot, menu, quick-start, after-boss and loading-cover
  e2e, `tests/arch`: all pass, exit 0.
- 2026-11-24 (lead): step 45 merged (`83fb0fd8`); seams on `cd5dcfcb`: 764 passing, 1 pending NOT MET (the final pace, carried), exit 0, 1,722 s, i7-10700K. The owner kept the 4-thread cap and asked for a paced load screen (P26, step 45b).

- 2026-11-24 (s45b): step 45b on `v0125-s45b`: BootSplash holds the title over Main until the `boot_warm` jobs are done (PackFxSessionWarm paced by frame time; BootWarm reads the first floor's common models), `low_priority_thread_ratio=0.5`. Measured exported, 3 cold + 2 warm before/after (STARTUP_FREEZE §Step 45b): smooth menu, level CPU, but the menu later (warm 9.2 → 18 s, NOT MET, D45b). Two model tasks beside 3 reads hung the game at the title (dropped). Tests: boot splash, main menu, quick start, loading cover e2e, the session warm unit, `tests/arch`: all pass, exit 0.
- 2026-11-24 (s45c): step 45c on `v0125-s45c`: BootSplash tells cold from warm by `user://boot_warm.cfg` (version, engine hash, exe and pck times, GPU and driver) and the shader cache; warm lifts after 20 settled frames and waits hidden (TAIL) for its jobs; the model task moved to ViewWarmup and the cover loads, the hub and the Playground wait for it. Measured exported, 2 cold + 3 warm (STARTUP_FREEZE §Step 45c): warm menu 9.2-9.3 s, cold 21.1-21.7 s; warm first-5-s frames NOT MET (49-111 ms), cause the effect spawns (3 trial launches), not retuned, D45c. Tests: boot splash e2e 4/4 (cold hold + marker, warm early lift + a run started during the warm-up), main menu, quick start, loading cover e2e, session warm unit: 16/16, `tests/arch` 8/8, exit 0. Lint clean.
- 2026-11-24 (s47): step 47 (P27). The Laser's hit test is GDScript (`LaserMods.ray`, `Collide.sweep_vs_circle` with
  `spec.radius_m`), so the wider hit is a data change; no native code touched. Tests: `test_laser`, `test_laser_mods`,
  `test_lance`, `test_laser_view`, `test_ability_squares`, the new `test_laser_cooldown_cue`: 95/96 on the first run (the new test counted one tick short; fixed), then the cue file 4/4;
  `test_e2e_laser` (all 3, the new one sees the square fill and the lance hit a dummy whose edge is 0.165 m off its
  line), `tests/golden` 5/5, `tests/arch` 8/8: exit 0. Lint clean.
- 2026-11-24 (s45d): step 45d on `v0125-s45d` (D45c): `PackFxSessionWarm(draws)` (Main: `not BootSplash.is_warm_start()`), `ViewBuildQueue.add_next_paced` for the floor's pack warm-up, `PackFx._scene` reads through the loader threads' path (a headless null-texture error in the first e2e run). Measured exported, before `0d5a809b` vs after, 1 cold + 3 warm each (STARTUP_FREEZE §Step 45d): warm menu smooth (0 frames > 33 ms), floor load unchanged within noise; cold 32.9 / 34.0 s, slower than 45c's 21 s on this head (not investigated). Tests: boot splash e2e 4/4 (after the fix; 3/4 before it), loading cover, main menu, quick start e2e 6/6; `test_view_build_queue`, `test_pack_fx_session_warm`, `test_pack_fx` and the vfx unit files 81/81; `tests/arch` 8/8; exit 0. Lint clean.
- 2026-12-13 (lead): from the owner's outside analysis (#9, #11): the hero-effects dimming moves by the ticks a sync covers (it assumed one tick a sync, so at 30 fps it dimmed half as fast), and the forms' on-hit work (Lance, Glaive, Seekers, Wisps) is counted inside `proj.procs` in the profile. Tests: `test_hero_fx_budget` (a new 30-vs-60 fps test), `test_view_sync_once_a_frame`, `test_native_shots`, the Wisps and Laser e2e: 32/32, exit 0.
- 2026-12-13 (lead): the boot log tags lower case (`0a436a49`); seams on `65d1fd1a`: 765 passing, 1 pending NOT MET (carried), exit 0, 1,583 s, i7-10700K.
- 2026-12-16 (lead): step 45e, found uncommitted in the lead worktree, kept and tested: `test_e2e_boot_splash` fails on the
  old code (the title never lifts) and passes 4/4 on the new, three runs in a row; its later-launch test failed in two
  earlier runs (HANDOVER §5). `test_e2e_boss_hints`, never finished in step 35, passes 1/1. Both native libraries
  rebuilt. Every other worktree but the VFX lab's removed. Handover written.
- 2026-12-16 (local changes on `86a17426`): [performance review and test cleanup](PERFORMANCE_REVIEW.md).
  Godot 4.7.2 headless at fixed 60 fps, isolated profiles. Modifier smoke 11/11, all 15 wand helper consumers
  161/161, boot splash 4/4 twice, exit 0 throughout. The original boot file also passed 4/4 but reported 732
  leaked objects and one resource in use on exit. Both edited runs reported 729 and one. The shutdown issue
  remains open. Format and lint passed on the five edited scripts. Full suite on these local changes NOT YET RUN.

### PR verification and test cleanup, 2026-12-17

- [Verify 49739174912](https://github.com/riusprime/zero-depth/actions/runs/49739174912)
  reported 19 failures across 13 files. The longest test group took 6,965 s, including 3,188 s
  for boss rhythms. PRs run all files across 14 groups with the same configurable seed limit
  as local runs (200). Manual Verify keeps the extended 1,000-seed sweeps. The passing minimum,
  missed-target reports, native fixtures and export checks remain in place.
- Scheduled Foundry attacks now respect the same hazard separation as ordinary picks. Updated
  assertions for floor 1, shorter boss fights, chained leaps and the piercing finisher wave.
  Step 19 changed only the two Blade outcomes in modifier_equivalence.json. Steps 32 and 33
  changed floor walls and simulation state. All six hall hashes and both Blade outcomes matched
  between the earlier Linux run and the playable Windows build. The arch traversal tests remain.
- The input tests walk around solid props, keep within Leap range and press Apply for language
  changes. The performance test requests a run census without waiting for two wall-clock seconds.
  All 126 targeted checks passed in two local batches. Godot still reports resources in use on exit.

- [The next run](https://github.com/riusprime/zero-depth/actions/runs/50038794295) exposed
  outdated assumptions about enemy batching and process-wide resource counts. Variant rendering
  remains covered by test_variant_views. The drone comparison now steps both animations manually
  without changing the visibility flag. The dummy renderer warms card icons synchronously.
  Regenerated audio credits include the CC0 effects and orchestral samples.
- The Foundry now reserves a safe slab 3.5 s before it cools, including during a melt warning.
  A heavy attack can last 4.2 s, leaving only 1 s of the slab's life for the 7 s cast and burn
  to begin. The cast itself still waits for the warning to clear. In the unchanged 60 fights of
  50 s, Overpressure appeared in 59 (previously 44 after separating lines and shots). All 112
  casts had a safe slab. The 30 Foundry and hazard tests passed locally.
