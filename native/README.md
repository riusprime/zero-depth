# The native library (GDExtension)

The sim's hot loops are C++, and only C++: since v0.11.1 step 54b there is no GDScript version of them. The library is
loaded by `native/zd_native.gdextension`, which the build writes from the tracked `zd_native.gdextension.in` (a
tracked `.gdextension` without its library would make Godot print an import `ERROR` on every machine). It registers four classes in Boost:
- **`ZdEffects`** batches ability surfaces and visual effects without mutating combat.
- **`ZdVisibility`** handles camera occlusion using a presentation-only index. See the [Boost guide](../docs/boost/README.md).
- **`ZdWorld`**, the sim's native side: one per `World` (`World.native`). It keeps only caches derived from the world
  (the walls and solids with their grid, the direction tables, the per-kind table and the tuning, the nav grid) and
  runs the five kernels below, each one batched call a tick phase. Every hashed column stays in GDScript
  (`ActorStore`, `ProjectileStore`, `NavField.dist`); a kernel reads them by name and writes the ones it changed back
  as new arrays. So the snapshot never holds the native side, and a restore only sends the caches again.
- **`ZdCrowd`**, a presentation helper (the batched enemies' furniture and avatars). It is not part of the sim and
  keeps its GDScript writer beside it as the reference (`EnemyBatch.native`, its own switch; the frame probe's
  `--ab=no_native_crowd`).

**The library is required.** The game, every test run and every tool that builds a `World` need it. Build it once per
checkout (below); after that the scripts that run tests keep it current themselves.

## How a `World` gets its native side, and what happens without the library

- `World._init` calls `NativeWorld.make()` (`src/sim/world/native_world.gd`), which instantiates `ZdWorld` and sends
  it the direction tables. That file is the one place in `src/sim` allowed to name `ClassDB`, with exactly the calls
  `ClassDB.class_exists(CLASS)` and `ClassDB.instantiate(CLASS)` (`tests/arch/test_sim_purity.gd`; LOCKED_DECISIONS
  2026-11-11: instantiating the sim's own kernel is not a node, a clock, content loading, randomness or library
  trigonometry). No factory has to be installed first: a `World` made anywhere (the game, a GUT test, a tool script)
  gets its native side.
- A `NavField` used on its own (the test bots' path fields) floods on a native side of its own, made the same way the
  first time it floods.
- **Without the library** the class is missing: `NativeWorld.make()` returns null and prints one error,
  `NativeWorld.MISSING` (how to build it), once a process. Then:
  - **the game** (`Main._ready` through `NativeCheck.passes`) stops its start, shows the message in a dialog when there
    is a display, and quits with exit code 1;
  - **a GUT run** stops before its first test with that error and exit code 1 (the pre-run hook
    `tests/support/native_required_hook.gd`, set in `res://.gutconfig.json`);
  - **a tool script** that checks (`scripts/checks/horde_phases.gd`, `shot_phases.gd`, `native_fixtures.gd`, the
    benches, the fixture generator) prints the error and exits 1; any other `World` prints it once and its `step()`
    only counts ticks. Nothing silently runs a different sim.

## Build and verify with Godot 4.8

Use the official Godot 4.8 stable editor for this checkout. The descriptor sets a minimum of 4.8. Keep each project's
API dump, generated descriptor and native libraries together. Close the editor and player before rebuilding.

Run the commands below from the project root with Python 3 and Git. On Windows, use Git Bash and install
the Visual Studio C++ x64 tools. The helper uses `vswhere -prerelease -latest`
to find Visual Studio and reads the environment from `vcvars64.bat`. On Linux, use GCC and G++ from `build-essential`.

On macOS, install the Xcode Command Line Tools (`xcode-select --install`) and set
`export GODOT=/Applications/Godot.app/Contents/MacOS/Godot`. The build uses Apple Clang and targets the
architecture reported by `uname -m`. Use a native terminal with the arm64 editor on Apple Silicon or
the x86_64 editor on Intel. The resulting `.dylib` files are for the local architecture only.

Put the matching editor on `PATH` as `godot` or set `GODOT` to its absolute path. On Windows, use the console
executable `Godot_v4.8-stable_win64_console.exe` alongside its GUI executable. Check for
`4.8.stable.official.6b1d9928d` before importing. If the Windows editor is missing, see the [Boost guide](../docs/boost/README.md).

```bash
export GODOT="${GODOT:-godot}"
"$GODOT" --version
python -m pip install -r native/requirements.txt
bash scripts/native/build.sh all
ZD_NATIVE_PREBUILT=1 bash scripts/native/ensure.sh
"$GODOT" --headless --path . -s scripts/checks/native_fixtures.gd
bash scripts/native/check_release.sh
```

Use `python3` if that is the Python command in your environment. Ensure the pinned SCons executable is on `PATH`.
The first build fetches the bindings commit in `native/GODOT_CPP_COMMIT` and compiles over 1,000 generated files.
SCons caches reusable objects under `SCONS_CACHE`, which defaults to `~/.cache/zero-depth/scons`.

`build.sh` defaults to the debug library used by the editor and headless checks. `build.sh release` builds the
export library. Use `build.sh all` after changing the native source, bindings, engine or API. The build creates
`native/zd_native.gdextension` from the tracked `.in` file. Keep the generated descriptor and binaries out of Git.

For a fresh checkout, run `ensure.sh` before opening the editor. It calls `scripts/native/import.sh`, which writes
the extension path to `.godot/extension_list.cfg` only if that file is absent. This loads the library at startup
and avoids a first-scan shutdown crash observed on Windows. The helper leaves existing registration lists to Godot.
`ZD_NATIVE_PREBUILT=1` skips compilation and requires the debug library and generated descriptor.

A first import with no previous registration runs twice and preserves `build/import_1.log` and `build/import.log`.
An already registered checkout only needs one pass. Each pass stops on editor failure or a reported script or
engine error. Check that `res://native/zd_native.gdextension` appears in the registration list. Both fixture
commands should print `native_fixtures: ok`. Run the release check on its own because it temporarily redirects
the generated debug entries to the release library. It restores the descriptor on exit.

## The kernels (one batched call a tick phase)

| Phase | Kernel (`ZdWorld` method, file) | GDScript bridge | What GDScript still does with it |
|---|---|---|---|
| 3 nav | `nav_flood`, `nav_dist`, `nav_directions` (`zd_nav.*`) | `NativeNav` (`NavField.flood`) | the grid, its steps and the seeds (`NavField.build`, `_seeds`), the skip rule, `direction()` for the script rows; `flood_reference` is the oracle the tests compare with |
| 3 ai | `think`, `ai_intents_i/_f` (`zd_ai.*`) | `NativeAi.think` | applies the intents in row order: every random draw (`rng_enemy`: windup lengths, spells, a Sniper's next spot), the Mender's heal, the Rubble Warden's crust, the Star Warper's star and cancel; then thinks the script rows (bosses, elites, signatures, the Cinder Priest, eggs, dummies) |
| 5 move | `move` (`zd_ai.*`), then `resolve_actors` (`zd_collide.*`) | `NativeAi.move`, `NativeMove.resolve` | steers the script rows first; applies the charge trails; builds the body grid the GDScript rules read (`World.actors_near`, `enemies_near`) |
| 6 resolve | `strike`, `strike_out_i/_f` (`zd_strike.*`) | `NativeStrike.resolve` | applies the hits (`Damage.hit`), bolts, pattern waves and the hooked kinds' rules in row order; resolves the script rows |
| 6 proj | `sweep_shots`, `shot_events`, `shot_t`, `sweep_one` (`zd_shots.*`) | `NativeShots.sweep` | steers the projectiles that have a behaviour first; runs every contact through `ProjectileContacts` (damage, procs, pierce, bounce, the end hooks) |

Which kinds the native side runs is the per-kind table (`src/sim/ai/native_kind_table.gd`, read by `zd_kinds.h`):
NATIVE (from the table alone), HOOKED (the table plus a GDScript hook on an intent) or SCRIPT (GDScript runs the
row; the bodies still go through the native collision passes). How to add a kernel: the top of `zd_world.h`.

## Where things are

| What | Where |
|---|---|
| The library's code | `native/src/` (a `.gdignore` keeps Godot out): `zd_world.*` (the class, its caches and setup, the kernel slots), `zd_geom.*` (boxes, sweeps, the wall and body grids, the direction tables), `zd_columns.*` (store columns by name), `zd_kinds.h` (the per-kind table's layout), one pair per kernel: `zd_ai.*`, `zd_collide.*`, `zd_strike.*`, `zd_shots.*`, `zd_nav.*`; the presentation's `zd_crowd.*`, `zd_crowd_avatars.cpp`, `zd_avatar.*` (AvatarBase's shared code, the horde kinds and the Chargers), `zd_avatar_dispatch.cpp` (which class's code runs a slot), `zd_avatar_thrower.cpp` (the Stone Thrower), `zd_avatar_needle.cpp` (the Needle), `zd_legged_rig.*` (LeggedRig: the legs' reach), `zd_avatar_lurker.cpp` (the Rock Lurker), `zd_avatar_warden.cpp` (the Warden), `zd_avatar_sniper.cpp` (the Sniper), `zd_avatar_arc_caster.cpp` (the Arc Caster), `zd_avatar_lens.cpp` (the Lens Drone), `zd_avatar_bomb_drone.cpp` (the Bomb Drone), `zd_avatar_scrap_hound.cpp` (the Scrap Hound), `zd_avatar_kiln_beetle.cpp` (the Kiln Beetle), `zd_avatar_cinder_priest.cpp` (the Cinder Priest), `zd_avatar_frost_spitter.cpp` (the Frost Spitter), `zd_avatar_glacier_turtle.cpp` (the Glacier Turtle), `zd_avatar_wire_weaver.cpp` (the Wire Weaver), `zd_avatar_gravity_node.cpp` (the Gravity Node), `zd_avatar_star_warper.cpp` (the Star Warper); `register_types.cpp` |
| The GDScript side | `src/sim/world/native_world.gd` (the seam: `make`, the caches' sync), `native_ai.gd`, `native_move.gd`, `native_strike.gd`, `native_shots.gd`, `native_nav.gd` (the bridges), `src/sim/ai/native_kind_table.gd`, `src/app/native_check.gd` (the game's start) |
| The build | `native/SConstruct` (flags, the library), `scripts/native/build.sh` (bindings, compiler, cache), `scripts/native/ensure.sh` (build and register), `scripts/native/import.sh` (prepare and verify editor imports) |
| The bindings (godot-cpp) | fetched by `scripts/native/fetch_bindings.sh` into `native/godot-cpp/` (git-ignored) at the commit in `native/GODOT_CPP_COMMIT`. Not a submodule: every git worktree would need it initialised by hand |
| The engine's API description | `native/api/extension_api.json`, from Godot `4.8.stable.official.6b1d9928d` (Windows x86-64): `godot --headless --dump-extension-api` in an empty folder produces this 7,116,095-byte file. Generate and commit a fresh dump when changing the engine pin. The interface itself comes with the pinned bindings (`gdextension/gdextension_interface.json`) |
| The built library | `native/bin/zd_native.<platform>.<target>.x86_64.{dll,so}` (git-ignored) |
| The tests | `tests/unit/native/` (each kernel's rules, the crowd writer), `tests/unit/app/test_native_move.gd` (the collision passes, the per-kind table, `determinism_probe`), `tests/unit/app/test_native_core.gd` (every `World` has its side; save and resume), `tests/golden/test_native_fixtures.gd` (the cross-compiler fixtures) |
| CI | `.github/workflows/verify.yml`: the prepare job builds the Linux library, debug and release (`scripts/ci/native_lib.sh`), and fails there if it doesn't build or load; the checks job and the gut shards restore it (a missing one fails the restore step) and the checks job runs the fixtures with both builds. `.github/workflows/windows.yml`: debug and release with MSVC, the fixtures with both, the release library into the export (the zip audit checks it is there) |

## Rules for code here

The sim's results are recorded on Windows (MSVC) and checked on Linux (gcc), so the library must give the same float
bits on both, in both build types:
- **Float flags** (`native/SConstruct`, which fails the build on a banned flag): MSVC `/fp:precise`, never `/fp:fast`,
  `/fp:contract` or `/arch:AVX*`; gcc/clang `-ffp-contract=off -fno-fast-math`, never `-ffast-math`, `-Ofast`,
  `-march=native`, `-mfma` or `-mavx*`. The target is the x86-64 baseline (SSE2): one IEEE single-precision rounding
  per operation, no fused multiply-add.
- **No `sin`, `cos`, `atan2`, `pow`, `exp` or `log`** from the C library in sim code: each C library rounds them its
  own way. The GDScript sim bans them too and uses the lookup tables in `src/sim/core/kin.gd`; the native side gets
  the same tables at its creation (`set_trig`). `sqrt`, `fabs`, `floor`, `min`, `max` are allowed (exact or correctly
  rounded by IEEE).
- **No threads, no clock in results, a fixed iteration order** (the clock only in the `bench_*` probes, which
  `src/sim` never calls). **No random draws:** every draw stays in GDScript on the sim's named streams, at the
  intents, in ascending row order.
- **Columns:** a kernel reads a store's columns by name (`Object::get`, sharing the buffer) and sends a changed
  column back as a new array (`Object::set`), never writing into the array it was given (`zd_columns.h`). GDScript
  must not hold a column in a local across a native call: the local keeps the old array.
- **Results must be deterministic and identical across Windows and Linux, debug and release.** What
  checks it:
  - `ZdWorld.determinism_probe()`: a fixed scene through the collision kernel; `tests/unit/app/test_native_move.gd`
    pins the value MSVC gives.
  - **The fixtures** (`tests/support/native_fixtures.gd`): every kernel called once, directly, on a seeded horde
    world (`nav`, `think`, `move`, `collide`, `strike`, `shots`, `shots_modes`, plus the probe), each hashed over its outputs and
    the columns it writes, in `tests/golden/fixtures/native_kernels_hash.txt`; and the same world played 600 ticks,
    its state hash in `native_horde_hash.txt`. `tests/golden/test_native_fixtures.gd` checks them in every GUT run
    (the debug library); `scripts/native/check_release.sh` checks them with the release library (it points the
    generated `.gdextension`'s debug entries at the release build for one run of `scripts/checks/native_fixtures.gd`,
    then puts the file back). A failure says "the native core gives different results on this compiler/platform" and
    names the kernel that differs: fix the build (its flags), never re-record to make it pass.
  - Re-record the fixtures only on purpose, from the owner's Windows build, when a kernel's code changes:
    `godot --headless --path . -s tests/golden/generate_native_fixtures.gd` (and name the change in PROGRESS).
