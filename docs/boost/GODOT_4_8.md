# Developing Zero Depth with Godot 4.8

The main project uses Godot 4.8 stable. The migration and both loading passes were built on game commit `fb3c0d06`. This engine update keeps game version 0.14.1 and the existing save layout.

## Open the project

Open **project.godot** from the repository root in Godot 4.8 stable. Complete the native setup below before the first import. Wait for import to finish before F5. Close Godot before replacing a library. The Windows Boost player in `build/parallel` picks up changes only after a new export.

| Component | 4.8 target |
| --- | --- |
| Editor | [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/) standard x64, `4.8.stable.official.6b1d9928d` |
| Renderer | Forward+ Vulkan. The editor runs in safe mode. Windows Boost selects `zd_parallel` and the separate render thread. Play Safe.cmd overrides this for diagnosis. |
| Desktop templates | Official stable templates matching 4.8. The setup action uses the three-part version `4.8.0` where required. |
| Windows Boost | [Patched engine](engine/Build.txt) built from the same commit, `4.8.stable.custom_build.6b1d9928d`. Verify [template and patch hashes](engine/godot-template.json). |
| Native | Pinned godot-cpp and the 4.8 API dump in `native/api`. Build x86_64 debug and release libraries and generate the extension descriptor. |
| Test framework | Vendored GUT 9.7.1. Preserve the existing simulation and save fixtures. |
| Windows saves | `%APPDATA%\Zero Depth 090 Boost` for F5 and the regular player. The art export uses `%APPDATA%\Zero Depth Studio Preview`. |

Follow [the Windows delivery and private profile guide](PLAYTESTS.md) for all local game builds. Keep the existing Boost profile and the separate Studio Preview profile. A normal install needs no save conversion. Private comparison profiles stay separate and are never copied over a player’s progress. Use disposable APPDATA and LOCALAPPDATA paths for tests. The original legacy importer still copies a pre-name profile only when no current profile or run exists.

## Local art review and test launchers

The main game, character trials and Studio are available from the repository. The optional [Keeper](../../Play-Keeper.cmd) and biome study launchers require local review files under `scripts/shots/atelier_02` or `scripts/shots/biome_trial`. Personal art studies, videos and raw modeling sources are outside the build prerequisites.

## Fresh checkout

Follow the [development checklist](../../AGENTS.md) and branch from current `origin/main`. The original v0.14.1 release tag predates this engine change.

Install the standard editor, corresponding export templates, Git with Git Bash, Python, the [pinned SCons requirement](../../native/requirements.txt) and the Visual Studio x64 C++ workload with a Windows SDK. Keep the console and windowed executables together. Set the example paths below to your installation.

Run these commands in Git Bash from the project root. The native [build instructions](../../native/README.md) cover compiler setup and troubleshooting. The native import helper registers the extension before the first editor scan and retains each pass log under `build`. Run the release check with the editor closed since it temporarily redirects the generated extension descriptor.

```bash
export GODOT="C:/Tools/Godot/4.8/Godot_v4.8-stable_win64_console.exe"
export GODOT_CONSOLE="$GODOT"
"$GODOT" --version
python -m pip install -r native/requirements.txt
bash scripts/native/build.sh all
ZD_NATIVE_PREBUILT=1 bash scripts/native/ensure.sh
"$GODOT" --headless --path . -s scripts/checks/native_fixtures.gd
bash scripts/native/check_release.sh
```

To refresh the native API on a future engine change, run the pinned editor with `--headless --dump-extension-api` in an empty directory and compare the dump to `native/api/extension_api.json` before updating. Check the descriptor compatibility minimum, bindings pin, workflows, setup scripts, launchers, custom patches and export guards together. Regenerate the DLLs, imports, pose tables and Vulkan archives. Leave raw source art under its existing import exclusions.

## Scenery after an importer change

Run the following only when rebuilding scenery. This checkout includes the refreshed `src/presentation/world_view/detail_kit.res`. The shipped GLBs stayed unchanged, but 4.8 imported 15 of 27 models with different vertex counts. The old library therefore failed the source geometry checks. Several walls used the fallback material and some scatter lost its painted shading.

Use the actual 4.8 import with both native targets available. From the project root in PowerShell, check that each command exits successfully before continuing. Adjust the Blender path for your machine.

