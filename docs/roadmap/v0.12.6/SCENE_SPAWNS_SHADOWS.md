# Scene sync, shadows and first-use costs

Combined comparison on 2026-12-16. The baseline already contains the [previous six upgrades](SIX_UPGRADES.md). The five combat controls used `dfcba271`. The two additional probes were run against the same gameplay at `5c25b1f0` before applying the three changes in `4914e6bd`. The two commits before this round differed only in documentation.

## What changed

- Actor sync reuses positions, HP, maximum HP, tick, egg presence and interpolation state. Native pose processing checks backend eligibility at the first row and again when the batch grows. Facing transforms are copied when changed. Forge height queries visit only visible slabs. The campaign primes the boss-specific views once, then skips that group until the first boss. It keeps updating after the fight for lingering effects and final-arena echoes.
- Shadow-only geometry for dense normal and elite enemies can share a vertex in a 10 mm cell and discard collapsed triangles. Maximum movement of a remapped vertex is under 17.4 mm. This is a small approximation to the cast shadow and can change shadow edges. The visible models, boss and player shadows, render scale, lighting options and effect budgets are unchanged. Without the new native method the original proxy is used.
- Elite reserve preparation now builds the matching proxy shadow too, moving the cost into the loading cover in proxy mode. The detailed trace records creation time by kind under `actors.spawn.kind_<id>`. The number of actors and the tick of each spawn remain unchanged.

## Comparison method

All captures ran one at a time using Godot 4.7.2 debug, Forward+, i7-10700K, RTX 3060, 2560 × 1421 viewport, full internal resolution, high effects and proxy shadows. VSync and frame limiting were off. Hardware, OS scheduling and shader caches can affect short runs. These are aggregate measurements of the three changes together.

In the matched runs, the engine advances at a fixed 1/60 s per rendered frame. FPS below measures how many such frames could be rendered per second of wall time. It is not a 60 FPS lock. Every combat and boss case uses three seconds of warm-up and eight seconds of measurement. The campaign measures 24 seconds after arrival on each floor. P99 is the frame time at the 99th percentile. Lower is better.

## Matched combat

| Encounter | Before FPS | After FPS | Change | P99 ms before → after | GPU ms before → after |
|---|---:|---:|---:|---:|---:|
| Frozen Shore · Basic | 104.5 | 109.8 | +5.1% | 12.53 → 13.29 | 7.01 → 7.42 |
| Ruins · Laser | 85.4 | 89.7 | +5.0% | 15.19 → 16.41 | 8.15 → 8.33 |
| Red Canyon · Wisps | 64.2 | 65.9 | +2.6% | 20.07 → 20.48 | 8.95 → 9.22 |
| Night Rocks · Double Fire and Venom | 56.4 | 58.5 | +3.7% | 23.17 → 21.98 | 11.67 → 12.01 |
| Starfall · Stacked Seekers | 51.4 | 54.0 | +5.1% | 26.43 → 24.08 | 12.48 → 12.24 |

Mean node processing time fell in all five fights. Night Rocks went from 10.65 to 10.10 ms and Starfall from 10.80 to 10.12 ms. Mean draw counts were unchanged to the nearest draw. The renderer submitted roughly 1.4–1.9% fewer primitives, but GPU time rose in four cases. This does not establish a GPU speedup. The heaviest two cases improved their tail latency while the lighter three regressed slightly.

## Bosses

| Encounter | Before FPS | After FPS | Change | P99 ms before → after | Median ms before → after |
|---|---:|---:|---:|---:|---:|
| Brood Mother · Frozen Shore | 119.4 | 126.4 | +5.9% | 13.68 → 11.88 | 7.40 → 7.50 |
| Foundry · Red Canyon | 109.8 | 115.2 | +4.9% | 18.32 → 18.19 | 8.84 → 8.36 |
| Gatekeeper · Ruins | 128.9 | 130.8 | +1.5% | 10.54 → 10.11 | 7.58 → 7.48 |

All three used Twin L1 and each boss was present for 480/480 measured frames in both runs. These are opening combat windows in the Playground. A 302.48 ms baseline frame at Brood Mother frame 413 included 252.63 ms after node processing. The corresponding frame was 34.15 ms after. Removing just the worst frame from both runs as a sensitivity check changes 119.4 → 126.4 FPS to 128.9 → 127.3. Treat the typical Brood Mother performance as flat. All headline figures include the stalls.

## Campaign progression

The campaign probe starts a seeded run through Main, waits for arrival, walks toward successive doorways using movement input and aims at nearby visible enemies. It uses the starter loadout, normal damage, actual campaign room logic, waves and pickups. There are no injected enemies, granted cards, invulnerability or teleports along the route. The third-floor segment enters through the normal next-floor function with earlier floors skipped. It does not represent a full playthrough or a developed late-game build.

| Segment | Before FPS | After FPS | Change | 1% low FPS before → after | P99 ms before → after | Frames over 10 ms before → after |
|---|---:|---:|---:|---:|---:|---:|
| Frozen Shore · Floor 1 | 106.3 | 107.2 | +0.8% | 45.5 → 51.8 | 14.68 → 14.53 | 245 → 267 |
| Night Rocks · Floor 3 | 100.2 | 104.1 | +3.9% | 46.2 → 53.2 | 14.45 → 14.19 | 618 → 460 |

