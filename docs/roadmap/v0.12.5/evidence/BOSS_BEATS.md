# BOSS_BEATS: one big mechanic at a time, on one shared scheduler (v0.12.5 Step 30, first part)

**Question.** Do the bosses built in this part run their big mechanics one at a time, show every mechanic in the
shorter fights after step 29, and do the bots still show that ignoring a mechanic costs more?

**Builds.** Step 30a is `2d7f36aa` and Step 30b is `3a38b453`, both on branch `v0125-beats`. The base is
`898821dc`, which is step 29 merged onto `1d917247`. Machine: the owner's PC, Windows, Godot 4.7.2,
`--headless --fixed-fps 60`, native debug library. Other agents were using the PC, so the times are not timing
evidence.

**Built.** The audit rows built here are R25, R26, R27, R28, R29, R30 and R31 for the shared scheduler and the Siege
Engine. R1 to R3 are the Gatekeeper's, R4 to R6 the Warlord's, and R7 and R8 the Brood Mother's. The Clockwork Judge,
Twin Wardens, Foundry, Hive Lens, Hollow Crown and The Fallen are not built here (the next agent's part).

## 1. The scheduler (R29)

`BossBeats` (`src/sim/ai/boss_beats.gd`) is the scheduler. It plays a phase's order round and round: the first beat
`first` after the boss stands, then a calm, then the phase's gap. During that time only light attacks may start
(`holds`). `BossBeatKinds` (`src/sim/ai/boss_beat_kinds.gd`) is one dispatcher, a `match` on the kind. For each kind
it gives what starts it, whether it still runs, what it needs (`ready`, `needs_idle`) and how a kneel stops it.

The scheduler's state is one hashed block in `BossFightStore`: `beat_boss`, `beat_phase`, `beat_k`, `beat_at`,
`beat_run`, `beat_from` and `beat_end`. It replaces `sg_beat_*`, `dance_beat_*` and the Warlord's
`wl_phase`/`wl_next`.

Orders come from the data's `beats` dictionary (`BeatRules`, `BeatCompiler`, `BossBeatTable`) for the Gatekeeper, the
Warlord and the Brood Mother. The Siege Engine's and the Tidecaller's orders and spacing are still read live from
their own siege and dance tables (`BossBeatTable.source`). Many tests edit those tables, and moving the keys would
have meant rewriting those tests, so the keys stayed where they are.

**Proof that nothing moved in 30a:** `test_siege_bots.gd` and `test_tide_bots.gd` were run on the base (the step-30
work stashed) and on 30a. All 28 `SIEGEBOT|` and `TIDEBOT|` lines are identical (`diff` of the sorted lines: no
output). The Siege, Tide, Tidecaller and view tests passed with their asserts unchanged. Only the field names were
renamed in 4 test files, and 2 errors in `test_tide_dance.gd` were from an old field name that had not been renamed
yet. Fixed in 30a and green in the 30b run. The only failures were the step-29 `a Target Lock came` red (4 asserts)
and the existing NOT MET lines.

## 2. No two big beats at once (new `tests/unit/sim/test_boss_beats.gd`, Seeds.count(1000) = 200 here)

Each seed fights the real boss, from its kneel into the phase, for 14 s. It checks that no two big mechanics run
together, that no attack other than a light one, the beat's own, a follow-up or the entry starts while the rhythm
holds, and each boss's own rules. Raw:

```
    gatekeeper beats: 200 seeds x 840 ticks, phases [1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "quake": 72000, "shock_lanes": 21000 } }
    warlord beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "javelin": 29398, "banner": 6767, "duel": 39600 } }
    brood_mother beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "egg_storm": 10117, "burrow": 9707, "egg_storm_5": 25669, "leap_chain": 35136 } }
test_boss_beats.gd: 5/5 passed
```

The counts are ticks during which each mechanic ran. The Brood Mother's Brood summon and Burrow 2 do not appear in
any 14 s window. Most likely Egg Storm, Leap Chain and Burrow come first, and the summon is the fourth beat. This
was not traced further: NOT YET RUN, a longer window.

The Siege's own test (`test_siege_beats.gd`, 200 seeds) gives
`{ "locks": 297, "carts": 200, "shocks": 100, "heavy_in_calm": 0, "overlaps": 0, "bare": 0 }`. On the base it gave
217, 200, 75, 0, 0 and 0.

## 3. Every mechanic in the shorter fights (asserts not edited)

- `test_siege_bots.gd` "a Target Lock came": **passes** (it was red on the base: 4 Blade fights with `locks=0`).
- `test_warlord_bots.gd` "a duel was fought": **passes**. Every one of the 12 fights shows `banners=1 duels=1`.

## 4. Ignoring still costs (the bots; NOT MET lines as printed)

```
    [Pending]:  NOT MET, ignoring the dance costs at least 30 % more HP: blade: ignoring cost 1211 HP in 8259 ticks, playing 1160 HP in 11463 ticks
    [Pending]:  NOT MET, ignoring the siege costs at least 30 % more HP: gun: the siege cost the bot that ignores it 225 HP, the one that plays it 225 HP
    [Pending]:  NOT MET, playing wins at least 10 % sooner or ignoring costs at least 30 % more HP: gun: playing 2707 HP in 18096 ticks, ignoring 2687 HP in 18175 ticks
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 18002, "hp_lost": 4333, "shell": 0, "shock": 120, "doom": 80, "blast": 25, "other": 4108, "shock_hits": 3, "strips": 3 }, ignores { "ticks": 13279, "hp_lost": 3105, "shell": 105, "shock": 40, "doom": 80, "blast": 0, "other": 2880, "shock_hits": 1, "strips": 0 }
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 7084, "hp_lost": 959, "shell": 0, "shock": 0, "doom": 0, "blast": 0, "other": 959, "shock_hits": 0, "strips": 0 }, ignores { "ticks": 6900, "hp_lost": 883, "shell": 52, "shock": 0, "doom": 0, "blast": 0, "other": 831, "shock_hits": 0, "strips": 0 }
TIDEBOT| weapon=gun over 3 seeds: plays { "ticks": 13835, "hp_lost": 1145, "rip": 0, "tide": 3, "eye": 0, "other": 1142, "strip_hits": 0, "throws": 0 }, ignores { "ticks": 13088, "hp_lost": 1744, "rip": 350, "tide": 108, "eye": 0, "other": 1286, "strip_hits": 10, "throws": 0 }
TIDEBOT| weapon=blade over 3 seeds: plays { "ticks": 11463, "hp_lost": 1160, "rip": 52, "tide": 36, "eye": 480, "other": 592, "strip_hits": 2, "throws": 16 }, ignores { "ticks": 8259, "hp_lost": 1211, "rip": 52, "tide": 87, "eye": 630, "other": 442, "strip_hits": 2, "throws": 21 }
WARLORDBOT| weapon=gun over 3 seeds: plays { "ticks": 18096, "hp_lost": 2707, "burst": 50, "fence": 130, "recall": 0, "other": 2527, "in_banner": 3097, "front": 950 }, ignores { "ticks": 18175, "hp_lost": 2687, "burst": 50, "fence": 450, "recall": 0, "other": 2187, "in_banner": 3097, "front": 856 }
WARLORDBOT| weapon=blade over 3 seeds: plays { "ticks": 6669, "hp_lost": 654, "burst": 38, "fence": 16, "recall": 0, "other": 600, "in_banner": 1498, "front": 468 }, ignores { "ticks": 8704, "hp_lost": 826, "burst": 38, "fence": 80, "recall": 0, "other": 708, "in_banner": 1695, "front": 459 }
```

| Bot rule | Base `898821dc` | Step 30 |
|---|---|---|
| Siege, ignoring costs 30 % more | NOT MET: Gun 190 against 205, Blade 90 against 90 | Gun NOT MET (225 against 225); Blade met |
| Tide, ignoring costs 30 % more | NOT MET: Gun 1933 against 1816, Blade 1262 against 1071 | Gun met; Blade NOT MET (1211 against 1160) |
| Warlord, playing wins 10 % sooner or ignoring costs 30 % more | Not run on this base. At step 29 (`wt-short`, before step 19's Blade) it was NOT MET, Gun 2449 against 2636 | Gun NOT MET (2707 against 2687); Blade met |

Nothing was retuned to meet these rules. There is no bot for the Gatekeeper or the Brood Mother (audit §5 asks for new
ones): NOT YET RUN, not built in this part.

## 5. Tests changed on purpose

Tests that asserted the old 6 s or 8 s first beat, or a gap in a phase's first round, now assert 3 s and the calm only:

- `test_siege_beats`, `test_siege_cover`, `test_tide_beats`, `test_tide_dance`, `test_tidecaller` and
  `test_warlord_duel`;
- the Warlord's banner and duel clock, now the shared rhythm;
- the duel cage, now 10 s.

R31 turned "a shell by a wall leaves no boulder" and "the cart denies the boulder" into "the boulder stands at the
nearest spot that fits", and adds a test for the Shockwave's wait. The quake tests count from the quake beat, not from
the pillar's rise. In two great-javelin tests the Warlord is held still: its light attacks during the javelin beat hit
the hero standing in the ring. `WarlordLab.ready` sets `beat_at` instead of `wl_next`.

## 6. Goldens and content

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/golden,res://tests/content -ginclude_subdirs -gexit
Tests               187
Passing Tests       187
exit=0
```

No golden file changed. The state hash of a boss fight that runs a rhythm changed, on purpose (the `beat_*` block).

## Not done in this part

- New bots for the Gatekeeper and the Brood Mother (§5): NOT YET RUN.
- The reachable e2e that reads the beat order from `main.tscn` (§5): NOT YET RUN.
- Whether the fights read as one beat at a time, and feel good: `OWNER ONLY`.

## Part three: Hive Lens, Hollow Crown, The Fallen (R18 to R24)

**Builds.** Branch `v0125-beats3`, from `5c94fbd9`. Machine: the owner's PC, Windows, Godot 4.7.2,
`--headless --fixed-fps 60`, native debug library. Other agents were using the PC, so the times are not timing
evidence. The commits are named in PROGRESS by the lead (the SHAs are in the agent's report).

**Built.**

- **Hive Lens, R18 and R19.** The Lattice is a beat kind of the shared scheduler (`BossBeatKinds.LENS_LATTICE`, a
  named beat `lattice` in `data/bosses/hive_lens.tres` `beats`). Phase 2 plays Lattice then Gaze, phase 3 the fast
  Gaze then Lattice (the Gaze as an ATTACK beat), the first 3 s into the phase, a 3 s calm, a 6 s gap after the first
  round (OQD2). The only light attack is Lens Flare. The Lattice's own clock is gone: `lattice_first_seconds`,
  `lattice_every_seconds`, `calm_seconds`, `lattice_holds`, `hl_phase`, `hl_due`, `hl_end`, `hl_gaze_end`. From the
  glass's phase no Focus Beam starts if the Lattice is due before the beam and its 6 s of glass are over (OQD3).
  R20 is kept.
- **Hollow Crown, R21 and R22.** Kept. The Prism's rotation stays her own (OQD7). No code changed.
- **The Fallen, R23.** The cause was **hit-stop**, not the HP-gate cast. `World._step` returns early on a frozen tick
  (`freeze_ticks > 0`). `w.tick` still counts on, so the window's clock (a pure function of the tick) moves too. But
  `FinalPace.advance`, where the window waits for a remembered mechanic, does not run. The wait kept the warning
  one tick ahead, so the frozen ticks of a hit let it in mid-mechanic. Probe (`build/probe/test_fallen_probe.gd`,
  not committed; the ignores bot of `test_fallen_bots.gd`, Gun and Blade, seeds 5 to 7, the full fight), ticks with a
  mechanic and a window or warning at once:

```
before: gun 5: 0, gun 6: 16, gun 7: 564, blade 5: 113, blade 6: 622, blade 7: 601
one-tick catch-up: 0, 4, 4, 14, 44, 40
FREEZE_CAP_TICKS + 1 margin (built): 0, 0, 0, 0, 0, 0
```

  The first fix (put back a warning that crept in) still let up to 8 frozen ticks of warning show. The built fix keeps
  the warning more than `FREEZE_CAP_TICKS` (8) ticks ahead while the mechanic holds it. The window and the mechanics
  were not put on the shared scheduler (OQD6). R24 is kept.

### Tests (`test_boss_beats.gd`, Seeds.count(1000) = 200)

The Lens runs 30 s a seed, phases 2 and 3 in turn. The Fallen runs 30 s a seed, Gun and Blade in turn, from just above
its 66 % or 33 % gate. `first` is [seeds it came in, earliest, median, latest] tick into the phase.

```
    hive_lens beats: 200 seeds x 1800 ticks, phases [1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "lattice": 121772, "gaze": 31598, "gaze_fast": 79542 }, "first": { "lattice": [200, 227, 1218, 1222], "gaze": [100, 1155, 1155, 1159], "gaze_fast": [200, 286, 1751, 1769] } }
    fallen beats: 200 seeds x 1800 ticks: { "overlaps": 0, "windows": 200, "mechanics": 200, "gate_casts": 200, "kinds": { 1: 48, 3: 52, 2: 47, 4: 53 } }
Tests 1 / Passing 1 (the Lens, after the fix below); the full file: 7 tests, the other 6 passing
```

`broken` also counts a web rising over burnt glass and a Focus Beam started under R18's rule: 0. The first run of the
Lens test counted 100 `heavy_in_hold`. All of them came at the phase-3 kneel's entry attack, in phase-2 seeds that
crossed into phase 3. The test compared against the seed's first phase. It now reads the boss's phase. This is a test
fix; nothing in the sim changed.

**Every mechanic in a short fight: NOT MET for the Hive Lens.** In phase 2 the Lattice comes at 3.8 s (median), the
Gaze at 19.3 s. In phase 3 the fast Gaze comes at 4.8 s, the Lattice at 20.3 s. Step 29's shortest Blade phases are
about 10 to 13 s, so a fast kill sees only the first beat of each phase. The audit's order with a 12 s Lattice and a
12 s Gaze cannot fit both. Not retuned (OQD5).

### Bots (asserts not edited; NOT MET as printed)

```
LENSBOT| weapon=gun over 3 seeds: plays { "ticks": 15337, "hp_lost": 2898, "strand": 0, ... }, ignores { "ticks": 15559, "hp_lost": 3230, "strand": 40, ... }
LENSBOT| weapon=blade over 3 seeds: plays { "ticks": 8692, "hp_lost": 705, "strand": 45, ... }, ignores { "ticks": 7576, "hp_lost": 723, "strand": 120, ... }
    [Pending]:  NOT MET, ignoring is 20 % slower or costs 30 % more HP: gun: ignoring took 15559 ticks and 3230 HP, playing 15337 ticks and 2898 HP; blade: ignoring took 7576 ticks and 723 HP, playing 8692 ticks and 705 HP
FALLENBOT| weapon=gun over 3 seeds: plays { "ticks": 18946, "hp_lost": 4700, ... }, ignores { "ticks": 20762, "hp_lost": 5574, ... }
FALLENBOT| weapon=blade over 3 seeds: plays { "ticks": 13505, "hp_lost": 3726, ... }, ignores { "ticks": 14453, "hp_lost": 4068, ... }
    [Pending]:  NOT MET, ignoring is at least 10 % slower or costs at least 30 % more HP: gun: ignoring took 20762 ticks and lost 5574 HP (340 to the mechanics), playing 18946 ticks, 4700 HP (166); blade: ignoring took 14453 ticks and lost 4068 HP (210 to the mechanics), playing 13505 ticks, 3726 HP (84)
    [Pending]:  NOT MET, a card is taken in every fight: none in gun seed 5, gun seed 6, gun seed 7, blade seed 5, blade seed 6, blade seed 7
```

Batch run: `test_lens_lattice`, `test_lens_bots`, `test_lens_views`, `test_fallen_remembered`, `test_fallen_bots`,
`test_fallen_theft`, `test_final_pace`, `test_prism`, `test_prism_last`, `test_colossus`, `test_nemesis`,
`test_final_boss`. Result: `Tests 182, Passing 177, Failing 2` (and the pending NOT MET lines). The two failing tests
are about pace and HP numbers that this part did not touch:

```
[Failed]: [40.1] expected to be >= than [40.128]:  absurd blade (Chain Blast + Double Slash + On Hit x2 Lv 5, loop 3), seed 23, body 0: never under 40.1 s (40.1 s)   (test_final_pace.gd:138, body 0 = the Colossus)
[Failed]: [3465] expected to equal [3938]:  120 s × sqrt(30 / 100), in ticks (the integer root: 0.547)   (test_prism.gd:565; 3465 = 3938 × 0.88)
[Failed]: [1657] expected to equal [1883]   (test_prism.gd:569)
```

3465 is 3938 × 0.88, which matches step 29's 12 % cut of the pace. Body 0 is the Colossus, which has no mimic windows.
They were not run on the base: NOT YET RUN there.

Reachable: `tests/e2e/test_e2e_boss_signatures_2.gd` (the Lens's Gaze, feeding and Lattice drawn in `main.tscn`): `Tests 5, Passing 5`.

Goldens, content and arch: `-gdir=res://tests/golden,res://tests/content,res://tests/arch`: `Tests 195, Passing 195`.
No golden file changed. The state hash of a Hive Lens fight and of a Fallen fight with hit-stop changed, on purpose (the
Lens's `beat_*` block replaces `hl_phase`/`hl_due`/`hl_end`/`hl_gaze_end`; the Fallen's `fl_delay` grows sooner).

### Tests changed on purpose

- `test_lens_lattice.gd`:
  - The data test reads the beat order, not the Lattice's own clock.
  - The rules test drops the removed keys and adds "no Lattice beat before its phase".
  - "cast on its clock" became "cast as its beat": due 3 s in, then the Gaze next after the calm.
  - The hold test: Petal Bloom is now held too, Lens Flare alone allowed, and the Gaze follows as the beat.
  - The rhythm test reads the calm from the beats.
- `LensLab.no_lattice` also takes the rhythm away (used by `test_lens_lattice` and `test_lens_views`).

### Not done in this part

- The reachable e2e reading the beat order from `main.tscn` (§5): NOT YET RUN.
- Whether these fights read as one beat at a time and feel good: `OWNER ONLY`.
# Part two: the Clockwork Judge, the Twin Wardens and the Foundry (Step 30c)

**Build.** Branch `v0125-beats2`: Step 30c is the one commit on top of `5c94fbd9`. Machine: the
owner's PC, Windows, Godot 4.7.2, `--headless --fixed-fps 60`, native debug library. Another agent ran Godot at the
same time, so no time here is timing evidence.

**Built.** R9–R17 as written, with the defaults of OWNER_QUESTIONS OQC1–OQC8:

- **Judge (R9, R10):** orders `[Echo, Time Wave]`, `[Time Wave, Echo, Bell, Echo]`, `[Bell, Echo, Time Wave]`, a 3 s
  calm and a 2 s gap; light: the phase's Gear Spiral. The echo's 10 s cadence, the Time Wave's 25 s clock and the
  Bell's 20 s clock are gone (the Bell is beat `JUDGE_BELL`: cast, tolls and the Bell's Verdict). Fields stay ambient.
