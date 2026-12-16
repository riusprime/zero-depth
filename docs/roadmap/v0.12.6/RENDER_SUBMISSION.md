# Rendering and submission

## Method

The comparison uses a fresh baseline at `90c4db5f` including the [scene, shadow and spawn changes](SCENE_SPAWNS_SHADOWS.md). Measurements are local to the same PC on 2026-12-16. Godot 4.7.2 debug, Forward+, RTX 3060, i7-10700K, 2560 × 1421 viewport at full 3D resolution, VSync and frame cap off. The effect budgets, light settings, enemy counts, gameplay and projectile rules stayed the same.

Reproduce with the [four benchmark commands](SCENE_SPAWNS_SHADOWS.md#reproduction), one at a time. Combat and bosses use 3 seconds of warm-up and 8 seconds of measurement. Each replay advances one 60 Hz simulation tick per frame. FPS here measures replay throughput in wall time. The ordinary real-time clock is reported separately. The detailed trace has extra instrumentation and is used only for attribution.

The boss rows cover the opening of each fight in the Playground with Twin L1. The campaign rows follow 24 seconds of regular starter gameplay on each selected floor, with movement, damage, loot and room transitions. The probe goes directly to the third floor through the normal next-floor function. This is a sample of progression, not a full campaign.

## Where the work went

A diagnostic paused the stacked Seekers replay and hid one group of render instances at a time. With everything visible, the 3D transparent pass measured 5.04 ms at the start and 4.71 ms at the end. Hiding the poison clouds brought it to 2.41 ms, hiding the bubbles to 3.90 ms, and hiding local omni lights to 3.72 ms. Those effects overlap, so the savings cannot be added. Each measurement used 25 frames after 10 settling frames. Pausing gameplay leaves shader time running. This identifies expensive layers in one scene. All gameplay comparisons below have the layers enabled.

## Changes kept in `2d8b9632`

- Transparent meshes, smoke and particles now skip unused mask and displacement work. Fully faded blended layers collapse at the vertex stage. The shader rejects zero-alpha fragments before normal, colour and lighting work. The original opacity curves, proximity fade and dither rules remain in use. No minimum visible opacity threshold was introduced.
- Textured stage floors use one world XZ texture projection with the original repeat scale, tint, mipmapping and anisotropic filtering. This applies to flat room tiles. Checkers and specially modelled ground retain their own materials. Each triangle of a procedural wall selects its top or face texture before sampling both sharp and soft detail levels. The same choice applies when a wall fades.
- The three textured elite models use the existing rigid skinning code. They keep the same pivot animations and use one surface per body for submission. The proxy shadow is built from the standing original model before merging. The larger culling bounds account for the rise out of the ground. Other enemy types keep their previous path. The probe's floor description and switches for comparing unmerged rigs were updated.

### Experiment removed

The first instrumented build (`650d12f4`) also bounded the crowd shader's interpolation loop by the active axes. Depth pre-pass times increased in every matched combat case, from 0.48–1.04 ms to 0.67–1.57 ms. That experiment was removed before collecting final control, boss, campaign and real-time results.

## Matched throughput

| Scenario | Before FPS | After FPS | Change | 1% low FPS | P99 frame ms | Draws | GPU ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Frozen Shore · Basic | 113.4 | 120.5 | +6.3% | 75.3 → 82.0 | 11.42 → 10.95 | 302 → 295 | 7.18 → 6.51 |
| Ruins · Laser | 90.8 | 94.9 | +4.5% | 55.2 → 74.5 | 15.93 → 12.79 | 394 → 383 | 8.09 → 7.54 |
| Red Canyon · Wisps | 68.0 | 67.0 | −1.5% | 50.0 → 47.2 | 19.07 → 19.85 | 479 → 468 | 8.42 → 8.50 |
| Night Rocks · Double Fire and Venom | 60.4 | 60.1 | −0.5% | 39.7 → 40.7 | 21.16 → 21.73 | 654 → 635 | 10.69 → 10.62 |
| Starfall · Stacked Seekers | 54.5 | 55.1 | +1.1% | 34.6 → 37.0 | 25.40 → 23.88 | 687 → 661 | 11.09 → 10.97 |
| Brood Mother | 126.7 | 140.2 | +10.7% | 23.2 → 44.5 | 18.63 → 10.72 | 150 → 150 | 5.71 → 5.36 |
| Foundry | 116.1 | 120.2 | +3.5% | 49.5 → 50.8 | 18.80 → 18.15 | 248 → 248 | 5.77 → 5.29 |
| Gatekeeper | 134.3 | 139.3 | +3.7% | 95.2 → 91.2 | 9.60 → 9.93 | 144 → 144 | 5.37 → 5.13 |
| Frozen Shore · Floor 1 | 119.1 | 123.8 | +3.9% | 48.6 → 66.4 | 13.68 → 10.92 | 371 → 371 | 7.33 → 6.99 |
| Night Rocks · Floor 3 | 116.2 | 119.2 | +2.6% | 58.9 → 62.0 | 12.22 → 11.14 | 345 → 345 | 7.24 → 7.01 |

All measured stalls remain in the table. Dropping the five slowest frames on each side as a sensitivity check changes Brood Mother from 126.7 → 140.2 FPS to 132.9 → 143.4. The 102.70 ms baseline stall exaggerates the improvement. The median frame improved from 7.38 to 6.81 ms.

Draw counts fell in every combat replay. The three boss openings had unchanged mean counts. Even with 26 fewer draws in Starfall, average throughput moved by only 0.6 FPS. Its slowest 1% of frames improved. The Wisps replay regressed slightly on both mean FPS and its slowest frames.

On floor 1, frames above the 10 ms budget for 100 FPS fell from 67 to 29 out of 1,440. The worst frame went from 60.06 to 46.52 ms. On floor 3, frames above budget fell from 64 to 39, with a worst frame of 53.26 → 52.74 ms. This gives higher averages and better lows on these routes, with occasional stalls still well over budget.

## Real-time game clock

| Scenario | Before FPS | After FPS | Change | 1% low FPS | P99 frame ms |
|---|---:|---:|---:|---:|---:|
| Basic | 134.4 | 137.7 | +2.5% | 90.4 → 94.0 | 9.76 → 9.51 |
| Laser | 113.5 | 117.1 | +3.2% | 68.3 → 74.3 | 12.76 → 12.36 |
| Wisps | 84.9 | 86.1 | +1.4% | 53.6 → 53.6 | 17.91 → 17.28 |
| Double Fire and Venom | 60.4 | 58.7 | −2.8% | 36.5 → 36.7 | 23.93 → 25.67 |
| Stacked Seekers | 59.7 | 58.7 | −1.7% | 34.4 → 37.2 | 27.59 → 24.17 |

On the ordinary clock, workloads change with frame timing. For example, Starfall averaged 589 draws before and 598 after on different frames. On identical ticks it went from 687 to 661. Each table uses a single pair per encounter. Small differences can fall within session variation. Even the previous session with the same baseline gameplay reached 57.6 FPS in real-time Seekers. The results do not demonstrate sustained 60 FPS in the two heavy builds.

## Detailed pass timings

Mean milliseconds in the separate instrumented combat captures. Each version had 2,395 matched GPU samples for 2,400 measured frames. The node and draw spans are elapsed main-loop intervals, and the draw span can include waiting. Viewport CPU is the engine's render CPU reading. CPU and GPU timelines overlap. Adding pass timings to the CPU intervals would double count work.

| Scenario | Opaque GPU | Transparent GPU | Depth GPU | Viewport CPU | Draw span | Node processing |
|---|---:|---:|---:|---:|---:|---:|
| Basic | 2.67 → 2.43 | 0.80 → 0.77 | 0.48 → 0.47 | 0.87 → 0.79 | 2.05 → 1.88 | 5.54 → 5.12 |
| Laser | 3.03 → 2.81 | 1.20 → 1.12 | 0.69 → 0.67 | 0.92 → 0.92 | 2.34 → 2.32 | 6.29 → 6.26 |
| Wisps | 3.24 → 3.02 | 1.34 → 1.26 | 0.91 → 0.91 | 1.15 → 1.13 | 3.25 → 3.19 | 8.97 → 8.93 |
| Double Fire and Venom | 3.35 → 3.12 | 3.52 → 3.02 | 0.97 → 0.96 | 1.47 → 1.44 | 3.74 → 3.65 | 10.11 → 9.99 |
| Stacked Seekers | 3.37 → 3.15 | 3.71 → 3.18 | 1.04 → 1.04 | 1.54 → 1.50 | 3.92 → 3.79 | 10.16 → 10.04 |

The two heavy fights each spent about 14% less GPU time in the transparent pass. Opaque timings fell by 0.22–0.24 ms across all five. The heavy builds saved only 0.03–0.05 ms of viewport CPU time. The ordinary controls above also showed smaller whole-viewport GPU gains than the detailed pass comparisons. These timings give no basis for predicting large FPS gains from more draw merging alone. The shared scene callbacks are a better next target to isolate in both heavy fights.

In Night Rocks and Starfall respectively, world-view sync took 4.37 and 4.88 ms, including 1.61 and 1.70 ms of actor sync. The attack-form canvas recorded 2.28 and 1.84 ms in its frame callback. Those callbacks are worth testing against matched inputs before deciding how much work to move to native code.

## Verification

- All ten pairs matched final simulation hashes, tick counts and per-frame actor and projectile counts across 6,720 frames per version. The campaign pairs also matched positions, button state, room and HP at every tick.
- Rendered comparisons of the two room textures at 800 × 600 showed a maximum difference of one level per 8-bit channel. The three sampled effect materials at zero and 0.65 opacity matched pixel for pixel at fixed shader time.
- The [rig comparison](../../../scripts/checks/rig_compare.gd) captured 13 poses for each elite, including attacks, flash, tint and death. All passed. Including the shadow proxy, the number of submitted model surfaces went from 9 to 2 on Breaker and Rift Hunter, and 6 to 2 on Conduit. This is a per-model surface count. Scene draws also depend on instancing and culling.
- All 101 scoped GUT tests passed. A first run reported nine temporary skeleton physics helpers after same-frame retirement and reuse. The test now waits for queued deletion and verifies each old actor was freed. The 13 affected elite and architecture checks passed on rerun without orphan warnings. Lint and formatting passed for nine edited GDScript files.
- Rendered runs still reported texture and resource cleanup errors on exit in the baseline and updated builds. No shader or script failures occurred in the final captures. Full CI, release-export performance and a complete visual review of all effects are outside these measurements.
