# Loading in playable 090

Play immediately covers the menu. The first launch for a new build or graphics cache prepares the Rune Ring behind the title. Later launches let the title finish sooner and turn the loading star as the room is built. Both paths fade into the same hall. Choosing a character keeps the existing walk into the portal. A floor change keeps the portal's iris, colours and reduced-motion behaviour.

## Where the work happens

- The title loads the main scene and constructs the menu off the active tree. A moving highlight gives feedback even while the scene compiler reports a single value. On a first launch the model worker prepares definitions, paving and shop pieces during effects preparation. The actual hall and the four character previews render behind the title, along with samples of the loading cover, character backdrop and both colour grading paths. It then parks with its camera, vignette and simulation disabled. On later launches, the hall can open while combat-only models and effects are still reading.
- The hall snapshots the player's outfit, archive progress and lock state. Its worker prepares the physical layout, environment and portraits off the tree. The main thread adds the camera, lighting, stations, input and HUD over several frames. A parked session has no input, HUD or achievement callbacks. Play checks the repository, profile, wardrobe, trophies and archive before reusing it. Continue releases it. Character previews retain their geometry when reopened and reapply the current lock state. On a quick pick the game retains the four detached previews while it builds the floor. After the floor renders it releases them under the cover. A rejected save also releases them.
- A floor always gets a new world. Definitions can be reused until an editor change invalidates them. World generation overlaps incremental removal of the previous view. GPU resource creation starts after the old renderer pools retire. Only the main thread touches the live scene tree.
- Batches that read files run on a dedicated thread. Pure jobs such as room layouts and wall geometry still use the worker pool. The queue checks completion on each frame and joins the reader at the handoff. The reader builds private pools, the hero, character fixtures and HUD. Room and wall planning can overlap that job. The render queue budgets mesh reads, stages the lights and HUD render targets, prepares just the floor's boss bodies and draws the scene in batches behind the cover. The driver begins stepping after the reveal.
- A repeat visit to the menu still reads the effect scenes. When a file finishes, the queue claims it and removes the request, even if the player never starts a run. At the final arena, the loader asks the simulation which attacks The Fallen can use. It prepares the corresponding apparitions, including both Wardens or the fallback pair when appropriate. The Playground can still use every apparition.
- New materials are registered out of sight before their first draw. Godot can queue compilation after registration. On Forward+ the queue briefly checks for available worker threads before drawing a group. The check is an estimate, bounded by retries. It accounts for background reads, yields every frame, and skips renderers with no known worker count. It never sleeps on the main thread.
- At a 30 FPS cap, normal 33 ms frames can make progress instead of repeatedly stopping the queue. On a close request, the loader stops accepting work and lets active workers hand their resources back before quitting. At the title timeout, optional reads can finish behind the menu. A staged hall must park before the menu becomes interactive. The first floor takes any effects still awaiting their first draw. Headless checks keep render allocations on the dummy renderer's owning thread.

## Rebuilding the Windows pack

Using the matching official Godot 4.7.2 console executable as `GODOT_CONSOLE`, import the project and build the native debug and release libraries first. See [the native build instructions](../../../native/README.md).

```powershell
./scripts/export_windows.ps1
```

The exporter regenerates the enemy pose tables from the rigs and verifies every value after compression. It bundles recorded Vulkan programs that match the engine hash. For a renderer or material change, run `./scripts/export_windows.ps1 -RecordShaders` on a Windows machine with Vulkan. This exercises the four heroes, eight biomes and final arena using an isolated profile. No player saves or driver pipeline caches are distributed.

The [Godot pipeline guide](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html) explains why the driver still has to build its own pipelines. The larger Windows [pipeline save interval](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-rendering-rendering-device-pipeline-cache-save-chunk-size-mb) reduces repeated saves during transitions. A normal exit still saves the cache.

## Why individual launches looked different

