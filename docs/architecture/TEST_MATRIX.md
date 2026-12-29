# Test matrix

What proof each kind of change needs. A version's PLAN may add stricter checks but never remove one listed here.
Evidence files are part of the deliverable, not a substitute for tests
([`../process/TEMPLATES.md`](../process/TEMPLATES.md) §3).

## 1. Toolchain and commands

- Use **Godot 4.8 stable** and the vendored **GUT 9.7.1** in `addons/gut/`. In the commands below, `godot` means the matching editor. On Windows, follow the [portable setup](../boost/GODOT_4_8.md) to set `GODOT` and `GODOT_CONSOLE`.
- On a fresh checkout, `bash scripts/native/ensure.sh all` builds both native targets, registers the extension and imports the project. Run `bash scripts/native/import.sh` after adding global classes or assets.
- Run `bash scripts/ci/gut_shard.sh pr` for the essential tests. Use `bash scripts/ci/gut_shard.sh --matrix` to list the fourteen shards for manual Verify. The `pr` subset draws from those shards.
- For an affected folder use `bash scripts/verify.sh res://tests/unit/app` or `pwsh -File scripts/verify.ps1 -TestDirectory res://tests/unit/app`. Both import first and run GUT at `--fixed-fps 60`. For the full release checks, use manual Verify (§5).
- Run the real-time hitch probe separately with `godot --headless --path . -s scripts/checks/hitch_probe.gd`. Omit `--fixed-fps` for this probe.
- Install the pinned gdtoolkit from `requirements-dev.txt`. Full lint runs `gdformat --check src scripts tests` and `gdlint src scripts tests`.
- Sims and benchmarks use `godot --headless --path . -s <script> -- key=value …`.

## 2. Test layers

The table covers manual Verify and the separate platform workflows. Pull requests run the subset in §5
and the shared engine checks. See §3 for how Verify detects incomplete runs.

| ID | Layer | Folder | What it proves | Runs in |
|---|---|---|---|---|
| T-UNIT | Unit | `tests/unit/` | Sim and application rules in isolation: kinematics, collision, damage pipeline, effect queue, statuses, caps, RNG | CI `verify` |
| T-ARCH | Architecture lint | `tests/arch/` | Layering and sim purity ([`ARCHITECTURE.md`](ARCHITECTURE.md) §3) | CI `verify` |
| T-GOLDEN | Replay goldens | `tests/golden/` | A recorded `InputFrame` log reproduces its checkpoint hashes. Few goldens, at milestones only | CI `verify` **and** `windows` (EI-11) |
| T-HITCH | Hitch rules | `tests/unit/sim/test_hitch_rules.gd` + `scripts/checks/hitch_probe.gd` | The unit test: `project.godot` holds 60 ticks and 4 max steps; a press latched before several back-to-back ticks is consumed exactly once. The probe (real time): a 250 ms `_process` stall is followed by at most 4 sim ticks in the next frame | CI `verify` |
| T-E2E | Real-input e2e | `tests/e2e/` | Boots `main.tscn` and drives it **only** through `Input.parse_input_event` + `Input.flush_buffered_events()` + `await physics_frame`, under `--fixed-fps 60`. No direct calls into game objects, no writes to private state | CI `verify` |
| T-INTEGRATION | Floor lifecycle | `tests/integration/test_floor_lifecycle.gd` | The real game resumes a save, advances one floor and restarts after death. Controlled portal and damage outcomes exercise wall geometry, simulation, view teardown and saves. | PR and manual Verify |
| T-CONTENT | Content | `tests/content/` | Every definition validates. References resolve. Pool limits hold. Rooms re-bake identically | CI `verify` |
| T-LOCALE | Locale coverage | `tests/content/test_locale_coverage.gd` | Every key has `en` and `es`; every `tr()` literal exists | CI `verify` |
| T-GEN | Generation properties | `tests/unit/sim/test_floor_generator.gd` | Seeded floors are deterministic, complete and reachable. | Manual Verify |
| T-PARITY | Forecast parity | `tests/unit/presentation/` | Telegraph areas and preview numbers equal the resolved outcome (EI-07) | CI `verify` |
| T-FUZZ | Chain stress | `tests/unit/sim/test_combos.gd` | A 5,000-tick run with all 24 items repeats and stays below the event watchdog. The separate target of 200 random 10–30-stack loadouts with zero `LIMIT` events and at most 256 events per tick has no dedicated test file here. | Manual Verify runs the all-item test |
| T-SAVE | Save round-trip | `tests/unit/sim/test_world_snapshot.gd`, `tests/unit/application/test_run_saves.gd`, `tests/e2e/test_e2e_saves.gd` | Save → load → continue gives the same hashes (and 600 more ticks stay equal). A bad save is kept and reported. Hashed state is always snapshotted (the guard) | CI `verify` (from v0.4.0) |
| T-EXPORT | Export smoke | `tests/export/export_smoke.gd` | The pack matches the content manifest and a 600-tick world hash, loads its audio and excludes tests, GUT and the gallery. Manual Verify also checks Spanish, the Engineer, boss models, regions, art and The Trials. | PR and manual Verify |
| T-BENCH | Bench | `scripts/bench/` | Sim tick cost against the budget in [`ARCHITECTURE.md`](ARCHITECTURE.md) §13 | Informational in manual Verify. Keep the result in `evidence/` for each version. |
| T-SIM | Balance sims (**retired**) | — (v0.5.5 EC removed `scripts/sims/scorecard.gd`, `scripts/sim/tuning_sim.gd`, the bots `tests/support/score_*.gd`, `run_bot.gd`, `tuning_run.gd` and `tests/unit/scorecard/`) | None. Owner, 2026-10-08: "From now on not run bot tests, because they do not represent reality". Tests that assert a balance band measured by bots (death rates, TTK, fight lengths) left the suite; scripted drivers (`FightBot`, the boss-fight drivers) stay only to prove a mechanic works (a boss takes hits and dies, a hit has a readable cause, replays match). Balance is judged by the owner's play (LOCKED_DECISIONS 2026-10-08) | Retired v0.5.5 |
| T-SHOTS | Screenshot tour | `scripts/shots/` | Every screen renders in en and es at the tested resolutions. It needs a real renderer, never `--headless` | CI `shots` (xvfb) and each release; evidence |
| T-CI | CI self-checks | `.github/workflows/` | Versions match the pins. GUT logs satisfy the selection and test count checks in §3. | PR and manual Verify |

