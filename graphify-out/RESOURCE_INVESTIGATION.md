# Zero Depth · Resource and floor-loading investigation

**v0.15.1 · Godot 4.8 · Apple silicon / Metal and Windows x64 / Vulkan Boost**<br>
The original investigation used the [runtime graph](graph.html), local imports and earlier reports. The [verification results](#verification-results) below distinguish subsequent private trials from that research. Production behavior is unchanged.

[Trace the graph](#where-the-graph-leads) · [Two-floor loading](#a-rolling-two-floor-window) · [Asset measurements](#file-level-findings) · [Mac](#mac-metal) · [Windows](#windows-boost) · [More opportunities](#more-opportunities) · [Validation](#validation)

## Decision

**Keep the current floor fully playable and prepare one small set of work for its successor.** First test whether identical texture files can share a single resident copy. A second complete level would duplicate expensive renderer state and could be wrong when the player takes a different portal. Even a perfectly predicted biome does not give us the player's final build, pickups, route or save state.

| Priority | Candidate | What the evidence supports |
|---|---|---|
| 1 · Both | Share identical textures before loading | 26 redundant local imports across 15 groups, **90.07 MiB** of identical file payload. Of this, **53.65 MiB** is in the kit and enemy sets requested at startup. Verify unique GPU allocations and exported bytes separately. |
| 1 · Both | Release wall construction buffers as each owner finishes. Avoid compiling unused final bodies. | Less overlap between the old and new allocations and fewer temporary objects. No change to wall geometry, effects or enemy count. |
| 1 · Mac | Isolate the cost of opening the 308 MiB Metal archive from lazy shader loading | In the small existing M5 Pro sample the title took about 11.4 s with the archive and 5.8 s in one control. The first floor moved the other way. The missing comparison is lazy loading alone. |
| 1 · Windows | Separate covered rendering waits, CPU generation, disk reads and uploads | Historical Boost gates stayed close to 7 s even on a returning profile at 60 FPS. Do not spend scarce combat frame time unless a specific load job delays player control. |
| 2 · Both | Restrict common warming to reachable models, then try one-floor lookahead | 26 regional kit models form a testable boundary. Their incremental imported payload after sharing identical maps is **25.26 MiB**. Do not add overlapping estimates. |
| 3 · Both | Cut redundant work during combat and in idle scenes | Test unchanged material writes, targeting allocations, beam processing and cache lifetimes separately. Keep every visible effect and the 60 Hz simulation. |

**What the two model changes could mean together.** The 139 kit and enemy scenes plus their 140 imported textures total **206.15 MiB** in this checkout. Sharing identical maps brings that file set to **152.51 MiB**. Moving the 26 district pieces out of the common set brings it to **127.25 MiB** before adding the current district. A Wispwood first floor would bring the set back to **135.15 MiB**. This compares the same category of files in all four cases, excluding other resources and any next-floor staging.

The file counts are measured locally. GPU payloads below are models. Changes in resident memory, power, load times and gameplay frame times remain unmeasured.

## Where the graph leads

[Graph data](graph.json) · [Coverage and limitations](GRAPH_REPORT.md) · [Interactive map](graph.html)

The JSON and offline map agree on 2,493 nodes, 11,003 unique undirected links and 58 communities. All 2,422 indexed files still exist. The runtime base is `4ab06365b`. Neither the handoff `bfa9ed943` nor the verification edits change indexed sources. The report now counts filename labels as well as class names. The custom Godot extraction, semantic links, grouped evidence and community assignments are intact. The arrows below follow the source, including dynamic calls. Timing evidence comes from the trials, never from edge counts.

| Starting point and path | What owns the cost |
|---|---|
| [BootSplash](../src/app/boot_splash.gd#L343) → [BootWarm](../src/app/boot_warm.gd#L36) → [ViewWarmup](../src/presentation/world_view/view_warmup.gd#L105) → KitModels, EnemyModels | The hall goes first. A serialized worker then requests 100 kit and 39 enemy models. The same loops run on kit-enabled floors, normally hitting static caches. Changing boot alone just moves misses into the next load. |
| [Main](../src/app/main.gd#L538) → [CoverLoads](../src/app/cover_loads.gd#L137) → [FloorPlan](../src/app/floor_plan.gd#L312) → [FloorScenario](../src/app/floor_scenario.gd#L54) → [FloorGenerator](../src/sim/map/floor_generator.gd#L66) | The portal closes, [run state commits](../src/sim/run/run_state.gd#L317), the old floor retires and a worker constructs a new world. Definitions can already be reused. |
| [Main](../src/app/main.gd#L448) → [FloorAssembly](../src/app/floor_assembly.gd#L93) → [WorldViewRoot](../src/presentation/world_view/world_view_root.gd#L383) → [StageView](../src/presentation/world_view/stage_view.gd#L658) → [StageKit](../src/presentation/world_view/stage_kit.gd#L139) | Construction of walls, pools, icons, actors and scenery. On eligible CPUs, dressing already overlaps pool preparation. A first-use miss here can involve reading, decoding, mesh readback and GPU work. |
| [WorldViewRoot](../src/presentation/world_view/world_view_root.gd#L425) → [ShaderWarmup](../src/presentation/world_view/shader_warmup.gd#L515) → BossModels, actor_bakes.gd → VatBake | Encounter-specific assets, pose textures, hidden first draws and first sync. A loaded file can still have an expensive first render. |
| [Main](../src/app/main.gd#L136) → PackFxSessionWarm → PackFx and [WorldViewRoot](../src/presentation/world_view/world_view_root.gd#L485) → PackPrefill → PackFx | Session-wide scene cache, a cold-start viewport and per-floor effect instances have different lifetimes. |
| [Main](../src/app/main.gd#L498) → [AudioDirector](../src/presentation/audio/audio_director.gd#L86) → [music_director.gd](../src/presentation/audio/music_director.gd#L54) → AudioStreamBank | Gameplay cues and two music decks have different readiness and release requirements. |

### What can actually make the gate shorter

The existing loading path and the proposed overlap fit together like this.

```text
Time →          In play           Portal taken       Cover closed                     Reveal
Current floor   Sim + rendering ──→ Commit carry ───→ Retire old view ─────┐
Proposed job    Hint → stage ─────→ Revalidate ─┐                         │
New world                                       └─→ Build world + setup ──┴─→ View → HUD → Input
                 On a miss, follow the existing build path under cover.
```

[CoverLoads](../src/app/cover_loads.gd#L168) waits for retirement before new renderer work. In a simplified timeline, let **R** be the time left to free the previous floor and **W** be world preparation plus main-thread setup over the same interval. If early work saves **s** from W, the best possible saving in this section is `max(R, W) − max(R, W − s)`. When retirement already dominates, moving generation earlier buys **zero** there. It may still consume cycles and memory in combat.

Measure the retirement tail separately. The existing `view` timer starts **before** the wait for `_retiring`. The `floor_dress` wait sees only the unfinished part of a worker that started earlier. Do not sum concurrent job timers. Track the player action through the first frame that displays the new floor and accepts real input, alongside each internal phase. Preserve [hidden draws on Continue](../src/app/cover_loads.gd#L193) so a restored fight cannot advance while the screen is black.

## A rolling two-floor window

Use one current world and one discardable preparation job. Never advance the seed stream, record a visit, generate loot, write a save, or build a second active simulation speculatively. [FloorPlan's concurrency rules](../src/app/floor_plan.gd#L5) require exclusive use of simulation scratch storage. [Main's adoption code](../src/app/main.gd#L448) performs persistent side effects.

| Moment | What is safe to predict | When to hold back |
|---|---|---|
| Start a campaign | Once [hero selection](../src/app/character_trial/campaign.gd#L40) has chosen the real seed, derive a private first-floor hint. The [portal walk](../src/presentation/world_view/hub_portal_walk.gd#L11) offers at most 2.9 s. | It can be skipped or bypassed. Never delay a skip, hub exit or challenge. |
| Ordinary floor in a loop | [Five slots come from eight biomes](../data/run/five_floors.tres#L7), [shuffled at run start](../src/sim/run/run_state.gd#L80). Use the existing order and `floor_seed(run_floor() + 1)` when another slot exists. Size by the **within-loop** index. | A missing future route defaults to normal. Wait for the actual choice when more than one exit remains possible. The first ordinary floor of a fresh run is a good low-risk pilot. |
| Purple route possible | Check the actual site, unlocks and save revision. Until the player commits, use only work shared by normal and Deep/Void. | [The runes can awaken after the boss dies](../src/sim/world/purple_runes.gd#L7). [Ordinary chances](../data/secrets/secrets.tres#L20) by slot are 0%, 50%, 100%, 0%, 0%, subject to eligibility and placement. [Nonfinal Void has a separate rule](../src/sim/world/purple_runes.gd#L61). A new Void replaces the scheduled biome. Legacy Deep can keep its original biome. |
| Entering a portal | [BossFlow](../src/sim/world/boss_flow.gd#L325) records the route and emits `FLOOR_EXIT`. That gives a late, high-confidence hint. At 60 Hz, entry is [60 ticks or 24 with reduced motion](../src/sim/world/boss_flow.gd#L50). | The animation must finish on schedule even when no work completes. Finish the real carry and revalidate after the commit. |
| Last floor | [Loop draws a new order. Ascension can enter the final arena on the same floor](../src/sim/run/run_state.gd#L329). Wait for the choice and the actual new order. | Test `is_last_floor` first. [Out-of-range biome lookup clamps](../src/sim/run/run_state.gd#L143) and can suggest the current biome again. Respect challenges, wins and unavailable exits. |
| Continue, death, restart, return to menu | Use the validated snapshot for Continue, including old geometry and an already active boss. [Restart selects another seed](../src/app/main.gd#L618). | Discard stale preparation. Keep the existing covered path for unrecognized modes, old saves, Playground, Trials and invalidated settings. |

### What to put in the job

1. **Start with a dependency list.** Resolve actual destination paths, subtract resident shared resources and admit the smallest reliable subset. Include the relevant wall pair, ground, trim, backdrop and door. Resolve vendors, devices, optional rooms and the boss only when known. [Regional guardians](../src/application/run_content_compiler.gd#L422), [previous boss draws](../src/sim/run/floor_shape.gd#L27), [twins and the three final bodies](../src/sim/world/world_reader.gd#L2395) can change the set. Keep all required encounter assets ready before first sync.
2. **If world generation delays control, isolate just the base layout.** Copy the exact map inputs and [room count parameters](../src/sim/run/floor_shape.gd#L17). [FloorGenerator](../src/sim/map/floor_generator.gd#L66) derives a private map RNG. Stop before [boss-room attachment](../src/app/floor_scenario.gd#L60). For current maps, [three districts have distinct layout inputs](../src/application/run_saver.gd#L194). A normal/Void fork may still share the base if the complete inputs match. Audit transitive scratch state first. Transfer one completed layout to a single owner, then do all mutations, spawn setup, nav and carried-state work in the existing order. Never share a mutable layout between runs.
3. **If disk reads delay control, stage data that can be consumed once.** Prefer small, independent CPU payloads such as precomputed pose rows. For ordinary images, test bounded cache hints against actual imported ranges or a supported handoff to the loader. Do not read the source PNG or GLB into a second buffer and then independently load it again. [Godot converts many files for export](https://docs.godotengine.org/en/stable/classes/class_fileaccess.html). A threaded scene or texture request can also create renderer work. Keep those under cover until target traces prove a safe exception.
4. **Do not call the current warmup on a live floor.** It [replaces shared references and requests shader RIDs](../src/presentation/world_view/view_warmup.gd#L28). [Godot's threading guidance](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html) warns about scene-tree changes, shared resources and GPU synchronization. Keep attachment, uploads, wall and actor handoff, first draw, HUD and readiness checks behind the existing cover.

### Rules that keep play first

- **One optional worker.** Start at most one bounded chunk at a time. If there is no capacity, do nothing. The existing [asset job](../src/presentation/asset_job.gd#L12) can fall back to a high-priority shared worker. Avoid that fallback during play. For approved threaded loads, coalesce by path, disable extra subthreads initially and [poll across frames before collecting](https://docs.godotengine.org/en/stable/classes/class_resourceloader.html). An early `load_threaded_get()` can block.
- **Zero is a valid budget.** Use measured CPU, render and GPU slack at the player's actual refresh and cap. At 60, 120 and 144 FPS a frame has 16.67, 8.33 and 6.94 ms respectively. The [cover budget](../src/presentation/world_view/build_budget.gd#L54) forces progress. Optional loading during play must be able to pause indefinitely. Pause for combat bursts, catch-up ticks, late frames, input pressure, thermal or memory pressure. At uncapped speed assume no spare capacity until measured. Resume only after sustained slack. [Card and shop screens still advance logic](../src/sim/world/world.gd#L926).
- **Bound total live bytes.** Reserve for the current floor, its largest observed burst, retirement, decoding and upload scratch, and the incoming compulsory work. Use the smaller of the remaining process and GPU allowances. On unified memory account for shared allocations once. With unknown headroom, keep the hint only. Under a tight memory budget, prefer CPU-only work and defer GPU allocation until the outgoing floor is retired. Do not trade a few seconds of load for swapping or a longer worst frame.
- **Revalidate each result.** Key it to run instance, seed, loop, absolute floor, slot, route or shared inputs, mode, content/tuning revision, art and graphics settings. Invalidate on a change, death, quit or restart. Stop issuing new work, finish or drain already-started requests once, and discard stale outputs. Never make gameplay join. On a miss use the existing covered path and avoid issuing a duplicate load for an in-flight path.
- **Retain the original job handle.** [The prior wall regression](../docs/boost/README.md#L57) arose when a newer pool task waited on an older job and returned `ERR_BUSY`. Keep polling and collecting on the owning side, in [paced and synchronous paths](../src/presentation/world_view/view_build_queue.gd#L205). If a job is late, the cover stays closed. Collision, walls, portals, telegraphs, sounds and effects must be correct from the first controllable frame.

## File-level findings

### What the next floor might actually read

I reconstructed the [wall and fallback selection](../src/presentation/world_view/stage_view.gd#L782), [surface list](../src/presentation/world_view/regional_stage.gd#L96), [backdrops](../src/presentation/world_view/biome_backdrop.gd#L122) and [door lookup](../src/presentation/world_view/boss_door_models.gd#L95). The table assumes all art layers, High effects and a different ordinary biome currently loaded. For each of the 56 ordered pairs, subtract paths already in the current surface list, count every remaining imported texture once, then add the destination door scene and its map if cold. Values are MiB of **local imported files**.

| Destination | Surface files | Full surface set | Surface difference | Door | Difference including cold door |
|---|---:|---:|---:|---:|---:|
| Ruins | 7 | 9.51 | 5.01–6.07 | 2.31 | 7.32–8.37 |
| Night Rocks | 7 | 9.51 | 5.01–6.07 | 0.50 | 5.52–6.57 |
| Red Canyon | 7 | 9.83 | 5.01–6.38 | 2.31 | 7.32–8.68 |
| Frozen Shore | 7 | 9.13 | 5.68 | 2.30 | 7.98 |
| Starfall | 10 | 11.38 | 6.57–7.94 | 2.44 | 9.01–10.37 |
| Wispwood | 8 | 8.31 | 4.87 | 2.02 | 6.89 |
| Belfry | 8 | 7.92 | 4.47 | 1.74 | 6.21 |
| Hanging Market | 8 | 8.86 | 5.41 | 2.11 | 7.53 |

**Worked example from the Mac route.** For Wispwood → Belfry, the two biomes share craft and carpet textures. Five wall, ground and backdrop files plus abbey trim add 4.47 MiB. Including a cold door brings this to 6.21 MiB. [Belfry selects Tollmaster](../data/biomes/belfry.tres#L116), whose [model](../src/presentation/world_view/regional_guardian_avatar.gd#L9) adds 5.52 MiB for its imported scene and map. The total from unrounded bytes is **11.74 MiB**. With the regional kit split proposed below, include another 6.25 MiB of local files previously requested at boot, bringing this partial destination list to **17.98 MiB**. This illustrates the tradeoff. Deferring more at startup makes selective lookahead more valuable later.

Belfry → Starfall adds 10.37 MiB for surfaces and door, including the star maps and motes. If Void is also possible, these destination-specific bytes can wait. For Void the surface path uses Ruins wall fallback, frontier fields and cloud noise, with a procedural gate. Confirm branch-specific needs before loading.

The union of the eight ordinary surface sets is 47.91 MiB. The table excludes the shared cover resource, combat kit, optional devices, actors, boss, audio, generated meshes and shader work. It measures neither physical disk reads nor runtime memory. Cache hits, file packing and decompression matter. Even staging every byte in the table cannot remove GPU warmup or guarantee a faster gate.

### Share immutable images first

I resolved model `.import` remaps to local `.ctex` files, grouped by length, compared full bytes, and decoded the corresponding compressed `.scn` records to check for distinct image dependencies. All 41 matched paths in the 15 groups also had distinct resource identifiers, identical import parameters and identical source-image bytes within each group. Duplicates account for 29.32% of the 182.96 MiB of kit and enemy texture files. The source splitters intentionally produce separate models. Keep their meshes, rigs, UVs and material parameters independent. [Scenery splitter](../scripts/assets/split_biome_scenery.py#L119) · [Enemy splitter](../scripts/assets/split_biome_enemies.gd#L21) · [Kit material handling](../src/presentation/world_view/kit_models.gd#L332) · [Enemy materials](../src/presentation/world_view/enemy_models.gd#L140)

| Group | Identical groups | Extra copies | Redundant imported bytes | Imported MiB | Conditional RGBA8 MiB |
|---|---:|---:|---:|---:|---:|
| Kit | 10 | 20 | 51,981,212 | 49.57 | 177.33 |
| Enemies | 3 | 3 | 4,269,770 | 4.07 | 16.00 |
| Final boss bodies | 1 | 2 | 37,634,248 | 35.89 | 170.67 |
| Other scenery | 1 | 1 | 561,136 | 0.54 | 1.95 |
| **Local import inventory** | **15** | **26** | **94,446,366** | **90.07** | **365.95** |

The useful runtime hypotheses are **193.33 MiB** of redundant texture payload in the common kit and enemy sets, and **170.67 MiB** when all three final bodies are prepared, **only if** these paths produce separate, simultaneously resident RGBA8 textures. The extra scenery pair was found in [asset tooling](../scripts/assets/biome_kit.gd#L19) with no direct gameplay reference identified. Exclude it from gameplay projections. Use the total only to compare file inventories. Totals use unrounded bytes.

The maps use lossless imports. I read dimensions, format and mip counts from the [Godot 4.8 texture header](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/resources/compressed_texture.cpp#L283-L288). The model uses four bytes per texel across actual mip levels, based on the [RenderingDevice RGB8 expansion path](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/servers/rendering/renderer_rd/storage_rd/texture_storage.cpp#L2232-L2247). For example, each of three 4096² final-boss maps has 18,817,124 identical imported bytes. Two extra mip chains are about 128 MiB at RGB8 or 170.67 MiB at RGBA8. Neither calculation includes allocation alignment, staging, driver reuse or other retained copies. Check actual format, texture handles and process/GPU high-water marks.

**First trials.** Share the map for `rug_chest / spice_cart / spice_stall` and the one for `root_masonry / shelf_log / wisp_hollow`. These 2048² triplets account for 22.02 MiB of redundant imported data and about 85.33 MiB in the same RGBA8 model. Then share the map for `final_boss_colossus / final_boss_prism / final_boss_nemesis`. [BossModels](../src/presentation/world_view/boss_models.gd#L66) keeps the skinned scenes. Preserve simultaneous readiness of all phases and the individual animations.

Route imported materials to a single immutable external texture **before** the scene is deserialized, via the existing art preparation pipeline or [Godot scene post-import](https://docs.godotengine.org/en/stable/classes/class_editorscenepostimport.html). Match channel meaning, color space, mips, alpha and import flags. Keep the original artist files. Rebuild generated dependencies when source content changes, and only share when still identical. A runtime swap after loading pays the initial decode cost. Both [Windows export presets](../export_presets.cfg#L8) use `all_resources`, so verify exported entries independently. Check one texture handle per group, unchanged per-material overrides and matched close-ups under every relevant lighting and damage state.

### Reduce the permanent model set

[The current warmup](../src/presentation/world_view/view_warmup.gd#L148) reads every model. An initial static review identified the following district candidates from [room generation](../src/sim/map/regional_rooms.gd#L50), [arena assets](../src/presentation/world_view/regional_arena.gd#L11) and [scenery](../src/presentation/world_view/region_scenery.gd#L179). These are candidates for a reachability check against real spawns and constructed names.

| District | Kit members to test as a group | Current scene and image MiB | Extra MiB after texture sharing |
|---|---|---:|---:|
| Wispwood | root_buttress, ivy_pier, saffron_stump, fallen_arch, canopy_arch, seed_lantern, moon_bloom, split_oak | 18.15 | 7.90 |
| Belfry | lancet_pier, bronze_winch, belfry_yoke, clapper_cradle, sundial, broken_cogs, bell_weight, fallen_bell, sun_bell | 15.04 | 6.25 |
| Hanging Market | rug_booth, flower_pier, spice_baskets, mosaic_font, mooring_crane, carpet_rack, rope_bollard, fruit_dome, silk_trader | 19.62 | 11.12 |
| **26 of 100 pieces** | **Remaining 74 stay common in the pilot** | **52.82** | **25.26** |

The difference is important. There are 55,384,082 bytes in these 26 scene and texture pairs. With identical maps shared and the Oath Sentinel atlas already pinned, their incremental footprint is 26,490,826 imported bytes. At most that much can be deferred by this split after deduplication. If the run starts in Belfry, its 6.25 MiB is needed at first entry. Other stages and forced modes may need more. Never sum 52.82 with the texture estimate.

- **Keep the hall and structure safe.** [The hall pair and structural test](../src/presentation/world_view/kit_models.gd#L292) must work before [early dressing](../src/presentation/world_view/stage_view.gd#L658). Keep cross-biome pieces, chests, room purposes, hazards, shop props and fallbacks. Apply the same rule to boot and per-floor warmup. Retire only old, unreferenced entries after teardown. Count the detail library, decor and split caches too. Do not clear the entire library between floors.
- **Then test a narrow enemy set.** [Nine surge kinds resolve to eight critter models](../src/presentation/world_view/critter_model.gd#L25). Star and Void share a model. Start with the actual [surge critter](../src/sim/world/surges.gd#L32) and saved actors. Six regional signatures are the pairs rootbinder/thornback, bell_keeper/chain_wraith and carpet_rider/glassblower. Require the complete [spawn roster](../src/application/variant_compiler.gd#L55), scripted rooms, summons, elites, boss adds and restored actors. Keep the other 25 models available. Filter **before** lookups in [model warming](../src/presentation/world_view/view_warmup.gd#L148), [capture](../src/presentation/world_view/actor_bakes.gd#L26) and [shader samples](../src/presentation/world_view/shader_warmup.gd#L429). One missed surge defeats the goal. Preserve the full fallback for tools and special modes.
- **Remove repeated conversion.** The current [detail library](../src/presentation/world_view/kit_models.gd#L304) still needs a full scene, [mesh array readback](../src/presentation/world_view/model_library.gd#L9), [normalization and LOD construction](../src/presentation/world_view/kit_models.gd#L498). Bake the same normalized runtime resources during content preparation if traces show this cost. Match bounds, normals, tangents, pivots, shadows, surface counts, material overrides and existing detail levels. Preserve original scenery comparison and missing-bake fallbacks. Check package growth against startup gains.

### Bosses need their own memory policy

The [normal staging path](../src/presentation/world_view/shader_warmup.gd#L515) already loads selected bosses and [keeps prepared actors after the hidden draw](../src/presentation/world_view/world_view_root.gd#L471). But [BossModels](../src/presentation/world_view/boss_models.gd#L72) caches each model by path for subsequent floors. Across the 17 local boss scenes, 29 texture dependencies alone total 206.35 MiB of files. A policy based on number of models would miss the spread.

| Encounter | Imported scene and map MiB | Modeled RGBA8 map MiB |
|---|---:|---:|
| Twin Wardens, both bodies | 7.06 | 32.00 |
| Stone Sentinel | 29.39 | 170.67 |
| Hive Lens | 44.09 | 170.67 |
| Final trio, separate maps | 56.59 | 256.00 |
| Final trio, one shared map | 20.70 | 85.33 |

**Keep the current encounter pinned.** Under memory pressure, wait for teardown and then release only older boss entries with no active actor, echo, preview or imminent use. Prefer expensive, unlikely-to-recur entries. Track the cost of loading them again on restarts, later loops or a visit to Playground. Keep the existing cache when memory is ample. Do not warm both a large normal boss and a possible Void alternative while fighting.

**A specific cold Continue opportunity.** The graph has a second route to boss models. [WorldViewRoot](../src/presentation/world_view/world_view_root.gd#L419) → [FallenRememberedViews](../src/presentation/world_view/fallen_remembered_views.gd#L101) → [FallenLooks](../src/presentation/world_view/fallen_looks.gd#L79) → BossModels. The game already restricts the ghosts to [eligible defeated bosses or a fallback pair](../src/sim/ai/boss_remembered.gd#L103). But a missing ghost calls the normal model loader inside the owner-thread `echoes` job, and then overrides every mesh with a [shader that samples none of those maps](../src/presentation/world_view/fallen_looks.gd#L28).

For a fresh process restoring a Gatekeeper echo, the two Stone Sentinel textures alone account for **29.00 MiB** of local imports. Test preparing just the required ghost geometry and original skin, normals, transforms and bounds offline, with no dependency on the regular color or normal maps. Use that resource only on a cold miss. Reuse an already loaded normal model where appropriate. As a smaller change, schedule missing eligible model reads on the existing serialized covered worker before constructing the ghosts. Keep the original paired Wardens, shade, material timing and hidden draws. Compare [fallback, paired and restored casts](../tests/unit/presentation/test_fallen_remembered_views.gd#L107) and inspect any extra package size. A warm run with those bosses cached may save nothing here.

## Mac Metal

Apple silicon with the local patched Godot 4.8 build. The stock editor ignores the project’s Metal archive override.

### Test lazy libraries independently of the archive

The [local M5 Pro record](../build/macos/metal-timings.md#L3) covers v0.15.1 at 1280 × 720, Forward+, TAA, silent audio, fixed 1/60 s simulation steps, warm OS caches and matched private game caches. Gun seed `12151695` goes through Wispwood, Belfry and Hanging Market. Each row below shows the range of the individual runs in that mode, in seconds.

| Mode | Runs | Process to title | Wispwood | Belfry | Hanging Market | Title + Wispwood segments |
|---|---:|---:|---:|---:|---:|---:|
| Archive, immediate libraries | 2 | 11.388–11.514 | 8.745–10.788 | 2.478–2.531 | 2.691–3.507 | 20.133–22.302 |
| Archive, lazy libraries | 2 | 11.361–11.528 | 8.741–8.936 | 2.514–3.240 | 2.719–3.599 | 20.102–20.464 |
| Both overrides off | 1 | 5.799 | 11.721 | 2.425 | 2.641 | 17.520 |
| Lazy libraries alone | 0 | — | — | — | — | **Missing comparison** |

The archive-plus-lazy runs reached the title 5.56–5.73 s later than the single control and spent 2.79–2.98 s less in the first-floor segment. **Do not conclude that the archive speeds up or slows down the full experience.** The last column adds paired segments only. It omits hall and roster, and [the harness waits 40 additional frames](../scripts/checks/transition_route.gd#L302). Its scripted boss visits and 654 sampled frames per run do not establish live combat performance. The control ran last. These are warm-cache observations with too few repetitions for a release decision.

The 308 MiB archive recorded 1,919 pipeline requests. A separate diagnostic replay saw 1,434 hits and zero misses through Hanging Market. That is useful coverage evidence. It does not show how much opening the archive costs, whether the same pipeline is requested repeatedly, or what happens on other settings. [Godot creates the pipeline cache during device initialization](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/rendering_device.cpp#L7992-L8000). The [local patch](../docs/macos/godot-metal-cache.patch#L132) calls `newBinaryArchive` there. [Lazy library creation](https://github.com/godotengine/godot/blob/4.8-stable/drivers/metal/metal_objects_shared.cpp#L735-L749) can still spend time in `newLibrary` at first demand. Measure each separately.

**Most informative experiment.** Repeat the four cells in interleaved order on the same patched binary, preserving the user's archive. In an isolated profile, leave the feature enabled, omit the archive file and leave strategy and recording unset for lazy alone. The patch sets lazy before testing file existence. Use `GODOT_MTL_SHADER_LOAD_STRATEGY=immediate` with the archive for the archive-only control and `ZD_METAL_CACHE=0` with no strategy override for the stock-behavior control. Confirm actual strategy and archive status. Keep hit probes and recording out of timings. Compare clean game caches and matched returns separately, with OS cache state recorded. Include normal launches. The [TAA recording harness](../scripts/checks/transition_frames.gd#L8) can add its own draws and synchronization before [the game's motion-vector priming](../src/app/boot_splash.gd#L122). Preserve the latter until the worker hazard is resolved.

- If opening dominates, compare lazy alone against a **small startup archive** containing measured menu/common pipelines. Only consider later archive attachment if the driver can publish it safely, avoid duplicate allocations and fall back without waiting. If lazy alone causes first-use hitches, retain coverage for those cases. Keep [recording device-specific](../docs/macos/metal-cache.md#L15) and read-only during play. Regenerate separately on material, engine, GPU or OS changes. [Apple binary archives](https://developer.apple.com/documentation/metal/creating-binary-archives-from-device-built-pipeline-state-objects)
- If first-floor CPU sampling dominates, try exact **precomputed animation rows** before changing shader policy. The [baker](../scripts/assets/bake_pose_tables.gd#L29) emits `build/pose-tables`. The [export plugin](../addons/transition_shaders/plugin.gd#L27) only injects them for opted-in Windows exports. The [runtime reader](../src/presentation/world_view/vat_bake.gd#L310) expects `.godot/zero_depth/poses`. No rows were present there in this Mac checkout. [ActorBakes](../src/presentation/world_view/actor_bakes.gd#L105) requests each pose before the packing worker. Validate exact fresh rows against locally sampled references, including same-size rig changes. Retain the live fallback and original precision. The baker itself can consult the reader, so isolate it from stale input.
- If reads actually block, consider small file-range hints for real imported files or pack offsets. Apple's [advisory read](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/fcntl.2.html) is an optional native experiment. Skip it on warm paths or pressure. It cannot prepare meshes or shaders.

### Unified memory, energy and frame pacing

Measure the process footprint, memory pressure, compression and swap alongside Metal heap and resource allocations. Use [Game Memory in Instruments](https://developer.apple.com/documentation/xcode/analyzing-the-memory-usage-of-your-metal-app) and compare [current allocation](https://developer.apple.com/documentation/metal/mtldevice/currentallocatedsize) against the device's [recommended working set](https://developer.apple.com/documentation/metal/mtldevice/recommendedmaxworkingsetsize), a moving guideline. CPU and GPU can share physical memory. Do not add these counters. Protect small-memory Macs by suppressing optional work well before pressure or swap.

Use [Game Performance and Metal System Trace](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app/) to distinguish application stalls, command submission, GPU work and display intervals. Compare a lower-memory Mac with the M5 Pro at matched resolution, refresh, thermal state and power source. Include sustained 120 Hz where supported. When the game window is fully occluded, suspend speculative work and proven-invisible decoration updates. Use [actual drawable state](https://github.com/godotengine/godot/blob/4.8-stable/platform/macos/display_server_macos.mm#L2629-L2641), preserve simulation, saves, sound and the existing foreground cap, and restore the correct visual phase before the first visible frame.

## Windows Boost

Windows x64 with the custom Vulkan player and matching native extension.

### What the last comparable release measured

The [v0.15.0 pacing comparison](../docs/roadmap/v0.15.0/PACING.md#L43) used the patched 4.8 player, i7-10700K, RTX 3060, 32 GB RAM, 2560 × 1440 High, TAA, enemy vertex animation textures and silent audio. Driver and OS caches were shared. There were 60 measured loads per build in the final round. The figures below are **historical** input-to-control medians in seconds for Blade seed `1239528712`. [The follow-up explicitly separates v0.15.1](../docs/roadmap/v0.15.0/FOLLOW-UP.md#L32).

| Frame limit | Profile | First floor | Gate | Death restart |
|---|---|---:|---:|---:|
| 60 | New | 16.414 | 7.075 | 8.141 |
| 60 | Returning | 17.845 | 7.017 | 8.199 |
| Uncapped | New | 13.730 | 6.659 | 6.996 |
| Uncapped | Returning | 13.768 | 6.491 | 6.987 |

The highest group medians were 5,612 MiB peak working set and 2,641 MiB sampled graphics memory. They are separate measures. The longest load interval was 96.89 ms. All 58 gaps over 33 ms were fully covered. Startup separately peaked at 142.33 ms. The gate medians alone cannot distinguish disk, rendering and intentional pacing. Do not compare these numbers directly to the Mac harness.

### Preserve Boost's existing protections

1. **Start with a trace of a real gate on the packaged player.** Compare normal Boost and Play Safe separately on the [same six-patch template](../docs/boost/engine/Build.txt#L3). It uses Vulkan for this path. The current [project](../project.godot#L68) caps the shared pool at four. Preserve renderer access, shader-priority handling and separate old-floor teardown. More workers can delay frame delivery. The [earlier startup investigation](../docs/roadmap/v0.12.5/evidence/STARTUP_FREEZE.md#L114) documents contention.
2. **Prove the cache hit is the right kind.** I counted 596 base and 304 art entries, 900 distinct Vulkan group names totaling 193.92 MiB uncompressed in the two [export archives](../addons/transition_shaders/plugin.gd#L40). This figure describes intermediate code. Actual video memory usage needs a runtime measurement. [Godot distinguishes driver pipelines from shader code](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html). Split [the game's combined counter](../src/app/perf_scene_census.gd#L215) into draw-time and background specialization deltas. Keep surface, mesh and canvas separate. [The boot marker](../src/app/boot_splash.gd#L447) checks build metadata, GPU name, API and a directory. Consider also the [pipeline cache UUID](https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html#class-renderingdevice-method-get-device-pipeline-cache-uuid), renderer, settings and archive revision. Treat missing or stale data as cold.
3. **Protect uploads and memory headroom.** The [Vulkan patch](../docs/boost/engine/godot-loading.patch#L292) limits qualifying initial off-main, off-render RGBA8 uploads over 32 MiB to one 8 MiB strip per worker. This is neither a global cap nor a limit on the complete decoded image. Count concurrent workers, staging, fence waits and queue delays before changing concurrency. Preserve graphics-family ownership. [Vulkan queues](https://docs.vulkan.org/guide/latest/queues.html) can compete for hardware, and [ownership transfers](https://docs.vulkan.org/spec/latest/chapters/synchronization.html) require correct synchronization. Test large bosses and the final trio on a lower-VRAM system.
4. **Use runtime budgets.** Log process private bytes, working set, hard faults and file I/O with [WPR/WPA](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/). Where supported, inspect [Vulkan heap usage and budget](https://docs.vulkan.org/refpages/latest/refpages/source/VkPhysicalDeviceMemoryBudgetPropertiesEXT.html) or [DXGI budget and usage](https://learn.microsoft.com/en-us/windows/win32/api/dxgi1_4/ns-dxgi1_4-dxgi_query_video_memory_info) for the matching adapter. Track local and nonlocal usage separately. On integrated GPUs account for shared memory. If faults dominate and the loader already owns suitable mapped ranges, test [PrefetchVirtualMemory](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-prefetchvirtualmemory) only for the chosen ranges. It requires valid process address ranges. Avoid adding a second mapping or buffering the entire pack for speculation.

## More opportunities

### Transition work and retained memory

**1. Shorten the life of procedural wall arrays.** [StageKit](../src/presentation/world_view/stage_kit.gd#L143) binds one dictionary of surfaces into many two-owner jobs. [The uploader](../src/presentation/world_view/stage_kit.gd#L293) creates each mesh, while [the queue](../src/presentation/world_view/view_build_queue.gd#L338) retains completed callables until the end. [One unindexed vertex](../src/presentation/world_view/procedural_wall.gd#L823) carries position, normal, UV and color. At 48 bytes per vertex in a normal float build, 100,000 triangles represent about 13.7 MiB of source arrays. This is a scale example. The triangle count varies by level. Release each owner's input after its last upload, including empty owners, following [the shard uploader](../src/presentation/world_view/shard_cluster.gd#L181). First prove exclusive ownership or partition inputs. Retain the meshes, wall indices, fade materials and visibility references. If the peak occurs before the first upload, stream smaller CPU batches in the same order under cover instead.

**2. Stop keeping construction-only data.** [StageView](../src/presentation/world_view/stage_view.gd#L679) retains placements and [shard input](../src/presentation/world_view/stage_view.gd#L855) after the dress plan has been released. Check the last queued consumer and drop private references, without mutating arrays another job still reads. Keep diagnostics available to [art tools](../scripts/shots/art_direction.gd#L298) and [dressing tests](../tests/unit/presentation/test_shard_dressing.gd). [Earlier endurance data](../docs/roadmap/v0.15.0/ENDURANCE.md#L225) show growth as scenes were visited, then a plateau around 2,900 MiB on the headless engine counter. A separate simulation check released prior worlds. Neither establishes a renderer leak. Compare repeat visits after teardown against the first visit.

**3. Keep animation texture precision and remove redundant CPU copies.** [VatBake](../src/presentation/world_view/vat_bake.gd#L377) retains float rows and an RGBAF image alongside the uploaded texture. The logical CPU payload is up to 32 bytes per texel across those two representations. A [historical 14-rig check](../docs/roadmap/v0.15.0/REGIONAL_ART.md#L45) found 20,610,704 raw row bytes, or about 39.31 MiB for two full copies of that subset if independently allocated. Keep the texture, rig metadata, albedo and restoration path. Release only after upload ownership is secure. Preserve an explicit path for [export verification](../tests/export/verify_boost_rigs.gd#L122), baking and tests. Count unique objects and allocator bytes. [Look-specific meshes](../src/presentation/world_view/vat_bake.gd#L440) and [mesh-keyed surface caches](../src/presentation/world_view/enemy_models.gd#L129) can keep old data alive. Never merge district gear or distinct looks based only on the rig name.

**4. Remove work with no consumer.** [FloorPlan](../src/app/floor_plan.gd#L150) compiles and scales all three final bodies on ordinary floors. Only the arena branch needs them. Move just those operations into that branch, retaining the ordering and values of the [33 attacks and five phase entries](../src/application/content_compiler.gd#L684) across [Colossus](../data/final_boss/colossus.tres#L351), [Prism](../data/final_boss/prism.tres#L291) and [Nemesis](../data/final_boss/nemesis.tres#L446). Never share already-scaled mutable tables. Conversely, [Hollow Arena has a mood](../data/final_boss/hollow_arena.tres#L59), so generic warming requests fallback dungeon surfaces even though [the final stage bypasses dungeon construction](../src/presentation/world_view/stage_view.gd#L120). Check consumers, then omit only unused floor surfaces. Keep all boss, echo, arena, shader and combat prerequisites.

**5. Check redundant rendering setup.** [Floor mount](../src/presentation/world_view/world_view_root.gd#L455) goes through [RenderSwitches](../src/presentation/world_view/render_switches.gd#L82) to [GraphicsSettings](../src/application/graphics_settings.gd#L190), which disables anti-aliasing and reapplies it. In TAA mode this can cause two real changes. Godot [reconfigures the viewport](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_viewport.cpp#L1345-L1365) and [cleans up render buffers](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_rd/storage_rd/render_scene_buffers_rd.cpp#L141-L168). Compare the desired tuple first and skip unchanged writes. Respect FSR2 conflicts and any necessary temporal-history reset on cuts. Reject ghosting or stale motion on the first frame after a portal.

**6. Keep the hidden draws and reduce their scheduling overhead.** On warm gates, [two consecutive jobs](../src/presentation/world_view/shader_warmup.gd#L129) individually prepare [eight spell](../src/presentation/world_view/attack_forms/spell_crests.gd#L184) and [eight fragment](../src/presentation/world_view/attack_forms/astral_fragments.gd#L43) samples before one draw. Each threaded launch [forces a queue yield](../src/presentation/world_view/view_build_queue.gd#L240). Test one ordered job with warm geometry while retaining all 16 samples, the surface budget and draw barriers. Reject a longer covered hitch. The [nine power samples](../docs/roadmap/v0.15.0/PACING.md#L29) already needed deliberate pacing. A faster mean is insufficient if first-use stalls come back.

**7. Separate warmup-only effects from live pools.** The current definitions contain 242 IDs referencing 133 distinct scenes. [PackFx](../src/presentation/world_view/vfx/pack_fx.gd#L142) already shares scene reads. Different IDs can have different colors and behavior. On cold start the [warmup viewport](../src/presentation/world_view/vfx/pack_fx_session_warm.gd#L69) stops rendering after the last draws, yet the node, [idle instances](../src/presentation/world_view/vfx/pack_fx.gd#L481) and child [processing](../src/presentation/world_view/vfx/pack_fx.gd#L406) can remain while [a fresh pool is created per floor](../src/presentation/world_view/vfx/pack_prefill.gd#L3). After all reads, pending probes and final warm frames, measure retiring only those private warmup instances in slices. Preserve shared scene references, compile coverage, actual live pool capacity and timeout/exit cleanup. Verify first use of every reachable family, including rare boss effects.

**8. Avoid synchronous duplicate saves at exit.** When both hints and progression are dirty, [Main](../src/app/main.gd#L952) may write the same shared profile twice. [ProfileStore](../src/application/profile_store.gd#L119) serializes, closes and renames a complete temporary file on each call. If traces confirm overlap, coalesce only within that boundary. Preserve atomic replacement, retries, dirty flags on failure, memory-only profiles, milestone saves and the separate run save. No delayed persistence across a transition.

**9. Keep sound ready.** The 634 local effect, take and ambience sample imports total 7.69 MiB. The 13 imported music streams total 15.28 MiB. [AudioDirector](../src/presentation/audio/audio_director.gd#L149) drains outstanding work at attach, and [the bank](../src/presentation/audio/audio_stream_bank.gd#L98) can block on first use. Protect short cues. If memory pressure warrants it, release old [music bank and player references](../src/presentation/audio/music_director.gd#L146) only after both decks have finished with a track. Keep imminent regional and boss tracks, beat-aligned Heart transitions, resume positions and immediate returns safe. This is a lower priority than model residency.

### Active play and energy

**High refresh and idle scenes.** [Completed pedestals](../src/presentation/world_view/event_pedestal_views.gd#L135) still assign at least three material properties every sync, or 360 assignments per second per completed pedestal at 120 rendered FPS. [The renderer](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_rd/storage_rd/material_storage.cpp#L2391-L2407) can queue work even for equal values. This does not imply 360 GPU uploads. Apply settled values on state changes. [Hidden rewards](../src/presentation/world_view/reward_views.gd#L74) still update child visuals. Keep gameplay state and animation clocks, skip only invisible writes and restore the correct phase before reveal. Account for lights, shadow reach and camera motion. Never cull active warnings by center point.

**Windows combat headroom.** The [v0.15.0 packaged stress replay](../docs/roadmap/v0.15.0/STRESS.md#L198) at 1600 × 900 recorded High Storm Roost over 16.67 ms on 97 of 420 frames, p95 23.67 ms, GPU p95 6.49 ms. High Live Rail crossed 33.33 ms six times, with a 57.15 ms peak and 32.64 ms of combat on that tick. CPU and GPU components overlap. These are synthetic late builds, useful for detecting interference. The following code paths are shared, so retest independently on Metal.

- [SeekerMods](../src/sim/combat/seeker_mods.gd#L405) → [native binding](../native/src/zd_world.cpp#L247) → [ZdWorld::seek_dart](../native/src/zd_shots.cpp#L304). Ordinary piercing darts use rank zero yet reserve a vector sized for every nearby actor. Test one stack candidate for rank zero. Preserve encounter order, the incoming double versus stored float comparison, index ties, no-target and fallback codes. Leave other ranks unchanged. Count calls and allocations first. A later experiment could keep unaffected rows in [batch steering](../src/sim/world/native_shots.gd#L115) when one dart has a hit history. Avoid double turns and require exact scalar parity.
- [Laser](../src/sim/combat/laser.gd#L197) → [LiveRail](../src/sim/combat/live_rail.gd#L76) → FusionStrike. Skip constructing attack contexts and formatting hit keys for empty legs unless a final main leg must call the end hook. Retain all beam geometry for hit tests, visuals, secondary powers and recording. Precompute incoming segment bounds once per cast with the same inclusive tests, muzzle exceptions and ordering. Inspect the six recorded Rail spikes individually. These operations are avoidable, but their share of those spikes is unknown.

## Validation

These are proposed comparisons for a later implementation phase. No performance campaign was started.

| Question | Comparison and rejection rule |
|---|---|
| Did the player wait less? | Match executable, game content, settings, seed, hero, route and input. Alternate control and candidate, separating new profiles, returning profiles and actual OS cache state. Measure process → title → hall → selection → first control, portal interaction → control, Continue and death → restart. Include first-room and first-boss costs. Reject wins that move stalls into another visible interval. |
| Was lookahead useful? | Compare current behavior, dependency hints only, base layout only, file staging only and the combination. Record job start, useful bytes adopted, late and discarded bytes, canceled requests, time waiting under cover, number of frames held, and the maximum extra resident bytes. Reject prefetch that saves no exposed time or causes paging, input delay or a first-use miss. |
| Did gameplay keep its frame time? | Compare median, p95, p99, 1% lows, worst frames, missed deadlines and consecutive misses separately for active play, visible transitions and closed cover. Correlate simulation, view sync, render submission, GPU and presentation times. Keep real playback separate from fixed-step correctness tests. Include a quiet room, real late-density combat, a boss, a first surge and a choice/menu return. Use the same cap or uncapped setting and audio on. Require no repeatable regression beyond matched baseline variability. |
| Did resource use really drop? | Inspect startup, peak overlap, settled play, repeated biomes, final arena and return to menu. Track unique resource handles, process and GPU memory, pressure, CPU time, I/O and energy. Retained caches should plateau and stay useful. Compare exported pack bytes separately. No aggregate estimate from adding shared, overlapping counters. |
| Did the game remain identical? | Match tick order, RNG, damage, actor order, inventory, loot, events, navigation and save/restore. Compare rendered frames and sound at first input, camera cuts, close-ups, effects, shadow changes, secret reveals and boss phases. Reject missing geometry, ghosting, pop-in, muted cues, lost warnings or a newly blocked skip. Keep every existing player setting. |

**Smallest useful order.** First isolate the archive behavior on Mac and the exposed gate waits on Windows. Establish memory and first-use baselines on both. Test immutable texture sharing, construction buffer lifetimes and unused work one change at a time. Then try the limited regional set. Only enable predictive loading on hardware and routes where it removes measured player wait and leaves gameplay and quality intact. If disk is already warm and renderer work dominates, leave speculative reads off.

**Regression routes.** Use the [existing transition check](../scripts/checks/transition_route.gd#L227) as a diagnostic alongside ordinary launches. Include consecutive portals, death and two restarts, checking walls from the camera against collision and minimap boundaries after leaving spawn. [Past runs with matching state hashes lost walls](../docs/boost/MEASUREMENTS.md#L11). Also cover a late purple choice, a legacy Deep save, Void, Loop versus Ascension, the final approach and all bodies, mid-fight Continue, an immediate skip and a canceled preload. Use private profiles. Keep safe rendering separate from normal Boost.

**Existing checks to reuse later.** [Floor plan](../tests/unit/app/test_floor_plan.gd) · [Queue](../tests/unit/presentation/test_view_build_queue.gd) · [Encounter warmup](../tests/unit/presentation/test_encounter_warmup.gd) · [Portal](../tests/e2e/test_e2e_portal.gd) · [Purple portal](../tests/e2e/test_e2e_purple_portal.gd) · [Graphics](../tests/unit/application/test_graphics_settings.gd) · [Effects](../tests/unit/presentation/test_pack_fx.gd) · [Darts](../tests/unit/native/test_native_shots.gd) · [Seekers](../tests/unit/sim/test_seeker_mods.gd) · [Laser](../tests/unit/sim/test_laser_mods.gd) · [Fusion](../tests/unit/sim/test_fusion_shrine.gd). These support correctness. Live rendering, audio and frame delivery still need direct observation.

### Identity groups for reproduction

Use exact imported-file comparisons within each row. Re-evaluate on a fresh export whenever assets change. A matching name or file length alone is insufficient.

| Family | Model IDs with identical imported maps |
|---|---|
| Kit · 2048 | rug_chest, spice_cart, spice_stall |
| Kit · 2048 | root_masonry, shelf_log, wisp_hollow |
| Kit · 1536 | canopy_arch, split_oak |
| Kit · 1024 | moon_bloom, seed_lantern |
| Kit · 1024 | oath_sentinel, silk_trader, sun_bell |
| Kit · 1024 | bell_weight, broken_cogs, fallen_bell, sundial |
| Kit · 1024 | carpet_rack, fruit_dome, rope_bollard |
| Kit · 1024 | bronze_winch, clapper_cradle, lancet_pier |
| Kit · 1024 | fallen_arch, ivy_pier, root_buttress, saffron_stump |
| Kit · 1024 | flower_pier, mosaic_font, spice_baskets |
| Enemies · 1024 | carpet_rider, glassblower |
| Enemies · 1024 | rootbinder, thornback |
| Enemies · 1024 | bell_keeper, chain_wraith |
| Bosses · 4096 | final_boss_colossus, final_boss_nemesis, final_boss_prism |
| Scenery · 619 | split_bell and tower_gear bronze maps |

## Verification results

### S00 · Shared baseline

**Metal first movement is measurable. Full qualification remains open.** See the [tracker](../docs/optimization/index.html#S00) for the individual readings. The conditions below apply only to this verification. No gameplay or loading code changed.

**Setup.** Source `bfa9ed943168b886bd85e42325325a781e98992b`, v0.15.1. Patched arm64 Godot 4.8 `6b1d9928daae3867beddb1110a99468b4b09cf34`, debug arm64 extension, Metal 4.0 Forward+, M5 Pro (18 CPU, 20 GPU, 64 GiB), macOS 27.3.1 (26C91), internal display reported 120 Hz. Private app copies used distinct bundle IDs to isolate driver storage. Checked native availability, user paths and open files. The OS file cache stayed shared. Prepared launches began with 672 recovery files, 1,928 binary libraries and the 261,025,280-byte archive, without a runtime shader cache or warm marker. Recovery and incremental preparation stayed on. The audio device was enabled except in the fixed-rate replay.

**Ordinary play.** `S00-visible60` used cloned test settings, no personal progress, gun, seed 12151695, 1280 × 720, TAA, 2× filtering, native scale, VSync, AO and glow off. Play, W to the portal, E, select with Return, then hold D. No game recorder. Window-only samples and directed key events used a common monotonic clock. The neutral control stayed at spawn. Values below are seconds from process launch. Movement is bounded by the last sample without clear displacement and the first with it.

| Trial | Title | Play | Hall | Picker | Select | Fully revealed | Movement bracket |
|---|---:|---:|---:|---:|---:|---:|---:|
| 60-1 | 19.742 | 20.239 | 20.864 | 23.840 | 24.589 | 30.648 | 34.612–34.713 |
| 60-2 | 19.633 | 20.060 | 20.649 | 23.625 | 24.402 | 30.589 | 34.544–34.651 |
| 60-3 | 19.705 | 20.187 | 20.846 | 23.775 | 24.533 | 30.558 | 34.464–34.562 |

Selection to full reveal took **6.059 s** at the median. Movement appeared by **10.124 s**, with **4.062 s** from reveal to response (medians of independent trial differences). This includes the portal walk and [designed arrival](../src/sim/world/boss_flow.gd#L51). The range of the three upper samples is 0.220342 s after selection and 0.1508 s after launch. Both exceed the roughly 0.10 s sampling interval. Use those margins only for the corresponding controls. One walk skip, E at +0.541 s, showed movement by +9.051 s. A warm room-entry Continue took up to 10.114 s. Neither changes the baseline.

**Pacing.** Single three-second gameplay samples ending 0.25 s before release, full game CSV, quiet room with up to one enemy. Times are update intervals in ms. Nearest-rank percentiles, reciprocal of the mean of the slowest rounded-up 1% for lows. The budget counts use 1,000 divided by the cap or reported refresh. Off uses 120 Hz for context. Small tails and update counts do not measure display deadlines.

| Setting | Samples | Updates/s | 1% low | p50 / p95 / p99 | Worst | Above budget / longest streak |
|---|---:|---:|---:|---|---:|---:|
| 60 | 180 | 60.0 | 56.9 | 16.669 / 16.943 / 17.422 | 17.700 | 92 / 3 |
| 120 | 360 | 120.0 | 102.3 | 8.022 / 9.500 / 9.686 | 9.954 | 180 / 1 |
| Off | 1,028 | 342.9 | 86.5 | 2.035 / 7.427 / 10.322 | 12.798 | 28 / 1 |
| First run, 3024 × 1898, off | 717 | 239.3 | 146.1 | 4.074 / 5.413 / 6.203 | 8.499 | 1 / 1 |

The [default cap is off](../src/application/game_settings.gd#L64). The 60 FPS profile is a repeatable comparison. [Simulation](../src/app/sim_driver.gd#L3) stays at 60 Hz. No active sample above exceeded 33.333 ms. At 60 the Play-to-hall worst was 21.241 ms (frame 458), whole hub 25.371 ms (667), and first enemy window 17.408 ms (1640). The default run includes 11.084 s on the menu. A prior 18,000-frame attempt ended in the picker with cleanup errors. The longer bounded repeat exited cleanly.

**Loading trace.** The unmodified three-floor check with `--cap=60 --breakdown` uses an in-memory profile, VSync, AO and glow on, TAA off. Its first RESULT includes [40 settling frames](../scripts/checks/transition_route.gd#L311). The first build took 20,632 ms, including 20,491 ms for view and 70.9 ms for hidden draws. Phase 2 peaks were 258.758 ms (first, row 555), 32.098 ms (Belfry) and 42.711 ms (Market). The largest phase 1 or 3 update was 17.424 ms.

For Belfry / Market the detach took 3.2 / 2.6 ms, world worker plus polling 49.6 / 67.0 ms, remaining dress wait 83.4 / 99.7 ms, attach 0.3 / 0.3 ms, first sync 5.8 / 5.8 ms, HUD mount 4.1 / 4.5 ms and first draws 63.4 / 63.3 ms. The queue first shows floor parts around the final retirement sample. Labels can persist a frame. The [view timer](../src/app/cover_loads.gd#L168) includes waiting, and [dress starts before pool assembly](../src/app/floor_assembly.gd#L93). Exact worker-end and exposed join times remain unresolved. Do not sum those nested spans. With retirement at 90 ms and preparation at 70 ms, saving 20 ms of preparation would expose zero at the join.

**Recorder interference.** In the isolated full replay, first row 804 reached 7,495.777 ms under cover. CSV frame 1449 took 7,482.620 ms, including 7,479.204 ms in the [preceding recorder callback](../src/app/perf_recorder.gd#L300). Light mode also stalled (frame 1411, 5,635.027 ms, 5,631.936 ms inside the callback). Both logged zero ticks there. The label `wait:warm_specializations` cannot apportion that wait. Keep the unlogged control. Exclude the earlier overlapping `route-cfg` outlier of 6,285.358 ms from comparisons.

**Quality and resources.** Two scripted checks used real portals with staged kills, two forced deaths and restart seeds 12151696 and 12151697. In `contact-long`, first and restart arrivals released at tick 240 and moved at 241. Gate arrivals released at 48 and moved at 49. In `motion`, sustained input, viewport snapshots and extra counters yielded the following observations. Movement here is a simulation poll. RSS is the median of the final second before each confirmed wall stop or menu sample. Godot reports video allocation separately and shares physical memory with the process.

| Segment | Trigger to uncover / movement (s) | RSS (MiB) | Godot video (MiB) |
|---|---:|---:|---:|
| Pick | 6.942 / 10.947 | 6,344 | 2,265 |
| Belfry | 3.933 / 4.733 | 6,420 | 2,425 |
| Hanging Market | 4.248 / 5.048 | 6,505 | 2,489 |
| Restart 1 | 2.410 / 6.411 | 6,536 | 2,489 |
| Restart 2 | 2.369 / 6.369 | 6,554 | 2,489 |
| Menu after three seconds | — | 6,554 | 2,489 |

All ten stops had drawn wall geometry and minimap boundaries. Travel stopped for 15 physics polls with at most 0.00000152 m penetration. The shorter exploratory wall searches are excluded. Five floor cues, two portal opens and two death cues appeared in the audio log. Master peaks exceeded −32 dB in all 4,011 samples. Sampling gaps reached 254 ms, so audible continuity remains open. The 91.2 s diagnostic consumed 246.0 J by process counter with pressure level 1 and zero system swap growth. The three ordinary controls peaked at a median 10,009 MiB RSS around launch +6 s and settled near 6,311 MiB in play. These are editor process observations. Three seconds back on the menu cannot establish a leak.

**Continue needs review.** Three private boss snapshots restored the same state and tick 370. Physics stayed frozen through [hidden draws](../src/app/cover_loads.gd#L197). With right held, tick 371 moved 0.0319 m while [cover amount](../src/presentation/hud/loading_cover.gd#L272) was still 1.0 at physics and 0.963 before drawing. Neutral input held position. The warning was already active before saving. Window samples at 38.4883, 38.5868, 38.6916 and 38.9881 s show the cover, a faint warning, the emerging hero and the fight in progress. This establishes attack progression during the fade. Exact first visible displacement and warning readability remain open. The separate warm keyboard replay logged four loading frames with the boss and zero ticks. macOS denied its window capture (−3801).

**Regression checks.** 55 focused GUT tests passed (6,075 assertions), including hub skip, surge, portal, save, late purple choice, legacy Deep, Void, Loop, Ascension and final bodies. In the 18 rendered 480-tick Rail and Roost cases, state checkpoints and combat outcomes agreed per form at fixed 30/60/144 with low, high and reduced settings. No missing hazard or damage mismatch was reported. Each Roost case still logged two early effect removals and one full tick. These were staged refill fights with Dummy audio. Recorded late rooms, speaker output, physical input and scanout, complete route coverage, long-term retention, and matching Windows Boost and Safe runs remain pending.

**Evidence.** Local `build/macos/verification/S00/` holds named runs, logs, launch metadata, window samples, private observer copies and `checks/compare.json`. The [historical archive](../build/macos/first-floor-traces.zip) and [report](../build/macos/metal-library-cold-timings.html) remain separate. Recomputed d1six/d2six/d3six, 1,197 active intervals each, including segment openings. Medians were 24.7562 s launch to reveal, 4.7799 s after selection, 14.1201 s for five gates, 133.26 updates/s, 59.63 low and 11.784 ms p95. Worst active interval was 20.966 ms (d1six, active_1[200]). All 16 first/gate intervals over 33.333 ms were phase 2. All 793 historical values across 30 references reconciled. No historical run serves as a matched candidate.
