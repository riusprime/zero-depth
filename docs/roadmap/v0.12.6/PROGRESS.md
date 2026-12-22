# v0.12.6 progress

## Where we are

**22 December · The Trials in [0.14.0](../v0.14.0/PROGRESS.md).** The [playable rules and controls](../../design/THE_TRIALS.md) and [verification notes](../../design/THE_TRIALS_PLAYTEST.md) cover the separate upper hall mode. The player can pick from five schools and lock in five spells. Staggered formations, the five events and Crown curses change the route through timed phases. Both modes use the same spell geometry and pooled effects for fire, frost, venom, storm and blood. Human feedback on the late fights is still open.

Local performance work based on 86a17426. PR #14 covers the previous patch. See the [Astra checklist](PLAN.md#astra-checklist-as-of-2026-12-16), the [combined six-change comparison](SIX_UPGRADES.md), the [scene, shadow and spawn benchmarks](SCENE_SPAWNS_SHADOWS.md) and the [rendering and draw submission results](RENDER_SUBMISSION.md).

See the [CPU and GPU profiles](FRAME_COSTS.md) for the five-fight comparison, resolution experiment, 100 FPS frame budget and recommended priorities. The [capture guide](../../process/COMBAT_TRACE.md) covers the raw logs and offline report.

See the [enemy sync and effect light measurements](VIEW_SYNC.md) for the latest native work in the playable folder and the pending rendered checks.

## Measurement notes

2026-12-16 on Windows, Godot 4.7.2, Forward+, RTX 3060, isolated APPDATA. Reports are under ignored `build/perf126/`. Windowed and borderless runs requested 2560×1440. Godot reported 2560×1421. All comparisons below use the reported size. No 1440p claim.

- `5cf73d0a` corrected the CPU probe. The 110 Charger run had 110 batched actors and just 5.381 active projectiles on average. Before and after the first presentation changes, tick 420 produced the same hash `399d4c9dbfb590e79a996d006917bb4b611e825210030273a01712b0b2ed5fce`. Combined CPU work averaged 10.255 and 10.381 ms respectively. The two samples do not establish an improvement.
- `7d0c957b` adds shared presentation routing and a native ordinary-pulse writer. Mixed pack groups retain the original renderer and its admission order. The CPU-only pulse probe includes data gathering and submission, with 30 measured iterations per path after warm-up. It uses synthetic shots and cannot predict whole-frame savings.
- `c2a02a35` adds a playable projectile matrix. Rius asked to prioritize real projectile builds over the explosion scenario. Twin and Halo occupy the same pattern slot. Split and Rapid Fire fill both secondary slots, so Echo would require a swap. The probe checks the final cards and levels before measuring. The earlier attempts with Echo or Halo are excluded.

### Ordinary pulses

| Shots | GDScript median µs | C++ path median µs | GDScript P95 µs | C++ path P95 µs |
|---:|---:|---:|---:|---:|
| 8 | 95 | 83 | 109 | 96 |
| 24 | 202 | 163 | 209 | 182 |
| 50 | 379 | 297 | 392 | 321 |
| 200 | 1384 | 1053 | 1407 | 1168 |
| 400 | 2717 | 2054 | 2803 | 2160 |
| 800 | 5583 | 4255 | 5790 | 4430 |
| 1600 | 11036 | 8424 | 11708 | 9133 |

### Starfall heavy effects

Seed 4404, 42 enemies, five seconds warm-up and 20 seconds measured. Baseline `86a17426` and the working tree with the first rendering changes, three sequential runs per group. These runs precede the final actor processing and pack transform guards. The historical heavy preset replaces cards as it grants them. It is an effects workload.

| Build | Mean ms | P95 ms | P99 ms | GPU mean ms |
|---|---|---|---|---|
| Base | 16.139 / 16.519 / 16.098 | 21.142 / 20.462 / 21.041 | 24.692 / 23.034 / 25.909 | 10.203 / 10.452 / 10.728 |
| First candidate | 17.031 / 17.684 / 14.550 | 23.392 / 23.192 / 18.933 | 30.834 / 27.056 / 21.695 | 10.652 / 10.927 / 10.431 |

**NOT MET.** Two runs worsened and one improved. No reliable GPU gain. The logs on both sides report shutdown leaks.

### Playable projectile builds

Starfall, 60 enemies, seed 4404, five seconds warm-up and 20 seconds measured per case. All three builds use Twin L3, Split L3 and Rapid Fire L1. Wisps adds Wisps L1. Seekers adds Seekers L1 and Venom L3. No Arcane Explosion. The extra cards mean this compares playable builds, not the isolated cost of a single card.

The second of three runs completed without script errors. The first exposed duplicate instrumentation registration and the third exposed a freed avatar during batch removal. Both fixes are in this branch. These figures precede the steering change. The probe printed a stale revision from the build metadata. Use the recorded workload and working tree description for attribution.

| Build | Mean / peak player shots | Mean ms | P95 ms | P99 ms | GPU mean ms | Over 16.67 ms |
|---|---|---:|---:|---:|---:|---:|
| Twin | 8.86 / 32 | 20.799 | 26.309 | 28.755 | 8.023 | 87.84% |
| Wisps | 8.31 / 24 including 1.21 / 4 Wisp shots | 22.430 | 27.809 | 30.381 | 7.870 | 100% |
| Seekers | 19.52 / 24 darts | 26.763 | 34.543 | 40.108 | 10.300 | 100% |

