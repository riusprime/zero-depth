# Art preview for Zero Depth 0.14.1 Boost

This local branch continues from `origin/main` at `0ba5a804`. The first playable color study is preserved at `7cf12c3f`. The combined preview covers the eight campaign biomes. Keep the public release number and the default Boost profile until a release is requested. Treat this branch as a candidate for review. Bring it forward selectively if other gameplay or sound work has landed.

The biggest changes are on the four ground treatments for Ruins, Night Rocks, Red Canyon and Starfall, the canopy in Wispwood and the new scenery library. Silent Belfry and Hanging Market keep their existing window and awning compositions. Frozen Shore has its own ice and water response. The final performance table compares the full build with the released game. It includes a late-wave stall and a separate check of that moment.

## Play and compare

- Use the **Art Preview** folder in Builds. Run `ZeroDepth.exe` to play all seven layers. Run `Choose Visual Layers.cmd` to choose a look before starting. Use `Play Safe.cmd` if the threaded renderer is unstable.
- The ten numbered launchers in Checkpoints use real room entrance saves. Pick a look, choose **Play with this look**, then **Continue** at the title. Each slot under `Checkpoints/Profiles` retains progress. A missing run is initialized from its seed. Move a slot folder to a safe place with the game closed if you want to begin that encounter again.
- The packaged preview uses `%APPDATA%/Zero Depth Art Preview`. The editor and a plain Boost export still share the normal Boost profile. For isolated development, launch the editor from a shell with disposable process-local `APPDATA` and `LOCALAPPDATA`. Avoid editing a real save for testing.
- Open `Compare.html` in the matching Reports folder. Numbers 1–8 select a map, arrow keys step through encounters and B, S and A show the reference, split and combined frame. The first three maps also offer the generated target as a clearly labeled reference. `Cover.html` shows the two actual frames side by side. **Ruins → Cover close-up → Compare first preview** in the main report isolates the same pair of repeated concrete blocks that prompted the prop work.

## Editor and release builds

The local project directory is `ZeroDepth-Art-Preview` on `codex/biome-lighting`. Keep the main `ZeroDepth` checkout available for independent development. Open the art branch's `project.godot` in Godot 4.7.2 stable with the matching debug GDExtension. F5 runs all layers. Open `src/app/art_review.tscn` and use F6 for the layer selector. The scene uses the existing menu artwork and fonts. It lets the loader warm the chosen materials only after a choice. Starting the normal game bypasses the selector. No action map or save field was added.

The regular editor run and the Boost release have different runtime costs. Use the [Boost guide](../boost/README.md) for native dependencies, custom Windows template and pose tables. Art, shader and GDScript edits need an export to update a packaged player. They do not require a native rebuild. Native changes require rebuilding both DLLs and restarting the editor.

From the project directory in PowerShell, with `$GodotBin` pointing to the matching console editor, the two commands below run the selector and build a private preview.

```powershell
& $GodotBin --path . -- --art-review
& ./scripts/export_boost.ps1 -GodotBin $GodotBin -ArtPreview
```

The optional switch writes `build/art-preview`. The export add-on selects the preview directory in memory while writing the project settings and restores the editor value afterwards. The first-launch selector accepts that directory and the Boost directory. With the switch omitted, the standard Boost export still writes `build/parallel` and uses the Boost profile. Keep the transition shader add-on enabled. The preview export rejects `ZERO_DEPTH_RECORD_SHADERS=1` and fails the build if the export log lacks the profile selection. If either check fails, keep the resulting files out of the playable folder. Verify the preview in a disposable profile before distribution. The local room seeds, recordings, authoring dependencies, Windows binaries, launchers and reports stay out of version control.

## Layer controls

Use 1–7 on the launch screen or click a row. B selects the original look, A enables all and Enter confirms. In a command line after `--`, use `--art-only=boost`, `--art-only=all`, `--art-only=grade,light` or `--art-off=scenery,water`. The parser lives in `src/presentation/world_view/art_layers.gd`. Choose once per launch because materials and geometry are shared by the loader. The Boost-look preset is an art reference. Benchmarks use the original released PCK for the baseline.