- **Twin Wardens (R11–R14):** the rest bolt waits through the leader's charge, Overhead and Sword Lane and through any
  beat (its clock is held back a tick at a time). Phase 2 `[Mirror Ward, Shadow Swords, Crossfire]`, light Orb Volley
  and Blink; the Shadow Swords beat lasts while its rift pools burn (`hazards_last`). Phase 3 `[ward, ward_charge]`
  (beats `TWIN_WARD`, `TWIN_CHARGE`), the ward-breaking charge off its random clock; Through the Rift waits for the
  beat running and is a beat of its own (`TWIN_RIFT`). The scheduler holds both bodies of the pair. R14: no change.
- **Foundry (R15–R17):** phase 2 `[plate]` with a 17 s gap (light Furnace Waves); no Bomb Launch while the plate's
  drone lives; Bomb Launch at most 3 drones (was 4). Phase 3 `[Overpressure, Molten Flood]`, light Bomb Launch.
  Overpressure waits for a safe slab without holding the boss, and holds it from 2 s before a pool cools into a slab;
  it also waits while a meltdown step glows, and the meltdown holds still while it runs.

## 7. No two big beats at once (`test_boss_beats.gd`, 200 seeds, 14 s from the kneel)

```
    clockwork_judge beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "echo": 19792, "time_wave": 8285, "bell": 21582, "verdict": 3104 }, "seen": { "0": { "echo": 67, "verdict": 32, "time_wave": 32 }, "1": { "time_wave": 67, "echo": 67 }, "2": { "bell": 66 } }, "seeds": { "0": 67, "1": 67, "2": 66 } }
    twin_wardens beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "crossfire": 22465, "mirror_ward": 4087, "shadow_swords": 15343, "ward": 4290, "ward_charge": 11520 }, "seen": { "0": {  }, "1": { "crossfire": 67, "mirror_ward": 67, "shadow_swords": 67 }, "2": { "crossfire": 66, "ward": 66, "ward_charge": 66 } }, "seeds": { "0": 67, "1": 67, "2": 66 } }
    foundry beats: 200 seeds x 840 ticks, phases [1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "slag_fountain": 57437, "plate": 9000, "meltdown": 15400, "firestorm": 2588, "overpressure": 4920 }, "seen": { "1": { "slag_fountain": 100, "plate": 100 }, "2": { "meltdown": 100, "firestorm": 14, "slag_fountain": 83, "overpressure": 41 } }, "seeds": { "1": 100, "2": 100 } }
```

