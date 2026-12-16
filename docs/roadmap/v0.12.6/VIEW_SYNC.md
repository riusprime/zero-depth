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
