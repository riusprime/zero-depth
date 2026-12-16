# v0.12.6 progress

## Where we are

Local performance work based on 86a17426. PR #14 covers the previous patch. See the [Astra checklist](PLAN.md#astra-checklist-as-of-2026-12-16) and the [latest fixed fights](#body-cues-and-actor-updates).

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