| Switch | Where to edit | What should stay true |
| --- | --- | --- |
| 1 · grade | `data/biomes/*.tres`, `ArtLayers.GROUND` and `ArtLayers.ORIGINAL` | Grade and hero light guide the eye. The view requests its own palette and mood from floor assembly. Preserve the map legend, dark-room cues and the Boost-look reference. |
| 2 · surfaces | `stage_ground.gdshader`, `regional_stage.gd`, `wall_calm.gd`, `procedural_wall.gd` and `stage_kit.gd` | Use world-anchored fields, shared weathering and vertex occlusion. Preserve opaque and faded surfaces, wall silhouette, breakable passages, original material ownership and the warm-up path. |
| 3 · light | `roof_light.gd`, `stage_atmosphere.gd`, terrain fields and the regional view | The feet of the Ruins and Night Rocks shafts line up with the baked openings. The decorative pass ignores hidden rooms. Keep density and motion preferences working. |
| 4 · actors | `player_avatar.gd`, `tailored_avatar.gd`, `elite_avatar.gd`, `enemy_looks.gd`, `boss_body_glow.gd` | Preserve matte cloth, the visor and heat signals. Shared priority materials must yield to hurt, warning and other state effects. Leave ordinary enemy VAT, animation updates and shadow policy alone. |
| 5 · effects | `blade_wave_look.gd`, `impact_fx.gd`, `vfx/hit_pack.gd`, pulse, fireball, ground slam and rune nova views | Preserve the existing effect allocations, timing, pools, warning radius and collision. Readability takes precedence over extra particles. |
| 6 · scenery | `stage_cover.gd`, `stage_foliage.gd`, `region_details.gd`, `region_scenery.gd` and the asset bakers | Choose once at placement using position and per-family ordering. Never consume a simulation random number. Reuse transforms and visibility slots. Keep leaves and small props on existing batches. |
| 7 · water | `biome_edge.gd`, Frozen Shore ice in `stage_ground.gdshader` | Use existing sea and ice materials. Keep the shoreline legible, respect reduced motion and avoid screen-space reflections. |

## Building the assets

The compressed Godot meshes and source masks are checked in. Editing their generators only changes future bakes. Run the relevant command in the project root and review the diff before committing generated assets.

```powershell
& $GodotBin --headless --path . -s res://scripts/assets/bake_stone_fields.gd
& $GodotBin --headless --path . -s res://scripts/assets/bake_frontier_fields.gd
& $GodotBin --headless --path . -s res://scripts/assets/bake_stage_meshes.gd -- shade
& $GodotBin --headless --path . -s res://scripts/assets/bake_stage_sets.gd
& $GodotBin --headless --path . --editor --import
```

- The 1024² stone field packs slate facets, lunar pools, staggered paving and broken sunlight. The second field packs Red Canyon strata and light plus Starfall planes and seams. Use lossless imports with mipmaps. Coordinate changes must also update the roof openings and the placement checks.
- `shade` refreshes the 27 reduced stage models from their current geometry. The offline baker traces 24 local rays per vertex. A packed stream check preserves position, normal, tangent and UV data exactly on Godot 4.7.2. A future mesh layout change must be handled explicitly. If a full source model changed, follow the original extraction, Blender simplification and packing sequence first.
- Edit `scenery_builder.gd`, `ruin_sets.gd` and `mineral_sets.gd` for the cover library. Each alternative has one normalized surface. Placement, collision, wall ownership and fading remain the original game's. The 16 industrial pieces cover six slab silhouettes, three wide obstructions, three pillars and four stacks. Red Canyon, Starfall, Frozen Shore and Night Rocks share the other 19 designs across five families. Rotation is inherited. Variation reduces visible repetition but the library is finite. `--original-props` bypasses those substitutions without disabling the other scenery changes.
- The model sheets in the local report show the actual packaged meshes in a separate studio lighting rig. Gameplay frames use only the room lighting. No new external models, paid generations or Tripo credits were needed.


## What changed in the busiest scene

A diagnostic held the real late Ruins encounter at floor 5, tick 18,145 with 67 living actors and 16 shots. It kept the camera fixed and compared three material paths on the same rough surfaces. The median draw count was 662 with 3,052,075 primitives in each case.

| Program on the rough masonry | Median GPU time | Decision |
| --- | ---: | --- |
| First combined art build, Burley | 10.759 ms | Retained for the reference look |
| Lambert with specular disabled | 10.455 ms | Selected for the rough walls and ground in seven biomes |
| Unlit diagnostic | 7.980 ms | Discarded because it lost the local light and shadow cues |

