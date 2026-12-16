# v0.12.6 progress

## Where we are

Local performance work based on 86a17426. PR #14 covers the previous patch. See [PLAN](PLAN.md).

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
