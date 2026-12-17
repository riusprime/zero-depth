# ATTACK_FORMS_DPS: the attack forms measured side by side (v0.12.5 Step 38, P11)

**Question (owner, P11).** Is Void really weaker than Wisp? Is Wave weak now? The owner's target: Void is tier S, Wave
is strong again, Wisp is not far above the others. This step measures only. Nothing in `data/` or `src/` changed.

**Build.** Base `57a8f68a`, plus the new script `scripts/sims/attack_forms_dps.gd` (committed with this doc). Owner's
PC, Windows, Godot 4.7.2, native debug library copied from the lead's worktree (scons is not installed here),
`--headless`. Everything below counts sim ticks, so the machine's load does not change any number.

## Method (the script's header has the full rules)
- **Builds.** The runner with the Gun and one form card at level 1 (or the Blade, for reference), plus 0, 3 or 6
  **Damage** stat cards (Rare, +15 % each, additive). These are the "power cards". Same builds for every form.
- **World.** Built like the Playground's (`PlaygroundScenario`: one walled room, every wand slot, heat on). The hero
  can't be hurt. The enemy and boss tables are scaled by `RunState.scale_enemies` / `scale_bosses` for **floor 2 of
  loop 1 or loop 2**. The danger tier and the hidden catch-up are left out, because they scale every form alike.
- **Three fights per case:**
  - **IDEAL:** one standing dummy 3 m away with huge HP, heat off, 10 s. This is the form's paper DPS on one target.
  - **BOSS:** the real Gatekeeper, with its AI, moves and phases. Heat on, 30 s cap.
  - **PACK:** a real mixed pack: 4 Dust Mites, 2 Swarmers, 2 Chargers, Needle, Sniper, Arc Caster. It is scattered
    5-9 m out by the seed, heat on, 30 s cap.
- **Seeds.** 20 per case (the world seed and the pack scatter), so 20 BOSS and 20 PACK fights per form, power and loop.
- **Input.** The hero aims at the nearest enemy (no lead) and keeps the form's range (walks in past it, backs off
  when much closer). SHOOT is held throughout. The Lance holds until the charge is full, then lets go. The Blade
  presses Primary every tick. No dash, vent or Skill.
- **Landed** = the `amount_applied` of the player's DAMAGE events. **Overkill** = (amount − applied) / amount.
  **Eff** = the fight's median DPS / IDEAL DPS. It folds misses, range, heat stalls and overkill into one number
  (it can go above 1 on a big body that one shot crosses twice).
- **Limits.**
  - No Shield Bearer. The hero never walks round a shield, so its front stalled the frontal forms in a first try.
    That is a bot artefact, so it was removed.
  - A scripted hero is not a player: no dodging and no positioning skill. Read the numbers relatively.
  - Pack DPS on loop 1 is capped by the pack's small HP (327 in total), so clear time is the better loop-1 figure.
  - "clear_s med" is the median over the fights that cleared. When few cleared (for example 6/20), the true median
    is above the 30 s cap.

## Commands
```
export APPDATA=C:/Users/extri/Desktop/zerodepth/appdata-s38
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20
# the dry runs (in memory, data/ untouched):
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=wave "tweak=gun_wave:life_ticks:108" tag=_dry_wave_range
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=wave "tweak=gun_wave:life_ticks:108;gun_wave:damage:8000" tag=_dry_wave_both
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=void "tweak=gun_void:damage:4000;gun_void:void_tick_ticks:24" tag=_dry_void_slow
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=wisps "tweak=gun_wisps:wisp_permille:600" tag=_dry_wisps
```
Exit code 0 every time. The determinism check (the first pack fight run twice, world hash) printed `MATCH`. The main
run took 1913.7 s of wall time. The raw files are in `build/attack_forms_dps*.txt` (not tracked).

A first dry run used the `.tres` names (`life_seconds`, `void_tick_seconds`). Those match no compiled op, so its
numbers were the same as the base run. It was discarded and rerun with the compiled names above.

Raw excerpt (`build/attack_forms_dps_raw.txt`, 2431 lines; mode 1 = BOSS, 2 = PACK):
```
void p3 L1 seed 1000 mode 1: landed 1848 raw 1891 hp 1848 ticks 1429 done 1429 hits 92 no_num 0 stall 72 kills 1 alive
void p3 L1 seed 1000 mode 2: landed 327 raw 377 hp 327 ticks 482 done 482 hits 26 no_num 0 stall 0 kills 11 alive
wave p3 L2 seed 1000 mode 1: landed 1480 raw 1480 hp 6468 ticks 1800 done -1 hits 27 no_num 0 stall 122 kills 0 alive 6@2.7m
wave p3 L2 seed 1000 mode 2: landed 1080 raw 1231 hp 1151 ticks 1800 done -1 hits 28 no_num 0 stall 122 kills 10 alive 17@4.0m
wisps p3 L1 seed 1000 mode 1: landed 1657 raw 1664 hp 1848 ticks 1800 done -1 hits 225 no_num 0 stall 122 kills 0 alive 6@3.2m
```

