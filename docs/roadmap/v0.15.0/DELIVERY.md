# Release review and rollback

Use the [short playtest](PLAYTEST.md) to check a package. [Progress](PROGRESS.md) tracks what has passed and which checks remain. [The release notes](../../patch-notes/v0.15.0.md) and [Spanish edition](../../patch-notes/v0.15.0.es.md) describe what players will see.

## What moved together

The development branch is `feature/v0.15.0-long-run`. Its base is `5e927f655724122a6b3b4cd076188a1a71443fc4`, the production merge of the completed Godot 4.8 Boost migration. The existing campaign director belongs to this base. Preserve the matching Windows Boost template, native extension and profile migration guard.

| Group | Changes to inspect together | Evidence |
|---|---|---|
| Collection and UI | Painted icon resources, atlas mapping, EN/ES, HUD forecasts, pickups, history and recap | [Inventory](ART.md) and [interactions](INTERACTIONS.md) |
| Progression | Real attack intervals, HP returns, critical tiers, triggered timers, overlevels, offers, damage credit and save migration | [Build comparison](PROGRESSION.md) |
| Powers and shrine | Twelve standalone powers, ten combinations, action cues and costs, movement checks, Forge preview and free slot | [Powers](POWERS.md) and [recipes](../../design/FUSIONS.md) |
| Route and endings | Independent gate activation, Void selection, Deep payout, normal Floor 5 ending, Loop access, secret dash and Hall reveal | [Void](VOID.md) and [Hall](../../design/HALL_RETURN.md) |
| Enemies and world | Equipment and local combat changes for 14 families in eight regions, six ordinary Void natives, shared elites, Void elite and darker scenery | [Roster](REGIONS.md) and [model ledger](ASSETS.md) |
| Heart | Dedicated court, geometry and camera, staged attacks, Broken Anchors, single health bar, first-clear grant, save state, effects and score | [Design](ABYSS.md), [simulation](ABYSS_SIM.md) and [music](../../audio/MUSIC.md) |
| Release | Shader coverage, warmed views, packed poses, lightning cache, versions and playable examples | [Crowded combat](STRESS.md), [endurance](ENDURANCE.md) and [Boost](../../boost/GODOT_4_8.md) |

The shrine and three native bodies use the four approved paid meshes. Rift Ray, Hollow Bloom, Gloam Weaver, regional gear, the Heart and its broken court use local geometry. These are intentional game assets. No replacement model, web generation or additional purchase is queued. Bounty Hunter and a separate Starfall elite are outside this release.

## Restore an earlier player

1. Close the preview. Keep its folder, including its sibling **Preview Data**, until the comparison is complete. A numbered example has its own copy of the starting save. The regular preview campaign has a separate profile.
2. Launch the previous 4.8 version from its own intact directory with its matching executable, pack and native DLL. If using the original profile, keep the same pre-upgrade backup of both profile and run. A new run can replace Continue. Avoid feeding a run containing new card IDs, a fusion or a Heart state to an older executable.
3. When returning to this version, run **Play Preview.cmd** again. The safe rendering launcher uses the same preview profile. A fresh copy of the package under a different parent directory on D: gives a separate profile.

## Recover the source without disturbing ongoing work

Use a fresh D: folder with a complete repository containing the production merge. Verify the source bundle from that repository. The bundle contains the local release commits and requires the migration base. The following PowerShell example creates two separate source trees. Pick fresh names if either destination exists. It leaves the original working files intact.

```powershell
$base = '5e927f655724122a6b3b4cd076188a1a71443fc4'
$bundle = 'D:/zerodepth/Builds/0.15.0/ZeroDepth-0.15.0-source.bundle'
$repo = 'D:/zerodepth/ZeroDepth-015'
$comparison = 'D:/zerodepth/Review-4.8-source'
$restored = 'D:/zerodepth/Review-015-source'
git -C $repo cat-file -e "$base^{commit}"
if ($LASTEXITCODE) { throw 'Migration prerequisite missing' }
git -C $repo bundle verify $bundle
if ($LASTEXITCODE) { throw 'Source bundle failed validation' }
git -C $repo worktree add --detach $comparison $base
if ($LASTEXITCODE) { throw 'Use an available comparison directory' }
git -C $repo fetch $bundle refs/heads/feature/v0.15.0-long-run
if ($LASTEXITCODE) { throw 'Source bundle could not be opened' }
git -C $repo worktree add --detach $restored FETCH_HEAD
if ($LASTEXITCODE) { throw 'Use an available restore directory' }
git -C $restored diff --stat $base HEAD
```

Generated native binaries, import caches, private saves and the patched template stay outside Git. Follow the [4.8 setup](../../boost/GODOT_4_8.md) in each fresh tree, use an isolated D: profile and import twice before opening it. Compare the committed release tree with the delivery manifest. Keep engine, native extension and template versions together.

## Back out a single change

The [commit table](PROGRESS.md) locates the first changes for each group. It records development history. Some intermediate commits reference types or assets added later. Build the complete candidate first.

- For an independent fix, use a fresh branch in the restored worktree. Inspect `git show --stat <commit>`, then `git revert --no-commit <commit>` on that branch. Inspect the staged changes and run its focused tests before committing. Use a fresh clone for experiments when worktrees are unavailable.
- For a coupled feature, trace references to the affected definition, simulation, view, migration, translation and tests. Preserve stable historical IDs. Withdraw offers or entry routes first. Keep any logic required to finish a saved encounter or decode an owned item. Reverting just the resource or just the simulator can strand a run.
- For an art revision, keep the matching rig, animation keys and material together. Re-bake the pose tables, refresh the shader pair, check cold and warm starts and inspect the shipped player. Rebuild the pack after any gameplay or asset edit.
- Before accepting a rollback, run the focused save tests, full suite, both locales, the relevant jump-in examples and a fresh exported-player check. For a full rollback, use the intact migration source and earlier player as a pair.