### Steering and hit checks

With the same Seekers cards and additional profiling, dart drawing averaged 0.619 ms. Steering averaged 3.978 ms. Ordinary darts now rank visible enemies once per steering pass. Pierce and Split retain their individual targeting. One instrumented repeat measured 2.407 ms steering, with P99 down from 8.882 to 4.724 ms. Sim time averaged 7.249 then 5.379 ms. Whole frame mean / P95 / P99 went from 29.241 / 42.005 / 48.484 to 27.615 / 36.182 / 44.489 ms. GPU mean rose from 10.652 to 11.458 ms. These two samples are directional. Compare only runs with the same instrumentation.

A synthetic lookup check over 64 records and 32 queries averaged 142.5 µs for repeated ring triple scans and 15.9 µs for building and querying a pulse dictionary. Fire took 6.5 µs with packed membership and 13.5 µs with a dictionary. Fire stays packed. Travelling rings index from the third eligible query, keep the ordered snapshot triples and compact them on expiry. The isolated timings exclude gameplay and the hybrid threshold.

### Final rendered check

One sequential repeat with the steering change, before moving health bar allocation to first sync. No script errors during play. Godot still reports a texture leak, null RenderingServer and resource cleanup errors on exit, also seen before these fixes.

| Build | Mean / peak player shots | Mean / P95 / P99 ms | FPS / 1% low | GPU mean ms | Over 16.67 ms |
|---|---|---|---|---:|---:|
| Twin | 9.00 / 28 | 19.343 / 24.127 / 26.156 | 51.7 / 34.9 | 8.619 | 80.95% |
| Wisps | 7.01 / 22 including 1.09 / 4 Wisp shots | 22.257 / 28.495 / 31.577 | 44.9 / 29.8 | 8.138 | 99.11% |
| Seekers | 13.60 / 24 darts | 21.996 / 30.066 / 36.783 | 45.5 / 23.5 | 10.047 | 83.41% |

The dart count changed materially from 19.52 to 13.60 on average. Do not attribute the entire frame difference to steering. A fixed-tick capture with identical active shots would isolate this.

### Regression checks

GUT passed 267 tests across 28 scripts including native and golden fixtures. Three orphaned BarChunks in fireball tests led to moving creation to first sync. A focused rerun covering health bars, fireballs, batches, native crowds and the expanded four-target ring case passed 48 of 48 with no GUT orphans. ObjectDB and resource warnings remain at exit. Formatting and lint passed on 29 GDScript files. These are targeted checks, separate from the previous patch’s CI.

### Remaining validation

The 60 fps floor remains open. The shader changes skip zero-alpha coverage and move atlas selection to vertices. No reliable whole-frame benefit has been demonstrated for transparency. Check visual parity and measure overdraw by effect family before larger changes. Defer generated texture consolidation until a clean import and export prove safety and residency savings. The other biomes, bosses, long soak and hardware coverage remain open.

### Reproduction

Run one at a time from the repository with an isolated APPDATA. The native debug extension must match the checkout.

```sh
godot --headless --fixed-fps 60 --path . -s scripts/checks/perf_probe.gd -- --horde=110 --seconds=6 --phases --tag=cpuNew
godot --headless --fixed-fps 60 --path . -s scripts/checks/pulse_probe.gd
godot --path . --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --enemies=42 --secs=20 --warm=5 --size=2560x1440 --spans --biome=starfall --heavy
godot --path . --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --enemies=60 --secs=20 --warm=5 --size=2560x1440 --biome=starfall --projectiles
godot --path . --gpu-profile --resolution 2560x1440 --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --enemies=60 --secs=20 --warm=5 --size=2560x1440 --biome=starfall --cards=gun_seekers:1,gun_twin:3,split_shot:3,gun_rapid_fire:1,venom_core:3 --breakdown --perf-log
```

## Fixed-input Seeker follow-up

Rius noticed darts vanishing before impact and requested longer flight and a higher-cap comparison. This is a gameplay change after the initial performance work. Earlier real-time runs are historical. The old refill condition could miss a whole second when no frame fell within a 16 ms interval. Refills now use crossed seconds. Fixed runs use the driver input source and reject a missing tick.

Starfall, 60 enemies, Gun with Seekers L1, Twin L3, Split L3, Rapid Fire L1 and Venom L3. Ten setup ticks, 180 warm-up frames and 600 measured frames, ending on tick 790. One physics tick per rendered frame. Frame time is measured in wall time. These runs isolate the simulation workload and do not model real-time catch-up. The initial mouse-driven runs produced different hashes and one run stopped at tick 275. Excluded those runs.

- Before changing flight time, the script and native target searches both produced hash `1c1dbdbcaafc1ae081c051cb6525a80289ecbc3f073edd711ce78e2cf3b521df`, 21.84 player shots on average and a peak of 24. Mean steering was 1.519 vs 1.313 ms. Whole frames averaged 24.862 vs 25.012 ms. No demonstrated whole-frame win.
- The next build also uses the existing native direction table for turning. Acquisition range stays at 12 m and speed stays at 10 m/s. A 1.8 s lifetime gives 18 m of travel around curves. For plain Seekers, 10 darts ended on their last life tick with 1.3 s, 5 with 1.6 s and 2 with 1.8 s. The stacked build had zero last-tick exits at all three durations.
- In the original oldest-first policy, mid-flight removals occurred at a median age of 24 ticks with 24 slots, 37 with 32 slots and 54 with 40 slots. The 13-second figures below include warm-up for direct damage events and removals. Wall-time measurements cover the last 10 simulated seconds. The rendered pair predates the packed row search. Each cap changes combat outcomes, including the number of subsequent enemies and Split children.