```powershell
$GodotBin = (Resolve-Path 'C:/Tools/Godot/4.8/Godot_v4.8-stable_win64_console.exe').Path
$Blender = 'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe'
& $GodotBin --headless --path . -s res://scripts/assets/bake_stage_meshes.gd -- extract --original-scenery
& $Blender --background --factory-startup --disable-autoexec --threads 4 --python-exit-code 1 --python scripts/assets/simplify_stage.py -- 1.0
& $GodotBin --headless --path . -s res://scripts/assets/bake_stage_meshes.gd -- pack --original-scenery
```

The port used Blender 5.2.2 LTS. The normalized input had 181,039 triangles and the 27 reduced meshes had 45,996. The comparison includes checks for bounds, normals, UVs, colors and cover fading. Keep the vertex and index guards in `KitModels._add_detail`. The `shade` mode refreshes lighting on existing reduced meshes. A changed import calls for the full extraction and packing pass above.

Reopen the project and run the original stage tests. For example, from PowerShell after import, use a temporary profile and the console executable defined above.

```powershell
$checks = 'test_stage_cover','test_stage_detail','test_stage_ground' | ForEach-Object { "res://tests/unit/presentation/$_.gd" }
& $GodotBin --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd "-gtest=$($checks -join ',')" -gexit
```

Check painted covers in a Ruins encounter, then record the shader groups and export again. Keep the generated `.full`, `.reduced` and tool logs under `build` out of Git.

## Vulkan recording

Run in PowerShell from the project root after the imports and both native builds. Use a Windows Vulkan machine. A normal export can reuse the matching pair of archives checked into the project. Re-record after changes to the engine, shaders or material variants.

```powershell
$GodotBin = (Resolve-Path 'C:/Tools/Godot/4.8/Godot_v4.8-stable_win64_console.exe').Path
& $GodotBin --version
pwsh -NoProfile -File scripts/prepare_windows_shaders.ps1 -GodotBin $GodotBin -PresetName 'Windows Boost'
```

Add `-StageOnly` to inspect the output under `build/shader-recording` before replacing the pair. Keep the base and art archives from the same build. The engine revision is part of their filenames. Renaming older bytecode will not make it compatible. Exclude machine-specific driver and pipeline caches. Clear `ZERO_DEPTH_RECORD_SHADERS` before exporting a playable build.

The stock editor can miss material variants that appear in a Windows release with the patched renderer. After the last recorded scene, `prepare_windows_shaders.ps1` checks the existing archives for the same engine revision. The art pass retains groups missing from the new recording. A same-name group with different bytes stops the job so the variants can be inspected. A new engine starts without an earlier pair. Use `-FreshInventory -StageOnly` when deliberately auditing removals, then compare both group lists before installing. The retention checks run without the GPU.

```powershell
pwsh -NoProfile -File scripts/checks/check_shader_retention.ps1
```

Launch a freshly exported Boost player with a private empty profile. Exercise the title, all heroes, both gates, combat and death restart. Inspect the profile’s `shader_cache` directory for new `*.vulkan.cache` files. Validate any missing portable groups against a second independent capture on the same engine. Rebuild the art archive from the augmented recording, verify both ZIP inventories and repeat the fresh-profile check. Keep `vulkan/pipelines.*` out of the archives.

## Loading and shutdown

The stock Forward+ editor primes a small TAA viewport before the first material loads. The patched Boost renderer selects the motion shader group during initialization. F5 and Play Safe keep using the normal game settings.

