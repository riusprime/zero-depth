# Zero Depth

An isometric action roguelike in Godot 4.7.2. Choose the Keeper, Duelist, Summoner or Engineer. Build a deck of attacks and spells, fight through five floors drawn from eight regions, then take the Ascension portal to try another route.

**v0.14.1 · Boost**

All future versions build on Boost in `main`. Start new branches from the latest `origin/main`. Read the [agent handoff](AGENTS.md) before editing or exporting. The v0.14.1 tag captures the original release.

[Development and release guide](docs/boost/README.md) · [Measured performance and limitations](docs/boost/MEASUREMENTS.md) · [What changed](docs/patch-notes/v0.14.1.md)

Boost batches simulation and visual work, prepares expensive effects during loading and fixes missing walls after portals and restarts. Windows Boost uses a custom release template and a separate save profile.

**Local art preview · Boost 0.14.1**

The [eight-phase visual plan](docs/art/VISUAL_ROADMAP.md) and [art preview guide](docs/art/ART_PREVIEW.md) describe the playable review build for all eight biomes. F5 runs the combined look. Use F6 on `src/app/art_review.tscn` to choose visual layers. The optional Windows preview export keeps a separate profile. Regular editor runs still use the Boost save directory.

**Previous milestone · 0.14.0**

The Trials add a separate endless Keeper run. Six visual revisions bring the combat effects, Frozen Shore, the Ruins wreck and the animated title closer to the art studies.

[Patch notes](docs/patch-notes/README.md) · [Plan](docs/roadmap/v0.14.0/PLAN.md) · [Checks](docs/roadmap/v0.14.0/PROGRESS.md) · [Playtest](docs/roadmap/v0.14.0/PLAYTEST.md)

Windows · Mouse and keyboard or controller · English and Spanish

## Explore this version

[The Trials](docs/design/THE_TRIALS.md) · [Windows playtest launcher](Play-The-Trials.cmd) · [Art Direction Hall](docs/art/hall/index.html) · [Six visual comparisons](docs/art/hall/v014/README.md#six-comparisons) · [Trial spell library](docs/art/hall/index.html#casts)

Open the Hall and the comparisons locally in a browser. In the campaign hall, collect the Keystone and knock on the empty pedestal three times. Wait for the discovery message to clear and interact once more to enter The Trials.

## Run

Godot 4.7.2 (the version `scripts/setup_toolchain.sh` pins). The sim's hot loops are C++, so **the native library is
required**: without it the game and every test run stop with a message that says how to build it. Build it once per
checkout. It needs Python 3 with SCons (`pip install -r native/requirements.txt`), git, and Visual Studio's C++ x64
tools on Windows or gcc on Linux ([`native/README.md`](native/README.md)).

```bash
bash scripts/native/ensure.sh                          # build the library (debug), then import
godot --path .                                         # play
```

On Windows, run the bash scripts from Git Bash and Godot natively. [`CLAUDE.md`](CLAUDE.md) has the full list of
commands.

## Test

- **A change:** lint (`gdformat --check src scripts tests && gdlint src scripts tests`), the test folders it touched
  and the e2e tests that reach it.
- **After merging branches:** `bash scripts/ci/seams.sh`, the tests where separate changes meet.
- **The full suite** runs once per version, on GitHub, in the PR into `main`, as six parallel shards
  (`bash scripts/ci/gut_shard.sh <shard>` runs one locally).

## Windows Boost export

Follow [the template setup](docs/boost/README.md) and run `pwsh -File scripts/export_boost.ps1 -GodotBin <path-to-Godot-console>`. Use build/parallel for the Boost player.

## Standard Windows export

```bash
bash scripts/native/build.sh all                       # the debug and the release library
bash scripts/native/check_release.sh                   # the release library gives the recorded native results
pwsh -File scripts/export_windows.ps1                  # export (PowerShell; Godot 4.7.2 export templates)
```

`export_windows.ps1` writes `build/windows/game_windows_x86_64.zip` (`game.exe`, `game.pck` and the release native
library beside them) and `SHA256SUMS.txt`. A player needs nothing else: unzip and run `game.exe`.

## CI

In `.github/workflows/`:
- **Verify on PRs into `main`** checks changed GDScripts, Godot and GUT versions, import, native debug and release
  fixtures, hitch recovery and two identical 20-seed runs. It checks the exported pack against this revision and runs
  the essential GUT files in one process. Run that subset locally with `bash scripts/ci/gut_shard.sh pr`.
- **Extended Verify** runs from **Actions → Verify → Run workflow**. Select the branch to test. This runs full lint,
  the shared checks, the benchmark, the detailed export checks and all GUT shards with extended seeds. Each test
  file must appear exactly once and the passing total must reach `tests/MIN_TEST_COUNT`. Run this before release.
- **Windows** (each push to `main`, or by hand): the native library built with MSVC, the golden replays and native
  results (cross-OS determinism), the release library checked, the release export, a zip audit (no tests, docs or
  scripts inside; the release library present), and the zip uploaded as an artifact for playtests.
- **Shots** (each push to `main`, or by hand; ubuntu, software renderer): the galleries and the screenshot tour in
  English and Spanish, uploaded as an artifact.

## Docs

| Start with | |
|---|---|
| [`CLAUDE.md`](CLAUDE.md) | How work is done here (read first, every session) |
| [`docs/roadmap/ROADMAP.md`](docs/roadmap/ROADMAP.md) | Versions, exit gates, release checklist |
| [`docs/design/GAME_BLUEPRINT.md`](docs/design/GAME_BLUEPRINT.md) | The game design |
| [`docs/LESSONS.md`](docs/LESSONS.md) | Lessons from the owner's previous game and the rules they became |
| [`docs/architecture/`](docs/architecture/) | Locked decisions, architecture, sim, content, presentation, tests |
| [`docs/architecture/NATIVE_CORE.md`](docs/architecture/NATIVE_CORE.md) | The native (C++) core |
| [`docs/OWNER_TODO.md`](docs/OWNER_TODO.md) | Everything waiting on the owner |
| [`docs/patch-notes/`](docs/patch-notes/README.md) | What changed in each version |