| Cap | Direct hits | Removed in flight | Mean active | Steering ms | Frame mean / P95 / P99 ms | GPU ms |
|---|---:|---:|---:|---:|---|---:|
| 24 | 335 | 444 | 21.84 | 1.188 | 24.184 / 30.092 / 32.047 | 11.137 |
| 32 | 534 | 291 | 28.35 | 1.398 | 26.109 / 31.039 / 34.022 | 11.135 |
| 40 | 622 | 235 | 33.82 | — | Headless only | — |

The packed row search preserved the two rendered hashes in the headless checks. Additional matches can be run with the following commands. Use `--ab=cap24` for the lower cap or `--ab=script_darts` for the reference target search and turn.

```sh
godot --path . --headless --fixed-fps 60 -s scripts/checks/seeker_probe.gd
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --enemies=60 --fixed-run --secs=10 --warm=3 --size=2560x1440 --biome=starfall --cards=gun_seekers:1,gun_twin:3,split_shot:3,gun_rapid_fire:1,venom_core:3 --breakdown
```

### Flight policy selected for playtesting

Use 1.8 s of flight. Split children can fill up to 32 live slots. Main volleys can use 48. A new child above the lower threshold is dropped before drawing. At 48 the oldest surviving children yield before the oldest main shots. The separate simulation row bound remains 64. At saturation, even a main dart can still be removed. No change to per-hit damage, launch cadence, steering rate, acquisition distance or visual quality settings.

| Policy | Mean / peak active | Direct hits | Removed in flight | Mean / P95 / P99 ms | FPS / 1% low |
|---|---|---:|---:|---|---|
| 32 Split threshold, 48 maximum | 35.02 / 47 | 629 | 0 | 25.882 / 30.261 / 34.098 | 38.6 / 24.6 |
| Temporary 192 maximum, 384 simulation rows | 54.74 / 81 | 847 | 0 | 28.874 / 33.982 / 37.404 | 34.6 / 23.6 |

The second run had effectively unlimited space in this fight. Its temporary pools were also larger. Both rows include native turning and packed row search. On the selected build, mean steering was 1.319 ms, the Seekers view cost 0.669 ms and GPU time was 11.679 ms. The rendered hash `b17cd0987ac14b0d79687128cc0f87d9bb8d7d971e2fc691ed09277e0f20c141` matched the headless trial. One sample per configuration cannot establish a frame-rate improvement.

In the policy experiment, protecting every previous dart at a flat 32 rejected 156 new main darts. The selected policy allowed all new main darts in this fight, with 602 prospective Split children removed before display. The extra hits are a significant buff. Review Split frequency and damage in play before release. The 60 fps target remains unmet.

Both Windows native configurations built. Formatting and lint passed on 17 scripts. The final targeted run passed 122 of 122 tests across 16 scripts, including direction and targeting parity, the turn to a target 11.5 m behind the hero, Split admission, snapshot continuation, golden fixtures and both Seeker end-to-end scripts. The run logged 1,238 ObjectDB instances and three resources still in use at shutdown. These warnings remain unresolved.

## Body cues and actor updates

The largest spike came from building curved paths for every Needle windup near Gravity Nodes. The enemy animation, sound cue and threat counter only need the windup data. The ground view skips these paths. Needle and Sniper body cues now omit that geometry. Full forecasts and recaps still request it, with Gravity Node positions collected once per burst. Actor sync also reads packed columns and avoids grounding a previous position when there is no anchor. The VFX overlap check reuses its nine offsets and empty cell. This pass leaves gameplay, density and effects settings unchanged.

Compared `b364cf06` with these changes on the same PC and reported window size as above. Each row is one pair of separate launches in Starfall, seed 4404, with one simulated tick per rendered frame. Each launch measured 600 wall-clock frame times after 180 warm-up frames. Both sides of each pair reached tick 790 with identical simulation hashes. This checks simulation parity. Visual parity still needs a separate review.

| Fight | Mean ms | P95 ms | P99 ms | Avg FPS | Frames over 16.67 ms | Cue sync mean ms |
|---|---:|---:|---:|---:|---:|---:|
| 42, Needle and Gravity Node stress | 21.442 → 13.271 | 36.539 → 16.565 | 40.871 → 18.901 | 46.6 → 75.3 | 411 → 28 | 7.333 → 0.054 |
| 42, mixed, Twin + Split + Rapid Fire | 16.506 → 15.462 | 20.284 → 19.198 | 22.157 → 20.503 | 60.6 → 64.7 | 277 → 191 | 0.553 → 0.221 |
| 60, mixed, stacked Seekers | 25.882 → 24.948 | 30.261 → 28.866 | 34.098 → 33.241 | 38.6 → 40.1 | 600 → 600 | 0.587 → 0.277 |