The Gatekeeper's and the Warlord's lines in the same run were identical to section 2 (72000/21000; 29398/6767/39600).
The extra rules checked: the rest bolt never cast while it waits; no Bomb Launch while the plate's drone lives; no
meltdown step during Overpressure (all in `broken`: 0).

**Every mechanic in a short fight: NOT MET for two bosses.** In 14 s the Judge's phase 1 showed its Time Wave in 32 of
67 seeds, phase 2 no Bell and phase 3 neither Echo nor Time Wave (the echo beat lasts about 4 s; with the calms a
round of three or four beats is 20–30 s). The Foundry's phase 3 showed Overpressure in 41 of 100 and its Molten Flood
in none: this lab starts phase 3 with no pool on the floor, so Overpressure waits up to 20 s for a slab. The Twin
Wardens showed every beat of phases 2 and 3 in every seed (Through the Rift needs its HP mark: not in 14 s). Nothing
was retuned for these.

## 8. Ignoring still costs (bots, 3 seeds; base `5c94fbd9` → Step 30c)

| Bot | Base: plays / ignores HP | 30c: plays / ignores HP |
|---|---|---|
| Judge, Gun | 1322 / 4706 | 1368 / 4860 |
| Judge, Blade | 376 / 871 | 51 / 276 |
| Twins, Gun | 4558 / 8370 | 3975 / 9039 |
| Twins, Blade | 824 / 830 (NOT MET) | 532 / 740 (met) |
| Foundry, Gun | 2566 / 4538 | 2220 / 5707 |
| Foundry, Blade | 871 / 728 (NOT MET) | 622 / 630 (NOT MET) |