## The table (summary output, 3 power cards; the full 0/3/6 table is below)
| Form | Ideal DPS | Boss DPS med L1 / L2 | Boss eff L1 | Pack clear s L1 (n) | Pack clear s L2 (n) | Pack DPS med L2 | Overkill % L1 | Mean hit number |
|---|---|---|---|---|---|---|---|---|
| Seekers | 66 | 80 / 93 | 1.21 | 7.0 (20/20) | 13.9 (20/20) | 83 | 2.7 | 6.6 |
| Void | 51 | 77 / 79 | 1.50 | 7.0 (20/20) | 16.7 (20/20) | 70 | 4.0 | 14.8 |
| Glaive | 53 | 72 / 115 | 1.36 | 9.4 (20/20) | 18.9 (20/20) | 64 | 5.1 | 18.1 |
| Wisps | 78 | 55 / 63 | 0.71 | 6.2 (20/20) | 16.7 (20/20) | 69 | 1.9 | 6.7 |
| Rune Explosion | 55 | 43 / 51 | 0.79 | 6.8 (20/20) | 16.5 (20/20) | 70 | 25.7 | 62.2 |
| Lance | 50 | 41 / 47 | 0.82 | 12.7 (20/20) | 20.0 (20/20) | 63 | 31.1 | 85.6 |
| Orbs (no form card) | 49 | 38 / 40 | 0.77 | 9.4 (20/20) | 25.8 (20/20) | 45 | 2.6 | 7.4 |
| Wave | 50 | 43 / 46 | 0.85 | 17.4 (20/20) | 28.0 (6/20) | 37 | 22.2 | 46.0 |
| Laser | 55 | 32 / 39 | 0.58 | 24.2 (19/20) | 27.2 (1/20) | 32 | 50.5 | 136.6 |
| Blade (reference) | 205 | 72 / 76 | 0.35 | 6.0 (20/20) | 9.8 (20/20) | 119 | 10.5 | 29.4 |

The Gatekeeper died within 30 s only on loop 1 (Void 20/20 at 24.4 s, Seekers 20/20 at 24.0 s, Glaive 14/20 at 25.3 s,
Blade 19/20 at 25.8 s, Wisps 1/20; the others 0/20). On loop 2 its HP is 6468 and no form killed it in 30 s.

## Tier reading
The score is the mean of four ratios to the plain Orbs at 3 power cards: boss DPS on L1 and on L2, and pack clear
speed (Orbs' clear time / the form's) on L1 and on L2. Where few packs cleared, the 30 s cap is used. The Blade is
left out: the hero can't be hurt, and that flatters melee.

| Tier | Forms (score) |
|---|---|
| S (≥ 1.7) | Seekers 1.91, Glaive 1.78, **Void 1.72** |
| A (1.3-1.7) | **Wisps 1.52**, Rune Explosion 1.34 |
| B (1.0-1.3) | Lance 1.07, Orbs 1.00 |
| C (< 1.0) | **Wave ~0.92**, Laser ~0.77 |

The order holds at 0 and 6 power cards (full table below). Void, Seekers and Glaive stay on top at every power. Wave
and Laser stay last against packs at every power.

## Where each owner target stands
- **Void tier S: already met in the sim.** Void is third of nine Gun forms, a whisker behind Glaive. On a moving boss
  it is near the top (1.5× its paper DPS, because the aura hits a big body many times). It is among the fastest
  at clearing packs (loop 1: 7.0 s; only Wisps 6.2 s and Rune 6.8 s are faster). So the sim doesn't show a weak Void. The owner's sense that "the damage didn't quite
  affect the enemies" fits how its damage reads:
  - Every Void hit does produce a number and a flash. `DamageNumbers` and `HitFeel` show both for every non-DOT
    DAMAGE event with amount > 0. Void's hits carry no DOT tag: 0 % of them get no number, the same as every form.
    The kill burst is the shared KILL burst.
  - But the damage arrives as many small ticks: about 15 per hit at 3 power cards, against 62 for Rune Explosion
    and 86 for Lance. It looks like chip damage, not a strong hit.
  - The run the owner played also had fewer power cards. At 0 cards Void's boss DPS is 53, against 97 at 6 cards.
  - No shot was taken: the counts showed nothing missing.
- **Wave strong again: not met. Wave is C tier.** Its single-target numbers are near the Orbs. Against packs it is
  the slowest form but one (L2: 6/20 packs cleared in 30 s). The cause is range. Its flight is 54 ticks at 6 m/s,
  so 5.4 m: half an orb's flight (cut in an earlier version "so the Void stays the crowd top"). Each wave only meets
  what is directly ahead, close in.