The stress fight deliberately amplifies the cost of the old path. Its cue P99 dropped from 29.962 to 0.127 ms with GPU mean about flat at 9.370 → 9.435 ms. The two mixed comparisons are directional. Actor sync means fell by 0.071–0.080 ms across the three pairs. No isolated whole-frame gain is claimed for the overlap lookup. The Seeker pair had the same mean of 35.02 and peak of 47 shots. It still missed 60 FPS on every frame.

The two 42-enemy pairs used GPU profiling. The transparent pass went from 1.99 to 1.88 ms in the stress run and 1.16 to 1.10 ms in the mixed run. The corresponding opaque passes went from 3.38 to 3.42 and 3.13 to 3.05 ms. The small GPU differences need repeats. The Seeker pair used the earlier fixed-input command without GPU profiling.

For the 42-enemy comparisons, run this command once as shown and once replacing `--kinds=needle,gravity_node,needle,needle` with `--cards=gun_twin:3,split_shot:3,gun_rapid_fire:1`.

```sh
godot --path . --gpu-profile --fixed-fps 60 --resolution 2560x1440 --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --enemies=42 --fixed-run --secs=10 --warm=3 --size=2560x1440 --biome=starfall --kinds=needle,gravity_node,needle,needle --breakdown --perf-log
```

Tick 790 hashes in table order

- `b0367ec93efc0b8169b6b2001a61b504801fa4beefc8bf7af6e081c0ec217c8f`
- `bdf04d430e00a07486fe431b8b1fd7ef0024878a66bddf9ca4f32fb8d4a4ab4e`
- `b17cd0987ac14b0d79687128cc0f87d9bb8d7d971e2fc691ed09277e0f20c141`

GUT passed 227 tests across 27 scripts, including body cue and forecast parity, Gravity Node bends, VFX overlap, variants, native crowds, audio, replays, golden fixtures and architecture checks. All 13 changed scripts passed formatting and lint. GUT reported 261 ObjectDB instances and one resource at exit. The rendered probes also continue to report shutdown leaks.

### Particle emission check

Repeated the fixed 60-enemy Seeker fight with `--gpu-profile` before `-s` and `--perf-log` after `--` in both launches. Added `--ab=no_particles` in the second launch only. Both ended on the same tick, hash and shot counts as the Seeker pair above.

| Probe | Mean frame ms | P95 ms | Avg FPS | GPU mean ms | Transparent pass ms | Opaque pass ms |
|---|---:|---:|---:|---:|---:|---:|
| Normal | 25.221 | 28.943 | 39.6 | 11.048 | 3.34 | 3.32 |
| Suppress particle emission | 25.237 | 28.880 | 39.6 | 8.830 | 1.47 | 3.28 |

This diagnostic keeps the particle nodes and turns off emission each frame, which adds CPU work of its own. The GPU savings did not translate into a measurable frame-rate gain here. Keep the existing effects. Investigate scene processing and draw submission before reducing any visual detail. GPU-limited hardware may respond differently.

## Scene and rendering pass

All gameplay comparisons below use the same local setup, fixed 60 Hz simulation and one rendered frame per tick. The game reports a 2560×1421 window. They compare the working tree against `3c42ed0f`. This pass changes presentation and probes only. No damage, spawn, cap, density or flight-time changes.

### Submission and native preparation

The `--process --proc-census --spans` diagnostic showed the attack-form view taking 2.229 ms per frame, including its shared VFX drawers. The profiler manually visits processing scripts and can call sleeping scripts too. Its timings help rank callbacks, and its overall frame time includes that overhead. The follow-up reduced the Seeker callback from 288 to 27 µs and its sync from 632 to 460 µs under this instrumentation. The attack-form callback stayed close to baseline at 2.205 ms. The second diagnostic captured frame 426 for inspection. Darts, impact effects and ground warnings were visible. That single frame cannot verify animation continuity. The ordinary frame comparison uses `--breakdown` without `--process`.

- The canvas only visits pools that were drawn last frame or receive an instance now. It clears an expired pool once. These pools already manage their own visibility, so EmptyDrawCull skips them.
- A pool with at least 64 instances in the preceding frame packs changed transforms and HDR colors in C++ and submits one full MultiMesh buffer. A smaller pool only writes changed rows. After a bulk upload, hidden rows must be rewritten before reuse.
- C++ prepares held Seeker transforms as one ordered batch. GDScript retains effect admission and fallback, checks for reclaimed effects, skips hidden round motes and avoids repeating placement with an unchanged camera. The Seeker, Glaive and Scatter frame callbacks sleep while empty. Seeker and Glaive view slots now reset interpolation on reuse and use the preceding tick when catching up.
- The extension remains optional for both presentation paths. The two Windows native builds compiled. The new tests cover the buffer layout including HDR, shrink and reuse, idle and wake transitions, zero velocity, effect reclamation and catch-up at two and four ticks.

The headless `pulse_probe.gd` measured 60 changing frames per mode after six warm-up frames for each occupancy of a 384-instance pool. Times include begin, add and finish. These timings exclude GPU costs and the first switch to a dense pool.

| Changing rows | Direct median / P95 µs | Bulk median / P95 µs |
|---:|---:|---:|
| 1 | 1 / 2 | 4 / 4 |
| 8 | 6 / 7 | 7 / 7 |
| 16 | 11 / 11 | 10 / 10 |
| 32 | 22 / 22 | 16 / 24 |
| 64 | 40 / 41 | 29 / 29 |
| 128 | 79 / 80 | 54 / 55 |
| 384 | 244 / 253 | 155 / 158 |

