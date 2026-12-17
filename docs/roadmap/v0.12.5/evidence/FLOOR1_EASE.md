# FLOOR1_EASE: floor 1's gentler curve and what the tests pin

- **Status:** RUN (tests only). The floor-1 balance bots are retired (SCORECARD banner, owner P1, 2026-10-08), so there is
  no death-share measurement. Whether floor 1 now teaches the game is `OWNER ONLY`.
- **Build:** the working tree on `c89bb836` (branch `v0125-rooms`, base `dc5a4266`); Godot 4.7.2.stable; Windows 11,
  i7-10700K PC (shared with other agents: no timing is claimed).
- **Date:** 2026-11-23
- **Who ran it:** agent

## What changed (floor 1 only)

| Value | Before | After |
|---|---|---|
| Phase starts, s (calm / stir / hunt / swarm / peak) | 0 / 30 / 50 / 70 / 90 | 0 / 40 / 67 / 93 / 120 |
| HP per mille | 600 / 700 / 725 / 750 / 775 | 550 / 650 / 675 / 700 / 725 |
| Damage per mille | 400 / 450 / 475 / 525 / 550 | 350 / 400 / 425 / 450 / 475 |
| First overtime tier, s | 90 | 120 (the rest stay 150, 240 ...) |
| `cap_by_floor[0]` | 14 | 12 |
| `pack_min_by_floor[0]` | 2 | 1 |

These are starting values (owner: "easy a bit on floor 1"), not measurements. Floors 2-5 data is untouched.

## Command
```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_difficulty_curve.gd,res://tests/e2e/test_e2e_quake_pillars.gd,res://tests/e2e/test_e2e_shop.gd,res://tests/e2e/test_e2e_enemies.gd,res://tests/e2e/test_e2e_dev_live_balance.gd -gexit
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_gatekeeper_quake.gd,res://tests/unit/sim/test_gatekeeper_quake_coverage.gd,res://tests/unit/sim/test_boss_room_builder.gd,res://tests/content/test_curve_validation.gd,res://tests/content/test_spawning_validation.gd,res://tests/unit/sim/test_difficulty_curve.gd,res://tests/unit/sim/test_catch_up.gd -gexit
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/content,res://tests/arch,res://tests/golden -ginclude_subdirs -gexit
```

## Raw output
```
(run 1, the curve test with the e2e files)  difficulty curve: 16/16 passed; shop e2e 3/3; enemies and live-balance e2e passed;
  Tests 24, Passing 23, Failing 1 (test_e2e_quake_pillars: an engine error "Parameter t is null" from the dummy renderer in
  stone_spike_views _draw, in a batched process); the file alone: Passing Tests 1, exit 0.
(run 2, first command's first seven files, before the one test edit below) Passing Tests 59, Failing Tests 1:
  ARRAY([0, 1800, 700, 450]) != ARRAY([0, 1800, 650, 400])   (floors 2-3 tied to floor 1's warm-up HP and damage)
(run 3) tests/content, tests/arch, tests/golden: Tests 195, Passing Tests 195, exit 0
```

## Result
| Check | Measured |
|---|---|
| Goldens or hashes moved | none: `tests/golden` is green unchanged |
| Tests edited because they pinned floor-1 values | `test_curve_validation` (overtime list, the peak line), `test_spawning_validation` (cap and pack), `test_difficulty_curve` (calm 40 s, ramp 80 s, peak 120 s, floor 1's overtime 30 s later) |
| One tie loosened | floors 2-3 started at "floor 1's warm-up level" in all four numbers; HP and damage are now asserted at least floor 1's warm-up, tier and interval stay equal |
| Floor-1 death share | `NOT YET RUN` (bots retired); owner playtest only |

## Interpretation
The curve is easier by data only. Nothing here shows the first floor is now easy enough or too easy: that is the owner's call.