Godot 4.8 [loads cached shader variants on its worker pool](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_rd/shader_rd.cpp#L624-L703). During direct scene teardown the model reader now receives the same stop signal as a window close. If the main thread owns rendering, it flushes outstanding renderer commands while waiting for an active asset reader. The effect warmer collects only scene reads already in flight. Normal frame-by-frame polling and the simulation remain unchanged.

On a warm launch the title can lift before model and effect preparation finishes. Check an early quit during this interval as well as a normal close after the menu is idle. Use `-- --perf-log=light` to distinguish `zd_boot` from `zd_boot_tail`.

## Keeping loading smooth

Windows Boost includes both loading passes. Apply all six patches in the [template recipe](engine/Build.txt). The stock editor exercises the GDScript path. Test render scheduling and upload behavior using the release player.

During a covered build, `BuildBudget` starts with 5 ms for construction and 2.5 ms for jobs that submit rendering work. The queue considers the time left in the frame and the previous cost of a repeated job. It grows after two steady samples, backs off on pressure and holds an expensive submission for at most two successive steps. It allows for the FPS limit and display cadence. The render callback samples command delay. A late callback alone cannot identify GPU work or a particular shader. Track `view_pressure_frames`, `view_render_lag_peak` and `view_longest_after:…` alongside actual frame intervals. Keep the sync and asynchronous build order identical.

The tuned template keeps large initial background RGBA8 uploads on a queue in the graphics family. Each worker can have one 8 MiB strip in flight. Validate the full mip chain and confirm the cover keeps moving during a first restart with a Stone Sentinel. When investigating queue ownership, see [Vulkan synchronization](https://docs.vulkan.org/spec/latest/chapters/synchronization.html#synchronization-queue-transfers). Keep driver and script working-set measurements separate.

In this copy the first covered floor requests a fixed set of effect programs in small groups. `floor_programs.gd` lists 26 texture-free material styles for the hall and roster, including eight that recur during play. The first floor adds another 34 samples. This keeps the 42 recurring floor programs alive across doors and restarts. The three textured plaza materials remain with `HubView`. Add a style only after observing the same generated program disappear and return on multiple floor changes. An unlisted material still works. Use `FxTextures.shader` for constant code. Keep fades, tints, glow, textures and other changing state on the owning material. Avoid keys derived from arbitrary player data or the current seed.

Before attaching Main, the splash joins the worker that read the menu assets. Load the default theme in Main._ready. Its font subscribes to changes through the [4.8 resource loader](https://github.com/godotengine/godot/blob/4.8-stable/core/io/resource_loader.cpp#L1124-L1146). Loading this theme on a worker can block shutdown when the main thread waits for that worker and can no longer process the subscription. It registers one small group of materials per draw. On a direct quit, collect outstanding audio reads, release the detached menu and discard all remaining jobs. Verify both the separate render thread and Play Safe after changing this order.

Keep the world plan, stage dressing and shard placement on their own tracked jobs. The renderer can execute jobs from Godot’s shared pool while waiting for a frame. A long geometry calculation on that pool can stop the loading cover. Publish worker results after the owner has joined the job. Keep scene attachment and freeing on the owner thread. Preserve the synchronous path for tools and the headless fallback. The graphics checks only estimate worker availability. They cannot guarantee that a GPU pipeline has finished.

When building procedural meshes, keep CPU arrays until the last transform or merge. `ShardMesh.baked_cluster` keeps those arrays only for one bake. `RuneBlade` appends the four layers to one target mesh. Reading the uploaded data back can stall all frames. Verify positions, indices, colors, UVs and tangent orientation when changing this path. Exercise two real portals, a curse altar, two death restarts and an early quit. Check wall visibility after every arrival. Compare a fresh profile and a returning profile separately, including the first input after loading and the tail of frame times in a recorded fight. A lower average load time can hide a long pause.

## Pull requests and manual checks

Verify runs the nine-file gameplay subset with `bash scripts/ci/gut_shard.sh pr` on pull requests. The [workflow](../../.github/workflows/verify.yml) runs the full fourteen-shard matrix on manual dispatch. The PR export check uses the current kernel smoke result for seed 1. The full export check uses the repository golden fixture. Both run inside the packed game.

## Export and verify

Follow the [Boost release checklist](README.md#how-to-export). The regular command exports to `build/parallel`. Use `-ArtPreview` for a separate `build/art-preview` export and confirm the preview profile message. Reserve `-AllowRuntimeShaders` for diagnostic builds while recordings are unavailable.

- Check both native targets against the original fixtures. Test save recovery and cross-version continuation on synthetic saves. Verify the release pack with the content manifest and unchanged golden world hash.
- Check normal and safe launches, Studio and a recorded busy room. Confirm wall visibility after two portals and after death and restart. Compare like-for-like release builds at the same resolution, settings and simulation tick. Separate cold launches, loading screens and active combat.
- Keep the existing fullscreen shortcut handling and input tests. The built-in 4.8 fullscreen shortcut is disabled in this project. The render-thread overrides are selected at startup.
- Rerun the Linux jobs and the Windows package checks before publishing. Retain the previous player and a backup of any progress you want to restore before testing rollback. The [4.7.2 measurements](MEASUREMENTS.md) remain historical evidence.

To reproduce older measurements, use a separate checkout with the corresponding engine, native libraries and template. Regenerate its own imports and run it with isolated user data.