- **Wisps not far above the others: met.** Wisps has the highest paper DPS (78 at 3 cards: 3 wisps × 80 % of an orb
  every 0.6 s, on top of the orbs). But it lands only 0.7-0.8 of it, because the wisps' small orbs miss moving
  targets. In real fights it sits in A, below Void, Seekers and Glaive. Its 8-10 small hits a second may make it
  *feel* stronger than it is.
- **Not asked, but seen:** Seekers is the strongest Gun form in every column. Laser is last against packs (a 3 s
  period, and 50 % of its damage is overkill).

## Proposals (only proposals; dry runs in memory, 20 seeds, 3 power cards; `data/` unchanged)
| # | Change (one family: the form's own card) | Dry-run result | Reading |
|---|---|---|---|
| W1 | Wave flight back to an orb's: `gun_wave.tres` `life_seconds` 0.9 → 1.8 (10.8 m) | Pack clear L1 17.4 → **7.5 s**, L2 28.0 (6/20) → **20.1 s (20/20)**; boss unchanged (43 / 46) | Wave C → about A (on packs it would be close to Rune and Glaive). The smallest change. |
| W2 | W1, plus Wave damage ×6 → ×8 (`damage` 6000 → 8000) | Pack clear L1 **5.0 s**, L2 **13.6 s** (the fastest of all forms); boss 54 / 61 | Wave to S on packs ("very strong" again). It would pass Void as the crowd form. |
| V1 | Void hits half as often and twice as hard: `damage` 2000 → 4000, `void_tick_seconds` 0.2 → 0.4 | Ideal 51 → 52 (the same on paper); mean number 14.8 → **29.6**; boss L1 77 → **92**, clear L1 7.0 → **5.9 s**, L2 16.7 → **13.4 s** | The hits read as twice as big. It is also a real +15-25 % buff in fights, because a passing shot's first hit is bigger. Void would be clear S, level with Seekers. |
| P1 | Wisps 80 % → 60 % (`wisp_permille` 800 → 600) | Boss 55 → 54; pack clear L1 6.2 → 8.7 s, L2 16.7 → 17.5 s | **Not recommended.** Wisps already meets the target. |

If both W2 and V1 went in, Void would stop being the crowd top. W1 + V1 keeps the order the earlier version chose
(Void ahead of Wave on packs) and still lifts both. A presentation-only option for Void (no balance change) would be
to group a shot's aura ticks on one enemy into a single rising number. That would be a G2 mockup, not data.