Floor 1 covered 101.1 m across four rooms with 156 ticks of visible targets. Floor 3 covered 45.3 m in two rooms with 290 such ticks. An initial Floor 3 baseline diverged after about 16 seconds and was discarded. The replacement probe isolates the driver's input latch from device events and logs position and held buttons. Repeating both versions with that probe matched player coordinates and held buttons on all 1,440 frames. The original Floor 1 pair already matched before the input isolation change.

## Spawn spikes

In the detailed Night Rocks trace, frame 242 brought 15 actors into the scene. The pre-change suite measured 30.42 ms of actor creation. A separate single-room capture with per-kind counters measured 33.81 ms. The combined update measured 16.25 ms. Breaker and Conduit together dropped from 20.09 to 0.71 ms across the two per-kind traces. Preparation moves their work earlier and is not included in the measured combat window. The same wave still spent 7.16 ms on one Swarmer. Starfall also still had a 14.39 ms spawn burst on frame 62, including 6.82 ms on a Mender. First-use costs are not fully solved.

Actor sync in the detailed traces went from 1.98 to 1.73 ms in Night Rocks and 2.03 to 1.85 ms in Starfall. The instrumented runs add overhead and exhibit variation elsewhere in the frame. Use the fixed controls above for whole-frame comparisons.

## Real-time combat

Without fixed steps, a faster renderer samples the simulation at different ticks. Actor and projectile populations can differ. These trials give a sense of actual play and of variation between runs. The last two columns are the latest pair run back to back with the baseline in a separate checkout.

| Encounter | Before range, 3 runs | After range, 2 runs | Latest before FPS | Latest after FPS |
|---|---:|---:|---:|---:|
| Basic | 112.8–130.6 | 118.5–119.6 | 112.8 | 118.5 |
| Laser | 91.0–109.8 | 104.0–110.4 | 91.0 | 110.4 |
| Wisps | 68.1–80.6 | 75.0–80.6 | 68.1 | 80.6 |
| Double Fire and Venom | 51.1–56.3 | 54.9–59.1 | 51.1 | 59.1 |
| Stacked Seekers | 50.7–53.8 | 52.4–57.6 | 52.1 | 57.6 |

All five ranges overlap. The first upgraded session trailed both earlier baseline sessions in four cases. The later paired runs improved in all five, but the Laser baseline alone varied by almost 19 FPS between sessions. The fixed comparisons give a better estimate of the size of the change. Neither heavy build held 60 FPS.

## Where GPU time goes

The instrumented build captured renderer timings for 2,395 of 2,400 measured combat frames. The table shows mean GPU milliseconds per matched renderer frame. CPU work overlaps GPU work, so saving a millisecond on the GPU does not guarantee a millisecond off the full frame.

| Encounter | Opaque | 3D transparent | Directional and spot shadows |
|---|---:|---:|---:|
| Basic | 2.73 | 0.82 | 0.08 |
| Laser | 3.13 | 1.33 | 0.10 |
| Wisps | 3.57 | 1.48 | 0.12 |
| Double Fire and Venom | 3.62 | 3.81 | 0.13 |
| Stacked Seekers | 3.75 | 4.23 | 0.12 |

Opaque rendering is the largest GPU pass in the first three workloads. Transparent rendering overtakes it in the last two. Prioritize isolating transparent layers in both heavy fights and measuring common opaque materials across the suite before spending more time reducing shadow triangles.

## Verification

The ten matched comparisons covered 6,720 measured frames per version. Final simulation hashes, tick counts and per-frame actor and projectile counts agreed. Both native builds succeeded. All 76 scoped GUT tests in 15 scripts passed with 32,940 assertions, including the boss effect sleep and wake checks. Formatting and lint passed for 13 edited GDScript files. Godot still reported 1,719 outstanding ObjectDB instances and three resources in use at test shutdown. These checks did not include full CI, release builds of the game or a manual comparison of shadow edges.

## Reproduction

Use the [combat profile guide](../../process/COMBAT_TRACE.md) for the isolated profile, native build and common Godot flags. Keep the requested window at 2560 × 1440 and check the recorded viewport. Run sequentially. `godot` below stands for the 4.7.2 console executable.

```text
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed -s scripts/checks/combat_trace.gd -- --fixed-run --size=2560x1440 --spans --warm=3 --secs=8 --suite --control
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed -s scripts/checks/boss_trace.gd -- --fixed-run --size=2560x1440 --spans --warm=3 --secs=8 --cards=gun_twin:1 --control
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed -s scripts/checks/progression_probe.gd -- --floor=1 --biome=frozen_shore --secs=24
godot --path . --fixed-fps 60 --resolution 2560x1440 --windowed -s scripts/checks/progression_probe.gd -- --floor=3 --biome=night_rocks --secs=24
```

For the real-time combat run omit `--fixed-fps 60` and `--fixed-run`. For instrumented combat add `--gpu-profile` before `-s` and omit `--control`. Each campaign run writes `frames.csv` and `run.json` under `build/perf/progression_*`. Compare only matching final hashes, tick counts, room, HP, actor and projectile histories. Current probes also record held buttons and coordinates. Real-time results lack corresponding fixed ticks and must be reported separately.