## 3. CI guards against a green run that tested nothing

GUT can exit successfully even if a test file fails to load ([earlier incident](../LESSONS.md) L5).
Verify checks both the process status and the logs.

- A failing import, an import error in the log, a nonzero GUT exit, a missing summary, a script error, a parse error, a GUT error or a failed script load fails the run.
- For `pr`, the sorted GUT file headers must match the nine selected files exactly. The passing count must reach the number of ordinary `func test_` methods in those files.
- For manual Verify, `bash scripts/ci/gut_shard.sh --check` proves that every `test_*.gd` file belongs to exactly one shard. Each shard needs a passing test. The combined passing count must reach `tests/MIN_TEST_COUNT`. Update that minimum only from a green manual full-suite result.
- `scripts/ci/check_gut_log.sh` allows a pending result only for a reported missed target starting with `NOT MET` and its measurements (owner, 2026-11-23). These results do not count as passing. Any other pending result, failure, risky test or skipped script fails the run.

## 4. Proof each kind of change needs

| Change | Needs |
|---|---|
| A sim rule (combat, effects, AI, generation, run rules) | T-UNIT tests written first. T-E2E if the player can trigger it. A sim or bench run in `evidence/` if it moves a scorecard number |
| A new player-facing feature | At least one T-E2E test that reaches it from the main menu or a dev-panel seed **through real input**. The PLAN step answers "reachable from the real game?" with the test's name |
| A new item, enemy or boss | T-CONTENT (validates), T-UNIT for its effect or behaviour, an entry in the stress matrix, and a sim row once sims exist |
| A presentation-only change | T-PARITY if it draws an area or number. T-SHOTS output for the owner. No change under `src/sim/` |
| A new screen | Gate G2 first ([`../process/OWNER_GATES.md`](../process/OWNER_GATES.md) §3), then T-SHOTS in en and es. v0.0.1's functional stubs are exempt until they're designed ([`PRESENTATION_CONTRACTS.md`](PRESENTATION_CONTRACTS.md) §9) |
| Content data only (tuning values) | T-CONTENT, plus a sim result if a scorecard metric moves |
| A save format change | Bump `save_version`, add a migration or a "can't load" path, and T-SAVE |
| A golden regeneration | Only on purpose. Named in PROGRESS "Goldens changed on purpose" with the reason, the old and new hash, and the commit |
| CI or export changes | A passing CI run on the PR, plus an export smoke log in `evidence/` |

