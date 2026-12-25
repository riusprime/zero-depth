# Zero Depth 0.14.1 Boost

Boost is the default development baseline on `main`. Follow the [session checklist](../../AGENTS.md) for every new branch. Continue from current sources even when the version number changes. The v0.14.1 tag is a reference for reproducing this release.

## Handoff between versions

- A merge updates the Git sources. Pull those changes into your development checkout before starting a new task. Keep the existing player's folder intact until its replacement has been packaged and checked.
- For each handoff, record the source commit, Godot version, native build and template used, asset regeneration steps and checks still outstanding. Separate editor results, standard Windows CI artifacts and Windows Boost exports. Only the last uses the custom release path described here.
- Review older contributions for accidental reversions to the stock export preset, missing extension registration, synchronous loading or changes to the order in which walls are collected and attached. Check the build matrix below whenever dependencies change.

## Release provenance

The wall-fixed candidate was called v15mt in the local audit. Version 0.14.1 adds the version metadata and bilingual What's New entry to that build. The release pack retained every gameplay and rendering resource from that candidate. Its changed existing entry is project.binary and the two new entries are the patch note and its remap.

## What to open

- **Play on Windows x64** by starting ZeroDepth.exe beside ZeroDepth.pck and zd_native.windows.template_release.x86_64.dll. Keep the files from the same export. Play Safe.cmd passes `--render-thread safe` to the same executable. It shares the Boost profile.
- **Develop in the delivered Project folder** by importing project.godot in Godot 4.7.2 stable and pressing F5. The supplied Windows DLLs support this. Let the initial import complete before opening scenes. Restart the editor after replacing either DLL.
- **Develop from Git** by following [native setup](../../native/README.md). Install Python and the pinned SCons requirements, Visual Studio x64 C++ tools on Windows, Git Bash and matching Godot templates. With the Godot console executable available as godot, run `bash scripts/native/build.sh all` then `bash scripts/native/ensure.sh`. Bindings are pinned in native/GODOT_CPP_COMMIT. The generated extension descriptor, native libraries, editor imports, pose tables and engine executable are local products excluded from Git. A clean checkout needs them rebuilt or supplied. C++ is required.
- **Save data** lives in `%APPDATA%\Zero Depth 090 Boost` on Windows. The editor and default Boost player share it. The numbered encounter launchers use separate profiles. Keep a private APPDATA and LOCALAPPDATA for automation and never use a player's run.save as disposable input.

## What changes when you make a new version?

The installed executable is a custom engine template. The PCK is a snapshot of the exported game. The DLL contains compiled game code. Editing the project changes future editor runs. It cannot update a previously distributed player. Re-export each release into a separate staging location and ship the matching set together.

| Change | Before editor play | Before shipping |
| --- | --- | --- |
| Scripts, scenes, parameters, localization, UI or art | Save and let Godot import changed assets | Re-export the PCK with the same compatible template and DLL |
| Native source, headers, class registration, bindings or extension API | Close the editor, rebuild debug and release, register the extension, reopen | Ship the rebuilt release DLL with the corresponding scripts and pack |
| Enemy rig or clip changes | Check mesh and skeleton compatibility | Re-bake poses. The Boost export helper does this each time |
| Imported scenery or detail policy | Validate the original and simplified geometry | Regenerate detail_kit.res using the commands below |
| New materials, effects or shader variants | Check the first encounter and repeated use | Refresh the Vulkan recording when coverage changes and review the export counts |
| Godot upgrade or rendering patches | Review extension compatibility and pin changes first | Rebase the five patches, rebuild the template and native pair, refresh shader and pose data and validate the exported player |
| Version string alone | Update config/version, both Windows file and product version pairs and patch notes | Re-export. The pinned Windows executable may have the same binary hash even when the game version changes |

## How to export

1. Obtain the pinned template from the supplied local Project/build/templates or copy the standalone 0.14.1 ZeroDepth.exe after verifying its SHA-256 against godot-template.json. The PCK is separate, so that exact executable is reusable. Alternatively build it using [the engine recipe](engine/Build.txt). The five patches and [recorded hashes](engine/godot-template.json) are adjacent to the recipe. Check `git rev-parse HEAD` against ed1daf0bf001b61586d9930840f2f1394092c079 in a separate clean Godot tree. Keep the template at build/templates/ZeroDepth.exe. Leave the stock editor alone.
2. Run the following in PowerShell from the project root using the actual console executable path.

```powershell
$godot = 'C:\Tools\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . -s res://scripts/content/build_patch_notes.gd
pwsh -File scripts/export_boost.ps1 -GodotBin $godot
```

