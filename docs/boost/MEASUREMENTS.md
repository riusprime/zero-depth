# Boost measurement record | 0.14.1

## Scope

Recorded Windows x64 release builds, Godot 4.7.2, Forward+ Vulkan, GeForce RTX 3060, Intel Core i7-10700K. Off-screen 2560 x 1440 at 100% scale, uncapped, VSync off, high lighting, shadows and effects, TAA, 2x filtering, enemy VAT and proxy shadows. Ambient occlusion and glow off. Dummy audio. Timings cover active play. Loading, transitions and decisions are separate. Main-loop and render-thread intervals are distinct from monitor presentation.

Compute FPS as total frames divided by elapsed play seconds. Compute 1% low as the reciprocal of the mean duration of the slowest 1% of intervals. Frame budgets are 16.67 ms at 60 FPS, 10 ms at 100 and 6.94 ms at 144. An average cannot guarantee a floor.

## What the evidence supports

The original 150.4 and 151.3 FPS Boost totals are withdrawn. Four floor visits on D4, Y4, X4 and X5 skipped wall creation even though gameplay hashes matched. All three affected pairs were removed from the historical comparison. The reference also reported exit or Vulkan errors for K4, K7 and H4. Keep those excluded. The earlier Wispwood K4 rune-swap pause of about 394 ms remains an open limitation.

| Six qualifying historical pairs B, S, E, A, T, K6 | Average FPS | 1% low FPS | p99 ms | Above 16.67 ms |
| --- | ---: | ---: | ---: | ---: |
| 090 | 126.9 | 61.3 | 13.50 | 364 / 303,423 |
| Boost v14mt | 151.8 | 88.9 | 10.60 | 18 / 362,677 |

The fixed v15mt player, subsequently versioned 0.14.1, had four targeted real-time checks. These are separate from the six historical comparisons. No full post-fix campaign average was measured.

| Resumed session | Average FPS | 1% low FPS | p99 ms | Longest ms |
| --- | ---: | ---: | ---: | ---: |
| Duelist, Wispwood to Night Rocks | 148.0 | 91.2 | 10.11 | 20.39 |
| Duelist, Night Rocks to Ruins | 160.6 | 87.5 | 10.35 | 39.95 |
| Summoner, Twin Wardens | 145.8 | 72.8 | 11.89 | 48.01 |
| Duelist, late Ruins wave | 98.2 | 59.9 | 15.44 | 21.53 |
| All four, 34,725 intervals | 140.5 | 68.4 | 13.25 | 48.01 |

There were 26 main-loop intervals above 16.67 ms, 21 in late Ruins. The independent render clock measured 140.6 FPS with 35 intervals above 16.67 ms. The 39.95 ms spike followed a choice at tick 17,648. Retain the slow frames. Sustained 100 FPS and a hard 60 FPS minimum remain unproven.

For wall cost only, intersect the old and fixed gameplay ranges on affected floors. Use D4 through tick 3,600, X4 after 15,879 through 17,884, X5 through 2,400, Y4 after 14,087 through 16,232 and X5 after 16,447 through 19,800. Exclude Wispwood, where both builds had walls. Over about 214.6 seconds per build the measured rate changed from 141.33 to 139.98 FPS, about 1% or 0.068 ms per frame. The 1% low changed from 70.3 to 67.6. Separate runs and different cache histories limit causal attribution. Never subtract averages across different workloads.

## Regressions to guard against

1. Preserve matched inputs, initial state, settings, tick endpoint and hero build. Check event order, damage, RNG, inventory, kills and hashes. Exercise stacked and refreshed effects, movement-dependent bleed, removal, floor transitions and save restoration.
2. Check both the queue and real rendered output. With seed 1239528712 the fixed Duelist route built 139 Wispwood, 150 Night Rocks and 167 Ruins procedural wall meshes. Six Ruins meshes were intentionally hidden. These counts describe the recorded route only. Require appropriate wall jobs for the actual map, including the dedicated final arena path. Confirm rendered geometry near the camera against collision and minimap boundaries.
3. Exercise consecutive portals in one process. Let a run end, press Restart on the end panel, walk to a boundary, and restart again. In the recorded Summoner run the death occurred at tick 16,232 after 525 kills. Belfry and Red Canyon loaded 96 and 92 wall meshes. Inspect the camera after leaving spawn. Empty space over a spawn pad is inconclusive.
4. Keep accelerated functional captures separate from real-time timing. Reject mismatched state, unexpected engine errors, missing geometry, other running games, contaminated profiles or missing clock samples. If a change only affects a subsystem, favor its small tests. When performance retesting is requested, start with five representative real rooms, including a dense late wave, and expand only when justified and authorized.
5. The local delivery includes the corrected audit, wall comparison and machine-readable checks. Large raw recordings and the private test controller are outside Git. A new clone needs the original tapes to reproduce the exact numbers. The repository's unit tests are useful for correctness but cannot reproduce those FPS figures.