## 5. Testing before a push

The same rule that worked in Deathventory (its ROADMAP §0.6):

| The change touches | Before pushing |
|---|---|
| Only docs, or scripts that write only under `docs/` | Nothing local; CI covers it |
| Installed assets or manifests (`assets/`) | The asset tests (`tests/content/test_assets*.gd`) |
| Code (`src/`), data (`data/`), tests, goldens, sims, the version or project files | Run lint and relevant tests locally. After merging branches, run `bash scripts/ci/seams.sh`. PRs run essential checks. Launch the full suite manually before release. |

Pull requests into `main` check formatting and lint for changed GDScripts under `src`, `scripts` and `tests`.
The `prepare` job checks the engine and GUT versions, import, native debug and release fixtures, real-time hitch recovery and two identical runs of seeds 1–20. For `bash scripts/ci/export_smoke.sh --pr`, the exported pack must match the same revision’s manifest and the seed 1 result in `build/smoke_a.jsonl`. Then `bash scripts/ci/gut_shard.sh pr` runs the essential files in one process. These cover simulation isolation, RNG, damage, input, saves, native state and the floor lifecycle. Configurable seed loops default to at most 200 seeds locally and on pull requests.

Use **Actions → Verify → Run workflow** on the target branch before release. This runs the shared engine checks, full lint, the informational benchmark and detailed export smoke with the recorded `tests/golden/fixtures/export_smoke_hash.txt`. Fourteen parallel shards cover every GUT file, including design-specific timing, balance, campaign and appearance checks. Only manual Verify sets `ZD_FULL_SEEDS=1` in CI and sums passing tests with `scripts/ci/check_gut_total.sh`. A release also needs the separate screenshot tour.

## 6. A review rejects a step when

