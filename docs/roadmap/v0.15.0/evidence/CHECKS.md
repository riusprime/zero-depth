# Verification record

Godot 4.7.2.stable.official.ed1daf0bf with the matching debug DLL. The root is the isolated gameplay worktree. `$godot` names the Windows console executable. Each process used private APPDATA and LOCALAPPDATA paths under the ignored build directory. Commands below omit the environment and shell redirection. Terminal colors are removed from the excerpts.

| Source | Revision |
| --- | --- |
| Boost | `0ba5a80499af5b84ae689fce2642774d7d8d141c` |
| Gameplay code | `a4f516e8579475458f957b2fbd01359f309b39ee` |

## Targeted GUT runs

These groups have **306 distinct passing cases**. The first and second groups overlap on 20 intensity tests. The last group and the combat observations ran during the final pass before the additional developer readout and unassigned custom-region fallback were complete. Those changes do not affect a region assigned by FloorPlan. The first two groups include the final readout and custom-region checks. Wall times below belong to testing only.

### Simulation, content, architecture and replays

```text
& $godot --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_intensity_director.gd,res://tests/unit/sim/test_intensity_fairness.gd,res://tests/unit/sim/test_horde_surges.gd,res://tests/unit/sim/test_campaign_pressure.gd,res://tests/unit/sim/test_damage.gd,res://tests/unit/sim/test_world_snapshot.gd,res://tests/unit/sim/test_pack_composition.gd,res://tests/unit/sim/test_pairings.gd,res://tests/unit/sim/test_spawn_director.gd,res://tests/unit/sim/test_difficulty_curve.gd,res://tests/unit/sim/test_biome_variants.gd,res://tests/unit/sim/test_new_biome_enemies.gd,res://tests/unit/sim/test_regional_pressure.gd,res://tests/content/test_content_valid.gd,res://tests/content/test_spawning_validation.gd,res://tests/content/test_curve_validation.gd,res://tests/arch/test_layering.gd,res://tests/arch/test_line_cap.gd,res://tests/arch/test_sim_purity.gd,res://tests/golden/test_replay_ground_plane.gd,res://tests/golden/test_native_fixtures.gd -gexit

Totals
------
Scripts              21
Tests               198
Passing Tests       198
Asserts           67976
Time              126.771s


---- All tests passed! ----
```

### Application, saves, developer controls and floor entry

```text
& $godot --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gtest=res://tests/e2e/test_e2e_floor.gd,res://tests/e2e/test_e2e_horde_surge.gd,res://tests/e2e/test_e2e_lockdown.gd,res://tests/e2e/test_e2e_after_boss.gd,res://tests/e2e/test_e2e_saves.gd,res://tests/e2e/test_e2e_old_save.gd,res://tests/unit/app/test_floor_plan.gd,res://tests/unit/app/test_trial_director.gd,res://tests/unit/sim/test_intensity_director.gd,res://tests/unit/application/test_dev_panel.gd,res://tests/unit/debug/test_dev_master_panel.gd,res://tests/unit/debug/test_dev_tuning.gd,res://tests/e2e/test_e2e_dev_panel.gd,res://tests/e2e/test_e2e_dev_master_panel.gd,res://tests/content/test_sim_tuning.gd -gexit

Totals
------
Warnings              1

Scripts              15
Tests                71
Passing Tests        71
Asserts           12247
Time              161.79s


---- All tests passed! ----
```

### Reserved modes, regional rooms and guardians

```text
& $godot --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/app/test_region_campaign.gd,res://tests/unit/app/test_region_save_compatibility.gd,res://tests/unit/sim/test_lockdowns.gd,res://tests/unit/sim/test_lockdowns_first.gd,res://tests/unit/sim/test_overrun.gd,res://tests/unit/sim/test_regional_rooms.gd,res://tests/unit/sim/test_regional_boss.gd,res://tests/unit/sim/test_arenas.gd,res://tests/unit/sim/test_wave_director.gd -gexit

Totals
------
Scripts               9
Tests                57
Passing Tests        57
Asserts           28297
Time              836.685s


---- All tests passed! ----
```

The integration group reports a float/integer assertion-type warning in `test_an_edit_reaches_the_store_is_saved_and_announced`. The two version-3 save rejections and the invalid HP warning are expected negative fixtures.

```text
Warn:  Float/Int comparison.  Got FLOAT but expected INT
```

## Combat output excerpts