### Effect isolation

The fixed Starfall Seeker command with `--gpu-profile` and `--perf-log` was run normally and with two diagnostic flags, one launch each. All three reached the same tick 790 and state hash. These earlier captures predate the final interpolation and idle changes.

| Flag | Pack roots affected | Sampled mean draw calls | Transparent pass ms | Opaque pass ms | Mean frame ms |
|---|---:|---:|---:|---:|---:|
| None | 0 | 1054 | 3.29 | 3.17 | 24.715 |
| `--ab=hide_pack_flight` | 49 | 969 | 3.38 | 3.33 | 26.023 |
| `--ab=hide_pack_hits` | 64 | 1020 | 3.61 | 3.58 | 26.152 |

The first mask suppresses projectile, trail and bolt geometry. The second covers impact, hit and explosion geometry. Both keep pack animation, lights and admission. GPU cost varied even in the opaque pass. The masks also add CPU work and draw counts are sampled once per wall-clock second. The results do not support removing these effects. A prototype that changed geometry layers caused a renderer crash at shutdown and was discarded. The final masks use renderer visibility and both completed without that crash.

### Transparent sprite experiment

A shader prototype discarded pixels after texture sampling when the atlas alpha or dissolve multiplier was exactly zero. In a separate render-only check, 64 sparks, 64 smoke sprites and 64 blast sprites overlapped on a fixed grid. The six runs alternated baseline, prototype, prototype, baseline, baseline, prototype within one process. Each block measured 100 frames after 50 warm-up frames. All six 2560×1421 captures matched byte for byte. Baseline median GPU times were 1.930, 1.933 and 1.931 ms. The prototype took 1.937, 1.940 and 1.941 ms. The difference is tiny and showed no gain. The prototype was removed. Existing atlas selection and zero-alpha vertex culling remain.

### Fixed fights across biomes

The four mixed rooms use the same 42-enemy Playground roster and Twin L3, Split L3, Rapid Fire L1. Boss rooms use Twin L1 and one boss. All six-second captures follow two seconds of warm-up. The 60-enemy Starfall comparison uses the stacked Seeker command above with three seconds of warm-up and ten seconds measured. All numbers are wall-clock times.

This first comparison included the experimental fragment discard on the candidate side. See the follow-up below for the retained version.

| Fight | Mean ms before → after | P95 ms before → after | Avg FPS before → after | Updated frames over 16.67 ms |
|---|---:|---:|---:|---:|
| Starfall, Seekers | 24.948 → 25.174 | 28.866 → 29.177 | 40.1 → 39.7 | 600/600 |
| Frozen Shore, mixed | 13.475 → 14.327 | 16.585 → 18.087 | 74.2 → 69.8 | 64/360 |
| Red Canyon, mixed | 13.439 → 14.177 | 16.423 → 17.743 | 74.4 → 70.5 | 47/360 |
| Night Rocks, mixed | 13.349 → 14.078 | 16.573 → 17.584 | 74.9 → 71.0 | 41/360 |
| Ruins, mixed | 13.342 → 14.355 | 16.355 → 17.625 | 75.0 → 69.7 | 56/360 |
| Frozen Shore, Brood Mother | 7.119 → 8.101 | 8.751 → 10.054 | 140.5 → 123.4 | 0/360 |
| Red Canyon, Brood Mother | 8.125 → 7.446 | 10.449 → 9.112 | 123.1 → 134.3 | 0/360 |
| Ruins, Gatekeeper | 7.168 → 7.665 | 7.859 → 8.698 | 139.5 → 130.5 | 0/360 |

**Whole-frame target missed.** Mean Seeker sync fell from 661 to 457 µs with 35.02 mean and 47 peak shots. Seeker GPU time rose from 11.097 to 12.024 ms and frame P99 rose from 33.241 to 34.963 ms. All four mixed rooms also ran slower, including the first room with no repeated callbacks. Frozen Shore had higher measured CPU cost even in unchanged simulation code and GPU time rose from 7.258 to 7.949 ms. One pair of separate launches per fight cannot isolate a cause.

The same simulation hash was verified on each side. The tick 490 hashes start with `aacd569b8910` for the four mixed fights, `a4ad45ae623d` for Brood Mother, and `c05d236ca55e` for Gatekeeper. Starfall matched the earlier tick 790 hash. Boss presence was 360/360 frames in each room. Biome comparisons change the Playground setting while retaining the same encounter. They do not measure campaign progression, full boss phases or a soak.

The initial multi-biome probe attempted to register the same node listener again after its first room. Treat those subsequent baseline rows as diagnostic. The updated probe registers global hooks once, resets boss placement per room, includes the boss in filenames, counts presence, and rejects an empty boss capture. The updated runs had no duplicate signal errors.

Reproduce with the same Godot flags as the 42-enemy command above, dropping `--gpu-profile` and `--perf-log`. Use `--secs=6 --warm=2` and replace the enemies, biome, kinds and cards with one row below.

```sh
--biome=frozen_shore,red_canyon,night_rocks,ruins --enemies=42 --cards=gun_twin:3,split_shot:3,gun_rapid_fire:1
--biome=frozen_shore,red_canyon --boss=0 --cards=gun_twin:1
--biome=ruins --boss=2 --cards=gun_twin:1
```

