# Keeper playtest · Void attack and cost

The [installed preview 4 comparison](#installed-preview-4) gives the measured costs for the live fight and the fixed grid.

## What changed

One launch now takes 48 ticks (0.80 s) instead of 36 (0.60 s). The rate goes from about 1.67 to **1.25 launches per second**, a 25% reduction. The original damage, 5.4 m/s travel, 18-tick aura and pull strength remain. Rapid Fire's 32-tick interval maintains its 1.5× cadence. Holding, tapping and alternating inputs use the same gate. Twin and Split can multiply one legal launch.

A Void build can reach Twin III + Split II or Twin II + Split III early. Once one reaches III, the last level of the other is held out of ordinary offers until **loop two, floor four**. This changes offer eligibility. A player who has both upgrades before switching into Void keeps them. Continue preserves owned levels. The game places no new limit on how many live shots can deal damage.

## Same targets, different builds

Each row held fire for 600 simulation ticks at 12 high-health targets arranged in two tight lines. A separate aiming trial used the 1,540 HP Gatekeeper and a 1,200-tick limit. Both used the same +100% damage setup and Keeper, with either level I cards and base speed, or level III where available and +100% speed. The lab allowed the tested levels directly. These are isolated interactions. Clustering particularly benefits area hits, and a fight with movement can produce a different ranking.

| Build | Early peak | Early damage | Early boss | Late peak | Late damage | Late boss |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Basic shot | 1 | 660 | >20 s | 2 | 1,150 | >20 s |
| Void | 3 | 10,440 | 17.97 s | 5 | 17,840 | 7.73 s |
| Void + Twin | 6 | 12,992 | 8.65 s | 20 | 27,654 | 3.53 s |
| Void + Split | 6 | 12,896 | 9.10 s | 16 | 22,272 | 6.92 s |
| Void + Twin + Split | 12 | 16,084 | 7.77 s | 64 | 34,224 | 3.38 s |
| Same three + Rapid Fire | 12 | 11,406 | 9.77 s | 76 | 24,642 | 3.82 s |
| Same four + Backfire | 12 | 9,788 | 10.70 s | 38 | 16,932 | 4.13 s |

The rapid combination first passed 72 at sample 114, about 1.9 seconds in. With Split II instead of III at the same speed, it peaked at 60 and dealt 18,246. At +175% attack speed the full rapid build reached 80. The largest shot count did not win the damage race. A high-damage late build is still possible.

## Simulation profiling

A second 600-tick trial discarded the initial 115 ticks for timing. The baseline already used the reduced fire rate. The revision reuses matching projectile definitions and pull weights, and lets the view read the current tick's lean without repeating every pull query. It does not save that transient cache. Seven builds produced identical before and after state hashes, field and pull samples, contact counts and damage.

| 76-shot case, milliseconds | Initial median | Revised median | Initial p95 | Revised p95 |
| --- | ---: | ---: | ---: | ---: |
| Simulation step | 4.486 | 4.157 | 9.258 | 11.780 |
| Find Void projectiles | 0.165 | 0.033 | 0.272 | 0.047 |
| Compute pulls | 1.649 | 1.189 | 2.677 | 1.948 |
| Read lens fields | 1.561 | 0.731 | 2.531 | 1.220 |
| Aura candidate and hit lookup probe | 1.071 | 0.954 | 1.766 | 1.569 |

The completed lean sample costs 0.021 ms median and 0.029 ms p95. Timed probes run independently after the step. Their times overlap the work already represented by a full step and should not be added together. The machine was also running other tests. A separate quiet-host repeat is reported below.

## Isolating the new lens

Godot 4.8 editor, Vulkan Forward+, RTX 3060, 1440 × 900. One background, fixed camera, moving shot grid. Each result uses the final 240 of 340 frames. One editor-only physics interpolation warning on the batch came from syncing on the rendering callback. The player check uses the physics callback.

| View | Draws before → after | View sync, median | GPU, median | Frame, median | Frame, p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 72 plain Void | 297 → 72 | 1.174 → 0.814 | 0.589 → 0.521 | 3.375 → 1.947 | 4.812 → 2.432 |
| 72 Fire Void | 297 → 8 | 1.126 → 0.655 | 0.589 → 0.523 | 3.106 → 1.482 | 4.524 → 2.133 |

Times are milliseconds for the whole viewport. These measurements isolate drawing and exclude a living room simulation. They do not predict a minimum FPS. All 72 centers, aura rings and lenses remain. The first 16 use individual nodes. Batches preserve the remaining centers and their individual phases while spending less on decoration. The old 128-shot drawing limit is unchanged.

## Reproduction files

Local QA files are under `v015-work/keeper-abyss/` outside the game. The combat probe is `void_trials.gd` with output in `trial2/`. The sampling scripts are `profile_void.gd` and `profile_cache.gd` with outputs in `cpu_start/` and `cpu_lean/`. Editor render samples use `lens.gd`, `lens_before/` and `lens_c/`. Results use the corresponding `script-godot.log` files.

## Earlier Windows Boost comparison

**Results** on the unmodified Windows 0.15.2 and Keeper preview, both with the tuned Godot 4.8 executable and matching native release DLL. These are private local performance probes. The player loaded the game pack with an external benchmark driver in a separate directory. No driver ships with the game. Both runs used Vulkan Forward+, RTX 3060, 1440 × 900, high effects, TAA, separate render thread, no VSync and 60 fixed simulation ticks per second. CPU and GPU can overlap. Frame here means elapsed time between the end-of-draw samples, including simulation, view sync and submission. It is not a GPU-only figure or a promise of a particular display rate.

### Fixed 72-shot burst

The same positions, travel and age sequence drove 72 visible lenses for 340 steps. Measure the last 240. This isolates rendering without changing the amount of work by slowing the gun.

| Test | Draws | CPU view median | GPU median | Frame median | Frame p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0.15.2 plain | 297 | 0.771 | 0.870 | 1.831 | 2.786 |
| Keeper plain | 72 | 0.484 | 0.794 | 2.326 | 2.566 |
| 0.15.2 Fire | 297 | 0.816 | 0.870 | 1.896 | 3.093 |
| Keeper Fire | 8 | 0.451 | 0.802 | 2.299 | 2.585 |

All times in milliseconds. Both revised cases cut view work, draw calls, measured GPU time and p95. The isolated **median frame interval increased** by 0.495 ms plain and 0.403 ms Fire in this Windows run. The editor result above and Windows result differ. Use the Windows comparison when deciding what to ship.

### Live Ruins room

Seed 42, Keeper, loop five, floor three. The driver fixes the Ruins layout and uses room 4 at (8.740004, −51.985) in both packs. It starts with 32 enemies, replenishes them, raises the player's HP for the sample and keeps damage and reactions enabled. It alternates fire and vent with the same movement and aim inputs over 540 ticks. Each build has +100% damage and speed. The two Void cases add Rapid Fire, Void, Twin III and Split III. Fire includes Ember Core. These are endgame stress conditions with the live simulation and world view, without the menu, audio mix or HUD.

Each row includes 418 measurements. Discard the first 120 ticks and the two intervals immediately after saving frames. Excluding the additional engine presents from the separate rendering thread changes the Fire frame median by less than 0.01 ms in either pack. The frame budget column counts samples above 16.67 ms.

| Version and build | Peak projectiles | Median | p95 | p99 | Over budget | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.15.2 basic | 5 | 6.919 | 8.715 | 14.283 | 0 | 413 |
| Keeper basic | 5 | 6.919 | 8.957 | 13.949 | 0 | 415 |
| 0.15.2 plain | 94 | 15.182 | 20.703 | 23.771 | 158 | 606 |
| Keeper plain | 75 | 11.699 | 15.513 | 17.978 | 12 | 512 |
| 0.15.2 Fire | 94 | 18.088 | 25.217 | 29.290 | 242 | 874 |
| Keeper Fire | 75 | 12.952 | 17.137 | 21.069 | 26 | 744 |

| Build | Sim median → median | View sync median → median | GPU median → median |
| --- | ---: | ---: | ---: |
| Basic | 1.331 → 1.314 | 2.743 → 2.839 | 5.581 → 5.541 |
| Plain | 4.144 → 3.055 | 6.641 → 4.232 | 5.480 → 5.289 |
| Fire | 4.726 → 3.295 | 7.286 → 4.674 | 8.558 → 8.094 |

**Interpretation.** Fire's median frame interval fell about 28% in combat. This comparison combines the cadence reduction, rendering, simulation and enemy changes. The stress build still reached 72 at tick 141 and peaked at 75. In the 47 Fire samples with 60 or more live shots, the median was 14.472 ms and p95 was 21.526 ms. Only ten samples reached 72 or more. The densest moments can still exceed the 60 FPS frame budget.

A separate quiet-host repeat of the 76-shot CPU probe matched all seven original damage, hit, state and drawing digests. The 76-shot case took 2.173 ms median, 5.830 ms p95 per simulation step. Readback took 0.395 ms median and lean retrieval 0.009 ms. The timing differences between background loads are substantial. Compare the paired Windows runs above to judge the result.

### Test identity

| Component | SHA-256 |
| --- | --- |
| 0.15.2 pack | `BDBB138473DCF6132EED3DACDEF51C4CE895FD0EFC01EC20BDEF6AE5268CE3A9` |
| Keeper measured pack | `A581E6917BB70D4AC35EA98510AD0DF0C10889D47B221476923C18B73D21531C` |
| Shared executable | `2C461CEFCA467E8604CA371D9D064A0FE28FF167BB4B3AAC987ACC3109CCF257` |
| Shared native DLL | `4AE468E595D14B4C95EA6DBE4781D65F01428AC6976D5415BD8A4E390E4B58E1` |

The local player harness is `boost-probe.ps1` with `boost-active.gd` under the same QA folder. Results are `bactive1` for standard and `kactive1` for Keeper. See each `probe.log`, `hashes.txt`, and `Shots` folder for the raw sample arrays and real-room captures. The quiet CPU run is `cpu_quiet1`.

## Installed preview 4

This Windows pair measures the installed preview at `538baec8b`, before the follow-up on Heart spawns. It uses the [same live Ruins room](#live-ruins-room), window, executable, DLL, build presets, inputs, sampling and exclusions described above. No other game tests or recordings ran alongside it. Each run reproduced its earlier enemy and projectile counts tick for tick in all three fights. The two versions have different firing rates.

| Pack and build | Peak shots | Median | p95 | p99 | Over 16.67 ms | Draws | Simulation | Sync | GPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.15.2 basic | 5 | 6.997 | 10.071 | 14.526 | 0 | 413 | 1.314 | 2.731 | 5.582 |
| Preview 4 basic | 5 | 7.098 | 8.493 | 11.723 | 0 | 415 | 1.352 | 2.908 | 5.533 |
| 0.15.2 plain | 94 | 15.358 | 20.905 | 23.684 | 152 | 606 | 4.091 | 6.655 | 5.398 |
| Preview 4 plain | 75 | 11.732 | 14.709 | 17.657 | 7 | 512 | 3.015 | 4.271 | 5.267 |
| 0.15.2 Fire | 94 | 17.958 | 24.653 | 28.998 | 238 | 874 | 4.696 | 7.341 | 8.480 |
| Preview 4 Fire | 75 | 13.259 | 17.607 | 20.826 | 36 | 744 | 3.360 | 4.788 | 8.043 |

Times in ms. Draws, simulation, view sync and GPU are medians. These measurements overlap. The **Fire median fell 26.2% and p95 fell 28.6%** across 418 samples per player. There were 238 over-budget samples on stable and 36 in the preview. Neither had a Fire interval above 33.3 ms. Filtering the extra engine present leaves the Fire medians unchanged. Combat timing includes the slower gun, simulation optimizations, enemy changes and rendering work together.

The preview's 47 samples at 60+ shots had a 14.496 ms median and 20.680 ms p95. Just ten reached 72+, at 15.349 ms median and 20.292 ms p95. This is too little evidence to promise smooth 60 FPS through every burst.

### Holding the shot count at 72

| Pack and build | Draws | CPU view median | GPU median | Frame median | Frame p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0.15.2 plain | 297 | 0.786 | 0.866 | 1.585 | 2.512 |
| Preview 4 plain | 72 | 0.479 | 0.794 | 2.435 | 2.714 |
| 0.15.2 Fire | 297 | 0.774 | 0.867 | 1.521 | 2.465 |
| Preview 4 Fire | 8 | 0.453 | 0.801 | 2.272 | 2.702 |

The fixed grid reduced CPU and GPU work, but elapsed frame intervals **rose** for both plain and Fire. Fire's median went up 0.751 ms and p95 went up 0.237 ms. The two Windows pairs disagree on the direction of the p95 change in this empty scene. The repeated result is less draw work and a longer median interval in isolation.

### Simulation checks

All six 3,600-tick native editor checks met their configured targets. Mean and p99 in ms were 0.295 / 0.394 for reference, 0.323 / 0.950 for the floor, 0.423 / 0.876 for the boss, 0.682 / 1.857 for AI stress, 1.102 / 2.209 for stress and 1.141 / 4.016 for the horde. The horde target applies to the mean. Thirty-six horde ticks exceeded 4 ms. These timings exclude the renderer.

The raw local results are in `bactiveFinal`, `kactiveFinal`, `paired-final.json` and `simBench1`. Reproduce the pair with `boost-paired-4.ps1` and `boost-active.gd` (SHA-256 `3e69824dc634688cbff43a92612c5c0879a40e3c88246a9e8fd14d077042ce3d`). The 0.15.2 pack above is unchanged. Preview 4 used `34F7F34E1A303C81D2BA4979E6DE4F97005DFFA6FC477D12239F9E87454B0380`.