## Full table (summary output, raw paste)
```
form | power | loop | ideal_dps | boss_dps p10/med/p90 | boss_ttk_s med (killed/n) | boss_eff | pack_dps p10/med/p90 | pack_clear_s med (cleared/n) | pack_eff | overkill% | stall% | hits/s | no_number% | mean_number
orbs | 0 | 1 | 34 | 23/27/31 | — (0/20) | 0.80 | 24/25/29 | 13.3 (20/20) | 0.74 | 3.0 | 4.7 | 5.4 | 0.0 | 5.2
orbs | 0 | 2 | 34 | 25/28/31 | — (0/20) | 0.84 | 34/36/40 | 28.8 (4/20) | 1.08 | 1.0 | 6.6 | 6.9 | 0.0 | 5.3
orbs | 3 | 1 | 49 | 31/38/43 | — (0/20) | 0.77 | 34/35/41 | 9.4 (20/20) | 0.71 | 2.6 | 5.2 | 5.3 | 0.0 | 7.4
orbs | 3 | 2 | 49 | 36/40/44 | — (0/20) | 0.81 | 41/45/48 | 25.8 (20/20) | 0.93 | 1.7 | 5.8 | 6.0 | 0.0 | 7.6
orbs | 6 | 1 | 64 | 44/50/54 | — (0/20) | 0.78 | 35/35/37 | 9.3 (20/20) | 0.55 | 4.3 | 5.2 | 4.5 | 0.0 | 9.7
orbs | 6 | 2 | 64 | 48/54/59 | — (0/20) | 0.85 | 56/62/66 | 18.9 (20/20) | 0.97 | 2.2 | 6.6 | 6.3 | 0.0 | 10.2
laser | 0 | 1 | 38 | 21/21/30 | — (0/20) | 0.55 | 12/14/14 | 24.2 (19/20) | 0.36 | 43.4 | 5.9 | 0.4 | 0.0 | 94.1
laser | 0 | 2 | 38 | 21/27/32 | — (0/20) | 0.71 | 22/30/33 | — (0/20) | 0.78 | 20.9 | 6.8 | 0.5 | 0.0 | 93.4
laser | 3 | 1 | 55 | 25/32/41 | — (0/20) | 0.58 | 12/14/14 | 24.2 (19/20) | 0.25 | 50.5 | 5.9 | 0.4 | 0.0 | 136.6
laser | 3 | 2 | 55 | 30/39/47 | — (0/20) | 0.71 | 27/32/37 | 27.2 (1/20) | 0.58 | 27.3 | 6.7 | 0.4 | 0.0 | 136.7
laser | 6 | 1 | 72 | 27/38/41 | — (0/20) | 0.52 | 12/14/14 | 24.2 (19/20) | 0.19 | 57.0 | 5.9 | 0.4 | 0.0 | 179.1
laser | 6 | 2 | 72 | 40/52/61 | — (0/20) | 0.72 | 27/38/42 | 27.2 (9/20) | 0.53 | 31.5 | 6.3 | 0.4 | 0.0 | 180.4
void | 0 | 1 | 36 | 50/53/60 | 29.0 (2/20) | 1.49 | 26/34/37 | 9.8 (20/20) | 0.95 | 5.3 | 4.9 | 4.1 | 0.0 | 10.2
void | 0 | 2 | 36 | 56/60/63 | — (0/20) | 1.68 | 43/48/55 | 24.4 (20/20) | 1.35 | 1.3 | 6.0 | 4.7 | 0.0 | 10.5
void | 3 | 1 | 51 | 71/77/80 | 24.4 (20/20) | 1.50 | 38/47/54 | 7.0 (20/20) | 0.92 | 4.0 | 3.8 | 3.5 | 0.0 | 14.8
void | 3 | 2 | 51 | 76/79/90 | — (0/20) | 1.54 | 58/70/81 | 16.7 (20/20) | 1.37 | 2.1 | 6.4 | 4.7 | 0.0 | 15.2
void | 6 | 1 | 67 | 83/97/106 | 19.6 (20/20) | 1.44 | 47/56/64 | 5.9 (20/20) | 0.82 | 6.7 | 4.7 | 3.7 | 0.0 | 19.4
void | 6 | 2 | 67 | 98/107/117 | — (0/20) | 1.59 | 75/85/96 | 14.0 (20/20) | 1.25 | 3.9 | 5.3 | 4.8 | 0.0 | 19.8
lance | 0 | 1 | 35 | 25/27/31 | — (0/20) | 0.77 | 23/26/30 | 12.7 (20/20) | 0.74 | 23.3 | 4.1 | 0.9 | 0.0 | 58.7
lance | 0 | 2 | 35 | 30/32/37 | — (0/20) | 0.92 | 44/46/58 | 24.8 (18/20) | 1.34 | 10.4 | 5.6 | 0.9 | 0.0 | 65.4
lance | 3 | 1 | 50 | 36/41/47 | — (0/20) | 0.82 | 23/26/30 | 12.7 (20/20) | 0.51 | 31.1 | 4.1 | 0.9 | 0.0 | 85.6
lance | 3 | 2 | 50 | 44/47/55 | — (0/20) | 0.93 | 53/63/69 | 20.0 (20/20) | 1.24 | 15.8 | 5.8 | 0.9 | 0.0 | 94.1
lance | 6 | 1 | 66 | 45/52/54 | — (0/20) | 0.78 | 23/26/30 | 12.7 (20/20) | 0.39 | 36.1 | 4.1 | 0.9 | 0.0 | 111.8
lance | 6 | 2 | 66 | 58/62/71 | — (0/20) | 0.93 | 58/69/81 | 16.8 (20/20) | 1.04 | 20.3 | 5.3 | 1.0 | 0.0 | 120.2
rune | 0 | 1 | 38 | 25/30/33 | — (0/20) | 0.80 | 41/41/56 | 7.9 (20/20) | 1.09 | 19.8 | 5.5 | 1.9 | 0.0 | 42.8
rune | 0 | 2 | 38 | 32/35/37 | — (0/20) | 0.93 | 47/50/58 | 23.1 (20/20) | 1.32 | 6.6 | 6.1 | 1.3 | 0.0 | 43.8
rune | 3 | 1 | 55 | 40/43/47 | — (0/20) | 0.79 | 41/48/70 | 6.8 (20/20) | 0.87 | 25.7 | 5.6 | 2.0 | 0.0 | 62.2
rune | 3 | 2 | 55 | 46/51/54 | — (0/20) | 0.93 | 65/70/93 | 16.5 (20/20) | 1.27 | 10.6 | 6.4 | 1.4 | 0.0 | 63.9
rune | 6 | 1 | 72 | 47/54/65 | 28.4 (5/20) | 0.75 | 57/71/93 | 4.6 (20/20) | 0.98 | 25.6 | 5.4 | 2.4 | 0.0 | 81.3
rune | 6 | 2 | 72 | 61/67/72 | — (0/20) | 0.94 | 93/102/114 | 11.2 (20/20) | 1.43 | 11.6 | 4.9 | 1.6 | 0.0 | 82.8
glaive | 0 | 1 | 37 | 47/53/75 | 26.0 (6/20) | 1.45 | 24/25/36 | 12.9 (20/20) | 0.69 | 3.2 | 4.4 | 2.5 | 0.0 | 12.7
glaive | 0 | 2 | 37 | 73/81/106 | — (0/20) | 2.21 | 42/48/56 | 24.1 (20/20) | 1.32 | 2.6 | 6.0 | 4.0 | 0.0 | 12.9
glaive | 3 | 1 | 53 | 53/72/81 | 25.3 (14/20) | 1.36 | 32/35/49 | 9.4 (20/20) | 0.66 | 5.1 | 4.1 | 2.5 | 0.0 | 18.1
glaive | 3 | 2 | 53 | 86/115/144 | — (0/20) | 2.16 | 53/64/70 | 18.9 (20/20) | 1.21 | 2.8 | 6.4 | 3.6 | 0.0 | 18.6
glaive | 6 | 1 | 70 | 59/76/100 | 24.3 (17/20) | 1.09 | 33/36/52 | 9.1 (20/20) | 0.52 | 7.6 | 4.1 | 2.2 | 0.0 | 23.8
glaive | 6 | 2 | 70 | 102/147/172 | — (0/20) | 2.12 | 51/71/85 | 16.9 (20/20) | 1.01 | 2.4 | 6.2 | 3.2 | 0.0 | 24.2
seekers | 0 | 1 | 45 | 60/63/66 | 28.7 (12/20) | 1.38 | 38/40/41 | 8.2 (20/20) | 0.88 | 1.9 | 4.2 | 9.2 | 0.0 | 4.6
seekers | 0 | 2 | 45 | 66/70/76 | — (0/20) | 1.55 | 50/53/55 | 21.8 (20/20) | 1.17 | 0.7 | 6.2 | 11.1 | 0.0 | 4.8
seekers | 3 | 1 | 66 | 70/80/84 | 24.0 (20/20) | 1.21 | 45/47/49 | 7.0 (20/20) | 0.71 | 2.7 | 3.9 | 7.7 | 0.0 | 6.6
seekers | 3 | 2 | 66 | 82/93/109 | — (0/20) | 1.42 | 78/83/87 | 13.9 (20/20) | 1.26 | 1.1 | 5.1 | 12.1 | 0.0 | 7.0
seekers | 6 | 1 | 86 | 82/128/139 | 15.9 (20/20) | 1.48 | 48/53/60 | 6.1 (20/20) | 0.62 | 3.8 | 2.8 | 7.1 | 0.0 | 8.7
seekers | 6 | 2 | 86 | 111/134/148 | — (0/20) | 1.55 | 95/99/103 | 11.6 (20/20) | 1.15 | 1.2 | 4.9 | 11.5 | 0.0 | 9.0
wave | 0 | 1 | 35 | 27/29/32 | — (0/20) | 0.84 | 15/19/32 | 17.4 (20/20) | 0.54 | 17.4 | 6.2 | 1.1 | 0.0 | 31.3
wave | 0 | 2 | 35 | 28/32/33 | — (0/20) | 0.92 | 30/33/35 | 27.4 (1/20) | 0.96 | 12.3 | 6.7 | 1.3 | 0.0 | 31.8
wave | 3 | 1 | 50 | 38/43/47 | — (0/20) | 0.85 | 16/20/35 | 17.4 (20/20) | 0.40 | 22.2 | 6.3 | 1.0 | 0.0 | 46.0
wave | 3 | 2 | 50 | 41/46/48 | — (0/20) | 0.92 | 35/37/45 | 28.0 (6/20) | 0.75 | 6.3 | 6.5 | 1.0 | 0.0 | 44.3
wave | 6 | 1 | 66 | 50/53/61 | — (0/20) | 0.81 | 20/49/81 | 7.6 (20/20) | 0.74 | 23.1 | 5.8 | 1.4 | 0.0 | 62.5
wave | 6 | 2 | 66 | 54/60/63 | — (0/20) | 0.91 | 39/50/59 | 22.9 (19/20) | 0.77 | 9.6 | 5.9 | 1.1 | 0.0 | 57.9
wisps | 0 | 1 | 54 | 37/43/48 | — (0/20) | 0.80 | 34/35/37 | 9.3 (20/20) | 0.66 | 1.8 | 5.2 | 8.2 | 0.0 | 4.6
wisps | 0 | 2 | 54 | 38/45/51 | — (0/20) | 0.84 | 47/52/57 | 22.5 (20/20) | 0.98 | 0.9 | 6.2 | 10.9 | 0.0 | 4.8
wisps | 3 | 1 | 78 | 50/55/61 | 29.4 (1/20) | 0.71 | 37/53/57 | 6.2 (20/20) | 0.69 | 1.9 | 5.4 | 7.6 | 0.0 | 6.7
wisps | 3 | 2 | 78 | 53/63/72 | — (0/20) | 0.81 | 65/69/82 | 16.7 (20/20) | 0.89 | 1.1 | 6.5 | 10.4 | 0.0 | 7.0
wisps | 6 | 1 | 102 | 67/77/87 | 24.5 (20/20) | 0.76 | 54/59/65 | 5.5 (20/20) | 0.58 | 3.4 | 4.0 | 7.7 | 0.0 | 8.8
wisps | 6 | 2 | 102 | 73/79/93 | — (0/20) | 0.78 | 84/86/88 | 13.3 (20/20) | 0.85 | 1.4 | 4.7 | 10.0 | 0.0 | 9.0
blade | 0 | 1 | 141 | 47/52/54 | — (0/20) | 0.37 | 39/49/67 | 7.2 (20/20) | 0.35 | 6.6 | 2.3 | 3.3 | 0.0 | 19.3
blade | 0 | 2 | 141 | 51/54/60 | — (0/20) | 0.38 | 82/92/113 | 12.6 (20/20) | 0.65 | 3.7 | 3.9 | 5.3 | 0.0 | 19.1
blade | 3 | 1 | 205 | 66/72/78 | 25.8 (19/20) | 0.35 | 39/55/68 | 6.0 (20/20) | 0.27 | 10.5 | 1.6 | 2.9 | 0.0 | 29.4
blade | 3 | 2 | 205 | 75/76/86 | — (0/20) | 0.37 | 101/119/137 | 9.8 (20/20) | 0.58 | 3.6 | 3.9 | 4.6 | 0.0 | 27.6
blade | 6 | 1 | 269 | 83/91/102 | 20.5 (20/20) | 0.34 | 45/60/69 | 5.8 (20/20) | 0.22 | 13.7 | 1.9 | 2.8 | 0.0 | 38.1
blade | 6 | 2 | 269 | 94/103/117 | — (0/20) | 0.38 | 116/134/155 | 8.6 (20/20) | 0.50 | 4.7 | 3.0 | 4.2 | 0.0 | 36.6
determinism (first pack fight run twice, world hash): MATCH
wall time 1913.7 s
```