The focused GUT run passed 323 tests across 37 scripts with 37,488 assertions and no GUT orphans. Two orphaned nodes in the draw culling tests were fixed. Godot reported 261 ObjectDB instances and one resource at shutdown. The rendered probes still report cleanup errors at exit. Formatting and lint passed for the 16 changed GDScript files.

### Retained code with the corrected probe

The final comparison used the same probe from `e9f48e79`, the original sprite shader, and the same Windows extension on both sides. The previous presentation scripts from `3c42ed0f` ignore the two added C++ writers. The new presentation ran first and the previous code ran second, reversing the earlier order. All five pairs matched on the full simulation hash, mean and peak player shots and measured frame count.

| Fight | Mean ms before → after | P95 ms before → after | P99 ms before → after | Avg FPS before → after | Frames over 16.67 ms before → after |
|---|---:|---:|---:|---:|---:|
| Starfall Seekers | 25.152 → 24.665 | 28.536 → 28.414 | 31.141 → 31.115 | 39.8 → 40.5 | 600 → 600 |
| Frozen Shore | 14.093 → 13.791 | 17.574 → 17.135 | 18.570 → 18.239 | 71.0 → 72.5 | 37 → 33 |
| Red Canyon | 14.157 → 14.115 | 17.428 → 18.385 | 18.627 → 22.490 | 70.6 → 70.8 | 38 → 49 |
| Night Rocks | 14.459 → 14.123 | 17.636 → 17.796 | 20.150 → 20.479 | 69.2 → 70.8 | 48 → 43 |
| Ruins | 14.014 → 13.954 | 17.293 → 16.964 | 18.692 → 18.182 | 71.4 → 71.7 | 34 → 32 |

In Starfall, average scene processing fell from 15.771 to 15.229 ms and Seeker sync fell from 655 to 450 µs. GPU time also fell from 11.938 to 11.513 ms. Both runs had 35.02 mean and 47 peak player shots. The 1% low went from 25.6 to 26.3 FPS. The change to P99 was negligible. No frame met the 16.67 ms budget.

The four mixed rooms averaged slightly faster in this reversed comparison. Their GPU times also fell. The gain is small relative to the variation between launches. Red Canyon and Night Rocks had worse P99 in this pair. A further repeat with the retained presentation measured 72.9 FPS and 18.554 ms P99 in Frozen Shore, then 71.8 FPS and 18.000 ms P99 in Red Canyon. Both hashes matched. The Red Canyon spike did not repeat. Do not infer a consistent frame-rate gain from these samples.

For that last repeat, the probe also reset the scene timer at the beginning of each measurement. Previously the first CPU span of a subsequent room included the transition from the previous one. Disregard the earlier multi-room `frame.scene_process` means after the first room. The independent whole-frame timer was already reset. The corrected span covered 359 of 360 frames in each room and averaged 9.355 and 9.408 ms respectively.

The largest remaining shortfall is the 60-enemy Seeker fight. Measure the engine's scene update, animated effects and render submission separately in a longer capture. The measured savings in the Seeker callback and native writer are too small to close that gap alone.

## Shared rendering and animated effects

The target is 16.67 ms per frame across builds. The stacked Seeker room is one stress case. Keep comparisons for the other attacks even when improving one form.

### Changes

- PackFx caches per-scene particle lists and switchable children, reuses local materials and looks up the live entry directly on release. Held effects with constant material tracks sample their pose once. Lights disabled by the pack can have animated intensity. Shader motion continues. Timed effects, moving tracks, fades and delayed starts retain normal playback.
- Compatible hero bolts, orbiters, Seekers and hostile shots submit one MultiMesh per mesh layer and effect ID. Placement uses each original root's interpolated transform. Concurrent incompatible tints, differing geometry and particle scenes keep individual meshes. All existing projectile caps, lifetime rules, enemy budgets and effects density settings stay in place.
- Overclock embers keep the same random draws, motion, fade and lifetime in a growing instance buffer. The heat callback sleeps between effects. Each elite bar draws its frame, track, trailing health and fill together. The name stays separate.
- The probe reports the top visible geometry owners after measurement. This count precedes camera culling. The draw column below uses the mean of Godot's once-per-second total draw call samples across passes. Use `--ab=node_projectiles` to isolate the projectile submission change.

### Combat measurements

Godot 4.7.2 Forward+, RTX 3060, 2560 x 1421, fixed input, one process at a time. Starfall uses the code at `e5307a2e` as its baseline. The three other baselines already include the first pack optimizations and Seeker batching. They measure the added shared changes. Each row is a single pair. Launch-to-launch variation can explain small differences.

| Fight | Draw calls | Mean ms | P95 ms | P99 ms | Avg FPS | Frames over 16.67 ms |
|---|---:|---:|---:|---:|---:|---:|
| Starfall, stacked Seekers, 60 enemies | 1049 → 875 | 24.364 → 22.137 | 28.993 → 25.869 | 31.968 → 29.434 | 41.0 → 45.2 | 600 → 600 |
| Red Canyon, Wisps, 60 enemies | 650 → 589 | 17.351 → 16.512 | 21.327 → 20.502 | 24.319 → 27.868 | 57.6 → 60.6 | 196 → 134 |
| Frozen Shore, Double Fire, 42 enemies | 492 → 460 | 13.487 → 13.027 | 16.397 → 16.153 | 18.296 → 16.861 | 74.1 → 76.8 | 16 → 7 |
| Ruins, Laser, 42 enemies | 464 → 434 | 11.504 → 11.385 | 13.209 → 13.610 | 14.374 → 14.753 | 86.9 → 87.8 | 0 → 0 |