The isolated Boost copy used the instrumented check. The earlier label `max` for a long Quiet was corrected to identify assistance explicitly during this work. It was never used to calculate the [paired results](CAMPAIGN_CHECK.md). Seed and scenario arguments below identify each invocation. All paired kills, HP, counts and refill sample sums are in [the CSV](MATCHED_RUNS.csv).

```text
& $godot --headless --path build/boost-0ba5a804 --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=1 seeds=11,12,13,14,15 seconds=300 log=0

director_fairness: seeds=[11, 12, 13, 14, 15] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: FloorPlan
CHECK 11 strong | hp lost 564 | dead false | surges 2 | refill n 5 sum 53 to 83
CHECK 14 expected | hp lost 697 | dead false | surges 2 | refill n 6 sum 50 to 104
MEAN weak     | kills/min 28.9 | alive 14.0 | quiet mean s 18.4 (31 quiets, 9 forced at max) | runs with no quiet 0
MEAN expected | kills/min 35.3 | alive 12.0 | quiet mean s 18.1 (30 quiets, 8 forced at max) | runs with no quiet 0
MEAN strong   | kills/min 39.2 | alive 12.3 | quiet mean s 17.4 (29 quiets, 6 forced at max) | runs with no quiet 0
```

```text
& $godot --headless --path build/boost-0ba5a804 --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=1 seeds=21,22,23,24,25 seconds=300 log=0

director_fairness: seeds=[21, 22, 23, 24, 25] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: FloorPlan
MEAN weak     | kills/min 27.9 | alive 13.1 | quiet mean s 18.9 (32 quiets, 19 assisted) | runs with no quiet 0
MEAN expected | kills/min 34.6 | alive 11.8 | quiet mean s 17.6 (33 quiets, 13 assisted) | runs with no quiet 0
MEAN strong   | kills/min 36.6 | alive 10.9 | quiet mean s 18.1 (31 quiets, 14 assisted) | runs with no quiet 0
```

```text
& $godot --headless --path . --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=1 seeds=11,12,13,14,15,21,22,23,24,25 seconds=300 log=0

director_fairness: seeds=[11, 12, 13, 14, 15, 21, 22, 23, 24, 25] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: FloorPlan
CHECK 11 strong | hp lost 727 | dead false | surges 2 | refill n 7 sum 69 to 141
CHECK 14 expected | hp lost 495 | dead false | surges 2 | refill n 6 sum 39 to 113
MEAN weak     | kills/min 31.0 | alive 11.5 | quiet mean s 17.1 (70 quiets, 21 assisted) | runs with no quiet 0
MEAN expected | kills/min 36.4 | alive 10.7 | quiet mean s 18.0 (65 quiets, 28 assisted) | runs with no quiet 0
MEAN strong   | kills/min 39.3 | alive 10.6 | quiet mean s 17.6 (65 quiets, 25 assisted) | runs with no quiet 0
```

```text
& $godot --headless --path build/boost-0ba5a804 --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=0 seeds=11,12,13,14,15 seconds=300 log=0

director_fairness: seeds=[11, 12, 13, 14, 15] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: SaveLab
CHECK 11 strong | hp lost 681 | dead false | surges 0 | refill n 6 sum 51 to 95
CHECK 14 expected | hp lost 620 | dead false | surges 0 | refill n 7 sum 83 to 142
MEAN weak     | kills/min 17.8 | alive 12.6 | quiet mean s 19.8 (32 quiets, 14 forced at max) | runs with no quiet 0
MEAN expected | kills/min 24.3 | alive 11.9 | quiet mean s 18.1 (32 quiets, 8 forced at max) | runs with no quiet 0
MEAN strong   | kills/min 30.0 | alive 11.0 | quiet mean s 18.4 (30 quiets, 9 forced at max) | runs with no quiet 0
```

```text
& $godot --headless --path build/boost-0ba5a804 --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=0 seeds=21,22,23,24,25 seconds=300 log=0

director_fairness: seeds=[21, 22, 23, 24, 25] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: SaveLab
MEAN weak     | kills/min 21.6 | alive 12.5 | quiet mean s 17.5 (35 quiets, 13 assisted) | runs with no quiet 0
MEAN expected | kills/min 24.6 | alive 11.2 | quiet mean s 17.9 (31 quiets, 14 assisted) | runs with no quiet 0
MEAN strong   | kills/min 31.2 | alive 10.5 | quiet mean s 17.8 (32 quiets, 13 assisted) | runs with no quiet 0
```