3. Review the export log. This baseline includes 38 pose tables and 648 precompiled Vulkan shader groups. Investigate missing data, script errors or native loading errors. The helper sets ZERO_DEPTH_BAKED_POSES=1 for the export, verifies the executable and DLL against its inputs and writes to build/parallel. Exporting from the GUI requires the same environment variable and freshly baked tables. The Windows Desktop preset and existing Windows CI job use the stock path. A passing stock build cannot establish Boost rendering performance.
4. Stage only the executable, matching PCK, release DLL and launcher, plus the required Godot and godot-cpp license notices and player instructions. Keep override.cfg, project.godot, test drivers, personal saves and local caches out of the player. Add optional encounter copies only from clean compatible fixtures. Verify the archive contents, hash the files and keep a rollback copy before updating an installation. The local play ZIP includes those extras.
5. For a version bump edit docs/patch-notes/vX.Y.Z.md and its .es.md counterpart, update the index, run the generator above and commit the resulting data/patch_notes resource. Keep old audit measurements labeled with their actual revision.

## Where the frame time goes

- **Simulation at 60 Hz.** SimDriver can advance several ticks before a render. World and its stores own the deterministic state. ZdWorld batches collision, navigation, movement and queries. Derived spatial state must follow movement, radii, grid edits, compaction and restore boundaries. Reusing an index after movement risks different targets. Keep the original iteration order, exact distance checks, ties, cooldown phases and random draws.
- **Cheap empty cases.** ItemEffects and Engines check packed columns before entering script loops. An active burn still scans forward because Wildfire can ignite a later actor during that very pass. Bleed timing follows movement. Contact expiry uses the earliest deadline in step_cache. Forms compare slots, ownership, levels, locks, constellation, loop and overlevel context before reuse. Pickup broad-phase rejection in zd_queries.cpp leaves exact collection order and reach checks in script. No blanket reduction in tick frequency is safe for impacts, dash, entry or overlap checks.
- **Presentation once per rendered frame.** LatchedReader keeps single-tick signals across catch-up ticks. ZdCrowd writes batched instance data. ZdEffects handles presentation geometry and projectile/ember output. ZdVisibility indexes walls for camera occlusion. Rebuild that index when walls or camera pitch change. Keep render state separate from damage and simulation visibility. HUD cooldowns and layered effects should dirty only the displays that change.
- **Loading and first use.** FloorAssembly overlaps the CPU dressing plan with pools and icons. ViewBuildQueue budgets attachments over frames while the cover draws. PipelinePace and ShaderWarmup spread first draws and preparation. Retain the direct synchronous setup used by tools. Keep scene-tree changes on the owner thread. Avoid resource loading from worker-pool tasks where the asset job uses its own thread.
- **Wall regression.** A newer pool task waiting on an older unfinished one can return ERR_BUSY. Previously this let the level mount an empty geometry dictionary while collisions remained. The owner now adopts the original task, polls readiness across frames and collects it once before attach. Keep this invariant in both step and run_all. The extra wait belongs behind the loading cover. Never force hidden rooms visible to mask an incomplete build.
- **Renderer.** Windows Boost enables zd_parallel with the custom 4.7.2 release template. Its separate render thread is experimental. The patch set covers render scheduling, queued image ownership, device shutdown, particle visibility and motion-vector shader setup. It retains Vulkan and OpenGL and omits D3D12. Play Safe changes threading but keeps the patched template. Some warmup work trades startup time for fewer stalls during combat.

## Refreshing generated assets

For replacement shader recordings inspect scripts/prepare_windows_shaders.ps1 and run it on Windows Vulkan with the matching editor and DLL. Pass -GodotBin and -PresetName "Windows Boost". Keep only the portable shader archive under addons/transition_shaders. Never commit a machine's driver pipeline cache. Different hardware may still compile pipelines.

For scenery use Godot 4.7.2 and Blender 5.2 in a prepared checkout. Retain the source kit for materials, fallback and comparison. Start a player with `-- --original-scenery` to compare original geometry.

```bash
godot --headless --path . -s res://scripts/assets/bake_pose_tables.gd
godot --headless --path . -s res://scripts/assets/bake_stage_meshes.gd -- extract --original-scenery
blender --background --factory-startup --disable-autoexec --threads 4 --python-exit-code 1 --python scripts/assets/simplify_stage.py -- 1.0
godot --headless --path . -s res://scripts/assets/bake_stage_meshes.gd -- pack --original-scenery
```

## Validation and limits

See [measurements and regression cases](MEASUREMENTS.md). Prefer exact local checks for the affected subsystem. Keep release checks separate from the editor, accelerated replays and debug overlays. Record the seed, hero, floor, tick window, build hashes, renderer, settings, cache state and the actual time spent in play. Preserve reports, source changes and the small inputs needed to diagnose failures. Retire duplicated exports and regenerable test caches once the delivery is verified.