The Red Canyon repeat measured 591 calls, 16.950 ms mean, 20.179 ms P95, 22.526 ms P99 and 59.0 FPS. Its hash and shot counts matched. The first run's P99 regression did not repeat, and neither run sustained 60 FPS. The repeat had 172 of 360 frames over budget.

The simulation hashes, tick counts, player shot means and peaks, and PackFx spawn and reuse totals matched within each pair. Laser reported zero player projectiles. This makes its change a useful check on the shared renderer. Its average change is small and the slow frames were slightly slower.

In Starfall the 1% low rose from 25.3 to 28.1 FPS. Time in node processing fell from 11.997 to 11.409 ms, the interval after processing from 2.654 to 2.099 ms, and the draw interval from 5.176 to 4.452 ms. The GPU timer fell from 11.795 to 11.064 ms. CPU and GPU intervals overlap. The original fight with all 3D drawing disabled still took 21.266 ms. The original with all animation mixers stopped took 23.063 ms. Those are diagnostic masks only.

Starfall still needs about 5.47 ms per frame to average 60 FPS. Every measured frame exceeded 16.67 ms. Batching increases the area covered by a single culling bound. Sampled primitives rose from 2.10M to 2.24M even as submissions fell. Future tests should include groups crossing the edge of the camera. The last Starfall frame included 116 visible elite body meshes, 50 sniper meshes and 40 damage labels before culling. Profile those costs across builds and keep tracking P99.

Reproduce with the fixed-input probe, using one argument row per process after the common flags.

```sh
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed --position -10000,-10000 -s scripts/checks/frame_probe.gd -- --fixed-run --size=2560x1440 --spans
--biome=frozen_shore --enemies=42 --secs=6 --warm=2 --cards=gun_twin:3,split_shot:3,gun_rapid_fire:1
--biome=red_canyon --enemies=60 --secs=6 --warm=2 --cards=gun_wisps:1,gun_twin:3,split_shot:3,gun_rapid_fire:1
--biome=ruins --enemies=42 --secs=6 --warm=2 --cards=gun_laser:1,gun_twin:1,storm_core:3
--biome=starfall --enemies=60 --secs=10 --warm=3 --cards=gun_seekers:1,gun_twin:3,split_shot:3,gun_rapid_fire:1,venom_core:3
```

### Visual and regression checks

Separate rendered comparisons used identical, stationary arrangements. The 20 elite bars with names fell from 120 to 60 calls, with a maximum channel difference of 1 in 255. The 132 embers fell from 132 calls to one. Twelve colour samples differed in one column of the image. The 42 Seeker darts fell from 126 calls to three. The 42 Lens orbs fell from 168 calls to four. Seven of the projectiles were deliberately overlapped. To compare the orbs, the probe also froze the glow texture scroll, which runs on shader TIME independently of the controller. All orb pixel differences were confined to the overlap region, with a maximum channel difference of 90 in 255. The production shader is unchanged. Check alpha ordering in crowded combat and against other translucent effects in play.

The targeted headless run passed 548 tests across 56 scripts with 56,028 assertions. Godot reported 283 ObjectDB instances and one resource at exit. GUT reported five UI orphans in the status tests. The rendered probes still report shutdown cleanup errors. An earlier Starfall sample taken while the new script was being renamed failed to load PackFx. It is excluded from all results.

After moving the interpolation reset to follow projectile placement, a final run passed 73 tests in 11 scripts, including end-to-end heat, elite, attack and gun pool scenarios. This run overlaps the larger set. Godot reported 1,310 ObjectDB instances and three resources at shutdown. Formatting and lint passed on all 14 changed GDScript files.

## Enemy rendering, damage numbers and statuses

The comparison starts from the shared rendering pass committed as `95c05d42`. Night Rocks has a fresh baseline. The other four baselines are the final runs in the preceding section, recorded before that commit. All five use the same fixed-input probe flags and machine as above. The additional fight uses the following arguments.

```sh
--biome=night_rocks --enemies=60 --secs=8 --warm=3 --cards=gun_twin:3,split_shot:3,gun_rapid_fire:1,venom_core:3
```

### What changed

- Contact discs have straight sides without intermediate rows. Target rings and daze markers retain 64 steps around the silhouette and use eight segments around the flattened tube. Both individual and batched actors use these meshes.
- Elite poses apply the final body offset and rotation once, without resetting every joint to rest. Wounded elites keep the ordinary health bar hidden. Actors skip redundant position, processing and interpolation writes.
- The room prepares a shared digit atlas from the engine font and draws outlines and fills in two passes. Up to four digits share an instance. A long integer can use several instances. Numbers retain their pool of 40, colours, crit motion, reduced motion and lifetimes. Standalone views, unsupported fonts and custom sizes can use Label3D.
- Status icons reuse their layout until counts, the anchor, camera direction or relative orientation change. The effect layer keeps animating between layout changes. Damage numbers and timed status effects sleep while empty.

### Fixed fights

Draw calls and primitives are means of the once-per-second samples across passes. Frame times use all measured frames. These are short paired runs, so small changes in FPS can reflect run-to-run variation.

