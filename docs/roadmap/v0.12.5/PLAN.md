# v0.12.5 — The v0.12.0 feedback pass: fair fights, clearer cards, readable signals (plan, DRAFT)

Recorded so these decisions never depend on chat context. Progress: [`PROGRESS.md`](PROGRESS.md). The owner's
words, line by line: [`FEEDBACK.md`](FEEDBACK.md).

## Context
- `main` is v0.12.0 at `0cf0b2f4` (PR riusprime/zero-depth#13). The owner played it and so did their friends.
  The feedback came on 2026-11-23.
- The owner's rule for this round is: "direct fixes can be applied directly, but open things or me saying "we need
  to change this" but not specifying what need to be talked over and discussed".
- Agents: "3 sonnet subagents for lighter tasks that don't need much thinking and 3 opus for the ones that are
  heavier". Each agent runs one Godot process at a time.
- Performance tweaks are out of this round. The owner: "performance wise we did a good job and we are keeping
  more tweaks out of the frame for now".
- Phase 0 was six read-only traces on 2026-11-23. Their findings are folded into the steps below with `file:line`.
- **Gates.** The design questions DQ1–DQ12 block steps 17–28 only. The direct fixes (steps 1–16) start at once.
  G2 mockups come before the minimap icons, card tints and the taken-cards display.

## Every owner line → where it lands
| # | Owner line (short; verbatim in FEEDBACK.md) | Decision | Step |
|---|---|---|---|
| F1 | Night Rocks Needle, bottom of body | Direct. This is the Dim Needle variant. It is the only Needle still on per-node meshes, so make a clip sheet against a Night Rocks floor, find the cause and fix it | 5 |
| F2 | Needle shots start almost black | Direct. The Dim Needle's shots are dark on purpose until 4 m from the hero (`variants.gd:167`, `fireball_views.gd:460-471`). Keep the trait but make the far look dim green, not black. The sim distance is unchanged | 5 |
| F3 | Needle shots hard to see, Frozen Shore | Direct. Add a dark rim behind a thicker, brighter core (`shot_views.gd:94-141`), on both Needles | 5 |
| F4 | Rock enemy last in a sealed room moves after 7 s | Direct. The Rock Lurker wakes 7 s after it becomes the last living enemy in a sealed arena or lockdown | 11 |
| F5 | "New Enemy" every run | Direct. Announce only kinds the profile's codex didn't know at floor start | 10 |
| F6 | Remove Fault Line | Direct. Remove the card everywhere. The Remnants engine stays (Stress Mark uses it) | 9 |
| F7 | Aegis vs Blink | DQ1 | 17 |
| F8, F34 | Modifier / form / secondary unclear; tint; terminology | DQ2 + G2 mockups | 18 |
| F9 | Blade balance, swarms, ranged | DQ3 | 19 |
| F11 | Spin swing looks like an octagon | Direct. Compute the spin angle every drawn frame, not per tick | 4 |
| F12 | Blade vs bosses | Waiting for the owner's notes | — |
| F13 | Lance + Big Shot through obstacles | Direct. A "skip walls" sweep mode in the native shots, for the Big Lance. The lead's default is that it still ends at the room's bounds | 2 |
| F14 | Glaive bounces off walls by default | Direct. One wall bounce by default; Ricochet adds to it | 3 |
| F15 | Siege Engine attacks overlap | Direct. A beat scheduler like the Tidecaller's: one big beat at a time (Lock, Shockwave, Cart) with calm between, and no falling rocks during a beat | 1 |
| F16 | Siege dark floor unavoidable; the cart unclear | Direct. It is the phase-3 Shockwave. It waits for a standing boulder; falling rocks look unlike cover; the cart gets an arrow, a glow and a louder fuse | 1 |
| F17 | Gatekeeper room open, spikes closer | Direct. Use the OPEN template (it was PILLARS by data) and spikes within 6 m of the boss | 12 |
| F18 | Boss entry heal inconsistent | Cause found: a full heal on floor 1 only (blueprint D9). The Brood Mother is in the floor 1 and floor 2 pools. The rule is DQ4 | 20 |
| F19 | Old store model | Direct. The old console is drawn when the tent stall can't be placed (`floor_scenario.gd:138-149`). Delete the console; find and fix the failing placement | 13 |
| F20 | Shop heal green | Direct. A green pack ring and lift area on the hero (PD-13) | 7 |
| F21 | Blizzard and Venom too bright | Direct. Lower the light, mark alpha, scale and near-white tint | 6 |
| F22 | Player hit not noticed | Direct goal: a red edge flash scaled by damage and an i-frame blink. A shot to the owner before it ships | 8 |
| F23 | Wave visual | DQ5 | 21 |
| F24 | Minimap icons | G2 mockups | 22 |
| F25 | Minimap without a window, overlay, larger | Direct part: drop the corner ticks and room wash. Size: with F24's mockups | 16, 22 |
| F26 | Rooms more clearly signposted | DQ6 | 23 |
| F27 | Taken stat cards visible, pause detail | DQ7 + G2 | 24 |
| F28, F30 | Teach dash and vent subtly | DQ8 | 25 |
| F29 | Heat near cap not noticed | DQ9 | 26 |
| F31 | Difficulty bar should say "difficulty" | DQ10 | 27 |
| F32 | Ease floor 1 | Direct, with the numbers in step 14 | 14 |
| F33 | Floor time bonus | DQ11 | 28 |
| F35 | Proximity sounds | Direct. A presentation-only proximity loop player, with synthesised placeholder sounds until the owner's own | 15 |
| F36 | Performance is good | Nothing | — |

## Steps

### 0. Setup
- The branch `claude/v0125` is cut from `origin/main` at `0cf0b2f4`. FEEDBACK, PLAN and PROGRESS are committed first.

### 1. The Siege Engine fights one beat at a time, and every hit can be dodged (sim + tests + sims)
- **Files:** a new `src/sim/ai/boss_siege_beats.gd` (modelled on `boss_tide_beats.gd`), `boss_siege.gd:118-145`
  (the Lock clock), `:446-457` (`holds()`), `boss_doom.gd:45-65` (the cart clock), `src/content/siege_rules.gd`,
  `src/application/siege_compiler.gd`, `data/bosses/siege_engine.tres`. Presentation: `objective_markers.gd`
  (a `SIEGE_CART` arrow), a glow on the cart from SENT, the fuse cue (`siege_cues.gd:20`) louder and looping, and
  the falling-rock hazard drawn as a flat rubble patch, not a rock.
- **Rule:** the big beats are Lock, Shockwave and Cart + Doom Shell. Only one runs at a time, with a calm of
  180 ticks between beats. During a beat, the boss starts only turret_cross and rail: no mortar or barrage, so no
  falling rocks, and no punish. The Shockwave fires only while a lock boulder stands; landing a shell no longer
  releases it. Starting order from the trace (ticks after the kneel):
  - Phase 2: Lock 360–600, calm, normal attacks 780–1140, Cart 1140–1740, Doom Shell 1800, calm, then repeat.
  - Phase 3: Lock 360–600, Shockwave windup 780–900, calm, Cart 1080–1680, Doom Shell 1740, calm, then repeat.
- **Tests:** a new test that no two big beats overlap and that a Shockwave never fires without a standing
  boulder, over 200 seeds. Re-run `test_siege_bots.gd` and `test_siege_cover.gd`, and refresh `SIEGE_BOTS` evidence.
- **Done when:** the bots show the beat sequence, and the "ignore the mechanic" bot still loses clearly more HP.

### 2. The Big Lance crosses obstacles (sim, native + tests)
- **Files:** `native/src/zd_shots.cpp:37-58, 141, 224` (a mode byte: 2 = skip the wall pass),
  `src/sim/world/native_shots.gd:48-53, 96`, `src/sim/combat/lance_mods.gd` (mode 2 when `mask & BIG`), and
  GDScript code that ends the ball at the room's bounds. `docs/architecture/NATIVE_CORE.md`.
- **Tests:** `test_lance_mods.gd`; a new native fixture case (`generate_native_fixtures.gd`, `test_native_fixtures.gd`).
  The MSVC and gcc builds give the same results (CI).

### 3. The Glaive bounces off walls by default (sim + tests)
- **Files:** `src/sim/combat/glaive_mods.gd:75, 189-190, 414-417` (`wall_bounces` 1 in `DEFAULTS`; Ricochet adds),
  the glaive row of `data/wand/attack_slots.tres`. The Ricochet card text, if it names the count.
- **Tests:** `test_glaive.gd`, `test_glaive_mods.gd`, the DEFAULTS-vs-data content test.

### 4. The Blade's spin is a smooth circle (presentation only)
- **Files:** `src/presentation/world_view/kit_view.gd:336-354, 405-410`, `summoned_blade.gd:179-185`. The spin's
  angle is computed in `_process` from the interpolation fraction; physics interpolation is off for the pivot
  and holder during the spin. The sim's 9-tick sweep is unchanged.
- **Tests:** the kit-view and summoned-blade tests; one shot sequence.

### 5. Needle shots read on every floor; the Dim Needle's body is fixed (presentation only)
- **Files:** `fireball_views.gd:460-476` (DIM_DARK: core about `#1E8C48`, energy about 1.2, a faint trail),
  `shot_views.gd:94-141` (a dark rim box behind a 0.55 × 0.09 × 0.11 m core, energy 3.5), and the Dim Needle's
  model path (`needle_avatar.gd:260-293`, its palette at `enemy_palettes.gd:161`, the prep and role map).
- **Tests:** `tests/unit/presentation`; one shot on Frozen Shore and one on Night Rocks.

### 6. Blizzard and Venom stay visible without taking over the screen (presentation only)
- **Files:** `vfx_layer.gd:22, 650, 747`, `vfx_pack_views.gd:32, 230-248`, `spell_fx.gd:388-396, 489, 617-633`,
  `element_looks.gd` (a cooler frost tint for ground use). These are starting values; the trace's list is
  in PROGRESS.
- **Tests:** `test_vx3_zones.gd`, `test_vx_looks.gd`, `test_attack_visuals_2.gd`; one shot on a light floor and
  one on a dark floor.

### 7. Healing at the shop glows green on the hero (presentation only)
- **Files:** a new view modelled on `relic_pulse_view.gd`, triggered by `reader.shop()` `last_action == SHOP_HEAL`.
  It uses pack ids in a `data/vfx/pack_fx_*.tres` (`pulse_area_vfx_02`, `lift_area_vfx_04`), tinted with a heal
  green (`#7CFF8A`), not Venom's green.
- **Tests:** the new view's unit test and the PackFx definition tests; e2e in the shop's e2e; one shot.

### 8. Taking a hit is unmistakable (presentation only)
- **Files:** `hit_feel.gd:91-92`, `low_hp_vignette.gd` (a hit flash on its strips, about 0.25 s, its strength
  scaled by damage as a share of max HP), and the hero blinking during i-frames. With reduced motion it stays steady.
- **Tests:** `test_hit_feel.gd`; one shot for the owner before the merge.

### 9. Fault Line is gone (content + tests)
- **Files:** `data/items/shared_faultline.tres`, `data/modifiers/shared_faultline.tres`, its icon, the strings
  `locale/strings.csv:1079-1080`, `card_order.gd:128`, `card_frames.gd:114`, `progression_audit.gd`. Tests:
  `test_remnants.gd` moves to `shared_stress_mark` as its fixture card. The trace lists the rest. The v0.8.0 patch note stays.
- **Tests:** the edited ones; `tests/content`. `MIN_TEST_COUNT` drops by the tests that are deleted.

### 10. "New: <enemy>" shows once per profile, not once per run (presentation + application)
- **Files:** `phase_hud.gd:29, 91-105`, `hud.gd:78`, `main.gd` (the codex and catalog are handed to the HUD).
  The known set is a snapshot taken at floor start; the pairing key is gated too; tweaked runs follow
  `codex_recorder.enabled`.
- **Tests:** the phase HUD unit test; an e2e of two runs through `main.tscn`, where the second run doesn't announce.

### 11. A hidden Rock Lurker gives itself away after 7 s as the last enemy (sim + tests)
- **Files:** `src/sim/ai/ruins_rocks.gd:389-441`, `src/sim/world/ruins_rocks_state.gd` (a hashed tick field),
  `data/enemies/rock_lurker.tres` (`hunt_seconds` 7), `behaviour_schemas.gd:277`, `content_compiler.gd`. The
  existing unhide burst shows the move.
- **Tests:** a new Lurker test, with sealed and unsealed rooms; `tests/content`.

### 12. The Gatekeeper fights in an open room with spikes near it (sim + tests)
- **Files:** `data/bosses/gatekeeper.tres:271` (`arena_template` 2 → 0, OPEN), `boss_quake.gd:93-135` (a
  `max_boss_m` 6.0 key, on the `on_phase` path only, `gap_m` about 5), `QuakeRules`, `quake_compiler.gd`.
- **Tests:** `test_gatekeeper_quake*.gd` (keep a fifth of the floor outside the rings), `test_e2e_quake_pillars.gd`.

### 13. Only the tent stall is ever drawn as the shop (presentation + sim map)
- **Files:** `world_view_root.gd:161, 708-715, 934-935` (the console branch removed), `shop_terminal_view.gd`
  (deleted), `floor_scenario.gd:138-149` and `shop_room.gd:54-84, 114` (find why placement fails and fix it
  there, with a relaxed retry). `run_content_compiler.gd:234` asserts that every biome has a shop room table.
- **Tests:** a seed loop per biome, where a shop present means a stall present; the shop view tests; `test_e2e_shop.gd`.

### 14. Floor 1 is gentler, to learn the game on (data + sims)
- **Starting values:** `data/curves/floor_1.tres`:
  - calm until 40 s and the peak at 120 s;
  - damage ‰ 350/400/425/450/475;
  - HP ‰ about −50 per phase;
  - `cap_by_floor[0]` 14 → 12;
  - the smallest pack 1;
  - the first overtime tier at 120 s.
- **Tests:** the curve and spawning content tests, `test_difficulty_curve.gd`, `test_catch_up.gd`, the enemy
  and live-balance e2e. The floor-1 death share in the SCORECARD bots is reported as evidence.

### 15. Items, chests, hidden walls and enemies can be heard as you come near (presentation only)
- **Files:** a new `src/presentation/audio/proximity_loops.gd` called from `AudioDirector.sync()`, and a `loop` /
  `max_dist` flag on `audio_cue_definition.gd`. New loop cues: ground item, chest/altar hum, cracked-wall rumble,
  enemy idle. The placeholders come from `scripts/audio/generate_sfx.py` and are listed in `docs/audio/SOUND_LIST.md`
  for the owner to replace.
- **Rule:** loudness is `(1 − d/12 m)²`, with at most 5 loops (2 per category), sorted by distance then id.
  It reads the sim and never writes to it.
- **Tests:** the curve and cap; an e2e near a pickup.

### 16. The corner minimap floats over the game, without a frame (presentation only)
- **Files:** `minimap.gd:13` and `minimap_view.gd:371` (CornerTicks removed), `minimap_style.gd:54` (ROOM_WASH
  off). The line shadow halo is kept for contrast. The size and icons wait for step 22.
- **Tests:** `test_minimap.gd`.

### 17–28. The design answers (owner, 2026-11-23)
The owner answered each question by choosing from options the lead wrote. Their own words are quoted where they wrote some.
- **17. Aegis becomes a Bubble (DQ1: "Bubble").** Press it for a 360° shield that lasts 1.5 s and absorbs
  30 damage (+10 per level). Cooldown 10 s. No slowdown, and you can attack while it is up. It ends in a
  knockback pulse of 20 damage over 2.5 m. Starting values. The old hold guard and its charge engine go.
  *Sim + tests + sims.*
- **18. Card roles get names and a tint (DQ2: "Rename + role tint").** The word "Modifier" goes. The roles are:

  | en | es |
  |---|---|
  | Form | Forma |
  | Volley (was Pattern) | Ráfaga |
  | Trait (was Secondary) | Rasgo |
  | Element | Elemento |
  | Passive (was Free) | Pasiva |
  | Ability | Habilidad |
  | Spell | Hechizo |
  | Boost (stat cards) | Mejora |

  Each card also gets a role-coloured band or corner gem, separate from its theme colour. **G2 first:** 2–3 card
  mockups, and the owner picks one. *Presentation + strings.*
- **19. The Blade throws a ranged slash (DQ3: "Add a ranged slash").** The finisher throws a slash wave of about 6 m,
  so the Blade can answer shooters and thin swarms. F12, the owner's notes on the Blade against bosses, may still
  change the tuning. *Sim + tests + sims.*
- **20. Every boss room heals 30 % when the door seals (DQ4: "Every boss heals a share").** A green glow and a sound
  show it, with the step 7 heal look. This amends blueprint D9 (it was a full heal on floor 1 only); the blueprint is
  edited in this step. *Sim (data) + presentation.*
- **21. Wave wears the pack's wave (DQ5: "Pack wave + spray").** The pack's magic wave projectile is held along the
  crest, the ground wash stays, and a spray burst plays at its foot, with sparks at both ends. *Presentation only.*
- **22. Minimap size and icons (G2: "Mockups first").** The lead makes 2–3 mockups: about 380 × 380 px, 10 px
  silhouette icons, and an optional fade during fights. *Presentation only, after the pick.*
- **23. Door runes signpost rooms (DQ6: "Floor rune at the door").** A small glowing rune outside each doorway,
  in that room's minimap icon shape and colour. It dims once the room has been visited. *Presentation only.*
- **24. Taken stat cards (DQ7).** The owner: "We already have this in the hud it is just not clear enough, pause
  panel should be there but one that shows the new icons, still has the first ones on the bottom right". So make the
  existing bottom-right HUD display clearer, give it the new card icons, and add a pause panel with the new icons.
  The Phase 0 trace missed that display; the step starts by finding it. *Presentation only.*
- **25. Teaching dash and vent without words (DQ8: "Wordless cues in play").**
  - At the first Hot, a ring at the vent radius pulses around the hero, and an arrow points from the heat bar to the
    Vent key glyph.
  - The first dash that passes through a shot shows a ghost trail and an i-frame shimmer.
  - The key-only hints stay.

  *Presentation only.*
- **26. Heat above 90 % (DQ9).** The owner: "Make it above 90% + hiss subtle". Above 90 % the hero's body glows
  white-hot and a subtle hiss plays, its pitch rising with the heat. *Presentation only.*
- **27. The danger bar says "danger" (DQ10: "Skull + tier pulse").** A small skull glyph sits at the bar's left end.
  At each tier rise, a red pulse runs out of the bar and the enemies' rims flash red for a moment. *Presentation only.*
- **28. The floor time bonus: declined.** The owner, to both options (show it on the bar, or add fast/slow rewards):
  "Don't like this one tho". Nothing is built. The hidden bonus stays as it is, unless the owner brings a new idea.

### 1b. The lock boulder's cover holds (sim + tests; part of step 1)
- The owner: "Lock boulders I know that mechanic but I was behind one and still took damage". So the Shockwave
  hit while they stood behind a standing boulder. The likely causes, to be confirmed:
  - the thin centre-to-centre sight line (`enemy_ai.gd:920`);
  - the boulder breaking during the windup.
- **Rule:** the hero is covered while their body is inside the boulder's shadow from the boss, with a small
  margin, matching what the player sees. The dark-floor telegraph draws that safe shadow without words.
- **Tests:** the hero behind a boulder, at the centre and at a body-radius offset, takes no damage; a boulder
  that breaks during the windup.

### 29. Every boss fight is 10–15 % shorter (data + sims)
- The owner (2026-11-23): "make the bosses just a bit shorter, like 10-15% shorter".
- **Rule:** boss HP drops by 12 % (a starting value) for every boss, The Fallen included. Phase thresholds stay
  shares of HP. The boss bots measure the fight length before and after, and the target band is 10–15 % shorter
  on the mean. If a boss misses the band, its numbers are reported, not retuned blind.
- The v0.12.0 pace test (`test_final_pace.gd`, red on purpose) is re-measured.
- **Tests:** the boss bot tests; evidence `evidence/BOSS_LENGTH.md`.

### 30. Every boss has a clear rhythm: one big mechanic at a time (sim + tests + sims)
- The owner (2026-11-23): "mechanics need to be organized as mentioned with siege engine make sure every boss has
  a clear and enjoyable rythm and not everything happening at the same time".
- **Rule:** R1 (one big mechanic at a time, with calm between) applies to **every** boss, not only the Tidecaller.
  The bosses it covers are the Gatekeeper, Warlord, Brood Mother, Clockwork Judge, Twin Wardens, Foundry, Hive Lens,
  Hollow Crown and The Fallen. The Tidecaller and the Siege Engine already have beat scripts. For each boss:
  - Phase 0 maps every clock (attacks, set pieces, adds, hazards) and every overlap a bot can produce, in the
    audit `BOSS_RHYTHM.md`. That audit comes to the owner as a G1 list, row by row, before any boss changes.
  - The beat scheduler from step 1 is shared, so no boss gets its own copy.
- **Tests:** per boss, no two big beats overlap over 200 seeds; the bots still show the mechanic costs HP when
  it is ignored.

### 31–46. The owner's first playtest (2026-11-24)
- The owner played one run of about an hour. Their 21 lines (P0–P20) and steps 31–43 are in
  [`PLAYTEST1_FEEDBACK.md`](PLAYTEST1_FEEDBACK.md): effects, empty boss rooms, the Tidecaller's safe spot, the
  Judge's Echo, the off-screen arrows, the HUD's bottom-corner order and icons, attack-form balance, the threat line,
  the big map, the boss door's sound, the heat glow, the portal tint, and the Siege cart and ground slam. Step 44
  (P21, added the same day) previews each robe on the hero in the Wardrobe, with the two epic ones dark until unlocked.
  At the end of the plan, step 45 (P22, P23) measures and fixes the start-up and boss-entry freezes, and step 46 (P24)
  stops the options from crashing and adds an Apply button.
- Its questions (Q4a, Q6, Q7, Q10, Q12a, Q16a, Q19a) are asked before their parts are built. R, the push and the
  PR come after these steps.
- The owner answered Q4a (both stay), Q7 ((a): a ring and a bullet-free landing), Q12a (curse icons), Q16a (90 %)
  and Q19a (haste: wind-ups and attacks 30 % faster, light attacks with no gap, movement unchanged) on 2026-11-24.
  The answers are in `PLAYTEST1_FEEDBACK.md` §3.

### R. Release
- Version 0.12.5, patch notes en + es, What's New, the ROADMAP row and History, the README status line,
  CLAUDE.md re-checked, PROGRESS final, PLAYTEST.md.

## Open items (what they block)
- DQ1–DQ11 and the G2 mockups (steps 17–28).
- F12: the owner's notes on the Blade against bosses.
- Placeholder proximity sounds until the owner's recordings are in (step 15 ships with placeholders).
- The eight `NOT MET` bot lines carried from v0.12.0.

## Verification
- Each agent runs lint, the tests of the folders it touched, and the e2e that reach its change, on its own branch.
- The lead merges and runs `bash scripts/ci/seams.sh` from a clean worktree.
- Goldens change only on purpose. They are named in PROGRESS: steps 1, 11, 12 and 14 move sim hashes.
- One shot per visible change for the owner. The full suite runs on GitHub on the PR, then the owner's Windows playtest.

## The owner's answers of 2026-11-24
- **The boss rhythm audit (R1–R31) is approved as proposed.** The owner: "the boss rythm is fine i'll playtest
  it". Step 30 builds every row. Step 29 (boss HP −12 %) lands with it, since R26 brings each phase's first beat at
  3 s so shorter fights still show every mechanic.
- **The card roles use variant B (step 18).** The owner: "Cards B option". Each card gets a corner gem in its role
  colour, and the role word in that colour leads the rarity line ("Trait · Common"). The theme colours stay on the
  title and inlay. The Fire-vs-Boost colour is OQ1 in [`OWNER_QUESTIONS.md`](OWNER_QUESTIONS.md).
- **The minimap uses variant C (step 22).** The owner: "minimap C". It is 380 px at 4.5 px/m with the new
  silhouette icon set, and it fades to 40 % in a fight. The door runes share the icon set. The edge fade and what
  counts as a fight are OQ2 and OQ3.
- **Wave is redone (step 21b).** The owner: "Nah not to good, we lost the wideness for wave, let's try again and
  pictures from different angles". The new look must keep the wave as wide as its hit band, and the shots show it
  from several angles.
- The owner is away. The rule while they are: "don't stop the plan, save the questions and keep going until done".
  Questions go to `OWNER_QUESTIONS.md`.

### 30g. The owner's changes to the rhythm defaults (2026-11-24; OWNER_QUESTIONS OQB4, OQE1, OQC3)
- **Brood Mother.**
  - An Egg Storm or Brood beat goes through even with 4 on the floor. The owner: "it should come due, … it is okay
    for it to go through".
  - Brood comes earlier in her order.
  - Her beat hits stay under 40 % of the hero's max HP. The owner: "let's look for the 40% hit as well".
  - The Blade's speed stays as it is. The owner: "the blade fastness is ok, it is slowed down by being a melee".
- **Twin Wardens.** The owner: "2 things happening at the same time is fine, it is the main point of the fight";
  then "Undo the waits, keep big beats apart".
  - The rest bolt fires every 4 s again, and Crossfire may cross burning pools.
  - Only the whole ward and Through the Rift still never start on top of each other.
