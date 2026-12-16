# Six combat performance changes together

The [original profile](FRAME_COSTS.md) measured the starting point. This follow-up compares that gameplay (`0768c746` with the trace harness) against `dfcba271` on 2026-12-16. The [capture guide](../../process/COMBAT_TRACE.md) describes the flags and the offline dashboard. All runs used the same i7-10700K, RTX 3060, Godot 4.7.2 debug executable, Forward+, 2560 × 1421 viewport, high effects, proxy shadows, full internal resolution, no FPS limit and VSync off. Each fight warmed for 3 seconds and ran for 8 measured seconds. Only one instance ran at a time.

## What changed

1. **Enemy animation.** Dim Needle, Ember Charger, Frost Charger and Split Sniper now use their base model's shared animation data and batched transforms. Their colours are baked separately. The Split Sniper retains its second kick. Turning enemy VAT off still builds individual models.
2. **Spawning.** Each floor can prebuild and retain one complete visual model per elite kind. After its fall the model resets its pose, movement, hit flash and timers. A new actor still gets its own ID, bar, attachments and shadow.
3. **Scene processing.** ActorViews advances the active elite poses and all elite bars together, reading the camera once. The four newly batched enemy variants also leave individual scene processing.
4. **Submission.** The variant bodies and their indicators use shared draws. Rubble patches keep the same 16 seeded pieces and sink animation using two MultiMeshes.
5. **Effects.** One native call draws a fan of impact sparks or spray within the full-brightness budget. At the budget boundary the existing per-piece rule still applies. Held effects skip countdown scans. Ground and status colours are reused. Light requests search compatible colours in their original order.
6. **Simulation.** The common Seeker rows share target ranks and turn in a packed C++ call. Special flight rules, personal hit lists, Split children and absent native support keep their existing steering. Projectile lifetimes, shot limits and the hit order are unchanged.

## Real-time game clock

The game can run zero or several physics steps in a displayed frame. Different timings can change the population sampled during a fight. The two after runs show how much results can vary. One baseline run is available. The comparison measures the combined change and cannot assign independent FPS gains to the six parts.

| Fight | FPS before | FPS after, runs 1 / 2 | 1% low before | 1% low after, runs 1 / 2 | P99 ms before | P99 ms after, runs 1 / 2 |
|---|---:|---:|---:|---:|---:|---:|
| Frozen Shore, basic gun, 20 enemies | 123.8 | 123.1 / 130.6 | 63.4 | 73.0 / 68.8 | 13.54 | 12.29 / 13.23 |
| Ruins, Laser, 42 | 105.2 | 106.0 / 109.8 | 64.8 | 60.3 / 63.7 | 14.26 | 14.76 / 13.97 |
| Red Canyon, Wisps, 60 | 66.6 | 77.9 / 80.6 | 32.8 | 43.8 / 43.5 | 27.65 | 20.54 / 21.05 |
| Night Rocks, Double Fire and Venom, 60 | 51.9 | 56.1 / 56.3 | 28.4 | 27.7 / 29.7 | 27.67 | 31.76 / 26.68 |
| Starfall, stacked Seekers, 60 | 46.8 | 50.7 / 53.8 | 27.5 | 28.6 / 32.5 | 34.42 | 31.81 / 26.67 |

The dense builds gained 8–21% on average FPS across the two runs. Frozen Shore varied on either side of the baseline. Ruins improved slightly on average but its 1% low fell on both runs. Night Rocks improved on average but had inconsistent tail latency. Every real-time frame in Night Rocks and Starfall still exceeded the 10 ms budget for 100 FPS.

## Matched input comparison

The controls advance one simulation tick per frame for 480 measured frames. These are elapsed times per frame. GPU work can overlap CPU work, so the GPU column cannot be added to wall time. The separate detailed trace costs time of its own.

