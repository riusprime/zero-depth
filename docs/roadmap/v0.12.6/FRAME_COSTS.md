# Where the frame goes

Measured locally on 2026-12-16 on the i7-10700K and RTX 3060. The game used Godot 4.7.2 Forward+, 2560 × 1421 windowed, high effects, enemy VAT, proxy shadows, no VSync and no FPS cap. The Windows editor executable reports a debug build. The matching export templates were absent. This is a project benchmark, and release performance still needs verification.

The [reproduction guide](../../process/COMBAT_TRACE.md) describes the logs. The runs used the gameplay at `0768c746` with additional opt-in timers. Each scenario warmed up for three seconds and measured eight. Repeating the suite does not establish a guaranteed minimum across all rooms, bosses or hardware.

## Real-time performance

These runs allow zero or more physics ticks per frame. The basic gun cleared 100 FPS on average. No workload sustained a 10 ms frame budget. The cards, enemies and biomes vary together. Do not infer the cost of one card by subtracting two rows.

| Fight | Mean FPS | 1% low FPS | Mean ms | P99 ms | Frames above 10 ms |
|---|---:|---:|---:|---:|---:|
| Frozen Shore, basic gun, 20 enemies | 123.8 | 63.4 | 8.08 | 13.54 | 70 / 991 |
| Ruins, Laser, 42 | 105.2 | 64.8 | 9.51 | 14.26 | 249 / 842 |
| Red Canyon, Wisps, 60 | 66.6 | 32.8 | 15.02 | 27.65 | 475 / 534 |
| Night Rocks, Double Fire and Venom, 60 | 51.9 | 28.4 | 19.28 | 27.67 | 415 / 415 |
| Starfall, stacked Seekers, 60 | 46.8 | 27.5 | 21.38 | 34.42 | 375 / 375 |

In Frozen Shore 510 of 991 frames had zero physics steps. In Starfall 106 of 375 had two. Starfall intervals with one step averaged 19.69 ms and those with two averaged 25.65 ms. Slow frames can cause catch-up. This comparison alone cannot assign the whole difference to the extra tick.

## Where to look on the CPU

For repeatability the next measurements drive the same inputs for 480 frames at one simulation tick per frame. The instrumented run records CPU and GPU detail. The control only keeps coarse timing spans and counters. All pairs matched state hashes and final ticks. One GPU readback per fight fell outside the measured range. The CPU profile partitions elapsed time, including engine waits. The following columns are separate intervals in milliseconds except the two totals. Rounding and the remaining intervals account for the difference.

| Fight | Control total | Trace total | Scene sync and frame listeners | Attack canvas and VFX | Other node processing | Draw and present | Simulation | Probe interval |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Basic | 10.10 | 10.16 | 3.50 | 0.62 | 1.68 | 2.02 | 0.91 | 0.67 |
| Laser | 12.41 | 12.77 | 4.41 | 0.96 | 1.81 | 2.52 | 1.12 | 0.69 |
| Wisps | 17.09 | 17.90 | 5.92 | 2.13 | 2.56 | 3.57 | 1.83 | 0.80 |
| Venom | 20.39 | 19.62 | 5.77 | 2.43 | 3.28 | 4.04 | 1.68 | 0.84 |
| Seekers | 22.64 | 21.89 | 6.27 | 2.12 | 3.25 | 4.19 | 3.46 | 0.87 |

The control and trace differ by up to 0.81 ms in either direction. A second uninstrumented run measured 21.94 ms in Starfall. These differences include launch variability. Use the trace for attribution, not exact savings. Within the instrumented Starfall frame, removing the entire 3.46 ms simulation would still leave about 18.43 ms at this cadence. A simulation-only rewrite cannot close that gap.

- Actor sync was the largest individual view across the five rooms at 0.91–2.25 ms. In Starfall it used 2.15 ms inside scene sync. The avatar callback also used 0.94 ms across about 21 calls per frame. HUD sync added 0.63 ms inside the frame listeners. The other node interval includes engine internals and callbacks that still need finer isolation.
- In Starfall the 2.12 ms attack canvas spent 2.02 ms in its effects drawers. Impacts, variant effects, status effects and hostile projectile lights accounted for 0.53, 0.47, 0.33 and 0.26 ms. The final attack pool upload took 0.004 ms. In Night Rocks the bolt drawing loop cost another 0.84 ms within the 2.43 ms total. Laser's worst frame included 7.87 ms in hostile projectile lights and no active damage numbers.
- In Starfall the damage number animation callback now costs 0.105 ms on average and status sync costs 0.141 ms. Small further improvements there cannot save multiple milliseconds by themselves.
- A different problem dominates some spikes. On measured frame 242 in Night Rocks, 15 actor views cost 32.14 ms to construct and attach within a 55.94 ms frame. The control peaked on the same frame at 66.94 ms. Starfall also peaked on frame 242, with 15 spawns costing 9.96 ms in the trace and a 42.58 ms control frame. Night Rocks only spawned new views on 13 of 480 frames. The probe refills enemies in groups, so confirm the frequency in normal rooms.

