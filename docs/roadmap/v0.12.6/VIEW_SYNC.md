# Enemy updates and effect lights

## Scope

The playable checkout is `zero-depth-v090`, on `codex/v0126-performance`. The [previous rendering pass](RENDER_SUBMISSION.md) identified actor synchronization and the attack-form callback as expensive across multiple builds. This pass targets two parts of that work. The rest of the world view still runs in GDScript.

- [ZdCrowd](../../../native/src/zd_view_sync.cpp) prepares position history, bar and recovery flags and pose inputs from shared actor columns in one call. It resolves live IDs against current batch slots, so a death or a reordered slot cannot redirect an update. The world columns stay read-only.
- [ActorViews](../../../src/presentation/world_view/actor_views.gd) skips height queries on flat floors. It keeps height, facing, visibility, interpolation and health trails in the view. New spawns, windups, latched strikes, anchors and special models keep their existing scene logic. The whole batch falls back for multiple ticks, eggs, leans or a missing extension.
- [VfxCore](../../../src/presentation/world_view/vfx/vfx_core.gd) collects effect light requests during its draw callbacks. A single native pass merges them in submission order, including requests already present. The same colour, distance, energy cap and range rules apply. Status lights keep their own priority and budget.
- Seeker flight, damage, enemy counts, visual budgets and rendering quality settings are unchanged.

## Measurements

Godot 4.7.2 debug on the same PC. A second game was running during the rendered capture. Timings for unrelated work also changed substantially, so the capture is useful for checking replay consistency only. A clean rendered comparison including bosses and normal progression is still pending.

A separate headless check alternated the order of the script and native paths on each pair in one process. Both actor paths used the existing native avatar animation backend. The test cycled positions and facings in a mixed crowd and timed `ActorViews.sync` after 40 warm-up pairs. The light test timed `VfxLayer.finish` with three repeating colours and checked the resulting requests for equality after each pair. The results below are medians, in milliseconds per call.

| Work | Pairs | Script | Native | Saved |
| --- | ---: | ---: | ---: | ---: |
| 60 enemies | 200 | 1.061 | 1.035 | 0.026 |
| 160 enemies | 200 | 3.212 | 2.847 | 0.365 |
| 8 light requests | 300 | 0.054 | 0.049 | 0.005 |
| 32 light requests | 300 | 0.117 | 0.090 | 0.027 |
| 96 light requests | 300 | 0.255 | 0.189 | 0.066 |
| 180 light requests | 300 | 0.459 | 0.296 | 0.163 |

The larger samples saved about 11% of actor sync and 36% of the synthetic light callback. The 60-enemy change is small relative to run-to-run variation. These separate workloads do not establish an FPS improvement. The local harness and output are in `build/perf126/sync_pair.gd` and `build/perf126/syncPair5b.log`. For a quiet-PC comparison use the [rendered replay commands](SCENE_SPAWNS_SHADOWS.md#reproduction).

## Checks

Both native configurations compiled. All 120 targeted tests across 13 scripts passed with 30,920 assertions, including the slot mapping, mixed avatar, altar, Foundry and lighting cases. The eight changed GDScript files passed formatting and lint. Godot reported 122 outstanding objects and one resource in use on headless shutdown, as in previous local logs.

The five rendered combat replays matched `2d8b9632` on simulation hashes and 2,400 frames of actor, projectile, pack, status, damage number, attack-form and telegraph counts. Draw submissions varied by up to four calls. Primitive counts differed on two Starfall frames. No pixel comparison, release-export benchmark or full CI run was performed.

## Follow-up from `154bc19f` · shared actor lookups and interpolation

The first pass above describes the original fallback rules. This follow-up keeps eligible enemies in the native pose batch even with a status anchor or a frame spanning multiple simulation ticks. The body keeps its last synced pose. The attached marker still uses the previous simulation tick when needed. A Void pull excludes only the affected rows. Eggs, new spawns and special poses retain their script handling.

The reader shares ordered boss and elite indices across views. It compares a separate snapshot of the kind column, so an in-place replacement or a same-tick edit invalidates the indices even if the actor count stays the same. Life and phase checks remain live. Menders, Snipers and Bomb Drones use targeted kind lookups. Wall occlusion reads packed positions. Enemy health bars write their fill directly to the known slot and skip unchanged targets.

### Headless CPU comparison

Godot 4.7.2 debug with native support, using the same local project settings in both builds. Reproduce with `godot --headless --fixed-fps 60 --path . -s scripts/checks/perf_probe.gd -- --horde=160 --seconds=8 --weapon=gun`. The probe holds Shoot for 60 warm-up ticks and 480 measured ticks, with 160 batched enemies and the probe's level-five explosive and elemental build.

| CPU time, ms | Before mean | After mean | Before P95 | After P95 | Before max | After max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Scene sync | 6.022 | 5.458 | 8.439 | 7.653 | 11.133 | 15.515 |
| Whole tick and frame | 12.279 | 11.437 | 17.393 | 16.504 | 21.123 | 33.521 |

Actor sync averaged 2.556 → 2.274 ms within the scene total. Both runs dealt 8,809 damage and ended at tick 540 with the same world hash. The mean and P95 improved, while the largest individual spike increased. Other CPU timings varied too, including time spent in the unchanged simulation. Background applications were active. These timings cannot establish a rendered FPS gain.

A repeat measured 5.605 ms mean sync, 8.181 ms P95 and 11.973 ms maximum. Whole tick and frame measured 11.739 ms mean, 17.031 ms P95 and 27.770 ms maximum. The same hash and damage repeated. The worst frame remained slower than the original sample.

### Isolated status anchors

Two views of the same mixed crowd alternated execution order. Each enemy had an anchor. The reference used the script preparation path previously used for these rows. Both views used the native pose backend. Each sample has 40 warm-up pairs and 160 measured pairs. Position history, anchors, fill and visibility flags agreed on each iteration. Local harness and log are under `build/perf126/paired6.gd` and `build/perf126/paired6.log`.

| Actors | Ticks per sync | Script median, ms | Native median, ms |
| ---: | ---: | ---: | ---: |
| 60 | 1 | 1.187 | 1.135 |
| 60 | 2 | 1.400 | 1.342 |
| 160 | 1 | 2.866 | 2.619 |
| 160 | 2 | 3.302 | 3.082 |

### Regression checks

Both debug and release native libraries built successfully. All 122 targeted tests and seven end-to-end checks passed. Coverage included same-tick roster changes, boss HP, status effects, horde attacks, Mender healing, five bosses' ground attacks, the portal to floor two, pause and restart. All 17 edited GDScript files passed lint and formatting checks. The status UI tests reported five orphan nodes. Godot also warned about outstanding objects and resources on exit in both test runs. Full CI, pixel comparisons, release performance and rendered FPS remain unverified for this pass.