```text
& $godot --headless --path . --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=0 seeds=11,12,13,14,15 seconds=300 log=0

director_fairness: seeds=[11, 12, 13, 14, 15] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: SaveLab
CHECK 11 strong | hp lost 701 | dead false | surges 0 | refill n 7 sum 57 to 106
CHECK 14 expected | hp lost 621 | dead false | surges 0 | refill n 6 sum 57 to 118
MEAN weak     | kills/min 18.5 | alive 10.8 | quiet mean s 18.6 (35 quiets, 14 assisted) | runs with no quiet 0
MEAN expected | kills/min 26.6 | alive 10.5 | quiet mean s 17.7 (31 quiets, 13 assisted) | runs with no quiet 0
MEAN strong   | kills/min 26.4 | alive 10.5 | quiet mean s 17.8 (31 quiets, 13 assisted) | runs with no quiet 0
```

```text
& $godot --headless --path . --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=0 seeds=21,22,23,24,25 seconds=300 log=0

director_fairness: seeds=[21, 22, 23, 24, 25] seconds=300 floor=1 build=blade heroes=["weak", "expected", "strong"] heal_below=150 permille
floor builder: SaveLab
MEAN weak     | kills/min 22.4 | alive 9.5 | quiet mean s 17.3 (36 quiets, 13 assisted) | runs with no quiet 0
MEAN expected | kills/min 27.7 | alive 9.8 | quiet mean s 17.5 (34 quiets, 12 assisted) | runs with no quiet 0
MEAN strong   | kills/min 30.8 | alive 8.8 | quiet mean s 16.5 (36 quiets, 9 assisted) | runs with no quiet 0
```

## Save compatibility

The temporary script used the real run save store and floor builder in write and read modes. It operated on a separate `user://boost-spawning-check/` directory and is excluded from the game. The method is described in the [check report](CAMPAIGN_CHECK.md).

```text
& $godot --headless --path build/boost-0ba5a804 --fixed-fps 60 -s scripts/checks/verify_boost_resume.gd -- write

BOOST_WRITE blade tick=3840 surge=74 members=6 hash=915fd4bc9dd55cf701e05abdbbde370365b2fbdd238652796b7d0d939a94dcf0
BOOST_WRITE gun tick=3840 surge=74 members=6 hash=8687040f9a7ad79464d443d035023cf1d79f0d7d6e36d765f36d6d502f0f23ff
BOOST_WRITE summoner tick=3840 surge=74 members=6 hash=924565d41d5474388daff58bff9fd7156f6f7528ef414fdc7cd2a51bc017d89c
BOOST_WRITE engineer tick=3840 surge=74 members=6 hash=4ae6a5cfad61d5e69f54afa357cd4f92b5d35b63ef67e68dee3da1186cdada56

& $godot --headless --path . --fixed-fps 60 -s build/verify_boost_resume.gd -- read

CONTINUE_OK blade state=915fd4bc9dd55cf701e05abdbbde370365b2fbdd238652796b7d0d939a94dcf0 checkpoints=20
CONTINUE_OK gun state=8687040f9a7ad79464d443d035023cf1d79f0d7d6e36d765f36d6d502f0f23ff checkpoints=20
CONTINUE_OK summoner state=924565d41d5474388daff58bff9fd7156f6f7528ef414fdc7cd2a51bc017d89c checkpoints=20
CONTINUE_OK engineer state=4ae6a5cfad61d5e69f54afa357cd4f92b5d35b63ef67e68dee3da1186cdada56 checkpoints=20
```

## First preference

A temporary script selected seeds, constructed new Blade runs using FloorPlan, stepped to the first ordinary pack and applied live tuning. It verified that the expected preference and region weights survived. The [playtest guide](../PLAYTEST.md) uses these starts.