```
[Pending]:  NOT MET, ignoring the forge is clearly slower and costs clearly more: blade: the forge cost ignoring 40 HP, playing 38 HP; blade: ignoring took 7374 ticks, playing 7445 ticks
```

`test_foundry_forge` "most last phases see an Overpressure": 49 of 60 (`FORGE| seeds=60 with_overpressure=49
casts=67`; it asks for more than 48). With a held 2 s wait it was 0 of 60, and with an unheld wait but no look-ahead
34 of 60, which is why the wait no longer holds the boss (OQC8).

## 9. Tests changed on purpose

- Labs that hush a boss (`JudgeLab.hush`, `only_wave`, `TwinsLab.hush`, `ForgeLab.hush`, the Judge tests' and views'
  own hush) also drop its rhythm, so their mechanics run on their own clocks, as for a boss without beats.
- `test_clockwork_judge`: the echo comes as a beat (first about 3 s in, once a round, 10–20 s apart), not every 10 s.
- `test_judge_time`: the Time Wave comes after the echo as its beat, two or more in 40 s (was exactly two at 8 s and
  33 s).
- `test_twins_tweaks`: the ward-breaking charge's clock test drops the rhythm (the beat is checked in
  `test_boss_beats`).
- `test_twin_wardens_roles`: the bolt-every-4-s test keeps the leader idle (a bolt now waits out the leader's swings).

## 10. Goldens and content (Step 30c)

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/golden,res://tests/content -ginclude_subdirs -gexit
Tests               187
Passing Tests       187
exit=0
```

No golden file changed. The state hash of a Judge, Twin Wardens or Foundry fight changed, on purpose (their rhythm's
`beat_*` block, the held-back bolt clock, the meltdown clock held under Overpressure). Also run, green: the Judge,
Twins and Foundry unit and view files (203 tests: 201 passed before the two fixes above, both then green), and the
three bot files plus `test_twin_wardens_roles` (18 tests, 17 passed, 1 pending: the Foundry Blade NOT MET line).

Not done: the reachable e2e per boss family (§5), NOT YET RUN. Whether the fights read one beat at a time: `OWNER ONLY`.

# Part four: the owner's changes to the Brood Mother and the Twin Wardens (Step 30g)

**Build.** Branch `v0125-30g`, one commit on top of `1cdfe4d5`. Machine: the owner's PC, Windows, Godot 4.7.2,
`--headless --fixed-fps 60`, native debug library. No time here is timing evidence. OWNER_QUESTIONS OQB4, OQE1, OQC3,
OQC4 (the owner's answers).

**Built.**

- **Brood Mother.** The swarm cap is gone (data and code: `swarm_cap`), so an Egg Storm or Brood beat goes through
  with any number of eggs and hatchlings on the floor. Brood is second in every phase's order: `[Egg Storm, Brood,
  Burrow]`, `[Egg Storm 5, Brood 4, Leap Chain, Burrow]`, `[Egg Storm 5, Brood 4, Leap Chain, Burrow 2]`. The beat hit
  that cost a Gun hero 50 of 100 HP was Burrow (the plays bot) and Leap Chain (the ignores bot; the base run's
  per-hit print). Leap Chain, Burrow and Burrow 2 now deal 36 (were 50; a starting value), so they are under 40 % on
  floors 1 and 2 (×1.1: 39); a loop's ×1.2 takes them over again. At 36 a hit no longer kills in 2, so their class is
  `medium` (3 hits) instead of `big`; their recovery and weak-point window are unchanged. The single Leap (a light
  attack, not a beat) still deals 50. Blade speed: no change.
- **Twin Wardens.** The rest bolt fires every 4 s whatever the leader does (`BossTwin.bolt_waits` removed). Crossfire
  stays the third beat of phase 2's order; only the wait is removed (`hazards_last`, data and code), so Shadow Swords'
  beat ends with its strike and Crossfire may come while its pools burn: the least code. Every normal attack of both
  bodies is light in phases 2 and 3 (phase 2: Orb Volley, Rune Ring, Blink; phase 3: Sword Combo, Chain Sweep,
  Overhead, Crossfire, Orb Volley, Rune Ring, Blink, Shadow Swords), so they run during each other's beats and holds.
  Kept: the beats never overlap each other (the whole ward, its breaking charge and Through the Rift each wait for the
  beat running), and the ward-breaking charge is not light. The phase-1 charge keeps its own clock (OQC4).

## 11. The beats (`test_boss_beats.gd`, 200 seeds, 14 s from the kneel)

```
    brood_mother beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "egg_storm": 10117, "brood": 3619, "egg_storm_5": 25669, "brood_4": 5189, "leap_chain": 11267 }, "first": { "egg_storm": [67, 268, 268, 444], "brood": [67, 599, 599, 775], "egg_storm_5": [133, 2, 2, 2], "brood_4": [133, 375, 375, 375], "leap_chain": [133, 738, 754, 778] }, "seen": { "0": { "egg_storm": 67, "brood": 67 }, "1": { "egg_storm_5": 67, "brood_4": 67, "leap_chain": 67 }, "2": { "egg_storm_5": 66, "brood_4": 66, "leap_chain": 66 } }, "seeds": { "0": 67, "1": 67, "2": 66 } }
    twin_wardens beats: 200 seeds x 840 ticks, phases [0, 1, 2]: { "overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": { "crossfire": 10519, "mirror_ward": 4087, "shadow_swords": 6767, "ward": 4290, "ward_charge": 10967 }, "first": { "crossfire": [67, 2, 2, 2], "mirror_ward": [67, 371, 371, 371], "shadow_swords": [67, 612, 612, 612], "ward": [66, 226, 226, 226], "ward_charge": [66, 510, 594, 599] }, "seen": { "0": {  }, "1": { "crossfire": 67, "mirror_ward": 67, "shadow_swords": 67 }, "2": { "ward": 66, "ward_charge": 66 } }, "seeds": { "0": 67, "1": 67, "2": 66 } }
