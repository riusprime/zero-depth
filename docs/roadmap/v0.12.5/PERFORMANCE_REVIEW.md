# Performance and test review, 2026-12-16

Rius asked to compare Astra's v0.12.0 proposal with v0.12.5 and remove redundant test work while preserving regression coverage. Compared `0cf0b2f4` with `86a17426` ([PR #14](https://github.com/riusprime/zero-depth/pull/14)). This is a source review. Fresh combat and GPU timings are **NOT YET RUN**.

## What to do first

1. Fix the probe before ranking work. Its defaults miss enemy batching and its model overcharges catch-up. Either can change which subsystem appears most expensive.
2. Measure the same fight with effects enabled, then isolate attack forms, actor sync and transparent rendering. Start with one common playable build and one stress case. Keep a reproducible baseline before changing sound, animation or effects.
3. If presentation dominates, try one shared projectile traversal and batched form uploads separately. If the GPU dominates, start with the effect family covering the most pixels. If simulation spikes dominate, profile fire and ring membership first. Keep only changes that improve whole frames and preserve behavior.

The [owner's target](../../process/PERF_TOOLS.md) is a 60 fps floor and up to 144 fps where possible. Use Astra's scenario budgets as diagnostic goals. The 182 fps empty-room figure only makes sense uncapped. The external Xeon measurements and isolated C++ prototypes cannot establish performance on the owner's RTX 3060.

## What changed since the proposal's base

- **Startup** — steps 45–45e cap workers at four, distinguish cold and warm starts, pace effect draws under the first floor cover on warm launches and handle a freed warm-up job. In the [step 45d comparison](evidence/STARTUP_FREEZE.md#step-45d-a-warm-launch-draws-the-effects-under-the-first-floors-cover-d45c), frames over 33 ms in the first five menu seconds fell from 9/8/4 to 0/0/0. A 3.0–3.2 s frame remained under the load cover on both sides. Investigate it separately from sustained combat.
- **Combat workload** — shorter trails, changed fire and frost visibility, new Wave effects, Blade slashes, revised boss rooms and changed attack rates mean old encounters can produce different work. The native shot changes support gameplay. They do not provide the proposed rendering pipeline. Compare like-for-like counts within the current build.
- **Two direct fixes** — `65d1fd1a` corrected hero dimming and included four extra on-hit handlers in the proc timer. See phases 0 and 9 below.

The [older combat report](../v0.12.0/evidence/COMBAT_FRAME_TIME.md) and handover flag five Starfall kinds for batching. The later `EnemyBatch.KINDS` already includes Needle, Warden, Star Warper and Gravity Node. Split Sniper remains a candidate. It shares Sniper's body but `ActorViews._batches` checks the actual kind first. Verify participation before expanding the list.

Two other leads remain relevant. Measure `EnemyAi.burst_lines` with a Needle near a moving Gravity Node, and `ProjectileMoves.steer` with level-five Seekers and Venom. Any cached warning must still match the path after a node moves or dies.

## Phase decisions

| Astra phase | Current implementation and next decision |
|---|---|
| 0. Probe and attribution | **First priority.** `scripts/checks/perf_probe.gd` constructs the view without the game's settings path. `ViewPrefs.enemy_vat` starts false, while `GameSettings` defaults to on. Apply a clean default profile plus explicit overrides and print actual batch participation, native build, renderer, resolution, shadows, density and counts. In `_hv_catchup`, sync is charged per tick. Follow `SimDriver` and `WorldViewRoot` instead. Test 0–4 ticks, charging tick and latch per step, one sync if advanced and one visual update per frame. Label estimates separately. `projectile_contacts.gd` now counts Lance, Glaive, Seeker and Wisp hooks. Both pierce checks remain outside that span. Measure them separately if material. |
| 1. Shared projectile data | **Partial, predates this patch.** `LatchedReader` already caches kind bits and previous positions. Multiple views still loop over `reader.projectile_count()`. Compare a single routing pass against that cache. Preserve stable IDs, ordering, specialized forms, pack fallback and newly spawned or removed shots. Avoid a second universal cache. |
| 2. Native preparation | **Conditional.** Native shot simulation and enemy drawing already exist. `HeroPulseViews` still gathers dictionaries. Prototype only ordinary pulses in the existing C++ extension if phase 1 leaves significant cost. Include gathering, transfer, upload and fallback in comparisons at realistic counts as well as 200–1600 synthetic shots. Skip Rust and a simulation rewrite. |
| 3. Attack forms | **High value to measure.** `AttackFormView` inherits its frame work from `AttackFormCanvas.draw_at`. Break down live bolts, forms, effects, pack holds and pool submission. `AttackFormPool.add` still writes transform and color separately. Compare reusable buffers at low and high occupancy. Preserve interpolation, density caps and effect lifetimes. |
| 4. Transparency | **Reprofile.** The [historical GPU run](../v0.12.0/evidence/PERF_LOG_GPU.md) was one busy-machine sample. Isolate glow, trails, impact layers and particles by family. Prefer tighter effect bounds and less invisible overlap. Keep hostile warnings and silhouettes legible. Any quality trade-off needs a visual comparison and owner decision. |
| 5. Actors | **Already batched in v0.12.0.** [Heavy fights](../v0.12.0/evidence/HEAVY_ALL_KINDS.md) showed lower node counts and gains that varied by biome. Measure residual `ActorViews` work with VAT active, including near actors, tint, flashes and transitions. Keep the existing native batch. |
| 6. Damage and modifiers | **Open, profile first.** `ElementAbilities.advance_fire` still checks `fire_ids.has(mark)`. `ModifierAbilities._seen/_forget` still scan ring records. Try an auxiliary membership index only if those paths spike. Keep ordered state, snapshot restore, RNG, rounding, hit order and goldens identical. Separate nested damage time before considering a native kernel. |
| 7. Event distribution | **Conditional.** `World.events_since` already binary-searches the start but slices the result. Measure copied events across consumers. A shared read-only batch must respect independent cursors, late subscribers, catch-up, world replacement and event order. |
| 8. Inactive work | **Partial.** See `test_idle_views.gd` for existing sleep, wake and cleanup coverage. Trace remaining idle callbacks before adding guards. Include lingering fades, delayed effects and room changes. |
| 9. Timing | **Dimming fixed.** `test_hero_fx_budget.gd` compares 30 and 60 Hz. Extend to irregular cadence and resets if changing it. Pulses and fireballs already use latched previous positions. `ShotViews` uses engine interpolation. Check fast turns, births and removals across 2–4 ticks. Glaive, Scatter, Seekers and Wisps still call placement from sync and frame processing. Verify first-frame placement and camera-facing work before removing either call. |
| 10. Duplication | **Maintenance.** Similar avatar and arc helpers alone do not establish frame cost. All three final-boss color JPEGs match by SHA-256, as do the three local imported textures (18,817,124 bytes each). Two extra copies total 37,634,248 imported bytes on disk. Check GLB references, UIDs, clean reimport, export and residency before sharing a texture. Leave generated assets alone for now. |

## Measurement sequence

Use the [performance tools](../../process/PERF_TOOLS.md) and [frame log](../../process/PERF_LOG.md) on a quiet machine with the owner's go. Fix seed, inputs, camera, native build, Forward+, 2560×1440, default graphics and uncapped VSync-off settings. Alternate at least three baseline and candidate runs. Separate cold launches, warm transitions and sustained frames.

Start with empty and exploration controls, 42–60 mixed enemies with Twin/Split/Rapid Fire/Halo, 110 Chargers with the heavy modifier stack, and a Starfall effects fight. Expand successful changes across all five biomes, 20/120 enemies, bosses, projectile extremes, other weapon families, rapid transitions and a ten-minute soak. Report mean, median, P95/P99, maximum, 1% lows, budget misses including >16.67 and >33.33 ms, CPU stages, GPU passes, draw calls, live counts and memory. Compare frame tails and visual captures before accepting a win. Preserve old evidence.

## Test cleanup

The checkout has 789 tracked test scripts. Matching test bodies alone would incorrectly merge different bosses, avatar models and two native horde scenarios whose spawn radii differ by two metres. The compiled modifier suite and equipped card suite also exercise different paths. Keep both.

- Compile card requirements once per suite and create fresh worlds for actual simulations. For pairs and synthetic layers, skip discarded hashes and digests. Keep the compiled suite's LIMIT checks, all caps, full tick counts, solo and combined replays and snapshot continuation.
- Resolve wand items from the same content compiler directly. Within each weapon, run each distinct ordered wand and replay once. Check all eight slots of every distinct order, including filler cards.
- The wand run covered 784 slot cases in 756 distinct fights plus replays. That removes 56 repeated simulations including replays. With 49 live cards, the equipped pair test alone also avoids 2,352 throwaway worlds (49 × 48 across both weapons).
- The warm-launch test releases its model worker after the normal cover delay and checks that loading is still waiting. The former 1.5-second delay could expire during input on a busy machine. The separate engine RID error in the handover remains open.
- Keep the six CI shards, seed counts, golden checks, missed-target reporting and passing floor unchanged. For further cuts, rank current shard JUnit durations first. Compare fixtures, inputs, assertions and failure modes before removing any scenario. No wall-clock speedup is claimed without comparable before and after runs.