Each program ran in three blocks, each with a 36-frame settling period and 92 measured samples. The table uses the central 85 per block. Including all 92 gave 10.756, 10.459 and 7.980 ms respectively. The comparison only estimates the cost at this camera angle. The gameplay table below uses moving, real-time combat. The diagnostic is excluded from that table.

The selected change preserves the approved light placement and the authored ice response. `RegionalStage.ground_program` and `WallCalm.for_look` choose a program before the first draw. Both the faded and opaque versions are prepared. Cloth stays matte. A menu teardown issue found during the first transition check was fixed before the final build.

## Shader and packaging handoff

The original 648 Vulkan groups remain byte-identical to Boost. The companion archive adds **63** portable Godot shader groups. The export plugin includes **711** groups after deduplication and 38 enemy pose tables. The Windows template and native release library are byte-identical to the released Boost files. This is a game-data change.

- Use the exact Godot 4.7.2 revision `ed1daf0bf001b61586d9930840f2f1394092c079` for these archives. Re-record for a different engine. Never include a GPU driver's pipeline cache, a user profile or a saved run. The matching engine can still need device-specific work on first use.
- For an incremental update, collect the existing supplemental groups and any new `*.vulkan.cache` files in a clean shader_cache folder with the same relative structure. Check duplicate paths before merging. The following command **replaces** the supplement from that union and skips groups already present in the base zip. Do not pass an isolated delta alone.

```powershell
& ./scripts/pack_windows_shaders.ps1 -Source $CombinedCache -EngineHash ed1daf0bf001b61586d9930840f2f1394092c079 -Art
```

- The source of a private recording can differ from a packaged profile. Inspect the active `user://` directory before collection. Verify the base and supplemental paths, the GDSC signatures, export log and packaged profile. Do not carry private override files into a playable build.
- The 28 gameplay comparisons use the same render programs, scenes, materials, scripts and game settings as the delivered player. The final package adds 10 precompiled shader groups to the capture pack. The manifest comparison checks every PCK entry. Fresh starts, the floor and restart sequence and the final five timing windows use the delivered pack.

## Verification

- Godot 4.7.2 stable with GUT 9.7.1 passed all 423 cases in 55 scripts with 1,864,789 assertions. The intentionally bad test profile produced its expected recovery warning. The pinned formatter and linter passed on 44 changed GDScript files. Test the final local checkout with disposable profile directories. `Test-list.txt` in the local report contains the exact resource paths. Run from the project root using the matching console editor.
- The geometry check covered 27 existing models with 89,763 vertices and 45,996 triangles. The rebake measured local shading on 74,076 vertices. It preserved position, normal, tangent and UV streams, index order and bounds. Each of the 35 alternatives passed its normalized bounds, single-surface, face-normal and triangle checks. The pair near the top of the Ruins frame changed from 5,898 to 2,768 triangles. That saves 53% of the triangles for these two props before shadow and visibility passes.
- Ten saved entrances across eight biomes matched the released game's ending tick, state hash, HP, kills and shards. Matching end states do not establish frame-by-frame visual equivalence. The captures use a fixed clock for registration. Shader time, particles and cloth can differ between launches.
- During development, low lighting, sparse effects and reduced motion were exercised in Wispwood and Frozen Shore. The final appearance selector check uses the standard high settings. In the preview launch screen B and the individual switches set a subset, A selects all seven, and Enter loads the choice.
- The private player reached the title with the normal threaded renderer and the safe renderer. The latter is a startup check only. The wall regression check used a real continuation, a floor change, a death followed by restart and a pause restart. Wispwood, Night Rocks, Silent Belfry and Red Canyon exposed 139/139, 150/150, 96/96 and 92/92 expected visible wall nodes. Only a subset is in camera view at a given moment. The report includes all four views.

```powershell
# In an isolated shell, point $Report at the matching local report folder.
$Tests = Get-Content -LiteralPath (Join-Path $Report 'Test-list.txt')
& $GodotBin --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd ("-gtest=" + ($Tests -join ',')) -gexit
```

## Stage 8 results

Values run from the original **Boost 0.14.1 → combined art preview**. Single Windows release samples at native 2560 × 1440 on an i7-10700K (8 cores, 16 threads) and a GeForce RTX 3060, driver 621.47. The renderer was Vulkan Forward+ with the Boost threaded template, 100% render scale, TAA, 2× filtering, high shadows, lighting and effects, proxy enemy shadows and enemy VAT. SSAO, glow, frame limiting and VSync were off. The runs used off-screen windows and dummy audio. The player's default full-screen experience can differ.