```

Brood now comes in every seed of every phase in 14 s (section 2: never). The Wardens' count of overlaps is now only
among the beats kept apart (Shadow Swords' pools and phase 3's normal Crossfire and Shadow Swords no longer count).

## 12. Ignoring still costs (bots, 3 seeds; base `1cdfe4d5` → Step 30g; asserts not edited)

| Bot | Base: plays / ignores | 30g: plays / ignores |
|---|---|---|
| Brood, Gun (beat HP) | 1496 / 1320 (NOT MET) | 810 / 1134 (met) |
| Brood, Blade (beat HP) | 550 / 552 (NOT MET) | 418 / 552 (met) |
| Brood, Gun (most one beat hit) | 50 in all 6 fights (NOT MET) | 36 at most (met) |
| Twins, Gun (HP) | 3975 / 9039 | 3975 / 8740 |
| Twins, Blade (HP) | 532 / 740 | 508 / 812 |

Still NOT MET, as printed: "every mechanic is seen in every fight". Gun fights now see Brood and Brood 4 in all six
fights; Burrow 2 is unseen in five of six. The Blade fights (about 34 s) still end before Leap Chain, Burrow and
Brood, which the owner accepts.

## 13. Tests changed on purpose (Step 30g)

- `test_boss_beats`: the Brood Mother's swarm-cap rule is gone, and the test now asserts that Egg Storm and Brood come
  in both versions. The Wardens' rest-bolt-waits rule is gone. Their overlap check covers only the beats kept apart:
  phase 2's Mirror Ward, Shadow Swords and Crossfire strikes, and phase 3's whole ward, charge and rift.
- `test_twin_wardens_roles`: the bolt-every-4-s test no longer keeps the leader idle. In "phase three both alternate",
  the two bodies' start counts may now differ by 2 (was 1). In 40 s that was 10 / 11 at the base and is 10 / 12 now:
  the beats start outside the turns, and the violet's normal attacks now run during them. "Never both at once" is
  still 0.
- `test_boss_pace`: 20 big attacks (was 23): Leap Chain, Burrow and Burrow 2 are medium.

## 14. Runs (Step 30g)

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=<test_boss_beats, test_brood_mother_bots, test_twins_bots, test_twin_wardens_roles, test_twin_wardens, test_twins_apart, test_twins_tweaks> -gexit
Tests                70
Passing Tests        68
Failing Tests         1      (test_twin_wardens_roles "they take turns": 2 <= 1; then changed, above)
Risky/Pending         1      (the Brood bots' "every mechanic seen" NOT MET line)
exit=1
godot ... -gtest=res://tests/unit/sim/test_twin_wardens_roles.gd -gexit      (after the change)
Tests                12
Passing Tests        12
exit=0
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/golden,res://tests/content -ginclude_subdirs -gexit
Tests               187
Passing Tests       187
exit=0
```

No golden file changed. The state hash of a Brood Mother or Twin Wardens fight changes, on purpose. Not run: e2e,
seams (the lead's). Whether the fights feel right: `OWNER ONLY`.