A first encounter with a shader, a new material or a different graphics setting can require driver work. A later launch can reuse the result. A fast run with a familiar executable could therefore hide a multi-second stall on the first launch, even with an empty game profile. Choosing a hero immediately also exercised a different path from looking at the roster for a while. With a fresh executable, the first build that waited for the driver still spent 876 ms releasing the previews on this PC. Giving them a lifetime through the floor build removed that dependency on the timing of the selection.

The loading star and the different portal animations are the same in these tests and in the playtest. Rendering frames while the old scene is released and the new one is built is what keeps them moving. The first launch after a driver change can still take substantially longer than a later launch.

## Measuring a transition

Run from the root of the project on a quiet machine. To check a Windows export, put the PCK next to its same-name EXE and release DLL. This runs the actual Windows build with the launcher's character profile and repeats the route on the same save.

```powershell
./scripts/checks/measure_transitions.ps1 -Pack 'build/regions-windows/Zero Depth.pck' -Standalone -CharacterPlaytest -Hero engineer -RepeatFloors 6
```

The check makes disposable copies under `build/transition-checks` and uses [Godot's project settings override](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#description) to load the test driver there. It leaves the export and the player's saves untouched. The other mode uses a matching Godot editor and debug native library with the exported game data. For a comparison, use two packs from the same content revision.

```powershell
./scripts/checks/measure_transitions.ps1 -Pack 'build/regions-windows/Zero Depth.pck' -BasePack 'build/combat-windows/Zero Depth.pck' -Standalone -CharacterPlaytest -Runs 3 -RepeatFloors 3
```

Use `-FirstUse` to exercise new executable names. Use `-Hero summoner -Seed 19` for the other three biomes. Use `-Cap 30` to check a slower frame cap. For visual inspection, `-Capture` writes PNGs between timed sections. Keep that separate from the comparison.

The runner uses isolated profiles, synthetic game actions and the actual Vulkan renderer, with sound output disabled. It advances boss fights by applying lethal damage and then uses the real portal. The JSON files and logs under `build/transition-checks/` include frame duration, work labels and phase. A fresh game folder does not clear the GPU driver's own cache. The test driver has already loaded the game's scripts when it starts timing, so the menu row excludes engine and script startup.

## 090 playtest verification, 21 December 2026

These are diagnostic runs in a working copy on `codex/v0126-performance` at `5d3271f6`. The builds include unpublished changes. Other Godot jobs ran on this PC. Timings are indicative, and small differences in total time should be treated as noise. See [the quiet-machine protocol](../../process/PERF_TOOLS.md#2-the-quiet-machine-protocol) for the conditions for release evidence.

| Windows artifact | SHA-256 |
| --- | --- |
| Previous game data | `BC40B00C63BFDC9968FB54B5EB301146C07F7239DD12DFE71959B68DC2458D3D` |
| Updated game data | `F58EA49A83FD5F499AD9ABD28A1B70A55758D20EB42235995427A453F2BF26B4` |
| Installed runtime | `D34D36F3BE1A6C49C56525AE86469B92E4F417DDF0B43CF00DD80C385C4B0562` |
| Installed native library | `2F7BD5B1FE73939CD0897773608C2D332049D279AE77B0190CCC2DB2C24D217E` |

Both Windows data packs ran at 1920 × 1080 on the RTX 3060, Forward+ and Vulkan 1.4.357. The paired comparison used the Godot 4.7.2 editor runner with a matching debug native library to collect the per-frame data. The separate installed game started with the release library, a new playtest profile and the actual launcher seed. Its title began to fade after 19.1 seconds on a fresh playtest profile and 11.1 seconds on the second launch. Neither startup test reported errors at shutdown. The three installed files and the ZIP entries matched the verified package by hash.

### Checking how assets are released

A small local test loaded a scene with 18 external gradients 84 times on Godot 4.7.2. After four warm-ups, loading from a task on the shared worker pool left 80 or 81 additional objects in 80 iterations. Running the same reads on a dedicated thread left zero in both trials. The main thread and Godot's own threaded request API also left zero in this test. [Godot's load token investigation](https://github.com/godotengine/godot/pull/121025) describes a related engine issue. The local test used the game's engine build, independently of that investigation.

The change applies to the boot menu, hall and shared models, uncached definitions and detached view batches. It does not create one thread per asset. The queue can fall back to the worker pool if the OS cannot create a thread. Code that reads no files can use the shared pool immediately. The test job in `test_view_build_queue.gd` holds the worker on a gate, checks that the owner can still poll, loads a real scene and reuses the handle.

### First use of a renderer

A separate executable name and empty game folder for each build exercised first-use driver work without deleting any caches. The previous run started and ended with no other Godot processes. For the updated run the count went from 10 to 2, including Godot console wrappers. It went from the first Play through an immediate Keeper pick, five floors and the final arena.

| Transition | Elapsed before | Elapsed after | Longest frame before | Longest frame after |
| --- | ---: | ---: | ---: | ---: |
| Play to the Rune Ring | 6.58 s | 0.74 s | 6,222 ms | 22 ms |
| Character selection | 0.68 s | 0.26 s | 360 ms | 44 ms |
| Wispwood | 41.01 s | 46.31 s | 11,089 ms | 54 ms |
| Silent Belfry | 8.60 s | 9.19 s | 819 ms | 44 ms |
| Hanging Market | 8.16 s | 7.43 s | 93 ms | 53 ms |
| Ruins | 10.53 s | 11.66 s | 1,504 ms | 36 ms |
| Starfall | 9.64 s | 10.47 s | 442 ms | 34 ms |
| Hollow Crown | 12.28 s | 18.66 s | 2,155 ms | 34 ms |

The count over 50 ms across the six floor loads fell from 150 to 2. First use can take longer in total, particularly Wispwood and the final arena. The first menu preparation also took 51.4 seconds after scripts loaded in this test, with a longest frame of 287 ms. A fresh driver can still cause occasional hitches behind the title. Both builds used the same frame settings and lighting. The previous trace is `build/transition-checks/20261221-123330-581/calibration1.json` and the updated one is `build/zd_090gate.json`.

### Repeatability checks

The second series used `scripts/checks/measure_transitions.ps1` with `-AllowBusy` for diagnostics, with output in `build/transition-checks/20261221-134929-392`. The three baseline calibration runs averaged 11.72, 11.68 and 11.76 ms per frame over all six loads. The range was 0.08 ms. Counts of concurrent processes include each console wrapper.

Three alternating pairs used fresh game folders and the same executable name. The driver could reuse compiled work. Each pass followed the same Keeper route. Times include the approach to each portal, its reveal and a few live frames. Durations are medians of the individual transitions. Frame statistics pool all recorded frames per row. The count of other processes was 6 to 6, 6 to 4, and 4 to 6 for the three calibrations, then 6 to 5, 5 to 5, 5 to 5, 5 to 4, 4 to 4 and 4 to 4 for the alternating runs.

| Sample | Median elapsed before / after | 99th percentile frame before / after | Longest frame before / after | Frames over 50 ms before / after |
| --- | ---: | ---: | ---: | ---: |
| Play to the Rune Ring, 3 visits | 2.34 / 0.74 s | 1,964 / 15 ms | 2,031 / 16 ms | 3 / 0 |
| First floor, 3 entries | 19.51 / 11.16 s | 261 / 26 ms | 1,128 / 54 ms | 221 / 2 |
| Later floors, 15 portals | 8.47 / 7.19 s | 65 / 24 ms | 367 / 134 ms | 201 / 6 |
| All 18 floor loads | 9.29 / 8.12 s | 129 / 24 ms | 1,128 / 134 ms | 422 / 8 |

Two updated frames exceeded 100 ms in the first pair. Drawing the first batch of Ruins scenery took 130 ms. One frame during final arena pool construction took 134 ms. The two later full runs each stayed under 60 ms across all six floor loads. The script reported no errors in the updated runs. The previous pack logged a rendering error while shutting down.

The repeat pair reused each build's third game folder. Other process counts were 4 to 4 for each run. Pressing Play immediately reached the Hall in 2.16 s instead of 12.77 s. The repeat starts the menu earlier and can finish the Hall under the Play cover. Wispwood took 12.01 s, the Belfry 6.81 s and the Market 7.19 s. The longest of those three loads' frames was 48.66 ms. The previous pack had 71 frames above 50 ms across them. The updated pack had none.

The script takes its first Hall measurement on the third frame of the interactive menu. The frame traces include 36 frames after entering the Hall, 30 on the roster and 40 after each new level is visible. The elapsed times for these sections therefore include a little additional time after arrival. The separate [comparison video](../../../build/Loading-090-Comparison.mp4) aligns Play, Engineer confirmation and the boss portal. Its timer stops at the first full reveal. During those takes Play took 2.25 s before and 0.54 s after. Wispwood took 20.62 s and 11.81 s. The Silent Belfry took 9.24 s and 6.80 s. The video samples both recordings at 30 frames per second in real time. Frame capture adds overhead, so these takes are excluded from the tables.

A separate 1080p Engineer pass at 60 FPS with recording off reopened the roster before taking the portal. Its longest frames were 20.6 ms for the Hall, 38.8 ms for Wispwood, 33.4 ms for the Belfry and 33.2 ms for the Market. The trace is `build/load-select-final.json`.

### Checking the Windows release library

The Engineer took all six transitions in an instrumented copy of the exact export, then repeated them using the same profile. The release executable, data pack and DLL hashes matched the table above. This test used the unlocked playtest roster. It shares the same room and portal logic with the paired tests. Its timings are separate.

| Visit | Hall | Wispwood | Silent Belfry | Hanging Market | Ruins | Starfall | Hollow Crown |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh profile, longest frame in ms | 12 | 62 | 40 | 41 | 45 | 45 | 139 |
| Repeat, longest frame in ms | 46 | 45 | 38 | 37 | 40 | 44 | 36 |

The slowest frame came during the render step while the final causeway was being built. It did not repeat. The final arena wait went from 17.4 s to 6.2 s. The traces are `build/load-export-engineer.json` and `build/load-export-repeat.json`.

The Duelist took the other route at 60 FPS using `-Standalone -CharacterPlaytest -Hero blade -Seed 19 -RepeatFloors 6 -Cap 60 -AllowBusy`. That covers Frozen Shore, Starfall, Silent Belfry, Night Rocks, Red Canyon and the Hollow Crown. Its longest floor frames were 57 ms fresh and 61 ms on repeat. The two Hall entries were 1.12 and 2.42 seconds, including the 36 frames after reveal. See `build/transition-checks/20261221-142155-483`. Across all 24 Engineer and Duelist floor loads, six of 19,843 rendered frames exceeded 50 ms. One of those exceeded 100 ms. The two heroes used different frame caps.

The editor runner also exercised a 30 FPS limit with the Summoner. Median frame time was 33.3 ms from Play to the Hall and during the first floor. The longest frames were 38 ms and 77 ms respectively. See `build/transition-checks/20261221-142504-813`.

### Additional checks

Across the loading pass, 443 distinct tests passed in 61 suites. The 440-test run was followed by targeted runs of 43, 48 and 32 tests covering the handoff and timeout refinements. Checks included changed unlocks and wardrobe state, leaving the Hall, interrupted loads, Continue, obsolete saves, held workers, reduced motion and current campaign seeds. One repeatable floor per biome had the same simulation signature, placement list, wall layout, kit triangle count and node count as before. The exporter verified all 38 enemy pose tables and included 341 Vulkan shader groups. The game content manifest covered 704 files. The export smoke test found all 206 audio cues and all three new encounters.

Both the editor test and the instrumented Windows copy report an ObjectDB cleanup warning on exit. In all three updated runs the live node count returned to 127 between each pair of floors. That checks scene retirement, but cannot rule out other resource retention. The separate content manifest tool also reports resources in use on exit. Neither warning appeared in the installed game smoke test. These measurements do not certify all hardware, combat performance or a complete release.