```text
& $godot --headless --path . --fixed-fps 60 -s build/region_playtest.gd

PLAY 1 red_canyon warlord SWARM tick=540 intensity 0 BUILD_UP strong / mix SWARM  extra 0/30
PLAY 8 frozen_shore warlord UNSTABLE tick=540 intensity 0 BUILD_UP strong / mix UNSTABLE  extra 0/30
PLAY 9 hanging_market silk_leviathan HUNT tick=540 intensity 0 BUILD_UP strong / mix HUNT  extra 0/30
PLAY 10 ruins gatekeeper SIEGE tick=540 intensity 0 BUILD_UP strong / mix SIEGE  extra 0/30
PLAY 14 night_rocks brood_mother CROSSFIRE tick=540 intensity 0 BUILD_UP strong / mix CROSSFIRE  extra 0/30
PLAY 22 wispwood graftheart HUNT tick=540 intensity 0 BUILD_UP strong / mix HUNT  extra 0/30
PLAY 39 belfry tollmaster SIEGE tick=540 intensity 0 BUILD_UP strong / mix SIEGE  extra 0/30
PLAY 108 night_rocks gatekeeper MIXED tick=540 intensity 0 BUILD_UP strong / mix MIXED  extra 0/30
PLAY 116 starfall warlord CROSSFIRE tick=540 intensity 0 BUILD_UP strong / mix CROSSFIRE  extra 0/30
CHECKED 9
```

The two Night Rocks examples were also checked through `RunSeeds.resolve` with private child-process data paths. The temporary launch check used the arguments from the guide and the same simulation stepping.

```text
& $godot --headless --path . --fixed-fps 60 -s build/verify_playtest_args.gd -- --seed=14
PLAY_GUIDE_OK seed=14 private=true night_rocks intensity 0 BUILD_UP strong / mix CROSSFIRE  extra 0/30

& $godot --headless --path . --fixed-fps 60 -s build/verify_playtest_args.gd -- --seed=108
PLAY_GUIDE_OK seed=108 private=true night_rocks intensity 0 BUILD_UP strong / mix MIXED  extra 0/30
```

## Static checks

```text
gdformat --check src/content/defs/intensity_director_definition.gd src/application/intensity_compiler.gd src/sim/world/intensity_table.gd src/sim/world/intensity.gd src/sim/world/intensity_state.gd src/sim/world/surges.gd src/sim/world/spawn_director.gd src/sim/core/world_snapshot.gd tests/unit/sim/test_campaign_pressure.gd tests/unit/sim/test_horde_surges.gd tests/unit/sim/test_intensity_fairness.gd src/sim/combat/damage.gd src/sim/world/combat_pressure.gd scripts/checks/director_fairness.gd src/sim/world/pack_composition.gd src/sim/world/pack_formation.gd tests/unit/sim/test_pack_composition.gd src/sim/world/pairings.gd src/app/floor_plan.gd src/app/live_tuning.gd src/application/biome_compiler.gd src/content/defs/biome_definition.gd src/sim/world/spawn_table.gd src/sim/world/regional_pressure.gd tests/support/save_lab.gd tests/unit/sim/test_regional_pressure.gd src/sim/world/world_reader.gd src/debug/dev_panel.gd tests/unit/sim/test_intensity_director.gd
29 files would be left unchanged

gdlint src/content/defs/intensity_director_definition.gd src/application/intensity_compiler.gd src/sim/world/intensity_table.gd src/sim/world/intensity.gd src/sim/world/intensity_state.gd src/sim/world/surges.gd src/sim/world/spawn_director.gd src/sim/core/world_snapshot.gd tests/unit/sim/test_campaign_pressure.gd tests/unit/sim/test_horde_surges.gd tests/unit/sim/test_intensity_fairness.gd src/sim/combat/damage.gd src/sim/world/combat_pressure.gd scripts/checks/director_fairness.gd src/sim/world/pack_composition.gd src/sim/world/pack_formation.gd tests/unit/sim/test_pack_composition.gd src/sim/world/pairings.gd src/app/floor_plan.gd src/app/live_tuning.gd src/application/biome_compiler.gd src/content/defs/biome_definition.gd src/sim/world/spawn_table.gd src/sim/world/regional_pressure.gd tests/support/save_lab.gd tests/unit/sim/test_regional_pressure.gd src/sim/world/world_reader.gd src/debug/dev_panel.gd tests/unit/sim/test_intensity_director.gd
Success: no problems found
```

The first draft of the extra reader test exceeded the linter's 20-public-method cap. The checks were folded into the existing reader test. All 29 scripts passed the subsequent checks.

```text
tests/unit/sim/test_intensity_director.gd:1: Error: "Class global scope" has more than 20 public methods (functions) (max-public-methods)
```

Human play, perceived challenge and actual FPS are **OWNER ONLY**. No release export, native rebuild, full CI suite or performance run was made.