- a test calls private methods or writes private state to make a player path pass;
- evidence lacks the exact command, the raw output or the build SHA, or contains placeholder values;
- a result is described that no command produced (see [`../../CLAUDE.md`](../../CLAUDE.md), "Evidence
  honesty");
- a golden changed without a PROGRESS entry;
- `src/sim/` gained a banned token, or presentation writes sim state;
- a visible string skips `tr()`.

## 7. The native core and the batched display

What each test proves about the C++ library ([`NATIVE_CORE.md`](NATIVE_CORE.md)) and the batched views
([`PRESENTATION_CONTRACTS.md`](PRESENTATION_CONTRACTS.md) §11). The library is required: a GUT run without it stops
before its first test (below).

| File | What it proves |
|---|---|
| `tests/unit/app/test_native_move.gd` | The collision passes part bodies and clear walls by their rules (a crowd pressed into a wall ends no deeper than the GDScript passes did, `GDSCRIPT_CROWD_DEPTH_M`, give or take 0.05 m); a kernel's columns come back as new arrays (an array read before the call is untouched); the same start gives the same hashes; **`determinism_probe` equals the value MSVC gives**; the per-kind table agrees with `EnemyAi` for every kind, every kind runs in its mode, hooks and shapes follow `EnemyAi`, the table's numbers are the `EnemyTable`s', the native side holds what was sent and lists the script rows |
| `tests/unit/app/test_native_core.gd` | Every `World` made directly has its native side (with the direction tables); a `NavField` of its own floods on its own native side; **a run saved through the real save path resumes into the same hashed state and matches the run that was not saved every 60 ticks for 600** |
| `tests/unit/native/test_native_geom.gd` | `dir` equals `Kin` for every angle (and the wrap), `angle_of` for seeded vectors, `turn_toward` exactly; the tables must be whole; the nav grid slot takes a world's field |
| `tests/unit/native/test_native_ai.gd` | The native side reads the table at `NativeKindTable`'s offsets; **every table kind only ever takes the state machine's steps** (SPAWN → MOVE → WINDUP → ACTIVE → RECOVER → MOVE, a windup that ends early to RECOVER) and most attack in 600 ticks; each intent reaches its rule (the Mender heals, the Rubble Warden sheds its crust, the Ember Charger leaves its trail, the Sniper relocates and walks to its spot, a wall sends the walk along the flow field); a horde run is the same twice and a snapshot restored mid-run continues exactly |
| `tests/unit/native/test_native_strike.gd` | The codes and shapes are the GDScript ones; **most table kinds hurt a hero standing in their reach and the shooters fire**; a wall raised during a windup stops the hit; same twice, resumes exactly |
| `tests/unit/native/test_native_shots.gd` | A tie goes to the wall, then the lower body; a Void shot meets walls only; a shot that meets nothing advances and ends with its life; the whole phase applies a hit, a pierce through two bodies, a bounce off a wall and the end of range; a body killed earlier in the phase is not hit; same twice; a snapshot restored mid-run goes on as the run did |
| `tests/unit/native/test_native_nav.gd` | **The native flood equals `NavField.flood_reference` (the GDScript oracle) cell for cell** on generated floors, from free and blocked hero cells, with and without extra cells (`ZD_NAV_FLOORS=<n>` for more floors); the native direction lookup equals `NavField.direction` bit for bit; a world floods whole on its period tick; deterministic, and resumes exactly |
| `tests/unit/native/test_native_crowd.gd` | **The native crowd writer's buffers equal the GDScript writer's, bit for bit,** over 300 seeded frames; events reach the buffers on their frame; the GDScript pass is taken without the library or with the switch off; the native avatars draw the script avatars' bodies; an avatar read during native play has the latest numbers |
| `tests/golden/test_native_fixtures.gd` | **Every kernel's hash on its seeded inputs, and the horde scene's state hash, equal the values recorded from MSVC** (`tests/golden/fixtures/native_*_hash.txt`, `NativeFixtures`); the same inputs give the same hashes twice. Linux CI (gcc) and `scripts/native/check_release.sh` (the release library) run the same check |

Since step 54b only the crowd writer's test compares two implementations (its GDScript writer stays). The sim's
native tests are rule tests and determinism tests: there is no GDScript version of the ported loops to compare with,
so each compares against a rule, an oracle that stays (`flood_reference`, `NavField.direction`, `Kin`), a value
recorded once (the probe, the fixtures, `GDSCRIPT_CROWD_DEPTH_M`), or the same run twice. The pending-without-library
rule and `ZD_NATIVE_REQUIRED` are gone: a GUT run without the library stops before its first test with one error and
exit code 1 (`tests/support/native_required_hook.gd`, set as the pre- and post-run hook in `res://.gutconfig.json`).

**Not tests:** the twin probe (`frame_probe.gd -- --twin`) compares the batched enemies with a node view every frame
of a real scene; `scripts/checks/native_compare.gd` compared fight outcomes over seeds until step 54b (deleted with the
GDScript path; its last output is the step's evidence); `view_dump.gd` and
`hud_still_diff.gd` give before/after dumps and pixel diffs. Their results go into evidence, never into CI
([`../process/PERF_TOOLS.md`](../process/PERF_TOOLS.md)).

### 7.1 How to run them

```bash
bash scripts/native/ensure.sh                                           # the library first: build + import (native/README.md)
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd \
  -gdir=res://tests/unit/native,res://tests/unit/app -ginclude_subdirs -gexit; echo "exit $?"
```
- `tests/unit/app` and `tests/unit/native` are both in `scripts/ci/seams.sh` (since step 54b).
- **Every rule test runs native.** The simulation tests and end-to-end tests exercise the kernels directly. `tests/support/native_required_hook.gd` stops GUT if the extension is missing. `ZD_NATIVE_PREBUILT=1` lets a prepared checkout reuse its native libraries.
- **Run the parts together.** Each kernel passed alone before the lead first ran them all on together; an exit crash
  appeared only with two test files in one process ([`../LESSONS.md`](../LESSONS.md) L25). After a merge, run the
  native, presentation, arch and golden folders in one process.

### 7.2 A run is judged by its exit code and its totals

- **The totals:** GUT exits 0 when it cannot start a test file (a parse error, an unimported `class_name`), so a run
  passes only when its summary meets the count and missed-target rules in §3 (`scripts/ci/check_gut_log.sh`).
- **The exit code:** an engine crash while quitting (a segfault, exit 139) comes after the summary, which still reads
  all passed. Only the exit code shows it. `seams.sh` fails on GUT's exit code; a hand-run command must print it
  (`echo "exit $?"`).

### 7.3 Native CI coverage

| Check | Where | Trigger |
|---|---|---|
| Linux (gcc) build, load and fixtures | `verify.yml` runs both native targets in `prepare`. Manual shards restore the cached build. | PR or manual Verify |
| `determinism_probe` on gcc | `tests/unit/app/test_native_move.gd` in the `rest` shard | Manual Verify |
| Windows debug and release builds, goldens and release export | `windows.yml` | Push to `main` or manual Windows |