| Fight | Mean FPS | Change | 1% low FPS | P99 ms | >1/60 s | Worst ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ruins · full horde | 129.1 → 133.6 | +3.44% | 76.7 → 74.9 | 11.76 → 11.73 | 2 → 2 | 17.61 → 17.19 |
| Ruins · late wave | 95.1 → 98.3 | +3.28% | 61.4 → 59.1 | 15.03 → 14.55 | 15 → 10 | 19.81 → 74.15 |
| Wispwood · Duelist | 135.9 → 138.3 | +1.77% | 87.3 → 87.8 | 10.59 → 10.51 | 0 → 0 | 15.55 → 15.56 |
| Wispwood · Graftheart | 151.4 → 155.0 | +2.38% | 85.6 → 86.7 | 10.05 → 9.80 | 1 → 0 | 17.32 → 15.56 |
| Night Rocks · Twin Wardens | 146.1 → 149.5 | +2.34% | 79.2 → 78.5 | 11.52 → 11.50 | 1 → 1 | 16.69 → 16.90 |
| All active frames | 130.2 → 133.3 | +2.40% | 69.3 → 70.1 | 13.38 → 13.14 | 19 → 13 | 19.81 → 74.15 |

Over about 276.6 active seconds per build, mean frame rate changed by **+2.40%** and the 1% low by **+1.16%**. The preview recorded 13 of 36,880 intervals over 1/60 s. 89.1% met the 100 FPS budget and 43.7% met the 144 FPS budget. A finite sample cannot guarantee a 60 FPS floor.

The render timestamps gave 130.2 → 133.3 FPS. Each side excluded 4 invalid timestamp intervals. That clock found 29 → 31 intervals over 1/60 s and a worst interval of 22.27 → 71.00 ms. Neither clock measures physical display scanout. Additional pipeline counter increments during active play were 0 → 0.

The preview averaged **133.3 FPS**, 2.4% higher than the refreshed Boost control. All five windows measured higher average FPS. The late Ruins fight stayed under 100 FPS on average at 98.3 FPS. It accounted for 10 of the 13 over-budget intervals in the preview.

The longest interval was 74.149 ms, at Ruins floor 5 tick 16,877. The independent render clock also recorded an interval of about 71 ms there. The engine reported 8.705 ms of GPU time on the sampled row and the pipeline count stayed flat. The surrounding frames did not show a sustained increase. The cause remains unknown. Within 60 ticks on either side, four earlier recordings peaked between 12.28 and 14.52 ms. One separate replay started at tick 16,447 and stopped at the next recorded checksum, tick 18,000. It matched the expected game state. Its longest interval was 19.63 ms across the segment and 11.69 ms around the original hitch. The original stall remains in the main numbers. The short verification is excluded from all five-window aggregates.

| Fight | GPU ms | Render CPU ms | Draw calls | Primitives | Peak live / shots | Busy MHz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ruins · full horde | 6.90 → 6.62 | 0.99 → 0.99 | 581 → 593 | 1,515,772 → 1,364,362 | 44 / 23 | 1882 → 1890 |
| Ruins · late wave | 9.74 → 9.37 | 1.07 → 1.06 | 639 → 656 | 2,637,839 → 2,504,989 | 68 / 23 | 1897 → 1897 |
| Wispwood · Duelist | 6.53 → 6.40 | 0.83 → 0.83 | 522 → 524 | 606,806 → 603,688 | 63 / 28 | 1867 → 1867 |
| Wispwood · Graftheart | 5.74 → 5.58 | 0.61 → 0.61 | 375 → 376 | 224,288 → 224,784 | 30 / 11 | 1852 → 1882 |
| Night Rocks · Twin Wardens | 5.72 → 5.50 | 0.83 → 0.80 | 488 → 483 | 712,319 → 684,642 | 45 / 143 | 1890 → 1882 |
| All active frames | 6.81 → 6.61 | 0.86 → 0.85 | 522 → 527 | 992,547 → 949,106 | 68 / 143 | — |