## Owner
- The decision on W1 / W2 / V1 / P1 (or none): `OWNER ONLY`. No data changes until the owner says go.
- Whether Void and Wave *feel* right in play: `OWNER ONLY`.

## Step 38b: after the owner's tuning (D72)
**The owner's decision** (OWNER_TODO D72, PLAYTEST1_FEEDBACK §3 P11): V1 for Void. For Wave: "We could do longer reach
but less damage boost so it is still behind void but we don't only boost reach".

**Data changed** (`data/modifiers/`):
- `gun_void.tres`: `damage` 2000 → **4000**, `void_tick_seconds` 0.2 → **0.4**. Each aura hit is 20 instead of 10
  (bare, level 1), once every 24 ticks instead of 12.
- `gun_wave.tres`: `life_seconds` 0.9 → **1.8** (10.8 m, as far as an orb), `damage` 6000 → **7500**. A bare hit is
  37 instead of 30 (5 × 7500 / 1000, the integer op rounds down).

**Build.** Base `6dc4e04e` plus the two data edits (this step's commit). Owner's PC, Windows, Godot 4.7.2, native
debug library copied from the lead's worktree, `--headless`. Sim ticks only, so the machine's load changes nothing.

### Choosing Wave's damage (dry runs, 20 seeds, loops 1 and 2)
```
export APPDATA=C:/Users/extri/Desktop/zerodepth/appdata-s38b
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=void "tweak=gun_void:damage:4000;gun_void:void_tick_ticks:24" tag=_dry38b_void
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=wave "tweak=gun_wave:life_ticks:108;gun_wave:damage:6500" tag=_dry38b_wave6500
# the same for 7000 and 7500; then, on the edited data (life 1.8 s), at 0 and 6 cards:
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=0,6 forms=wave "tweak=gun_wave:damage:6000" tag=_dry38b_p06_wave6000
# the same for 6500 and 7000
```
Exit code 0 every time; determinism `MATCH` every time.

At 3 power cards (Void with V1: boss 92 / 101, pack clear 5.9 / 13.4 s):

| Wave damage (+ 10.8 m) | Boss DPS L1 / L2 | Pack clear s L1 / L2 | Tier score | Void's lead, worst column |
|---|---|---|---|---|
| 6000 (W1, step 38) | 43 / 46 | 7.5 / 20.1 | 1.20 | — |
| 6500 | 46 / 49 | 7.5 / 17.4 | 1.29 | pack L1: 7.5 vs 5.9 s (Void 27 % faster) |
| 7000 | 49 / 53 | 7.5 / 16.9 | 1.35 | the same |
| **7500 (chosen)** | **51 / 56** | **7.5 / 16.9** | **1.38** | **the same; boss Void +80 %, pack L2 Void 26 % faster** |
| 8000 (W2, step 38) | 54 / 61 | 5.0 / 13.6 | — | Wave ahead on pack L1 (5.0 vs 5.9 s): fails |

**Why 7500:** it is the highest value searched that keeps Wave behind Void in every column at 3 cards with a margin
well above 5 % (the closest is the loop-1 pack: 7.5 s vs 5.9 s). 8000 passes Void on the loop-1 pack. 7500 is clearly
better than reach alone: boss DPS +19 % / +22 %, the loop-2 pack 20.1 → 16.9 s, score 1.20 → 1.38.

**Not met at 0 and 6 cards: the loop-1 pack.** Here Wave clears faster than Void:

| Wave damage | 0 cards: pack clear L1 (Void 8.2 s) | 6 cards: pack clear L1 (Void 5.4 s) |
|---|---|---|
| 6000 (reach only) | 8.8 s (behind) | **5.0 s (ahead)** |
| 6500 | **7.5 s (ahead)** | **5.0 s (ahead)** |
| 7000 | **7.5 s (ahead)** | **5.0 s (ahead)** |
| 7500 (chosen) | **7.5 s (ahead)** | **5.0 s (ahead)** |

At 6 cards the reach alone does it, so no damage rise keeps Wave behind Void there. The cause is the reach, not the
damage. The loop-1 pack has only 327 HP in all, so one 10.8 m wave crossing it kills most of it. The clear time
jumps in steps (7.5 s for every value from 6500 to 7500), so it reads like a threshold. Every other column at 0
and 6 cards still has Void well ahead (boss DPS 65-129 against 35-73; loop-2 pack 19.0 / 10.5 s against
21.1 / 12.2 s). Whether this loop-1 exception is acceptable is the owner's call (`OWNER ONLY`, OWNER_TODO D72b).

### The full table on the edited data
```
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 tag=_38b
```
Exit code 0. Determinism `MATCH`. Wall time 1516.5 s. Raw files: `build/attack_forms_dps_38b.txt` and
`build/attack_forms_dps_38b_raw.txt` (2431 lines, not tracked). Only the Void and Wave rows differ from step 38. Every
other row is identical to the step-38 table above, line for line.

Raw excerpt (mode 1 = BOSS, 2 = PACK):
```
void p3 L1 seed 1000 mode 1: landed 1848 raw 1865 hp 1848 ticks 1045 done 1045 hits 46 no_num 0 stall 72 kills 1 alive
void p3 L1 seed 1000 mode 2: landed 327 raw 522 hp 327 ticks 490 done 490 hits 18 no_num 0 stall 0 kills 11 alive
wave p3 L1 seed 1000 mode 1: landed 1552 raw 1594 hp 1848 ticks 1800 done -1 hits 25 no_num 0 stall 122 kills 0 alive 6@2.7m
wave p3 L2 seed 1000 mode 2: landed 1151 raw 1498 hp 1151 ticks 838 done 838 hits 28 no_num 0 stall 0 kills 11 alive
```

The changed rows (summary output, raw paste):
```
void | 0 | 1 | 36 | 59/65/72 | 26.6 (14/20) | 1.82 | 33/41/53 | 8.2 (20/20) | 1.13 | 7.9 | 4.0 | 2.8 | 0.0 | 20.4
void | 0 | 2 | 36 | 71/75/78 | — (0/20) | 2.08 | 54/61/74 | 19.0 (20/20) | 1.68 | 2.2 | 6.5 | 3.1 | 0.0 | 21.1
void | 3 | 1 | 52 | 81/92/106 | 20.0 (20/20) | 1.77 | 40/56/64 | 5.9 (20/20) | 1.07 | 11.1 | 4.6 | 2.8 | 0.0 | 29.6
void | 3 | 2 | 52 | 95/101/105 | — (0/20) | 1.93 | 71/86/98 | 13.4 (20/20) | 1.65 | 5.0 | 5.6 | 3.2 | 0.0 | 30.3
void | 6 | 1 | 68 | 110/117/134 | 16.2 (20/20) | 1.71 | 52/61/74 | 5.4 (20/20) | 0.90 | 15.1 | 4.4 | 2.8 | 0.0 | 38.8
void | 6 | 2 | 68 | 122/129/141 | — (0/20) | 1.89 | 86/109/118 | 10.5 (20/20) | 1.60 | 6.4 | 5.0 | 3.4 | 0.0 | 39.1
wave | 0 | 1 | 43 | 30/35/39 | — (0/20) | 0.83 | 35/44/51 | 7.5 (20/20) | 1.03 | 18.5 | 5.4 | 2.0 | 0.0 | 38.7
wave | 0 | 2 | 43 | 35/39/41 | — (0/20) | 0.91 | 50/55/63 | 21.1 (20/20) | 1.28 | 4.8 | 6.3 | 1.6 | 0.0 | 36.8
wave | 3 | 1 | 62 | 48/51/58 | — (0/20) | 0.82 | 35/44/51 | 7.5 (20/20) | 0.71 | 26.4 | 5.4 | 2.0 | 0.0 | 56.2
wave | 3 | 2 | 62 | 51/56/60 | — (0/20) | 0.91 | 66/69/102 | 16.9 (20/20) | 1.12 | 11.0 | 6.0 | 1.8 | 0.0 | 54.6
wave | 6 | 1 | 81 | 58/66/74 | 26.9 (13/20) | 0.82 | 53/70/113 | 5.0 (20/20) | 0.87 | 23.4 | 4.6 | 2.3 | 0.0 | 77.1
wave | 6 | 2 | 81 | 67/73/76 | — (0/20) | 0.91 | 82/95/122 | 12.2 (20/20) | 1.17 | 13.5 | 5.0 | 1.9 | 0.0 | 72.4
determinism (first pack fight run twice, world hash): MATCH
wall time 1516.5 s
```

### Before / after (3 power cards)
| Form | Ideal DPS | Boss DPS L1 / L2 | Pack clear s L1 / L2 | Mean hit number | Tier score |
|---|---|---|---|---|---|
| Void before | 51 | 77 / 79 | 7.0 / 16.7 | 14.8 | 1.72 |
| **Void after** | 52 | **92 / 101** | **5.9 / 13.4** | **29.6** | **2.12** |
| Wave before | 50 | 43 / 46 | 17.4 / 28.0 (6/20) | 46.0 | ~0.92 |
| **Wave after** | 62 | **51 / 56** | **7.5 / 16.9 (20/20)** | **56.2** | **1.38** |

### The tiers after (3 power cards, the same score as above)
| Tier | Forms (score) |
|---|---|
| S (≥ 1.7) | **Void 2.12**, Seekers 1.91, Glaive 1.78 |
| A (1.3-1.7) | Wisps 1.52, **Wave 1.38**, Rune Explosion 1.34 |
| B (1.0-1.3) | Lance 1.07, Orbs 1.00 |
| C (< 1.0) | Laser ~0.77 |

- Void is now the top Gun form. At 3 cards it leads every column except loop-2 boss DPS, where Glaive has 115
  against Void's 101. Its hits read twice as big (mean number 14.8 → 29.6).
- Wave rises from C to A, below Void in every column at 3 cards. The loop-1 exception at 0 and 6 cards is above.
- Combos that scale off one aura tick double as well: a Void Ring is 60 instead of 30 (it is 60 % of one tick × 5),
  and Echo, Split, Big Shot and Rapid Fire voids hit for twice as much, half as often. The Ring is a one-off burst,
  so it is a real ×2 buff. Nothing was retuned for it (not asked; owner D72b).

## Step 47: the Laser's hit a little wider (owner P27)
**Data changed:** `gun_laser.tres` `radius_m` 0.15 → **0.18** (the lance's hit half-width, +20 %). The drawn lance's
outer glow now reaches exactly that half-width (WorldReader.beams' `r`), so an enemy it visibly touches is hit.

**Build.** Base `c54806dd` plus this step's edits. Owner's PC, Windows, Godot 4.7.2, native debug library copied from
the lead's worktree, `--headless`. Sim ticks only. "Before" is a dry run of the old width in memory.

```
export APPDATA=C:/Users/extri/Desktop/zerodepth/appdata-s47
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=laser "tweak=gun_laser:radius_m:0.15" tag=_s47_before
godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20 powers=3 forms=orbs,laser tag=_s47_after
```
Exit 0 both; determinism `MATCH` both; wall time 54.1 s and 104.3 s.

Before (0.15 m, dry run):
```
laser | 3 | 1 | 55 | 25/32/41 | — (0/20) | 0.58 | 12/14/14 | 24.2 (19/20) | 0.25 | 50.5 | 5.9 | 0.4 | 0.0 | 136.6
laser | 3 | 2 | 55 | 30/39/47 | — (0/20) | 0.71 | 27/32/37 | 27.2 (1/20) | 0.58 | 27.3 | 6.7 | 0.4 | 0.0 | 136.7
```
After (0.18 m, the data):
```
orbs | 3 | 1 | 49 | 31/38/43 | — (0/20) | 0.77 | 34/35/41 | 9.4 (20/20) | 0.71 | 2.6 | 5.2 | 5.3 | 0.0 | 7.4
orbs | 3 | 2 | 49 | 36/40/44 | — (0/20) | 0.81 | 41/45/48 | 25.8 (20/20) | 0.93 | 1.7 | 5.8 | 6.0 | 0.0 | 7.6
laser | 3 | 1 | 55 | 25/32/41 | — (0/20) | 0.58 | 12/14/14 | 24.2 (20/20) | 0.25 | 50.5 | 5.9 | 0.4 | 0.0 | 136.1
laser | 3 | 2 | 55 | 30/39/47 | — (0/20) | 0.71 | 27/33/38 | 27.2 (2/20) | 0.60 | 27.3 | 6.7 | 0.4 | 0.0 | 136.3
```
The before run gives the same Laser rows as the step 38 table. The Orbs are unchanged. With the wider hit, one more L1
pack clears (19 → 20 of 20) and one more L2 pack (1 → 2 of 20); L2 pack DPS goes 32 → 33 (p90 37 → 38). Boss DPS does
not move: the bot aims straight at the boss, so the extra 3 cm rarely matters there. Tier score stays ~0.77 (C). The
change makes near misses hit; it is not a power change, and no other number was retuned.
