# Zero Depth

An isometric action roguelike in Godot 4.8. Choose the Keeper, Duelist, Summoner or Engineer. Build a deck of attacks and spells, fight through five floors drawn from eight regions, then take the Ascension portal to try another route.

**v0.14.1 · Godot 4.8 Boost loading improvements**

The development branch uses Godot 4.8 stable with adaptive loading, deferred shader preparation and paced texture uploads in Windows Boost. The game version is still 0.14.1. See the [4.8 setup and validation guide](docs/boost/GODOT_4_8.md) and [development handoff](AGENTS.md).

[Development and release guide](docs/boost/README.md) · [Earlier 4.7.2 measurements and limitations](docs/boost/MEASUREMENTS.md) · [What changed](docs/patch-notes/v0.14.1.md)

Boost batches simulation and visual work, prepares expensive effects during loading and fixes missing walls after portals and restarts. Windows Boost uses a custom release template and a separate save profile.

**Local art preview · Boost 0.14.1**

The [eight-phase visual plan](docs/art/VISUAL_ROADMAP.md) and [art preview guide](docs/art/ART_PREVIEW.md) describe the playable review build for all eight biomes. F5 runs the combined look. Use F6 on `src/app/art_review.tscn` to choose visual layers. The optional Windows preview export keeps a separate profile. The editor and normal 4.8 player share `%APPDATA%\Zero Depth 090 Boost`. The preview export uses `%APPDATA%\Zero Depth Studio Preview`.

**Previous milestone · 0.14.0**

The Trials add a separate endless Keeper run. Six visual revisions bring the combat effects, Frozen Shore, the Ruins wreck and the animated title closer to the art studies.

[Patch notes](docs/patch-notes/README.md) · [Plan](docs/roadmap/v0.14.0/PLAN.md) · [Checks](docs/roadmap/v0.14.0/PROGRESS.md) · [Playtest](docs/roadmap/v0.14.0/PLAYTEST.md)

Windows · Mouse and keyboard or controller · English and Spanish

## Explore this version

[The Trials](docs/design/THE_TRIALS.md) · [Windows playtest launcher](Play-The-Trials.cmd) · [Art Direction Hall](docs/art/hall/index.html) · [Six visual comparisons](docs/art/hall/v014/README.md#six-comparisons) · [Trial spell library](docs/art/hall/index.html#casts)

Open the Hall and the comparisons locally in a browser. In the campaign hall, collect the Keystone and knock on the empty pedestal three times. Wait for the discovery message to clear and interact once more to enter The Trials.

## Run

Open `project.godot` in the matching editor and press F5 after import. Build the native library first on a fresh checkout.

Use Godot 4.8 stable, as pinned in `scripts/setup_toolchain.sh`. The simulation runs its hot loops in C++. **Build the native library** once per checkout. It needs Python 3 with SCons (`pip install -r native/requirements.txt`), git, and Visual Studio's C++ x64
tools on Windows, GCC on Linux or Xcode Command Line Tools on macOS ([`native/README.md`](native/README.md)).
On macOS, use a terminal matching the editor's architecture and set
`export GODOT=/Applications/Godot.app/Contents/MacOS/Godot` before running these commands.

```bash
bash scripts/native/ensure.sh                          # build the library (debug), then import
"${GODOT:-godot}" --path .                            # play
```

For Metal shader precompilation and particle and audio cleanup on Apple Silicon, see the [project-local Mac editor](docs/macos/README.md).

On Windows, run Bash scripts from Git Bash and Godot natively. Set `GODOT` and `GODOT_CONSOLE` to the same 4.8 console executable as shown in [the Windows setup](docs/boost/GODOT_4_8.md). [`CLAUDE.md`](CLAUDE.md) has the full list of
commands.

## Test

- Run `gdformat --check src scripts tests && gdlint src scripts tests`, then test the affected folders and the end-to-end paths that reach your change.
- After merging branches, run `bash scripts/ci/seams.sh` to check how the changes work together.
- Run `bash scripts/ci/gut_shard.sh pr` for the nine GUT files selected for pull requests. Configurable seed loops use up to 200 seeds by default. Manual Verify uses the full count.

## Windows Boost export

Follow [the template setup](docs/boost/README.md) and run `pwsh -File scripts/export_boost.ps1 -GodotBin <path-to-Godot-console>`. Use `build/parallel` for the Boost player. Keep its three binaries and safe launcher together. The standard export below uses the stock template.

## Standard Windows export

```bash
bash scripts/native/ensure.sh all                      # build both libraries, register and import
bash scripts/native/check_release.sh                   # the release library gives the recorded native results
pwsh -File scripts/export_windows.ps1                  # export (PowerShell; Godot 4.8 export templates)
```

`export_windows.ps1` writes `build/windows/game_windows_x86_64.zip` (`game.exe`, `game.pck` and the release native
library beside them) and `SHA256SUMS.txt`. A player needs nothing else: unzip and run `game.exe`.

## CI

[Verify](.github/workflows/verify.yml) runs on Ubuntu. Select the branch under **Actions → Verify → Run workflow** to run the full suite before release.

| Trigger | Checks |
|---|---|
| Pull request into `main` | Lint and format changed GDScripts under `src`, `scripts` and `tests`. Check the Godot and GUT versions, import, native debug and release fixtures, real-time hitch recovery and two identical 20-seed runs. Compare the exported pack with the same revision’s content manifest and seed 1 result. Run the essential GUT files in one process. |
| Manual Verify | Run the shared engine checks, full lint, the informational benchmark and detailed export checks. Cover every GUT test file exactly once across fourteen parallel shards with extended seeds. The passing total must reach `tests/MIN_TEST_COUNT`. List the shard names with `bash scripts/ci/gut_shard.sh --matrix`. |

[Windows](.github/workflows/windows.yml) and [Shots](.github/workflows/shots.yml) run on pushes to `main` and by manual dispatch. Windows builds both native targets with MSVC, checks replay goldens and native results, then exports, audits and uploads the standard Windows release zip. Shots uses software rendering on Ubuntu to capture the galleries and the English and Spanish tours.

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