All times are in milliseconds. Use frame count divided by summed time for the mean FPS and the reciprocal of the mean duration of the slowest 1% of frames for the low. P99 uses the observed 99th-percentile interval. The summary pools the raw frames. Render CPU and GPU intervals are separate measurements that can overlap. Draw, primitive and GPU values are per-frame means. Live and projectile counts are sampled maxima for the preview and can occur at different moments. The last column gives the median graphics clock on post-load samples with at least 90% reported GPU utilization, at roughly one sample per second.

### Interpreting the comparison

The average GPU frame cost fell by 0.20 ms. Average draw calls increased by about five while mean primitive count fell by roughly 43,400. The geometry savings occurred mainly in Ruins. The final late-wave GPU mean of 9.37 ms leaves little margin inside a 10 ms budget. The main and render clocks disagree on the direction of the rare over-budget count. The evidence supports keeping the look for review. It does not show a reliable reduction in every hitch.


The initial combined pass measured 130.18 FPS against an older 138.33 FPS Boost control. Its 1% low was 69.47 vs 65.84 FPS. The largest apparent loss came from the long Wispwood Duelist window. The original executable itself went from 157.49 to 135.86 FPS there on recheck. The first combined build measured 135.32 and 133.74 FPS on that route. Night Rocks changed from 154.01 to 146.09 FPS for Boost, with a contemporary 148.02 FPS for the first art build. The data support substantial run-to-run variation. They cannot identify a single cause of the drift.

The main table uses one refreshed control per room from the same validation session. Each control was chosen before the final timing pass. The earlier build with refreshed controls gave 130.19 → 129.76 FPS overall, with 69.31 → 69.49 for the 1% low and 19 → 17 intervals over 1/60 s. The report retains the original screen and the control recheck. Avoid reading small differences as reliable speedups.

Each side used the same saved entrance, seed, recorded inputs, start and end ticks, renderer options and replay driver. Both used the same hardware sampling interval. The 60 Hz simulation ran with unconstrained rendering. The analysis excludes loading and paused intervals, checks for other Godot workloads and retains spikes during active play. Only the five listed windows were timed. The five other entrances cover the remaining biomes visually. This is a targeted comparison of the complete change set.

### Evidence in the local report

- `Compare.html` contains the frame slider, an encounter timeline, model sheets and four transition views. `Cover.html` opens directly to the repeated Ruins blocks. The actual screenshots and the generated targets are labeled separately.
- `Frame-evidence.json` records entrance, input and pack checksums, frame ticks and the wall observations. `Cover-evidence.json` compares the original and new layer selections at the specific cover positions. `Models.csv` lists each mesh budget.
- `Frame-timings.csv` and `Measurements.json` contain the primary results. `Combat-logs.zip` contains the ten frame and GPU sample pairs, checksums and instructions for independent calculation. It excludes saved games and driver caches. `Ruins-hitch.json` covers the separate short follow-up. `GPU-clocks.csv` records the sampling conditions and `Material-study.csv` the paused material diagnostic.
- `Initial-screen.json` and `Refreshed-controls.json` preserve the earlier comparisons, including the original lower result. `Player-files.sha256` and `Frames.sha256` cover the distributed files.

### Build identities

- Original release PCK `3b51e9002f30a4342fda997cc4eebb6e7a8329b38462b25d4e4c73791bc963e8`
- Capture PCK `fe74a209e21af1f817b4c22a985aad72a78c377ef481e47ed9ae27916c9d0261`
- Delivered and timed PCK `61172cd103323ef2258f96f8981bca00098dad57e614517082780f8aba1d7efe`

## Future development

Use the [visual plan](VISUAL_ROADMAP.md) and [Boost guide](../boost/README.md) together. The first approved checkpoint and its measurement notes are historical. The preview code is isolated from other development. Some raw GLB source files produce local sidecars and extracted base-color images inside `unprocessed_images/` on editor import. Keep these out of the art commit. The export preset already excludes that directory. Check the current upstream history before integrating. Review floor assembly, shared shaders, cover collision ownership, battle readability, save paths and loading against newer changes. Re-export the player after any source change. Avoid copying another branch's template, PCK or user profile over the preview.

During iteration, inspect a few relevant saved views and run the focused tests that exercise the change. Reserve the shared real-time test for a combined candidate. When a result looks substantially slower, first compare the same unmodified release under the current conditions. Keep the heavy rooms in the set. Recheck the affected path only when there is evidence of a problem. For new visuals, record any new shader programs and verify both high and reduced-motion settings. A replay endpoint hash alone cannot tell whether a wall rendered.