| Fight | Draw calls | Primitives (M) | Mean ms | P95 ms | P99 ms | Avg FPS | Frames over 16.67 ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Night Rocks, Double Fire + Venom, 60 | 794 → 770 | 1.830 → 1.590 | 19.051 → 17.915 | 22.338 → 20.443 | 25.535 → 23.151 | 52.5 → 55.8 | 438 → 370 |
| Starfall, stacked Seekers, 60 | 875 → 810 | 2.243 → 2.034 | 22.137 → 21.352 | 25.869 → 25.704 | 29.434 → 32.133 | 45.2 → 46.8 | 600 → 595 |
| Red Canyon, Wisps, 60 | 589 → 569 | 1.659 → 1.455 | 16.512 → 15.784 | 20.502 → 19.077 | 27.868 → 23.350 | 60.6 → 63.4 | 134 → 110 |
| Frozen Shore, Double Fire, 42 | 460 → 445 | 1.118 → 0.976 | 13.027 → 13.354 | 16.153 → 16.004 | 16.861 → 19.033 | 76.8 → 74.9 | 7 → 8 |
| Ruins, Laser, 42 | 434 → 449 | 1.214 → 1.162 | 11.385 → 13.740 | 13.610 → 16.508 | 14.753 → 18.740 | 87.8 → 72.8 | 0 → 16 |

All five comparisons matched on simulation hash, final tick, frame count, player shot means and peaks and PackFx spawn and reuse totals. The three follow-up runs matched those checks too.

- Night Rocks spent 10.865 ms in node processing, down from 11.205 ms. The interval after processing fell from 1.503 to 1.117 ms, and the draw interval from 3.958 to 3.678 ms.
- Starfall repeated at 46.3 FPS with 806 sampled calls and 29.527 ms P99. The first run's 32.133 ms P99 did not repeat. The two runs spent 11.686 and 11.826 ms in node processing against 11.409 ms previously. Savings came mostly after processing and during submission. This fight is still about 4.7–5.0 ms above budget on average.
- Frozen Shore repeated at 69.2 FPS with 456 sampled calls and 24.215 ms P99. Ruins repeated at 79.8 FPS with 458 sampled calls and 17.963 ms P99. Both were slower than the previous pass. Wall-clock sampling visits different points in a fight when frame rate changes.

### Draw calls across the entire fight

The probe now reports `draw_calls_avg` and `primitives_avg` for every measured frame. The old one-second samples remain available for the expensive particle and object counts. A fresh comparison ran the previous presentation code at `95c05d42` and the revised code separately with the updated probe. Each process alternated Ruins Laser and Frozen Shore Double Fire twice with the same cards, 42 enemies, two seconds of warm-up and 360 measured frames per fight. A local wrapper switched only the cards by biome.

| Fight | Mean calls | Mean primitives | Mean ms | P99 ms | Avg FPS | Frames over 16.67 ms |
|---|---:|---:|---:|---:|---:|---:|
| Laser 1 | 450.48 → 450.48 | 1,312,388 → 1,164,660 | 11.455 → 12.652 | 15.226 → 18.163 | 87.3 → 79.0 | 1 → 13 |
| Double Fire 1 | 454.66 → 442.81 | 1,150,489 → 1,007,194 | 13.250 → 12.580 | 17.613 → 16.485 | 75.5 → 79.5 | 10 → 2 |
| Laser 2 | 450.48 → 450.48 | 1,312,394 → 1,164,660 | 11.731 → 12.003 | 15.241 → 16.440 | 85.2 → 83.3 | 1 → 2 |
| Double Fire 2 | 454.66 → 442.81 | 1,150,489 → 1,007,194 | 13.112 → 12.751 | 19.079 → 16.505 | 76.3 → 78.4 | 8 → 3 |

All four pairs matched on the same simulation and pool checks. Double Fire improved on both fresh comparisons. Laser still regressed despite 11% fewer primitives and slightly lower GPU time. Its node processing rose from 6.641 to 7.333 ms and from 6.598 to 6.722 ms. Physics and draw timings varied too. The data do not isolate a cause. Profile CPU callbacks during beam combat and the remaining animated body meshes before drawing conclusions about general frame rate. The 60 FPS floor remains open.

### Visual checks

- A fixed layout of 35 sets of discs, rings and daze markers fell from 313,600 to 80,640 triangles with 19 calls in both cases. In a 1920 × 1080 capture, 52 pixels changed.
- Twelve damage numbers fell from 24 draw calls to two. The stationary comparison covered normal, critical, double critical and weakness hits. Glyph edges differ slightly. The batch shares one transparent sorting bound, so overlapping labels and translucent effects still need a moving-camera play check.
- An intermediate version submitting one instance per digit reduced Night Rocks to 769 calls but measured 19.115 ms per frame against 19.051 ms initially. The final pass includes both grouped digits and the marker geometry change. The fight alone cannot attribute the difference to one optimization.

### Regression checks

The final targeted run passed 218 tests in 29 scripts with 33,258 assertions. It covered the damage pool, idle views, badges, actor visibility, packs, native fixtures, replay checkpoints and end-to-end elite, heat, attack and gun pool fights. Formatting and lint passed on all 11 changed scripts. GUT reported five UI orphans and two numeric comparison warnings. Godot reported 1,318 ObjectDB instances and three resources at exit. The rendered probes also report shutdown cleanup errors. The full CI suite was outside this local check.