## GPU and draw workload

The two controls below differ only in internal 3D scale. The full window and 2D layer stay at 2560 × 1421. The half-scale 3D target is 1280 × 711. State hashes and tick counts match across the two controls and full profile. These are one pair each. Small FPS differences can fall within run variation.

| Fight | Mean draws | Primitives, millions | GPU ms full → half | Whole frame ms full → half | FPS full → half |
|---|---:|---:|---:|---:|---:|
| Basic | 333 | 0.52 | 7.05 → 2.93 | 10.10 → 9.02 | 99.0 → 110.8 |
| Laser | 453 | 1.11 | 7.98 → 3.67 | 12.41 → 11.72 | 80.6 → 85.3 |
| Wisps | 565 | 1.38 | 8.85 → 4.97 | 17.09 → 16.83 | 58.5 → 59.4 |
| Venom | 781 | 1.64 | 11.75 → 5.58 | 20.39 → 18.61 | 49.0 → 53.7 |
| Seekers | 810 | 1.99 | 12.08 → 6.05 | 22.64 → 21.75 | 44.2 → 46.0 |

Starfall's GPU saved about 6 ms. The frame saved 0.89 ms. CPU and GPU timelines overlap, and most of that GPU saving did not shorten the frame. The GPU alone also exceeded 10 ms in both heavy full-resolution controls.

The separate timestamped trace identifies the expensive passes. In Starfall transparency cost 3.73 ms, opaque geometry 3.22 ms, the depth prepass 0.93 ms and screen-space indirect lighting 0.88 ms. In Night Rocks transparency cost 3.52 ms and opaque geometry 3.19 ms. The basic scene already spends 2.67 ms on opaque geometry, against 0.83 ms on transparency. Transparent effects are only one part of the cost. The engine includes the full-screen ink outline in the transparent pass. Its time cannot be assigned to particles alone.

Starfall averaged 4,527 nodes in the tree, 107 active pack effects, 630 visible-pass draws, 107 shadow draws and 72 canvas draws. Shadows contributed about 853,000 primitives, but the GPU shadow render pass itself only measured 0.19 ms. The 3D draw count, viewport time and scene node count describe different work.

## Why the increments are small

The Astra plan for v0.12.0 proposed reductions in individual systems. Its 40–60% goal referred to inclusive attack processing and its 25–40% goal to the transparent GPU pass. Its extreme-build target was 60 FPS. The older scenes and workloads are different, so these captures cannot prove a reduction relative to those percentages. A 40% cut to today's 2.12 ms attack callback would save at most 0.85 ms directly. At 22.64 ms a frame that is about 44.2 → 45.9 FPS, even if the whole saving reaches the frame. At 100 FPS every frame has only 10 ms.

## Priorities for the next implementation

1. **Reduce recurring actor work.** Measure individual enemy kinds, then separate reading columns, computing pose and effect data, and applying changes to nodes. Expand packed actor and animation batches where many enemies share geometry. Preserve silhouettes, hit cues, attack windups and interpolation. Prove the gain on the same scenes with instrumented and control timings.
2. **Remove creation spikes.** Time model construction, rig binding, bar setup, materials and tree attachment separately. Test bounded prewarming and reuse by enemy kind, with resets for tint, status, death and interpolation. Keep the same spawn tick and population. Confirm the hitch also occurs in live rooms.
3. **Batch effects and submissions.** Start with variants, hits, hostile lights and status effects. Measure the cost of updating their scene nodes separately from GPU transparency. Compare reversible diagnostic masks for the opaque stage and the ink and effect layers. Keep visual quality and enemy readability constant for any shipping change.
4. **Use C++ for measured loops.** Existing native Seeker targeting and turning still leave 1.34 ms in the full steering phase. Test one call over packed rows, with hit ordering and replay parity. The broader candidate is generating packed per-enemy transforms and flags. Wrapping individual scene setters in C++ still pays for node updates and rendering. Do not start with the 0.004 ms pool upload or a general simulation rewrite.
5. **Validate in a release export** before judging the final 100 FPS target. Compare debug and release on a representative live floor with boss phases, then repeat after individual changes. Track both the 10 ms miss count and P99.

## Verification

The full profile, fixed control, real-time control and half-scale control contain 10,357 frames in total. The report checked the wall interval sum on every frame, matched 2,395 GPU readbacks to 2,400 instrumented frames and validated the three fixed-input hashes for each fight. A further control using the original frame probe supplied the repeat noted above. Smoke checks covered the report's five selectors and rejection of mismatched hashes and settings. The local archive contains the four primary sets of logs and the standalone dashboard.

All 103 targeted tests passed across 15 scripts, including the recorder and end-to-end play log. The six changed Godot scripts passed formatting and lint. Godot reported 992 ObjectDB instances and three resources at headless shutdown. Rendered probes also reported cleanup errors at exit. No full CI run or release export was performed.
