# Zero Depth · Resource and floor-loading investigation

**v0.15.1 · Godot 4.8 · Apple silicon / Metal and Windows x64 / Vulkan Boost**<br>
The original investigation used the [runtime graph](graph.html), local imports and earlier reports. The [verification results](#verification-results) below distinguish subsequent private trials from that research. Production behavior is unchanged.

[Trace the graph](#where-the-graph-leads) · [Two-floor loading](#a-rolling-two-floor-window) · [Asset measurements](#file-level-findings) · [Mac](#mac-metal) · [Windows](#windows-boost) · [More opportunities](#more-opportunities) · [Validation](#validation)

## Decision

**Keep the current loading behavior.** The [Metal comparison](../docs/optimization/index.html#M01) reached a first movement tick about 14 seconds sooner with the prepared archive than with the same compiled stages alone. Peak resident memory rose by 6.54–6.94 GiB. One separate C probe crashed in a pose worker before title. Other checks exposed failed stage opens under a 256-file limit, uncovered stalls on the source path, a stale alert when resuming combat and 51 detached nodes at Quit. Check those risks before changing defaults. The measured trials used the existing preparation policy. No new lookahead was enabled.

**Keep Windows timings separate by build and mode.** The [W01 checks](#w01-windows-verification) verified the six patches and 900 archive entries. The available gate times describe an earlier 887-group build. Regular Boost and Play Safe both need a matching Windows capture.

### Original investigation priorities

**Keep the current floor playable.** The original proposal was to prepare one small set of work for its successor, starting with a test of whether identical texture files can share a single resident copy. A second complete level would duplicate expensive renderer state and could be wrong when the player takes a different portal. Even a perfectly predicted biome does not give us the player's final build, pickups, route or save state.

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

The [v0.15.0 pacing comparison](../docs/roadmap/v0.15.0/PACING.md#L43) used the patched 4.8 player, i7-10700K, RTX 3060, 32 GB RAM, 2560 × 1440 High, TAA, enemy vertex animation textures and silent audio. Driver and OS caches were shared. There were 60 measured loads per build in the final round. The figures below are **historical** input-to-control medians in seconds for Blade seed `1239528712`. The [later v0.15.0 preview](../docs/roadmap/v0.15.0/FOLLOW-UP.md#L32) had separate checks. [v0.15.1](../docs/patch-notes/v0.15.1.md#L8) also changes the title artwork. See [current Windows verification](#w01-windows-verification).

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

**Setup.** Source `bfa9ed943168b886bd85e42325325a781e98992b`, v0.15.1. Patched arm64 Godot 4.8 `6b1d9928daae3867beddb1110a99468b4b09cf34`, debug arm64 extension, Metal 4.0 Forward+, M5 Pro (18 CPU, 20 GPU, 64 GiB), macOS 27.3.1 (26C91), internal display reported 120 Hz. Private app copies used distinct bundle IDs to isolate driver storage. Checked native availability, user paths and open files. The OS file cache stayed shared. Prepared launches began with 740 recovery files (672 restored on fresh startup), 1,928 binary libraries and the 261,025,280-byte archive, without a runtime shader cache or warm marker. Recovery and incremental preparation stayed on. The audio device was enabled except in the fixed-rate replay.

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

The [default cap is off](../src/application/game_settings.gd#L64). [This project](../project.godot#L15) also [starts with VSync off](../src/application/game_settings.gd#L98) on an empty player profile. The settings fallback for VSync is on. Existing player choices take precedence. The 60 FPS profile is a repeatable comparison. [Simulation](../src/app/sim_driver.gd#L3) stays at 60 Hz. No active sample above exceeded 33.333 ms. At 60 the Play-to-hall worst was 21.241 ms (frame 458), whole hub 25.371 ms (667), and first enemy window 17.408 ms (1640). The default run includes 11.084 s on the menu. A prior 18,000-frame attempt ended in the picker with cleanup errors. The longer bounded repeat exited cleanly.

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

All ten stops had drawn wall geometry and minimap boundaries. Travel stopped for 15 physics polls with at most 0.00000152 m penetration. The shorter exploratory wall searches are excluded. Five floor cues, two portal opens and two death cues appeared in the audio log. Master peaks exceeded −32 dB in all 4,011 samples. Sampling gaps reached 254 ms, so audible continuity remains open. The 91.4 s diagnostic consumed 246.0 J by process counter with pressure level 1 and zero system swap growth. The three ordinary controls peaked at a median 10,009 MiB RSS around launch +6 s and settled near 6,311 MiB in play. These are editor process observations. Three seconds back on the menu cannot establish a leak.

**Continue needs review.** Three private boss snapshots restored the same state and tick 370. Physics stayed frozen through [hidden draws](../src/app/cover_loads.gd#L197). With right held, tick 371 moved 0.0319 m while [cover amount](../src/presentation/hud/loading_cover.gd#L272) was still 1.0 at physics and 0.963 before drawing. Neutral input held position. The warning was already active before saving. Window samples at 38.4883, 38.5868, 38.6916 and 38.9881 s show the cover, a faint warning, the emerging hero and the fight in progress. This establishes attack progression during the fade. Exact first visible displacement and warning readability remain open. The separate warm keyboard replay logged four loading frames with the boss and zero ticks. macOS denied its window capture (−3801).

**Regression checks.** 55 focused GUT tests passed (6,075 assertions), including hub skip, surge, portal, save, late purple choice, legacy Deep, Void, Loop, Ascension and final bodies. In the 18 rendered 480-tick Rail and Roost cases, state checkpoints and combat outcomes agreed per form at fixed 30/60/144 with low, high and reduced settings. No missing hazard or damage mismatch was reported. Each Roost case still logged two early effect removals and one full tick. These were staged refill fights with Dummy audio. Recorded late rooms, speaker output, physical input and scanout, complete route coverage, long-term retention, and matching Windows Boost and Safe runs remain pending.

**Evidence.** Local `build/macos/verification/S00/` holds named runs, logs, launch metadata, window samples, private observer copies and `checks/compare.json`. The [historical archive](../build/macos/first-floor-traces.zip) and [report](../build/macos/metal-library-cold-timings.html) remain separate. Recomputed d1six/d2six/d3six, 1,197 active intervals each, including segment openings. Medians were 24.7562 s launch to reveal, 4.7799 s after selection, 14.1201 s for five gates, 133.26 updates/s, 59.63 low and 11.784 ms p95. Worst active interval was 20.966 ms (d1six, active_1[200]). All 16 first/gate intervals over 33.333 ms were phase 2. All 793 historical values across 30 references reconciled. No historical run serves as a matched candidate.

### M01 · Metal startup and archive costs

**Test design.** v0.15.1 at `208c1dc2a513f0fbb534e2aeb6138cb0f9b4347c` uses the S00 engine, native extension and M5 Pro. S00 changed documentation only. Private copies retain the editor's code section and executable timestamp. Each launch has its own app identifier, HOME and Metal cache namespace. A headless preflight checks the private paths and native extension. Open files corroborate the driver namespace and archive choice. System caches stay shared. These conditions do not establish a machine-wide cold start.

| Mode | Library strategy | Pipeline archive | Precompiled stages |
|---|---|---|---|
| A | Immediate | Absent | Absent |
| B | Lazy | Absent | Absent |
| C | Immediate | Source-derived | Absent |
| D | Lazy | Source-derived | Absent |
| B+ | Lazy | Absent | 1,928 files |
| D+ | Lazy | Binary-derived | 1,928 files |

Only A and C set `GODOT_MTL_SHADER_LOAD_STRATEGY=immediate`. All six preserve [shader recovery](../src/presentation/mac_metal.gd#L23), both [early](../src/app/boot_splash.gd#L127) and [under-title](../src/app/boot_splash.gd#L349) motion draws and [incremental preparation](../src/app/mac_floor_warm.gd#L40). The shared disable switch, capture, recording, archive probing and CSV logging stayed off in timed play. B+ versus B isolates stage availability. D+ versus D changes both the archive and stage bundle.

**Provenance.** In a separate disposable home the [recording route](../scripts/macos/record_biomes.gd) used a fresh output and empty writable library directory. It visited 18 floors covering all nine areas with TAA, reported 2,269 source requests and zero binaries, serialized 1,927 entries, and exited cleanly. C and D use read-only copies of that one 323,139,248-byte file. D+ uses the existing 261,025,280-byte archive together with the 96,844,776-byte binary set. No installed archive was recorded into. The private preparation pass is excluded from all timing estimates.

The recovery directory holds **740 files** (251,408,924 bytes). A fresh launch already has 68 entries by restoration. The log reports **672 restored**, consistent with the final group of file creation times covering 249,313,948 bytes. This corrects the S00 inventory label and leaves all S00 values intact. A return launch clones the completed S00/60-1 shader cache and matching marker, with no initial save. [The splash checks both](../src/app/boot_splash.gd#L468) before the restoration step. The marker alone cannot prove a return launch.

**Exclusions.** The initial `fresh-1-*` and `fresh-2-*` screen is outside the matched series. The [power log](../build/macos/verification/M01/power-transitions.txt) reports battery during `fresh-1-C` at 00:35:17 and 00:35:58 and during `fresh-1-D` at 00:39:27 on 1 January 2027 (UTC+1). Both endpoints of D said AC. The preliminary launch-to-control readings of 327.356, 178.359, 320.277 and 159.468 s for A, B, C and D cannot establish a matched effect. The next comparison requires AC throughout sampled playback. No individual hitch was removed.

The preliminary lazy runs illustrate why the [input boundary](../src/app/sim_driver.gd#L129) matters. In `fresh-1-B`, release at tick 240 preceded movement at 241 by 236.622 ms. The incoming update spanned 237.677 ms. Post-draw callbacks 6329 to 6330 were 247.843 ms apart. Starting the pacing sample after movement would hide the delay. These are engine events. They do not prove which pixels reached the display.

**Separate startup trace.** In `verbose-A`, the [immediate strategy](../docs/macos/godot-metal-cache.patch#L108) had no archive. Instruments captured 2,472 library-creation intervals in a 64.814 s launch excerpt. Up to 18 overlapped. Their union was 57.522 s and the sum was 965.629 s. Of 1,019 display records naming the game, 242 included another surface owner. Between labelled frames 982 and 983, a 34.750 s gap in attribution overlapped 1,388 library intervals. Frame 983 had a 34.710 s main-thread encoding interval. Stack samples show the owner and four rendering workers waiting, with source creation on separate worker samples. This does not isolate a blocking function or a GPU duration. Raw anchors are `displayed-surfaces-interval.xml` rows 1232 and 2294, `metal-application-intervals.xml` row 8861, and `stacks1.txt`, `stacks2.txt` and `stacks6.txt`.

**Timing boundaries.** The observer starts the real splash, records its input release and presses Play 27 process frames later. The same 126 physics ticks of forward input, E and 45 process frames to select the gun run in every cell. The first menu observation marks picker open. The 60 FPS test setting makes pacing comparable at the same target. The game [defaults to off](../src/application/game_settings.gd#L64) and the [simulation](../src/app/sim_driver.gd#L3) stays at 60 Hz. The [view builder](../src/presentation/world_view/build_budget.gd#L41) uses the longer of the display and capped frame intervals for its budget. Changing the cap can change the loading workload per update. S00 has the separate 120 and uncapped samples. Stalled updates stretch fixed frame counts. They remain in the measured route.

A return title can [release during preparation](../src/app/boot_splash.gd#L237). In `return-1-A`, Play found no prepared hall and both kit and common work pending. The hall took 33.945 s, then 10.752 s to the picker and 14.449 s to selection. [Eight environment fields](../src/app/perf_scene_census.gd#L285) were absent together at title because [no environment was present](../src/app/perf_scene_census.gd#L325). All viewport, device and saved option fields still matched. Check the actual environment on each floor separately.

The observer uses the minimum receipt offset across timestamps in `game.log` to align the game clock to launch. Within-game differences use the monotonic engine clock. A portal interval starts at scripted placement after a forced boss kill. Full cover means a sampled amount of 1 in phases 1–3, held to the next sample. The remainder includes fades and the [walk into the portal](../src/app/character_trial/campaign.gd#L43). Samples bracketing a phase change have uncertain opacity. Reveal is the first poll with no cover. Control is the first displaced simulation tick with movement held. The active windows include the update leading into that tick. A post-draw callback does not establish a display deadline.

In `return-1-A`, 46.026 s passed from selection to the first phase 2 observation. Updates 2811 and 2812 were **27.738 s** apart with the cover hidden at both polls. A further 145.123 s of the 191.600 s wait to uncover was fully covered by this estimate. The 74.713 s labelled `floor_camera` includes [graphics readiness](../src/presentation/world_view/view_build_queue.gd#L205). Labels such as `warm_surfaces` also include polling. Neither isolates CPU time in the named function. The movement boundary at frames 9650–9651 took 38.414 ms, versus 20.212 ms worst if measuring only after that first step.

**Display conditions and rejected comparisons.** The first AC return block preceded session sampling. Early prepared launches then showed repeated pauses after post-draw. macOS reported a lock timestamp of 00:38:59 UTC on 1 January 2027, during `fresh-2-Bplus`. Two-second lock-state sampling started at 00:39:32. The earlier trials cannot establish foreground status. Keep these records outside the comparisons with continuous session checks. The first three prepared launches already showed pauses before the reported lock. Its timing alone cannot explain them.

| Early series, orders 1 / 2 | Launch to movement (s) | Worst incoming update (ms) | Updates over 33.333 ms | Peak RSS (MiB) |
|---|---:|---:|---:|---:|
| Return A | 303.195 / 308.882 | 38.414 / 38.868 | 1 / 1 | 4,362 / 4,287 |
| Return B | 155.186 / 154.033 | 220.399 / 216.939 | 1 / 1 | 3,472 / 3,454 |
| Return C | 298.599 / 298.171 | 19.851 / 20.293 | 0 / 0 | 9,943 / 9,932 |
| Return D | 142.155 / 143.542 | 208.767 / 212.954 | 1 / 1 | 9,911 / 9,916 |
| Fresh B+ | 54.691 / 54.212 | 192.081 / 109.105 | 82 / 92 | 3,326 / 3,316 |
| Fresh D+ | 34.106 / 33.594 | 117.266 / 130.571 | 91 / 80 | 9,999 / 9,991 |

In `fresh-1-Bplus/route.json`, update 2548 started at 56,439,391 µs. Its post-draw callback ran at 56,443,684 µs. Update 2549 began at 56,631,472 µs. **187.788 of 192.081 ms** fell after the callback. Process CPU advanced only 2.89 ms during the intervening 105.485 ms between samples in `usage.csv` lines 551–552. A 77.449 ms gap on frame 3662 of `fresh-1-Dplus` fell entirely between samples. These findings do not establish which thread, device or scheduler incurred the wait.

`fresh-3-A/B/C` under lock averaged 44.25, 43.68 and 45.65 updates/s. No compiled stages were installed. The repeated pauses therefore do not require stage binaries. The lock indicator changed in the final seconds of `fresh-3-D`, which ended this block. In the next prepared pair `fresh-3-Dplus` recorded shot angles 2113 and 3491 on the first two floors instead of 512. The [input device](../src/presentation/input/player_input.gd#L43) can switch on mouse motion. The trace establishes divergent input, without identifying its origin. The isolated observer experiment `fresh-5-A` ignored zero pointer events and logged one leaked object. The measured series uses the original observer throughout.

**Matched fresh launches.** The two orders in `fresh-7-*` and `fresh-8-*` used identical starting files within each configuration, with the same recovery set throughout. All 12 reported the hall prepared and the Mac job released by Play. Both D+ launches lack a separate release timestamp. On `fresh-8-A` the [splash](../src/app/boot_splash.gd#L403) reported only BootWarm complete at lift and wrote no marker. The [effects warmup](../src/presentation/world_view/vfx/pack_fx_session_warm.gd#L110) can hand remaining work to the floor at timeout. Play to hall was 1.323 s. Keep the trial as a fresh outcome. It cannot seed a return control. The finished shader caches had five different content fingerprints despite equal counts and sizes.

`fresh-8-B` had a **229.841 ms** incoming update at frames 6375–6376 (176,290,456–176,520,297 µs). The adjacent post-draw interval was 241.262 ms. In `fresh-7-D`, 59.706 of 66.026 s from selection to movement had full sampled cover, leaving 6.320 s including the arrival. Phase 2 alone accounted for 59.674 s. `usage.csv` line 108 recorded 10,046,013,440 bytes of resident memory. `fresh-7-Bplus` missed draw callback 2810 during a covered Belfry load and reported **one leaked ObjectDB instance** after TRACE DONE. Its timing samples remain in the comparison. Exit code 0 does not pass its shutdown check.

**Matched returns.** All 12 launches in `return-7-*` and `return-8-*` read the same 107-byte marker and a byte-matched 740-file cache (`initial.json` group fingerprint starts with `3c6f2c0c`). All were warm. At Play, none had a prepared hall or had started staging it. Common work was pending in all 12. Ten were waiting for surface work to begin. The two D+ launches had begun [reading surfaces](../src/app/mac_floor_warm.gd#L64). Median D+ time to title fell from 18.721 s fresh to 11.522 s on return, but Play to hall went from 0.567 to 1.902 s and selection to movement from 9.863 to 12.606 s. The net launch-to-movement difference was 3.113 s.

On `return-8-C`, Play to hall took 102.344 s. The 60,742.777 ms gap between frames 1703 and 1704 was bracketed by cover samples of 0.213 and 0.058. On `return-7-C`, frames 3594–3595 were 42,548.415 ms apart with the picker open and no sampled cover. The same run had 69 active gaps over 33.333 ms. Of the 76.621 ms at 10305–10306, 74.897 ms followed the draw callback. The other C run had none above the threshold. D had 28 and 1. Keep both orders. The trace alone cannot assign these differences to the archive.

**Exposure after reveal.** B and D deferred a long update into the first movement window. In `return-8-B`, 219.622 of 222.356 ms elapsed before the draw callback at the transition between frames 4872 and 4873. D took 209.895 and 208.892 ms on the two returns. D+ avoided that spike in these samples. Its worst active update across both returns was 21.915 ms. Callback gaps at frame 10635 in `return-7-C` and frames 4–9 in `return-7-D` limit alignment. No displayed frame rate follows from these timings.

**Comparability.** Within the 24 primary launch windows the power monitor supplied 4,519 readings, all on AC with thermal states 0 or 1. The session monitor supplied 2,273 readings without a lock indication. Maximum gaps were 1.434 and 2.146 s respectively. Across 43,853 process samples, the system pressure value stayed at 1 and swap usage stayed at zero. Eligibility checks also looked 1.6 s beyond each endpoint for power and 3.2 s for session changes. The same 44.1 kHz game audio, 1280 × 720 window, TAA, 2× filtering, VSync off, AO off and glow off applied in both orders. The main matrix ran A B C D, then D C B A. The compiled-stage pair ran B+ D+ then D+ B+ separately. Raw launches, settings, per-process counters, flags, logs and frames are under [M01](../build/macos/verification/M01/) with `mains.csv` and `session.csv`. The two orders below correspond to directory numbers 7 and 8.

**Game timings in seconds**

Medians of two launches per cell except where both readings appear. The first pair of numbers for each floor is reveal / first displaced tick. The two launch-to-control readings follow the run order. Binary and source numbers count requests across the whole route, separate from archive hits.

| Cache | Mode | Title | Pick to Wispwood | Launch to control, 7 / 8 | Belfry | Hanging Market | Binary · source, 7 / 8 |
|---|---|---:|---:|---:|---:|---:|---:|
| Fresh | A | 191.239 | 97.917 / 101.935 | 295.209 / 300.819 | 5.096 / 5.904 | 4.718 / 5.518 | No counters |
| Fresh | B | 95.086 | 69.627 / 73.839 | 170.529 / 176.605 | 5.476 / 6.276 | 5.144 / 5.944 | 0 / 0 · 1707 / 1701 |
| Fresh | C | 193.100 | 88.690 / 92.694 | 288.841 / 291.614 | 4.789 / 5.588 | 4.696 / 5.496 | No counters |
| Fresh | D | 89.637 | 62.588 / 66.791 | 161.057 / 161.003 | 5.160 / 5.959 | 5.084 / 5.885 | 0 / 0 · 1702 / 1704 |
| Fresh | B+ | 24.535 | 13.802 / 17.820 | 47.010 / 46.638 | 4.352 / 5.152 | 4.302 / 5.111 | 1699 / 1701 · 2 / 2 |
| Fresh | D+ | 18.721 | 5.860 / 9.863 | 32.980 / 33.056 | 4.054 / 4.854 | 4.221 / 5.022 | 1700 / 1697 · 2 / 6 |
| Return | A | 48.036 | 193.946 / 197.965 | 292.637 / 303.807 | 5.150 / 5.959 | 4.675 / 5.486 | No counters |
| Return | B | 14.899 | 89.076 / 93.278 | 153.005 / 154.626 | 7.585 / 8.385 | 5.117 / 5.918 | 0 / 0 · 1698 / 1702 |
| Return | C | 52.076 | 111.910 / 115.918 | 283.751 / 287.892 | 9.038 / 9.842 | 6.870 / 7.671 | No counters |
| Return | D | 18.687 | 79.333 / 83.525 | 141.931 / 143.626 | 5.460 / 6.260 | 5.056 / 5.870 | 0 / 0 · 1699 / 1698 |
| Return | B+ | 7.444 | 21.338 / 25.351 | 44.091 / 43.986 | 4.251 / 5.061 | 4.310 / 5.111 | 1702 / 1702 · 2 / 2 |
| Return | D+ | 11.522 | 8.604 / 12.606 | 29.944 / 29.865 | 4.146 / 4.945 | 4.243 / 5.043 | 1695 / 1694 · 2 / 2 |

**Paired change in launch-to-control time**

Seconds and percent relative to the starting mode in each order. The screen requires both reductions to exceed the larger of the two within-mode ranges. Two samples measure repeatability here. They cannot establish a population effect. See the [interactive pairs](../docs/optimization/index.html#M01) for individual intervals, fully covered time, and changes relative to the previous and original controls.

| Change | Fresh, 7 / 8 | Range | Return, 7 / 8 | Range |
|---|---:|---:|---:|---:|
| A → C | -6.368 (-2.16%) / -9.205 (-3.06%) | 5.610 | -8.886 (-3.04%) / -15.916 (-5.24%) | 11.170 |
| B → D | -9.472 (-5.55%) / -15.602 (-8.83%) | 6.076 | -11.075 (-7.24%) / -11.000 (-7.11%) | 1.695 |
| A → B | -124.680 (-42.23%) / -124.214 (-41.29%) | 6.076 | -139.632 (-47.72%) / -149.182 (-49.10%) | 11.170 |
| C → D | -127.784 (-44.24%) / -130.611 (-44.79%) | 2.773 | -141.820 (-49.98%) / -144.266 (-50.11%) | 4.141 |
| B → B+ | -123.519 (-72.43%) / -129.967 (-73.59%) | 6.076 | -108.914 (-71.18%) / -110.640 (-71.55%) | 1.620 |
| D → D+ | -128.077 (-79.52%) / -127.947 (-79.47%) | 0.076 | -111.986 (-78.90%) / -113.761 (-79.21%) | 1.695 |

**Pacing and memory**

Median application update rates and tails over three 180-tick windows per run. Worst is the slower of the two maxima. Active counts above 33.333 ms are shown for each run. The separate load count in the tracker uses a strict 33 ms limit. The raw recount includes five values between the two thresholds, in fresh-8-C, return-7-A and return-7-C. RSS, process footprint and physical reads are in MiB. CPU is process time in seconds. A zero read count can reflect the shared file cache.

| Cache | Mode | Updates/s · 1% low | p95 / p99 / worst ms | >33.333 ms | Peak RSS / footprint | CPU | Reads |
|---|---|---:|---:|---:|---:|---:|---:|
| Fresh | A | 60.0 · 45.8 | 17.520 / 18.671 / 37.528 | 1 / 1 | 4348 / 5549 | 62.66 | 1.00 |
| Fresh | B | 58.7 · 18.7 | 17.452 / 18.117 / 229.841 | 1 / 1 | 3544 / 5370 | 47.43 | 0.71 |
| Fresh | C | 60.0 · 52.7 | 17.573 / 18.321 / 21.158 | 0 / 0 | 9812 / 9798 | 70.01 | 0.44 |
| Fresh | D | 58.8 · 19.2 | 17.537 / 18.391 / 220.767 | 1 / 1 | 9585 / 9554 | 51.17 | 0.37 |
| Fresh | B+ | 60.0 · 46.6 | 17.322 / 18.489 / 36.361 | 1 / 1 | 3304 / 5251 | 39.64 | 0.10 |
| Fresh | D+ | 60.0 · 55.4 | 17.044 / 17.443 / 21.714 | 0 / 0 | 10005 / 10032 | 42.95 | 0.04 |
| Return | A | 60.0 · 45.0 | 17.482 / 19.001 / 36.262 | 1 / 1 | 4386 / 5465 | 72.98 | 0.66 |
| Return | B | 58.8 · 19.2 | 17.303 / 18.248 / 222.356 | 1 / 1 | 3455 / 5352 | 44.24 | 0.48 |
| Return | C | 56.1 · 33.5 | 35.208 / 42.803 / 76.621 | 69 / 0 | 9938 / 9950 | 69.54 | 0.54 |
| Return | D | 57.5 · 16.2 | 25.632 / 34.365 / 209.895 | 28 / 1 | 9914 / 9940 | 47.45 | 0.20 |
| Return | B+ | 60.0 · 45.6 | 17.783 / 19.554 / 32.515 | 0 / 0 | 3221 / 5253 | 37.03 | 0.40 |
| Return | D+ | 60.0 · 53.3 | 17.501 / 18.373 / 21.915 | 0 / 0 | 10329 / 10416 | 40.37 | 0.03 |

**What changed between configurations.** Without the archive, adding compiled stages to B shortened fresh launch to movement by 123.519 and 129.967 s. With lazy source stages, adding the source archive reduced the same wait by 9.472 and 15.602 s. A → C on return failed the repeatability screen. Its first difference of 8.886 s was smaller than the 11.170 s spread within A. Compared with D, the full prepared pair reduces the two fresh observations by 128.077 and 127.947 s. Relative to B, the cumulative differences are −137.549 and −143.549 s fresh, −123.061 and −124.760 s on return. D+ includes a different archive and the compiled stages. The game already supports this configuration. No implementation or release performance changed.

**Trade-off.** On this machine, B+ reached the first displaced tick in 46.824 s fresh and 44.038 s on return. D+ reached it in 33.018 and 29.905 s. With the same stage set, the prepared archive was associated with roughly 14 s less waiting in all four pairings and 6.54–6.94 GiB more peak RSS over the whole route. The corresponding peak process footprint difference was 4.66–5.05 GiB. B+ exceeded 33.333 ms on the first movement update in both fresh launches (36.361 and 34.627 ms). The four D+ launches had no active gap over that threshold. These data do not justify switching defaults. Investigate the archive's peak and retention alongside first-use costs. Memory reported by the rendering server shares physical memory with the process on this Mac.

**Where the time went.** D+ reached title 4.054 and 4.102 s later than B+ on return. Yet it reached movement 14.147 and 14.121 s earlier. Across both cache conditions, selection-to-movement fell by 7.927–12.752 s. Almost all that difference was under full sampled cover. The remainder, including arrival, was 6.105–6.136 s across all eight trials. Faster preparation reduced the total observed wait, with physical display response still open.

**When memory rose.** Only the 12 launches with an archive crossed 8 GiB RSS. The last sample before the archive message was within 89 ms of receipt and already at 9,212–9,683 MiB. In `fresh-7-Dplus/usage.csv`, line 52 reported 9,653 MiB at 5.047 s. Lines 61–62 went from 10,003 MiB at 5.948 s to 3,630 MiB at 6.047 s. The drop preceded the title by more than ten seconds. On the four D+ launches, consecutive readings of at least 8 GiB spanned 2.049–2.643 s before title. The B+ peaks came during Hanging Market. These are whole-process readings. They cannot assign all bytes to Metal, determine file mapping residency or show individual allocations. RSS and footprint peaks are sampled near 10 Hz with occasional larger gaps, up to 844 ms.

The gap in settled RSS persisted into play. In the 1.9–2.9 s window after displacement on each floor, fresh B+ and D+ had medians of **3,149 / 6,301 MiB** in Wispwood and **3,304 / 6,445 MiB** in Hanging Market. On return they were **3,081 / 6,235** and **3,221 / 6,359 MiB**. The first-room differences are about 3.1 GiB in both cases. The tracker’s individual launch table separates these readings from the startup peak.

**Saved state.** The [save reader](../src/application/run_save_store.gd#L75) accepted all 24 private saves. Decoded payloads in `save-review/decodes.log` matched apart from one field. In `return-8-Bplus`, `run.ticks_done` was 729 instead of 728. Its second forced boss kill was at tick 312 instead of 311, consistent with the [cumulative counter](../src/sim/run/run_state.gd#L318). Keep that route in the timing series and leave full save parity open. The staged kill occurs outside the controlled input windows.

**Open files and resource failures.** The private [Mac launcher](../scripts/Play%20Zero%20Depth.command#L13) control inherited a shell limit of 1,048,575. `launch-normal` completed all three floors, logging 1,699 binary and two source loads. It peaked at 1,652 descriptors (`usage.csv` line 519). With the same launcher and only the disposable process's soft limit reduced to 256, `launch-256` reached descriptor 255. Three stage rejections began at 12.389 s. Ten errors included a particle shader and texture load failure. The exact stages were open as descriptors 256, 257 and 265 in the control (`files.log` lines 692, 693 and 701). At the same limit without an archive, `noarchive-256` rejected a stage at 9.316 s. A snapshot 61 ms later found 246 stage files open. Both restricted tests stopped deliberately at the first failure. No missing texture was established in the latter run. B+ and D+ both peaked at 1,652 descriptors fresh and 1,649 on return. The 16 launches without precompiled stages peaked at 13–17. In `launch-normal/usage.csv` lines 564–565, the count fell from 1,652 to nine on shutdown.

The initial Instruments launch `trace-Dplus` also reached 256 open descriptors. It logged 244 rejections and 472 error lines, never reached title and was stopped. Of its 239 distinct rejected stages, 237 were observed open in `launch-normal`. Keep that trace out of the timings. Inspect [the lifetime of file-backed libraries](../docs/macos/godot-metal-cache.patch#L69) and check what a Finder launch actually inherits. Neither a permanent descriptor leak nor the precise OS error was demonstrated. No system or launcher limits changed.

**Shutdown fails at title.** Three Down presses and Return after boot in `title-quit/actions.log` selected Quit. At exit code 0 the prepared D+ launch logged 61 errors, 23 warnings, five unfreed shaders and 70 leaked objects (`game.log` lines 7274–7522). Immediate mode A without an archive or stage bundle reproduced the same object counts via Cmd-Q in `verbose-A`. In a separate ordinary D+ playback the keyboard sequence wrote the gun entry save. Closing later produced no errors and the open descriptor count dropped from 1,632 to nine. This one nonverbose pass cannot establish clean shutdown across gameplay.

A headless lifecycle check in `detached/detached.log` released [UtilityView](../src/presentation/world_view/utility_view.gd#L24) and [ModifierOverlays](../src/presentation/world_view/modifier_overlays.gd#L25) before their children could be attached in `_ready`. Across seven detached roots, 46 MeshInstance3D, three Node3D and two OmniLight3D instances survived. The diagnostic then freed those roots and counted zero survivors. This matches the 51 leaked nodes in each title log. Check ownership on the [prebuild path](../src/app/mac_floor_warm.gd#L61) separately, including the other 19 reported resources. No production fix was tested.

**What Instruments saw on D+.** The healthy attachment `trace-prepared` followed process 76594 under the ordinary file limit. Its first Time Profiler sample, 0.322 s into the recording, was already inside archive loading. A total of 3,226 main-thread samples spanned 3.232 s there. An independent system sample in `qa-Dplus/stacks0.txt` lines 52–55 shows 4,042 samples in the initializer, 4,012 of them under `loadFromURL`. Neither supplies both API timestamps. For the primary launches the strategy-to-archive log interval was 4.728–4.877 s for C/D and 4.898–5.024 s for D+. That bracket includes path checks, descriptor creation and output delivery. The exact Metal archive duration stays blank.

The trace labels 3,416 surface intervals with the game. Of these, 2,771 were direct and game-only, 418 were composited with only the game label and 227 carried other owners too. Across the three control-to-180 windows, 530 adjacent direct game-only starts within a window gave nearest-rank p50 / p95 / p99 / worst intervals of **16.667 / 35.737 / 38.083 / 99.999 ms**. There were 41 intervals below 2 ms on the reported 120 Hz display. The 3,440 presentation requests gave no explicit target timestamps.

**From request to surface.** Matching process, command buffer, Metal frame number and surface ID linked 3,415 requests to labelled intervals. There were 2,770 direct game-only matches. Their request-to-start nearest-rank p50 / p95 / p99 / worst were 16.417 / 23.954 / 26.228 / 28.633 ms. In each room one request fell between arrival release and movement. All three of those surfaces started after movement. Looking only at requests made **after** displacement, the estimated starts of the first linked direct surfaces were 26.897, 26.519 and 29.158 ms after that tick. One earlier request in the third room lacked a match. The 63 clock offsets spanned 0.387 ms. The alignment used their median of −1.750867 s. See [the joined events](../build/macos/verification/M01/trace-prepared/swap-links.json), including request → surface XML rows 1937 → 2228, 2598 → 2885 and 3264 → 3548. This join carries no pixels. It cannot certify displayed FPS, missed deadlines or the first visible response.

The Belfry surface with XML row ID 3059 in `game-surface-times.csv` (frame 2782) lasted **116.649 ms** across the boss entrance. Both adjacent window summaries omit this interval. In Hanging Market a 99.999 ms surface interval with XML row ID 3648 was near an 89.525 ms application gap leading into update 3364. Of that update, 87.824 ms preceded post-draw. Neither long surface interval coincided with recorded compiler activity. The first Wispwood movement update was 18.839 ms and overlapped nine compiler records for 9.314 ms of combined wall time. Temporal overlap alone cannot establish blocking. See `trace-stats.json`, `stack-summary.json`, `surface-summary.json` and the per-process raw tables in the local trace folder.

### M01 · A saved return to Hanging Market

**Saved-room playback.** Each launch started in its own returning profile with the 16,162-byte Hanging Market entry save from the private pilot, seed 12151695 and the gun. Each save group began with fingerprint `109707db44aa`. Down twice and Up twice traversed Continue, Play, Options, Play and Continue. The first order was D+ B+ D B C A. The second reversed it. Boss placement and kills were scripted, with the player invulnerable during the boss segment. Recording, the game CSV, archive probing, viewport capture and profiling were off. The tracker keeps this separate from gun selection. See `M01-late-*`, `late-*` and `late2-*`.

Medians of two trials in seconds, from Continue or portal placement to reveal / first displaced tick. The last column gives per-launch stage requests on the full route. The third gate triggered the Ascension cue.

| Mode | Continue to Market | Ruins | Starfall | Hollow Arena | Binary · source |
|---|---:|---:|---:|---:|---:|
| A | 240.012 / 240.832 | 10.207 / 11.007 | 8.899 / 9.699 | 22.034 / 22.834 | No counters |
| B | 125.475 / 126.482 | 17.800 / 18.600 | 8.107 / 8.907 | 14.927 / 15.736 | 0 / 0 · 1783 / 1784 |
| C | 226.881 / 227.688 | 9.569 / 10.369 | 8.456 / 9.256 | 20.274 / 21.074 | No counters |
| D | 109.356 / 110.346 | 14.342 / 15.144 | 7.373 / 8.183 | 12.869 / 13.669 | 0 / 0 · 1782 / 1786 |
| B+ | 28.507 / 29.326 | 5.291 / 6.092 | 4.525 / 5.326 | 6.594 / 7.394 | 1782 / 1779 · 2 / 2 |
| D+ | 10.343 / 11.148 | 4.666 / 5.475 | 4.543 / 5.344 | 4.757 / 5.557 | 1783 / 1786 · 2 / 2 |

Worst active update in ms for each order, including the update leading into the first displacement. Columns cover the four separate 180-tick windows. The final two columns give the median pooled update rate and 1% low, then the median process peak in MiB.

| Mode | Market | Ruins | Starfall | Hollow Arena | Updates/s · low | Peak RSS |
|---|---:|---:|---:|---:|---:|---:|
| A | 37.394 / 35.870 | 18.739 / 18.513 | 18.426 / 18.782 | 18.830 / 17.978 | 60.0 · 47.9 | 5161 |
| B | 232.638 / 216.379 | 18.468 / 17.667 | 18.791 / 18.746 | 18.418 / 20.142 | 59.0 · 22.4 | 4099 |
| C | 22.468 / 21.283 | 18.487 / 18.129 | 21.789 / 19.627 | 17.657 / 18.416 | 60.0 · 52.0 | 9939 |
| D | 202.142 / 213.084 | 18.203 / 18.856 | 18.756 / 21.749 | 18.265 / 18.516 | 59.1 · 23.4 | 9912 |
| B+ | 34.985 / 34.324 | 17.617 / 18.579 | 19.574 / 18.486 | 17.871 / 19.091 | 60.0 · 48.0 | 3896 |
| D+ | 17.448 / 23.628 | 18.064 / 22.494 | 19.206 / 18.800 | 17.891 / 18.242 | 60.0 · 51.2 | 10328 |

**Exposure and input.** Both lazy source cases had a first movement update over 200 ms in both orders. D reached movement 17.517 and 14.753 s sooner than B from Continue, yet still paused for 202.142 and 213.084 ms at that boundary. In `late2-D`, movement at update 5659 followed reveal by 0.996 s, versus 0.801 s at the next gate. The matching compiled archive in D+ shortened Continue to movement by 18.092 and 18.264 s relative to B+. Its two first movement updates took 17.448 and 23.628 ms. No active update after the three later gates exceeded 22.494 ms. Across all rooms, the fire event reached the next simulated input tick in 16.021–18.260 ms. The timer stops before hardware display or speaker output.

**What matched.** Each entry released the arrival lock at tick 48, moved at 49 and registered fire at 77. All 12 launches matched on 908 recorded tick rows, four tick-228 checkpoints, 46 cue identifiers in order, and three scripted boss kills at tick 311. The final save group was identical (11,390 bytes, fingerprint starts with `3c07d6c45047`). Each observation window had just the player, with zero incoming or outgoing damage. Use the separate combat checks for crowded play. All 12 exited cleanly. Within those windows from launch to exit, 2,453 power samples showed AC and thermal states 0–1, and 1,224 session readings showed no lock indication. Peak descriptor count rose to **1,693** in each B+ and D+ run. Pressure stayed at 1 and swap stayed at zero across 23,828 process samples.

**Where a three-second sample misses the stall.** Immediately after the Market approach to the Silk Leviathan, B had an uncovered 445.471 / 440.626 ms update. D had 423.924 / 422.268 ms. The two D gaps span frames 5829–5830 and 5837–5838 in `late-D` and `late2-D`. Of these, 421.702 / 420.059 ms elapsed before the post-draw callback. The first warning cue was logged 1.390–1.414 s after the scripted entry across B and D, versus 1.032–1.033 s with the compiled stages. Neither spike appears in the movement windows. The D+ peaks were 20.936 and 21.406 ms. These are game clocks. The cue timestamp does not measure when a sound reached the listener.

Two updates can also separate adjacent simulation ticks. The arrival release to movement interval reached 34.840 ms at Hollow Arena in `late2-B`, 35.384 ms at Starfall in `late2-D` and 35.667 ms at Ruins in `late2-Dplus`. Compare those intervals to the individual update peaks in the [tracker](../docs/optimization/index.html#M01). For the primary route, `return-7-C` also had 61.542 and 67.384 ms boss peaks. The reverse order was below 19 ms for both. The tracker measures adjacent updates wholly within each scripted boss segment. It includes the approach and forced ending, outside the 180-tick samples.

**Limits on inference.** Menu dwell took 59 updates (0.983–0.984 s) on the saved route. C had not begun reading surfaces in one order and had 279 meshes left with the current surface index at 2 in the other. The process read counter in D+ ranged from 0.02 to 115.71 MiB. The two orders preserve this variation. The source archive brought lazy Continue forward in both, but C still reached control in Ruins 4.775 s sooner than D at the median. No one mode won every interval.

**Queue handoff.** The [first surface reads](../src/app/mac_floor_warm.gd#L45) to program queue transition spanned 1.935 / 2.384 s in fresh D+ and 2.067 / 1.967 s on return. That observer interval starts after the model worker publishes its mesh list. [Asset work and pose jobs](../src/app/mac_floor_warm.gd#L23) can run in parallel with reads. Either can begin before the first poll. Across all 120 floor visits, [remaining actor pose jobs](../src/presentation/world_view/actor_bakes.gd#L116) took 0.023–0.108 ms per visit. This cannot tell us the CPU cost of [sampling rigs earlier](../src/presentation/world_view/vat_bake.gd#L233).

A larger difference occurred in the [graphics waits](../src/presentation/world_view/shader_warmup.gd#L157). Median Wispwood `warm_surfaces` / `warm_specializations` times in ms were 9,478 / 11,825 in fresh D, 2,059 / 2,699 in B+ and 137 / 625 in D+. D+ still spent 237 ms in actor bakes. The [queue](../src/presentation/world_view/view_build_queue.gd#L206) measures time until the [worker probe](../src/presentation/world_view/pipeline_pace.gd#L41) finishes or exhausts retries. Those waits include polling and other activity. Treat the values as components of the load, separate from CPU sampling or GPU execution time.

**Focused regressions.** In a private headless profile, 26 splash, effects and settings cases passed with 909 assertions, and 15 audio cases passed with 880. The first log scan stopped at the single warning produced by the [deliberately malformed profile](../tests/unit/application/test_settings_profile.gd#L78). The original output confirms the test quarantined that fixture and completed. See `checks1/boot.log` and `checks2/audio.log`.

### M01 · Quality and input

These untimed checks used the same six modes on warm private copies, with simulated inputs, verbose logging, viewport reads and a game-only audio meter. Each took immediate Play, held movement and fired, staged a surge, visited two bosses, resumed a warning save, used two consecutive gates, died and restarted twice, then returned to the menu. See [the D control](../build/macos/verification/M01/qa-D/), `qa-A`, `qa-B`, `qa-C`, `qa-Bplus` and `qa2-Dplus`. The earlier `qa-Dplus` pilot checked the wall **before** the surge. Exclude all of these from the timing comparisons.

**Simulation and saves.** Checkpoints after the first 180 active ticks on each visit agreed across modes. Compare by tick number. Of the 1,711 input rows across the five visits in D, B missed first-room tick 2. D+ also captured Belfry tick 1. All 1,710 shared rows agreed. All 659 combat rows (421–1079) matched for movement, aim, shots, actor order, HP, deaths, damage and seven RNG streams. The observer advanced the schedule at tick 420, with invulnerability. The surge began at 480. It saw 54 distinct critters with 49 concurrently assigned to draws at peak. Damage dealt reached 5, 10, 15 and 20 at ticks 936, 945, 954 and 972. No incoming damage was taken in that segment. Each forced death separately changed HP from 130 or 100 to zero. Restarts used seeds 12151696 and 12151697. The final profiles and saves matched. The [game decoder](../src/application/run_save_store.gd#L74) checked the original private entry plus 12 later-room and six restart saves. Within each set there were no differences. See `save-review/extra-latesave.log`.

**Boss warning.** The game started the Graftheart warning voice at tick 1566 before the private save. Each run restored the tick-1570 state, with the original player position, HP, boss index and world hash. Held input moved the player on tick 1571 while the physics sample still read full cover. Cover remained nonzero for 27–28 ticks. The warning lane was visible after the fade, but the old **“A horde is coming!”** banner reappeared over the encounter in all six runs. Compare [warning](../build/macos/verification/M01/qa-D/boss1-warning.png), [clear](../build/macos/verification/M01/qa-D/resume-clear.png) and [threat](../build/macos/verification/M01/qa-D/resume-threat.png). The observer saw no active surge and one prior surge. A [new HUD](../src/presentation/hud/phase_hud.gd#L34) queues the announcement when the [cumulative count](../src/sim/world/surges.gd#L43) increases. The [audio event reader](../src/presentation/audio/audio_events.gd#L171) instead [primes the current attack](../src/presentation/audio/regional_boss_cues.gd#L36). Resume logged floor entry and rune eruption without another telegraph cue.

In this first pass movement release was scheduled by process frame. Restored positions matched through tick 1603. At 1630 the Y coordinate ranged from 35.03349 to 35.17491. The forced boss kills also varied from ticks 1706–1708 and 512–513. These observations cannot establish matched movement throughout the resume.

**Audio.** Each pass registered the same 78 cue names in order. The [log](../src/presentation/audio/audio_director.gd#L369) precedes playback. The observer matched 77 to [playing voices](../src/presentation/audio/audio_voice_pool.gd#L94), including both boss warning pairs. The first menu move predates reliable player sampling. Individual [takes can vary](../src/presentation/audio/audio_stream_bank.gd#L77). Across 60,711,936 stereo frames at 44.1 kHz, the CoreAudio game mix meter recorded zero discarded frames, zero channels at full scale and at most one consecutive frame below the near-zero threshold. The meter observes the application mix. It cannot certify output at the speakers, underruns downstream or the clarity of each warning.

**Walls and death.** In all six passes the two consecutive portals led to solid visible geometry in [Belfry](../build/macos/verification/M01/qa-D/gate2-wall.png) and [Hanging Market](../build/macos/verification/M01/qa-D/gate3-wall.png). Both death panels appeared. The injected restart signal returned to [Wispwood](../build/macos/verification/M01/qa-D/restart1-wall.png) and a [new layout](../build/macos/verification/M01/qa-D/restart2-wall.png). Each of the 24 checks showed a wall and minimap, with 15 consecutive stopped samples. Travel agreed with the predicted contact distance within 0.000003 m. Maximum overlap was 0.00000152 m. Button navigation on the death panel remains a separate physical check.

**Contact under crowd pressure.** The [earlier clear approach](../build/macos/verification/M01/qa-Dplus/first-wall.png) to Wispwood wall 4 stopped at x = −15.71. The [post-surge approach](../build/macos/verification/M01/qa2-Dplus/first-wall.png) failed the same rest criterion in all six modes. In the separate `contact-Dplus` diagnostic, 123 of 416 consecutive held-movement ticks showed over 0.0001 m overlap. Every one also had another live actor within 0.001 m of body contact or overlapping. The longest streak was 17 ticks. At tick 1365 the peak was **0.062526 m**. The centre stayed outside the wall. At release, lateral displacement was 1.407 m and normal overlap 0.008972 m. The screenshot follows release and cannot establish the peak.

The [two passes](../src/sim/core/sim_tick.gd#L17) end with [pair separation](../native/src/zd_collide.cpp#L23), which can leave residual overlap after wall correction. The [existing crowd fixture](../tests/unit/app/test_native_move.gd#L46) explicitly checks this behavior against its own reference. It reached 0.1018 m in its distinct scene. The 11 native movement cases including the recorded compiler probe passed with 2,203 assertions in `checks3/native.log`. That fixture supplies no acceptance threshold for this approach. The evidence supports a shared contact behavior. It cannot identify a particular pair as the cause.

**Visual scope and shutdown.** Each pass produced 59 game viewport reads. Review included the arrival, first movements, shots, surge, warning effects, walls, death panels and menu. Against D, 218 pairs matched the capture tag, world tick, player position and cover amount. The largest mean absolute RGB difference was 8.19 on the 0–255 scale for B+ at `first-active29.png`. Lighting and effect phases varied. The green fountain effect overlapped the [first warning image](../build/macos/verification/M01/qa-D/boss2-warning.png), with the orange circle clear in the [later image](../build/macos/verification/M01/qa-D/boss2-telegraph.png). These spot checks cannot qualify every frame or the legibility of a warning in motion. Each run exited zero with no logged ObjectDB leak, but each verbose log reported nine texture format notices (expected four 16-bit float channels, actual two) and 83 unclaimed string names. Keep these diagnostics distinct from the 70 leaked objects on a title exit.

**Repeat with fixed input ticks.** The six one-room `tick-*` checks released movement after tick 1598, with stick aim fixed at 512. They reproduced all 416 held wall samples (1083–1498), including 132 positive overlaps, 123 above 0.0001 m and the peak at tick 1365. None crossed the wall or stopped for 15 consecutive ticks. The same 659 combat rows and tick-1570 restore matched again. The 120 consecutive ticks after Continue agreed on recorded movement, aim, shots, logged coordinate strings, actor order, HP, deaths, damage and seven RNG states. Five sampled state hashes agreed. Movement lasted 28 ticks, then 92 neutral ticks. Clear cover came at tick 1599 in A and 1598 elsewhere. All 18 resume HUD samples still showed the horde announcement with the surge inactive. See [the D replay](../build/macos/verification/M01/tick-D/route.json) and `observer/stickqa.gd.txt`.

Each replay logged 38 cue events. The observer at title matched 37 playing voices. Only D+ caught the remaining `ui_move.wav` playing during four earlier polls. The other five are inconclusive. The two compiled bundles recorded 15 source loads each on this route and 17 each on the longer combat and restart checks. These are separate workloads from the timed routes. All six replays exited zero. [A reported a leaked object](../build/macos/verification/M01/tick-A/game.log#L54) after `TRACE DONE`. The shutdown check failed and the game state comparison above is independent of it.

### M01 · Later rooms on screen

Six separate warm launches used the same private save. See `qa-late-{A,B,C,D,Bplus,Dplus}` under [M01](../build/macos/verification/M01/). Down, Down, Up, Up moved focus from Continue to Play, Options, Play and Continue in every mode. Each floor released movement at tick 48, moved at 49 and registered fire at 77. All 908 observed tick rows and four tick-228 checkpoints per launch matched the timing control `late-D`. The visits had no live combat during the initial movement windows. The observer subsequently staged each boss entrance, held the player invulnerable and forced the kill.

**Walls and visuals.** Each of the 24 approaches had a visible mesh, a visible minimap and 15 stationary ticks. The maximum measured overlap was 0.00000152 m. Inspect the D captures in [Hanging Market](../build/macos/verification/M01/qa-late-D/continue-wall.png), [Ruins](../build/macos/verification/M01/qa-late-D/gate4-wall.png), [Starfall](../build/macos/verification/M01/qa-late-D/gate5-wall.png) and [Hollow Arena](../build/macos/verification/M01/qa-late-D/gate6-wall.png). The [arena](../src/presentation/world_view/final_arena_stage.gd#L217) supplied 32 mesh nodes for 32 colliders. Each run tested wall 30 after matching its name and center. The [stair view](../build/macos/verification/M01/qa-late-D/arena-stair.png) shows the same corner four ticks later. No stair traversal was tested.

All 252 captures were 1280 × 720. Of the 210 comparisons to D, 171 aligned on the capture tag, tick, player coordinates and cover amount. The largest mean absolute RGB difference was 15.60 out of 255 at [B+ in the arena](../build/macos/verification/M01/qa-late-Bplus/gate6-active29.png). The moving star field differed while the platform and parapet remained in place. A [reveal](../build/macos/verification/M01/qa-late-D/gate4-reveal.png) can precede the [hero stepping out](../src/presentation/world_view/portal_transit_view.gd#L440). The first active capture landed on ticks 49–52. Readback and image saving took 106–255 ms per capture, which excludes these trials from frame pacing.

**Sound and save review.** Each run logged 48 cue names in the same order and matched 47 to playing voices, including the three boss warnings. The first menu move remained unconfirmed. The game mix meter counted 51,723,264 stereo frames with zero dropped or full-scale frames. All six processes exited zero. Six texture format notices and 83 unclaimed string names appeared in each log.

The [save check](../build/macos/verification/M01/save-review/qa-qadecode.log) found all six one-room replay saves identical. The four-room QA saves differed only at `run.ticks_done`. B forced the Starfall boss kill at tick 528 instead of 527 and C the Ruins kill at 530 instead of 529. Both had 2,341 cumulative ticks against 2,340 in the other four. In the [Starfall frame in B](../build/macos/verification/M01/qa-late-B/boss5-telegraph.png) the timer reads 00:08 and the banner reads “The Hunt.” [D](../build/macos/verification/M01/qa-late-D/boss5-telegraph.png) shows 00:07 and “They Stir.” Both show the red targeting ring. These two frames are a tick apart, so the text difference does not establish a mode-specific defect. The 12 timed saves remain identical. Neither staged sequence establishes input or save equivalence for a real fight.

### M01 · Which work reached play

The following are **diagnostics only**. The private process emitted [Metal interval markers](../docs/macos/godot-metal-cache.patch#L5). Pair synchronous events by PID, thread, name and ID. Immediate shader creation uses a separate asynchronous check below. Align with the median wall-clock offset of the game markers. Intersect the actual event endpoints with each frame, then take the union of the intersections. Avoid adding overlapping workers or counting an enclosing pipeline twice. The lazy `shader_compile` marker includes [binary lookup](../docs/macos/godot-metal-cache.patch#L11) as well as a possible source compile. The Instruments compiler table separately covers library and shader work.

The first recorder, `trace-D`, stalled in [authorization](../build/macos/verification/M01/trace-D/recorder-wait.txt) despite running without prompts. The game reached `TRACE DONE`. The recorder was stopped without granting access. Its project log, input trace and 7,743 captured Metal markers survived. Do not use the incomplete Instruments package. On the way into movement, frames 5618–5619 spanned 217.808 ms. Four shader intervals overlapped 206.818 ms, including Canvas vertex and fragment intervals at [marker lines 7408 and 7410](../build/macos/verification/M01/trace-D/metal-markers.ndjson). No such marker intersected the first fire-to-tick interval.

**Matched room, separate profilers.** The working path attached Instruments to an already launched private process. [Source D](../build/macos/verification/M01/trace-late-D/metal-review.json) and [prepared D+](../build/macos/verification/M01/trace-late/metal-review.json) used the same saved route as the timing controls. The largest deviation from each median alignment was 0.919 / 0.195 ms. All 1,786 / 1,789 stage intervals paired. The independent shutdown counters showed zero binary and 1,786 source loads versus 1,787 binary and two source loads.

| Market interval | D game time | D stage count · union | D+ game time | D+ stage count · union |
|---|---:|---:|---:|---:|
| Into first movement | 216.101 ms | 4 · 216.101 ms | 15.905 ms | 4 · 0.395 ms |
| Displacement to tick 228 | 2,952.212 ms | 20 · 2,952.212 ms | 3,006.103 ms | 2 · 443.401 ms |
| Boss approach to forced kill | 1,757.217 ms | 17 · 1,757.217 ms | 1,396.978 ms | 16 · 2.362 ms |
| Worst update within that approach | 423.556 ms | 9 · 423.556 ms | 19.846 ms | 0 · 0 ms |

The D movement update (5670–5671) ended with displacement at tick 49. Release to movement was 215.338 ms. XML surface row 6744 spanned 241.665 ms across it. The next direct start was about 21.223 ms after movement. Its command buffer had no matching Metal row. The first fully linked start was 22.831 ms after movement. At the boss, frames 5847–5848 were uncovered. The post-draw callback came 421.303 ms into the gap. Direct surface row 6921 lasted 424.997 ms and overlapped 414.256 ms of the gap. Seventeen Instruments compiler records and nine game stage intervals overlapped that update. See [the boundary review](../build/macos/verification/M01/trace-late-D/layer-review.json) and [the paired events](../build/macos/verification/M01/trace-late-D/metal-intervals.csv). These overlaps cannot determine the exact reason for the main thread wait.

D+ also exposed an **87.927 ms** update at frames 1611–1612. An approximately 100 ms surface (row 1836) overlapped it, with no compiler activity or stage lookup recorded then. The [two likely source fallbacks](../build/macos/verification/M01/trace-late/stage-review.json) were earlier. The vertex and fragment stage identifiers `67C1201A` and `DE930A3F` had no corresponding short prefix among the 1,928 distinct file prefixes. The two spans took 177.438 and 265.963 ms during frames 1474–1501. No overlapping game update exceeded 16.810 ms. Both coincided with similar-length library creation records. On D those identifiers occurred under full cover on the way to Ruins. Short names and counts corroborate the likely pairing. They do not prove which files the driver tried to open. Addressing only those two misses would leave the later stall unexplained.

**Actor preparation.** Neither `.godot/zero_depth/poses` nor `build/pose-tables` was present. [ViewWarmup](../src/presentation/world_view/view_warmup.gd#L165) starts an asset worker. [MacFloorWarm](../src/app/mac_floor_warm.gd#L23) publishes meshes before assets and [pose tables](../src/presentation/world_view/vat_bake.gd#L262) finish. Here the [row reader](../src/presentation/world_view/vat_bake.gd#L310) takes its sampling path. Three pool workers can run those jobs alongside owner surface reads and the separate model thread.

Some editor frames have no names. A [short headless control](../build/macos/verification/M01/group-control1/waitfixture.gd.txt) verified the sleeping group but failed the full stack match with an unbound callback. A [typed, bound group](../build/macos/verification/M01/group-control2/waitfixture.gd.txt) matched the game on all seven outer worker return addresses and on the three caller frames immediately before the condition wait. The [later queue probe](../src/presentation/world_view/pipeline_pace.gd#L60) uses a different callback. In the independent `qa-Dplus/stacks1.txt` lines 32790–32806, 771 of 1,015 asset-thread samples were on that wait.

In `trace-prepared`, the asset thread's largest gap in running samples was 924 ms. In that gap three workers supplied [2,540 matching dispatch samples](../build/macos/verification/M01/trace-prepared/prepare-samples.json) over 922 ms. In `trace-late-D` the gap was 940 ms and [2,673 samples](../build/macos/verification/M01/trace-late-D/prepare-samples.json) spanned 938 ms. The observer saw program work 1,126 / 555 ms after the respective last matching worker sample. These intervals are consistent with pose preparation. They do not measure exclusive CPU time or the time a player would save by eliminating it. The residual queue values reported earlier exclude this work.

**First Wispwood movement.** The same four short stage identifiers appeared during the update leading into tick 241 in all four lazy diagnostics. These were the vertex and fragment stages for `SceneForwardClusteredShaderRD:18` (`31C468A3`, `4270CE31`) and `CanvasShaderRD:0` (`89E9F60C`, `C690A966`). The time spent inside at least one such interval fell from over 200 ms to under 1 ms with the compiled stages present. These are separate instrumented launches. The union includes work that can proceed in parallel.

| Trace | Update frames | Update ms | Before post-draw ms | Stage union ms | Direct surface row · full ms |
|---|---:|---:|---:|---:|---:|
| [B](../build/macos/verification/M01/trace-B/metal-review.json) | 6507–6508 | 222.082 | 219.321 | 214.988 | 8156 · 233.332 |
| [D](../build/macos/verification/M01/trace-Dfull/metal-review.json) | 5955–5956 | 208.947 | 206.330 | 201.683 | 7453 · 233.332 |
| [B+](../build/macos/verification/M01/trace-Bplus/metal-review.json) | 2410–2411 | 32.655 | 30.343 | 0.657 | 2456 · 58.333 |
| [D+](../build/macos/verification/M01/trace-preparedFull/metal-review.json) | 1955–1956 | 16.707 | 15.121 | 0.492 | 2176 · 25.000 |

The surface column gives the full length of the direct, game-only interval with the largest overlap. It can start before movement and end later. On D, [marker lines 7417–7431](../build/macos/verification/M01/trace-Dfull/metal-markers.ndjson) include a 286.268 ms fragment interval, of which 201.601 ms overlapped the update. The two likely stage misses occurred **after the first shot** in both B+ and D+. Their longest overlapping updates were 18.480 and 16.828 ms respectively. The earlier movement stall therefore calls for stage coverage at the point of use as well as a total fallback count.

### M01 · Immediate requests and pipeline reuse

The [pinned 4.8 Metal implementation](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/drivers/metal/metal_objects_shared.cpp) starts the immediate request in `MDImmediateLibrary` and ends it in an asynchronous callback. The [local change](../docs/macos/godot-metal-cache.patch#L5) affects the lazy path. Requiring the same ending thread for immediate requests discarded most completions. Preserve that negative control in `metal-review.json`. For `immediate-review.json`, order the events by Mach time and pair each process-scoped shader request by private PID, name and ID. Require one open request per ID and allow reuse only after completion. Keep thread identity for synchronous calls.

| Mode | Complete | End on starting thread | Reused IDs | Peak pending | At least one pending · s | Source stacks · within 2 ms of a start |
|---|---:|---:|---:|---:|---:|---:|
| [A](../build/macos/verification/M01/trace-A/immediate-review.json) | 11,472 | 258 | 114 | 1,943 | 275.457 | 534 · 519 |
| [C](../build/macos/verification/M01/trace-C/immediate-review.json) | 11,415 | 258 | 16 | 1,810 | 271.942 | 542 · 541 |

Each source stack contains both shader creation from the container and the Metal source-library API. The second count checks for a start within ±2 ms on that same worker. Proximity does not uniquely pair the stack with one request. The constructor name itself was unavailable in the symbolized stacks.

For example, C's [Time Profiler row 3412](../build/macos/verification/M01/trace-C/stack-summary.json) fell about 0.103 ms after [signpost line 75](../build/macos/verification/M01/trace-C/metal-markers.ndjson) on worker 6849462. The file order has 720 backward steps in shader timestamps. Ordering by Mach time recovered 11,157 completions on a different thread with zero unmatched shader events. All 16 reused IDs were sequential. The longest single request took 98.973 s to complete. These lifetimes include waiting on other work. They are unsuitable as estimates of exclusive execution time or savings.

In A, 7,633 requests overlapped the pre-title period for a union of 189.366 s. In C, 7,619 requests were outstanding for a union of 185.978 s before title. Another 3,461 in C covered 83.188 s between Wispwood's phase 2 and phase 3 markers. The two later gates had 170 and 165 requests, all inside the respective closed-cover phases. None reached first movement or the two boss sequences. Separate render-pipeline work did overlap. On C, one ObjectDB warning followed `TRACE DONE`. The process exited zero but failed the clean-exit check. The completed trace was exported separately.

**Instruments cross-check.** One attachment per listed configuration and route, outside the 36 timed trials. The initial files, editor code, extension, effective graphics settings, input and shot ticks were checked against the corresponding control. Same-stack counts cover the two immediate traces above. Only lazy loads have binary and source counters at shutdown. The library column reports the number and union in seconds of Instruments library creation intervals from this process. It covers the whole attachment. This is a different population from the game markers.

The movement column gives the game update into Wispwood tick 241 or saved Market tick 49, then the union of compiler events overlapping it. The direct column counts adjacent distinct game-only direct surface starts within each active window. Require continuity within 2 µs and use nearest-rank percentiles. The long surface carrying entry can start **before** the active window and is then excluded. See the incoming update table above. These starts can be less than 2 ms apart and have no corresponding frame image. Do not equate intervals over 33.333 ms with missed display deadlines.

| Diagnostic | Binary / source | Same-stack samples | Create MTLibrary · count / s | Movement / compile ms | Direct intervals | p50 / p95 / p99 / worst ms | >33.333 ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Fresh A](../build/macos/verification/M01/trace-A/) | — | 534 | 13111 / 288.866 | 36.119 / 28.166 | 532 | 16.666 / 36.601 / 39.564 / 99.999 | 34 |
| [Fresh B](../build/macos/verification/M01/trace-B/) | 0 / 1702 | — | 4108 / 171.980 | 222.082 / 215.863 | 528 | 16.667 / 31.725 / 37.959 / 106.724 | 9 |
| [Fresh C](../build/macos/verification/M01/trace-C/) | — | 542 | 11454 / 274.465 | 20.245 / 10.163 | 533 | 16.667 / 35.490 / 39.070 / 98.391 | 36 |
| [Fresh D](../build/macos/verification/M01/trace-Dfull/) | 0 / 1700 | — | 2396 / 150.394 | 208.947 / 202.712 | 532 | 16.666 / 38.947 / 39.564 / 115.041 | 47 |
| [Fresh B+](../build/macos/verification/M01/trace-Bplus/) | 1697 / 2 | — | 2224 / 28.118 | 32.655 / 24.329 | 531 | 16.667 / 37.836 / 39.317 / 99.999 | 49 |
| [Fresh D+](../build/macos/verification/M01/trace-preparedFull/) | 1699 / 2 | — | 688 / 3.708 | 16.707 / 8.062 | 531 | 16.666 / 31.601 / 39.441 / 99.999 | 11 |
| [Saved D](../build/macos/verification/M01/trace-late-D/) | 0 / 1786 | — | 2473 / 150.416 | 216.101 / 216.101 | 708 | 16.667 / 36.725 / 39.070 / 100.016 | 48 |
| [Saved D+](../build/macos/verification/M01/trace-late/) | 1787 / 2 | — | 689 / 3.443 | 15.905 / 6.560 | 703 | 16.667 / 31.725 / 39.317 / 100.016 | 29 |

**Archive probes.** Completed fresh probes on C, D and D+ used the corresponding read-only file and `ZD_METAL_PROBE=1`. The [render](../docs/macos/godot-metal-cache.patch#L154) and [compute](../docs/macos/godot-metal-cache.patch#L193) paths contribute to the same counters. A failed first attempt is counted as a miss, then retried normally. The C row is a new private launch after the first C probe crashed before title. That failure has no counters. Keep these out of the timing series and separate from the [library counters](../docs/macos/godot-metal-cache.patch#L221).

| Mode | Hits | Misses | Total | Hit rate | Binary / source |
|---|---:|---:|---:|---:|---:|
| [C](../build/macos/verification/M01/hit-C-repeat/game.log) | 1,442 | 13 | 1,455 | 99.11% | — |
| [D](../build/macos/verification/M01/hit-D/game.log) | 1,442 | 5 | 1,447 | 99.65% | 0 / 1703 |
| [D+](../build/macos/verification/M01/hit-Dplus/game.log) | 1,431 | 16 | 1,447 | 98.89% | 1699 / 2 |

The source-derived archive hit on **99.65%** of D requests and still required 1,703 source stage loads. D+ had a lower hit rate with two source loads. A high pipeline hit rate alone cannot predict time to control. Across the eight profiler launches and four probe attempts, 2,076 power readings showed AC and thermal states 0–1. All 1,038 session readings lacked a lock indication. System swap in these diagnostics reached 1.25 MiB. The matched timing series is separate.

### M01 · Failure during the C archive probe

The first [C probe](../build/macos/verification/M01/hit-C/game.log#L14) loaded the source-derived archive and restored 672 shaders. The last observer marker was the start of surface reads at 71.350 s. At 90.984 s the engine reported signal 11 and ultimately [exited with status −6](../build/macos/verification/M01/hit-C/outcome.json). It reached neither title nor the shutdown counters. The [private cache](../build/macos/verification/M01/hit-C/final.json) held 740 entries without a warm marker. The input archive was unchanged and there was no save. This failed sample contributes no timing, hit rate or assumed zero. Its profile was never reused.

The macOS report matched both PID 95349 and the unique test bundle. [Selected worker frames](../build/macos/verification/M01/hit-C/worker-frames.json) show an invalid memory access at 0x10 on WorkerThread 3. Workers 0, 2 and 3 matched all seven outer group-dispatch offsets from the control. Worker 1 was waiting below Metal pipeline creation. Godot's [macOS signal handler](https://raw.githubusercontent.com/godotengine/godot/4.8-stable/platform/macos/crash_handler_macos.mm) sends a crash notification before printing the signal and aborting. The [scene tree](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/main/scene_tree.cpp) propagates that notification on the root. This can explain the preceding thread warning. No Quit action had occurred.

Both GDScript backtraces end at [CritterModel.on_model](../src/presentation/world_view/critter_model.gd#L139). The [Mac preparation path](../src/app/mac_floor_warm.gd#L34) dispatches [up to three pose jobs](../src/presentation/world_view/vat_bake.gd#L260). The [row callback](../src/presentation/world_view/vat_bake.gd#L368) reaches [HordeAvatar](../src/presentation/world_view/horde_avatar.gd#L690) and [HordeVat.natural](../src/presentation/world_view/horde_vat.gd#L168). The [owning thread is intended to handle lookups and cache writes](../src/presentation/world_view/vat_bake.gd#L230). This path still checks [a shared dictionary](../src/presentation/world_view/critter_model.gd#L126) and can insert a missing key immediately before reading it. The imported [EnemyModels cache](../src/presentation/world_view/enemy_models.gd#L109) and this map are distinct. All eight distinct model files were present.

A [serial control](../build/macos/verification/M01/checks5/critter.log) loaded 39 model entries, ran the supported-kind filter and constructed all nine critter references and rigs. The flag dictionary was still empty. Invoking each rig's first row once inserted its own key, changing the flag count from zero to nine while the model count stayed at 39. The separate [critter and flyer tests](../build/macos/verification/M01/checks5/poses.log) passed 27 cases and 969 assertions, including missing assets, reduced motion, pose fidelity and death. Neither serial check exercises concurrent mutation.

One [repeat](../build/macos/verification/M01/hit-C-repeat/game.log) from fresh, matching files passed this stage, visited all three rooms, emitted the C counters above and exited without warnings. Shared first writes in the worker path warrant review. The evidence cannot prove simultaneous writes, an archive fault, a probe effect or a failure specific to one mode. Keep the crash open. No cache or scheduling change was tested.

### M01 · Title, sound and Quit

Six separate warm launches used the same files as their return controls. The observer listened for completion **before** the title became interactive. Each played `ui_move.wav` once for Play and once each for Options, Credits and Quit. The first completion preceded title input by 583–648 ms. The earlier post-title polls in the quality runs missed that window. Before navigation only D+ had a UI meter reading above −75 dB in these six launches. All three navigation windows in every mode peaked between −15.30 and −14.98 dB. A completion callback confirms a particular player finished its stream. Speaker playback, intelligibility and perceived timing still need listening checks.

| Warm title log | First completion before title · ms | Quit signal to process exit · s | Quit confirmation finished |
|---|---:|---:|---|
| [A](../build/macos/verification/M01/titlevoice-A/game.log) | 644 | 29.832 | Yes |
| [B](../build/macos/verification/M01/titlevoice-B/game.log) | 632 | 0.240 | Unobserved |
| [C](../build/macos/verification/M01/titlevoice-C/game.log) | 631 | 39.918 | Yes |
| [D](../build/macos/verification/M01/titlevoice-D/game.log) | 648 | 0.229 | Unobserved |
| [B+](../build/macos/verification/M01/titlevoice-Bplus/game.log) | 647 | 1.229 | Yes |
| [D+](../build/macos/verification/M01/titlevoice-Dplus/game.log) | 583 | 0.578 | Yes |

One observation each. All six exited zero, with 46 unclaimed string names each and no leaked instances reported. Quit to exit subtracts the host timestamp of `OBS quit-selected` from process duration in `outcome.json`. This includes log delivery and process observation error. It cannot say how long the window remained visible. The two immediate runs received separate two-second process samples while closing. Under the AppKit window close, [A](../build/macos/verification/M01/titlevoice-A/closing-stacks.txt) and [C](../build/macos/verification/M01/titlevoice-C/closing-stacks.txt) had 1,319 of 1,420 and 1,441 of 1,441 main-thread samples respectively waiting on a condition variable at the same Godot offset (`0x11c4af8`). The stripped image does not identify the owner of the wait. Keep these out of the loading comparisons.

**Which objects survive.** Two more D+ launches from identical starting files varied only the dwell before navigation. The [early exit](../build/macos/verification/M01/titleowner-early/teardown.json) caught surface preparation with an empty prebuilt map. No object leaks were logged. The [later exit](../build/macos/verification/M01/titleowner-late/teardown.json) followed worker release. The [exit handler](../src/app/boot_warm.gd#L27) had [emptied the map](../src/presentation/world_view/world_view_root.gd#L326) from 72 entries to zero and released both tracked owners. All seven tracked roots had been parentless. All 51 nodes in their trees survived, matching by **instance ID and type** in the [exit log](../build/macos/verification/M01/titleowner-late/game.log). The four [UtilityView](../src/presentation/world_view/utility_view.gd#L51) roots accounted for 48 nodes and the three [ModifierOverlays](../src/presentation/world_view/modifier_overlays.gd#L41) roots for three. None of the other 19 resource IDs was traced to an owner. The observer retained names and numbers only. Both exits returned zero. Clean early closure cannot qualify the later path.

### M01 · Display requests and decision

In the [fresh D+ attachment](../build/macos/verification/M01/trace-preparedFull/display-requests.json), Instruments listed identical sets of 7,303 VSync request timestamps under two labels for display 1. Using one set, 1,179 within-window spacings had a median of 8.333 ms. All 531 adjacent direct game-only surface intervals had both endpoints on request timestamps. Each of the 57 intervals under 2 ms spanned one request spacing. The two approximately 100 ms intervals in Belfry and Hanging Market spanned twelve each (surface rows 2968 and 3560). Request timestamps can arrive closer together than the nominal 120 Hz period and carry no frame content. They cannot establish physical refresh count, missed target deadlines or when the player first saw motion. The in-game VSync setting stayed off.

**Retain the prepared pair and existing defaults.** With compiled stages held constant, the archive added roughly four seconds before the returning title and over 6.5 GiB at peak, while movement arrived roughly fourteen seconds earlier. The matched source-only modes still exposed substantial work during first movement and a boss entrance. Investigate the startup failure, file limits, unused parts at Quit and contact and warning failures before considering a runtime change. For memory work, measure the archive's peak and settled resident cost independently of the overlapping pose and surface jobs. The comparison cannot assign a saving to removing either job. No candidate has passed all quality checks.

The [local observer and analysis copies](../build/macos/verification/M01/observer/) accompany the raw runs outside Git. The plan's 62 watched paths map to 63 existing graph nodes, 160 internal edges and 976 incident edges. The JSON and HTML agree on 2,493 nodes, 11,003 edges and 58 communities. Source and runtime relationships are unchanged. The shared baseline and Windows verification remain separate.

### W01 Windows verification

**Both Windows targets remain pending.** At `81518c03337de15104bd64d776fc93ee4f466ff7` the [local preflight](../build/macos/verification/W01/preflight.json) found a Mac arm64 host without a Windows graphics session, PowerShell, WPR/WPA, the x64 template, release player, PCK, Windows DLLs or baked pose index. The earlier raw Windows route and playback files were also absent. The [comparison](../docs/optimization/index.html#W01) has separate Boost and Play Safe views. Without a historical reference both templates expose the same 27 fields. Selecting the older fresh 60 FPS group in Boost adds four fields for the five-wait total, maximum interval, count above 33 ms and menu time. Neither has a current control or trial. No gate ranking, measured timeline or performance gain is supported yet.

#### What the source check establishes

Applied the [six patches in order](../docs/boost/engine/Build.txt#L101) to disposable copies of the nine affected engine files from Godot 4.8 `6b1d9928daae3867beddb1110a99468b4b09cf34`. The patch checks, all nine [result hashes](../build/macos/verification/W01/pinned-source.json) and reverse check passed. The native descriptor and pinned `godot-cpp` checkout match. The [manifest](../docs/boost/engine/godot-template.json#L25) calls for a 63,733,248-byte x64 release template. No Windows binary was compiled or launched here.

The [bank comparison](../build/macos/verification/W01/archive-comparison.json) checks ZIP integrity, unique case-insensitive paths across both archives, GDSC v4 headers, slot counts, payload bounds and exact final offsets. All earlier entries retained the same length and SHA-256. Sizes below are expanded bytes.

| Source checkpoint | Base | Art | Total groups | Bytes |
|---|---:|---:|---:|---:|
| [run6 source](../docs/roadmap/v0.15.0/QA.md#L5) `654572d98` and record `52af4cae8` | 596 | 291 | 887 | 200,376,760 |
| [Later v0.15.0](../docs/roadmap/v0.15.0/FOLLOW-UP.md#L36) tag `17e180b1c` | 596 | 302 | 898 | 203,138,780 |
| v0.15.1 `b66e0d138` and `81518c033` | 596 | 304 | 900 | 203,335,992 |

The later preview added eleven clustered scene groups. The current banks add one canvas and one clustered scene group. The [export helper](../scripts/export_boost.ps1#L46) can warn and continue on a different template. Check the [actual EXE digest](../scripts/delivery/package_boost.py#L209), loaded release DLL, [pack version and profile](../scripts/delivery/package_boost.py#L125), and extracted [shader and pose bytes](../addons/transition_shaders/plugin.gd#L78) against the current inputs. An export count alone cannot establish inclusion or driver behavior. The older 61 poses and zero group misses do not qualify this pack.

The diagnostic route, cover, view queue, simulation driver and recorder match the run6 source checkpoint. The current [floor plan](../src/app/floor_plan.gd#L94) also reads [challenge unlocks](../src/app/challenge_rewards.gd#L26). Match those, the active challenge, locked cards and restart seeds across paired profiles. The added [Mac preparation](../src/app/boot_warm.gd#L25) requires [macOS and Metal](../src/presentation/mac_metal.gd#L10).

#### Reading the published runs

Reconciled [109 values across 16 references](../build/macos/verification/W01/published-groups.json) with the original tables. The [historical setup](../docs/roadmap/v0.15.0/PACING.md#L7) used three starts, six gates and six restarts per cap and profile condition, 12 launches and 60 loads per build. The four historical comparisons in the tracker subtract the corresponding 4.8 Tuned group statistic. They cannot recover paired variance from medians.

- At 60 FPS the fresh and returning gate differences were **+200 ms (+2.91%)** and **+183 ms (+2.68%)**. Uncapped they were +151 and +97 ms. The fresh 60 FPS five-wait median was 46.796 s. Adding the component medians with their visit counts gives 46.846 s, a different statistic.
- Run6 counted 58 complete load intervals above 33 ms under full cover across the four groups. The longest transition interval outside full cover was 18.06 ms. The [separate menu observer](../docs/roadmap/v0.15.0/QA.md#L124) measured script updates through menu availability. Its 64.14 ms capped peak has a different window from the 142.33 ms startup maximum. The working set and graphics peaks above are maxima of group medians.
- The [synthetic 420-frame High cases](../docs/roadmap/v0.15.0/STRESS.md#L198) at 1600 × 900 exceeded 16.67 ms on 21 Live Rail and 97 Storm Roost frames. Six Rail frames and zero Roost frames exceeded 33.33 ms. The [older 34,725 intervals](../docs/boost/MEASUREMENTS.md#L26) belong to a different engine and recording set. Neither dataset supports a current FPS guarantee.
- The [91.91 ms Safe probe](../docs/roadmap/v0.15.0/PACING.md#L36) was a surface setup interval. The [returning Safe check](../docs/roadmap/v0.15.0/QA.md#L114) reached a menu. Neither report gives a Safe gate time.

#### When control really returns

The patched Mac debug editor ran the shared scripts headlessly with private profiles at a fixed 60 FPS. The [recorder](../build/macos/verification/W01/record/gut.log), [control](../build/macos/verification/W01/control/gut.log) and [motion](../build/macos/verification/W01/motion/gut.log) suites passed 8, 19 and 20 cases respectively, 3,090 assertions total. The [migration fixture](../tests/unit/application/test_user_dir_migration.gd#L94) deliberately blocked a synthetic destination and verified both errors. Four [portable package tests](../build/macos/verification/W01/portable/archive.log) passed. Three Windows launcher tests skipped. These are functional checks only.

Re-read [eight full and light CSVs](../build/macos/verification/W01/csv-summary.json) with 4,159 rows and checked the [summarizer](../build/macos/verification/W01/record/summarizer.log). The [3,824-row fixture](../build/macos/verification/W01/record/perf_e2e_4910735/perf_20270101_071153.csv) shows why the recorder's [run label](../src/app/perf_recorder.gd#L564) cannot end a control measurement.

| [Frame IDs](../build/macos/verification/W01/phase-rows.json) | Rows | Evidence after the run label appeared |
|---|---:|---|
| 3344–3372 | 29 | No simulation tick |
| 3373–3612 | 240 | One step each, no ordinary AI, actions or movement phase |
| 3613–3823 | 211 | All three phases present. One scripted F9 mark at 3793 |

[Transit returns before normal input](../src/sim/world/world.gd#L944). After cover clearance the [authored holds](../data/tuning/sim.tres#L10) take 240 ticks on first entry, 48 on later gates or 18 with reduced motion. In open space the next tick can first use normal movement. Those phase names alone cannot prove displacement or a displayed input response. A restored active fight can already step during the fade.

#### Windows capture still required

Use the [W01 verification plan](../docs/optimization/sdlc_planner-w01-boost-trace.html#integration). Before starting any child, isolate `APPDATA`, `LOCALAPPDATA`, `TEMP` and `TMP`, including the [old sibling directory](../src/application/user_dir_migration.gd#L17). Confirm the [resolved Windows roots](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/platform/windows/os_windows.cpp#L2452-L2477). Use a new private copy with no junctions or personal saves. Preserve OS and driver caches. Verify [boot identity](../src/app/boot_splash.gd#L457) after copying or renaming files.

| Private release child | Mode check | Ordinary timing |
|---|---|---|
| `ZeroDepth.exe -- --seed=1239528712` | Regular Boost, separate renderer, verify live activity | Pending |
| `ZeroDepth.exe --render-thread safe -- --seed=1239528712` | [Safe override](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/main/main.cpp#L1535-L1546) on the same player and shaders | Pending |

The [Safe launcher](../scripts/Play%20Safe.cmd#L4) starts a child asynchronously without forwarding the seed. Follow the actual PID. In each mode alternate at least three unlogged and three light runs per matched cache state with sound and a synthetic Blade profile. Separate [untouched defaults](../src/application/game_settings.gd#L77) from the in-game 60 FPS comparison at native 2560 × 1440 High, TAA and enemy VAT, VSync, AO and glow off. Check effective settings in a separate full capture. Use independent timestamps for overhead.

1. Record initiating input, [iris motion](../src/app/main.gd#L536), outgoing pause, save writes, detach and last free. The [total timer](../src/app/cover_loads.gd#L268) starts after the initial portal wait and ends around unveil. Mark the first and last fully covered frames separately.
2. On one clock let R end at final retirement and W at [view entry after world setup](../src/app/main.gd#L408). With those two prerequisites alone, the exposed setup interval lies between `max(0, W_low − R_high)` and `max(0, W_high − R_low)` before frame rounding. The [view timer](../src/app/cover_loads.gd#L168) includes residual retirement. Never sum overlapping children and parents.
3. Check [early dressing](../src/app/floor_assembly.gd#L92) and the [later fallback](../src/presentation/world_view/stage_view.gd#L670). The queue times adoption through polling and join. [Dedicated jobs](../src/presentation/asset_job.gd#L12) can run outside the four-worker pool. With no reserved workers the [capacity probe](../src/presentation/world_view/pipeline_pace.gd#L56) can request three slots in Boost or four in Safe. Establish actual GPU waits from submissions and stacks.
4. Track HUD binding, [four hidden process boundaries](../src/app/cover_loads.gd#L201), unveiling, clearance, release, first displacement, first attack and displayed change. Check frame tails, memory, physical reads, faults, audio and effects through the fight. Confirm side walls, blocked movement and minimap after both consecutive gates and both death restarts. Include crowd contact and a mid-warning Continue. Verify actor order, damage and RNG alongside visible results.

The [standalone wrapper](../scripts/checks/measure_transitions.ps1#L103) uses a hidden window, Dummy sound and an initial 144 FPS setting. The [route](../scripts/checks/transition_route.gd#L33) skips ordinary first-run graphics, applies its requested cap and warps. Its [40-update tail](../scripts/checks/transition_route.gd#L311) can end the timed floor segment before movement. The [next gate setup](../scripts/checks/transition_route.gd#L328) waits out any remaining arrival outside that segment. Inspect stderr and the game log even on exit zero. [DRAW deltas](../scripts/checks/transition_route.gd#L135) appear only above 30 ms and can span unlabeled gaps. Space F9 presses across rows because [only one mark is pending](../src/app/perf_recorder.gd#L232). Keep missing GPU lag unknown, preserve blank threaded draw times and check for [forced synchronization](../src/app/perf_recorder.gd#L309). Compare like percentiles from complete intervals.

The [local checks](../build/macos/verification/W01/observer/) remain outside Git. Of 70 watched paths, 27 map to 30 graph nodes with 51 internal and 821 incident edges. Reviewed the wrapper, manifests and tests directly. The JSON and HTML still agree on 2,493 nodes, 11,003 relationships and 58 communities. No runtime source, relationship or optimization changed.