| Fight | Mean ms before → after | P99 ms before → after | Draws before → after | GPU ms before → after |
|---|---:|---:|---:|---:|
| Frozen Shore | 10.10 → 9.57 | 15.25 → 12.53 | 333 → 302 | 7.05 → 7.01 |
| Ruins | 12.41 → 11.71 | 15.21 → 15.19 | 453 → 394 | 7.98 → 8.15 |
| Red Canyon | 17.09 → 15.59 | 23.37 → 20.07 | 565 → 479 | 8.85 → 8.95 |
| Night Rocks | 20.39 → 17.73 | 28.80 → 23.17 | 781 → 654 | 11.74 → 11.67 |
| Starfall | 22.64 → 19.45 | 32.91 → 26.43 | 810 → 687 | 12.08 → 12.48 |

All five fixed comparisons matched game settings, ticks, frame counts and final simulation hashes. Actor, projectile, pack-effect, status-view and damage-number counts agreed frame by frame across the 2,400 measured before/after trace frames. The offline report validated the frame intervals and matched 2,395 GPU samples. These checks cover gameplay and effect counts. Visual inspection is still useful for the baked palettes and motion.

## What moved

The gains came primarily on the CPU. Draw calls dropped across the suite, but the GPU still shaded similar geometry. For example, Starfall averaged 1.99 million primitives before and 2.02 million after.

| Starfall detail, mean ms | Before | After |
|---|---:|---:|
| Projectile steering phase | 1.344 | 0.669 |
| All simulation, including steering | 3.459 | 2.776 |
| Avatar processing | 0.941 | 0.303 |
| Actor sync | 2.149 | 2.031 |
| Impact drawer | 0.531 | 0.385 |
| Variant drawer | 0.474 | 0.401 |
| Status drawer | 0.328 | 0.326 |
| Hostile projectiles and lights | 0.257 | 0.249 |
| Attack canvas including effects | 2.122 | 1.863 |
| Draw and present | 4.193 | 3.875 |

These intervals include nested measurements. The status and projectile-light differences were tiny. Avatar processing still covers the centrally stepped elite bodies. The Starfall scene averaged 4,278 nodes, down from 4,527.

## Limits and next measurements

- Night Rocks still spent 30.42 ms in 15 actor creations at fixed frame 242 (32.14 ms before). Starfall's corresponding spawn time was 10.44 ms (9.96 ms before). A single reserve per elite kind cannot cover a whole mixed wave. Record the individual kinds and time the model, bar, attachment and first material use before expanding the reserve.
- Starfall needs about 2.8 ms less per fixed frame to average 60 FPS. Its detailed trace still spends 6.12 ms synchronizing the scene and notifying frame listeners, including 2.03 ms in actor sync. The next CPU measurement should separate reading actor state from applying node changes.
- The GPU alone exceeded 10 ms in the two heaviest fixed cases. Starfall's biggest measured GPU passes were transparency (3.68 ms) and opaque geometry (3.36 ms). Isolate those layers before reducing quality or committing to a wider simulation rewrite.

## Elite reuse check

A separate headless check built a view, attached each actor, added its named bar and then repeated the same construction with the retired body. After one warm-up pair per kind the median over 64 pairs was 241 → 146 µs for Breaker, 237 → 144 µs for Rift Hunter and 225 → 141 µs for Conduit. Each second spawn reused its original model and its fall had reset. The check excluded the retirement work and GPU rendering. It measures the cost paid at spawn, without establishing an equivalent saving over a whole actor lifetime.

## Checks

Both native binaries built locally. The two final targeted test runs passed 113 and 75 tests across 23 scripts, including the 10,000-tick replay, native parity, elite lifecycle, VAT fallback, VFX budgets and end-to-end combat. Formatting and lint passed on 21 changed Godot scripts. No full CI run, release export benchmark or manual visual sign-off was performed.

Godot reported outstanding resources at shutdown in both headless runs (130 and 1,959 ObjectDB instances, one and three resources respectively). The rendered probes also logged renderer and texture cleanup errors at exit, as the baseline did. These remain unresolved.
