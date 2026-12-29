# CLAUDE.md

A real-time, low-poly isometric action roguelike in **Godot 4.8 (3D)**. The simulation is a deterministic 2D plane
stepped at 60 Hz, and a fixed orthographic iso camera draws it. The game is called **Zero Depth** (owner, 2026-10-26; the same in Spanish).
`config/name` and `export_presets.cfg` carry it. This comparison build disables automatic pre-name save import to keep every profile isolated.

The owner is **Rius**. They decide what the game is; you build it, prove it and report honestly. The process
copies what worked in the owner's previous game, Deathventory ("DV"). The rules exist because of what didn't:
[`docs/LESSONS.md`](docs/LESSONS.md).

## Start every session here

Read [AGENTS.md](AGENTS.md) first. Use the [4.8 setup guide](docs/boost/GODOT_4_8.md) for this comparison checkout. Preserve its local changes and isolated profile. Boost is the baseline on `main` for every version from v0.14.1 onward. Follow the [build matrix](docs/boost/README.md) for native changes and Windows releases. The v0.14.1 checkpoint is complete. Use its handoff for maintenance and the next approved plan for new milestone work.

1. Read this file, then [`docs/roadmap/ROADMAP.md`](docs/roadmap/ROADMAP.md) §0 (the pickup protocol).
2. Open the active version's `docs/roadmap/vX.Y.Z/PLAN.md` and `PROGRESS.md`. Start from PROGRESS's
   "Where we are" block (the SessionStart hook prints it), then continue from the first step that isn't Done.
3. If you lead (merge agents' work, talk to the owner), follow
   [`docs/process/LEAD_PLAYBOOK.md`](docs/process/LEAD_PLAYBOOK.md).
4. If there's no PLAN for the active version, you're its lead: do Phase 0 (ROADMAP §0.2), write the PLAN, and
   commit it before any code.

## Authority

A higher rank wins over a lower one. Stop and ask the owner when:
- two sources of the same rank disagree;
- a lower-ranked source looks more right than a higher one.

Never resolve a conflict quietly.

1. The owner's explicit instructions, once written into a PLAN, PROGRESS or LOCKED_DECISIONS.
2. [`docs/architecture/LOCKED_DECISIONS.md`](docs/architecture/LOCKED_DECISIONS.md) and
   [`docs/design/GAME_BLUEPRINT.md`](docs/design/GAME_BLUEPRINT.md). The blueprint draws on
   [`docs/design/ROGUELIKE_AUDIT_FRAMEWORK.md`](docs/design/ROGUELIKE_AUDIT_FRAMEWORK.md) (the five design pillars,
   the only design source).
3. [`docs/roadmap/ROADMAP.md`](docs/roadmap/ROADMAP.md), the process docs in `docs/process/`, and the contracts:
   - [`ARCHITECTURE.md`](docs/architecture/ARCHITECTURE.md);
   - [`SIM_CONTRACTS.md`](docs/architecture/SIM_CONTRACTS.md);
   - [`CONTENT_SCHEMA.md`](docs/architecture/CONTENT_SCHEMA.md);
   - [`PRESENTATION_CONTRACTS.md`](docs/architecture/PRESENTATION_CONTRACTS.md);
   - [`TEST_MATRIX.md`](docs/architecture/TEST_MATRIX.md);
   - [`SCORECARD.md`](docs/balance/SCORECARD.md);
   - [`ART_DIRECTION.md`](docs/art/ART_DIRECTION.md).
4. The active version's PLAN. It refines the ROADMAP scope for its version. It may add stubs ahead of the
   roadmap, but it drops roadmap scope only with the owner's agreement.
5. Existing code and tests.

Superseded rules are listed in ROADMAP §3.

## Hard rules

- **The sim is pure** (EI-02). `src/sim/` never uses:
  - Nodes, the scene tree or Godot physics;
  - `Input`, `OS`, `Time` or `Engine`;
  - `load()` of content;
  - `randf`/`randi`/`RandomNumberGenerator`;
  - `sin`/`cos`/`atan2`/`pow`/`exp`/`log`.

  The arch lint enforces this.
- **The sim's hot loops are C++** (`native/`, LOCKED_DECISIONS 2026-11-11): enemy thinking, steering and strikes, the
  collision passes, the projectile sweep and the path flood. Both languages obey the purity rules above; the C++ draws
  no random number, keeps no state between calls, and its results must stay deterministic and identical across the
  Windows (MSVC) and Linux (gcc) builds. Read [`docs/architecture/NATIVE_CORE.md`](docs/architecture/NATIVE_CORE.md)
  before touching `native/` or a kernel's GDScript bridge (`src/sim/world/native_*.gd`).
- **One clock** (EI-03). `World.tick` at 60 Hz is the only gameplay time. No `Timer`, tween or animation decides
  an outcome.
- **Input is an `InputFrame` per tick** (EI-04). Randomness comes only from named streams (EI-05).
- **Presentation reads, never writes** (EI-07). Forecasts call the same sim function as the outcome.
- **Content is typed `.tres`, validated, and discovered through `ContentScanner`** (EI-08).
- **Every visible string uses `tr()`, with `en` and `es` in `locale/strings.csv`** (EI-10).
- **Decide before you build** anything that isn't a direct fix. Use the gates in
  [`docs/process/OWNER_GATES.md`](docs/process/OWNER_GATES.md): an owner-lines table, G1 audits, G2 mockups,
  design questions.
- **No minor version without an owner playtest of the previous one** (ROADMAP §0.3).
- **Every player-facing feature is reachable from the real game,** proved by an e2e test that drives `main.tscn`
  through `Input.parse_input_event` only.
- **Decisions go into docs the same day** (PLAN, PROGRESS, LOCKED_DECISIONS). Never leave them only in chat.
- **Comments say what and why, not when** (owner, 2026-11-10). No version, step id, owner-line id or date in a code
  comment (`# v0.9.0 P3 (owner O32): …`): git and the PLAN hold the history. A decision's reason belongs in the
  sentence itself.
- **No lambda in a static var** (found twice in v0.11.1). An inline function kept in a `static var` (or in a static
  table such as `DebugApi.view_switches`) until the engine quits can crash the engine on exit, depending on which
  script loaded first. Store a named static function. And check a test run's exit code, not only its pass count.
- **The 1,000-line file cap is not dodged** (owner, 2026-11-10: the lead decides the cap; it stays 1,000). Split a
  file by responsibility, never just to fit, and never into a helper that only holds the overflow. An exemption
  (`# gdlint: disable=max-file-lines`) needs a row with its reason in `tests/arch/test_line_cap.gd`.

## Evidence honesty

Deathventory once shipped an agent-written "human playtest" and a smoke test with made-up checksums (L1). So:

- **Never write a result you didn't produce.** Evidence pastes the exact command, the raw output and the build SHA
  ([`docs/process/TEMPLATES.md`](docs/process/TEMPLATES.md) §3).
- **`NOT YET RUN` is a legal status.** Use it instead of a guess.
- **Owner-only fields stay empty for the owner:** playtest answers, "fun", feel, results on their hardware.
  Mark them `OWNER ONLY`.
- **No placeholder that looks like data:** no fake hashes, timings or counts. Write `—`, or the real value.
- **Tools never write into tracked evidence.** A script writes to `build/`. Evidence files are edited by hand, from
  the script's output.
- **If a target is missed, report the numbers and stop.** Never quietly widen the target, retune blind, or skip
  the check.
- **Report failures as failures.** Paste the failing output.

## Testing before a push

| The change touches | Before pushing |
|---|---|
| Only docs, or scripts that write only under `docs/` | Nothing local; CI covers it |
| Installed assets or manifests (`assets/`) | The asset tests |
| Code (`src/`), data (`data/`), tests, goldens, sims, the version or project files | An agent: lint + the tests of the folders it touched and their e2e. The lead, after merging agents' branches: `bash scripts/ci/seams.sh` (the seams: 760 tests in 1,997 s with the native build, on 2026-11-23, owner's PC; it was 3,185 s before v0.11.1), then push. **No local full suite** |

**The native library is required.** The simulation runs in C++. For a local test run, `verify.sh`, `seams.sh` and
`gut_shard.sh` prepare the library with `scripts/native/ensure.sh`. CI can reuse a registered build.
GUT stops before the first test if the library is missing. See [native setup](native/README.md).

**Pull requests into `main` run essential checks.** Launch the extended suite manually before release. See the [test matrix](docs/architecture/TEST_MATRIX.md) for the coverage and failure conditions.

- **Agents** test what they changed: lint, the test folders they touched, and the e2e that reach their change.
- **Seed loops** in [Seeds](tests/support/seeds.gd) use at most 200 seeds locally and on pull requests by default. Manual Verify sets `ZD_FULL_SEEDS=1` for the requested loop count, including all 1,000 for `Seeds.count(1000)`.
- **e2e tests start a run directly** (`Main.quick_start`, set by `E2e.boot`; owner, 2026-11-10: "yes skip them"). A
  test about the hub, the portal, the arrival or the run flow sets `e.real_start = true` before `boot()`.
- **Batch e2e files into one Godot process:** the first run start in a process costs about 30 s, later ones about
  6 s (`docs/roadmap/v0.11.1/evidence/E2E_FIXED_COST.md`).
- **The lead** runs `scripts/ci/seams.sh` from a clean worktree after merging production branches and fixes what breaks before pushing. The seams are the tests where separate changes meet: content, arch, goldens, application, debug (the dev
  panel's folder list), the every-card soak, and the run/save/menu/dev-panel e2e. When a cross-step bug
  gets past the seams, add the test that caught it to `seams.sh`.
- **Pull requests** run `bash scripts/ci/gut_shard.sh pr` and the shared engine checks. Verify checks the changed GDScripts, imports the project, checks both native builds and compares the exported pack with the same revision. Run the affected tests locally even when they fall outside the nine selected GUT files.
- **Actions → Verify → Run workflow** on the target branch runs full lint, the shared checks, the benchmark, detailed export checks and fourteen parallel GUT shards with extended seeds. Each test file belongs to exactly one shard.
- Update **`tests/MIN_TEST_COUNT`** only from a passing manual full-suite total.
- **A release** runs everything (ROADMAP §0.4).

Supersedes the "one full run per wave" rule (owner, 2026-10-09).

### Keep steps fast (owner, 2026-10-18)

The owner: "lately subagents take very long … is everything that they are doing necessary"; then "Yes let's do it,
they are taking way too long". Cloud machines have 4 CPUs and Godot runs at half speed when they're crowded. So:
- **One heavy job at a time.** At most one agent runs Godot tests or shots at a time. The lead runs `seams.sh` only
  when no agent is testing. Other agents can read, write code and lint meanwhile.
- **Small steps.** One owner request is one step. Split a big request (many models, several systems) into steps that
  each report back, rather than one long step.
- **Test only what the change reaches.** Run the touched tests first and the e2e that reach the change. The slow
  seed-loop tests (for example `tests/unit/sim/test_curse_room.gd`, about 14 min) run only when the step changes
  that system. Manual Verify covers them before release.
- **Few shots.** One shot per biome, or per thing the owner will look at. Before/after pairs only when asked.
- **No timing on a busy machine.** Frame times and load probes here are noise. Run a probe once to catch a gross stall,
  and mark the target `NOT YET RUN (owner hardware)` rather than re-running it.
- **No re-runs to "be sure".** If a run is killed by a limit or memory, re-run only the files that didn't finish.
- **No baseline copies.** Don't check out and import an old tree for before/after shots or probes unless the owner asks.
- **Wait, don't poll.** Start long runs with `run_in_background` and wait for the completion notice. No `until … sleep`
  loops: each check is another full turn.
- **Read small.** Find a file's lines with `grep -n`, then read just that range. Don't `cat` whole large files or docs
  (`OWNER_TODO.md`, `PLAN.md`, 1000-line scripts). Only look at the shots you need to check; each image costs tokens on
  every later turn.
- **Hand back early.** Report when the step is done, and leave polish for the owner to ask for. The lead starts a fresh
  agent for a follow-up rather than resuming one with a very long history.

## Commands

```bash
bash scripts/native/ensure.sh debug                                   # build, register and import on a new clone
bash scripts/native/import.sh                                         # refresh imports after adding classes or assets
bash scripts/verify.sh res://tests/unit/app                            # import and test an affected folder
bash scripts/ci/seams.sh                                               # the lead's check after a merge (no full suite locally)
bash scripts/ci/gut_shard.sh pr                                       # run the essential PR files in one process
bash scripts/ci/gut_shard.sh --matrix                                 # print the fourteen manual Verify shard names
bash scripts/ci/gut_shard.sh e2e_a                                    # run one shard locally
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit/sim -ginclude_subdirs -gexit   # one folder
godot --headless --path . -s scripts/checks/hitch_probe.gd             # real-time hitch rule
godot --headless --path . -s scripts/bench/sim_bench.gd                # bench → paste into evidence
godot --path . --position -10000,-10000 -s scripts/shots/tour.gd -- lang=en   # screenshot tour (renderer, off screen; lang=es too) → build/shots/<config/version>/<lang>/
gdformat --check src scripts tests && gdlint src scripts tests         # lint (pip install -r requirements-dev.txt)
bash scripts/native/build.sh [debug|release|all]                       # build the native library only (release: what an export ships)
bash scripts/native/check_release.sh                                   # the release library gives the recorded native fixtures
godot --path . -- --perf-log[=light]; python scripts/perf/summarize_perf.py <csv>   # log normal play, F9 marks (docs/process/PERF_LOG.md)
```

After editing patch notes, run `godot --headless --path . -s scripts/content/build_patch_notes.gd`. Run `bash scripts/ci/export_smoke.sh` from the repository root for detailed export checks. The script runs the pack from a separate directory. The `--pr` variant needs the same revision’s `build/smoke_a.jsonl` from the kernel smoke step.

## The owner's PC (local sessions)

This checkout targets the [Godot 4.8 Boost evaluation](docs/boost/GODOT_4_8.md). Its engine, template, DLLs, shader groups and save directory belong together. The Windows comparison workspace supplies an isolated editor and an entry point called `Edit 4.8 Tuned.cmd`.

The owner also runs Claude Code on their own PC (i7-10700K, RTX 3060), from the latest pull of the session branch.
- **Setup, once:** Godot `4.8` (the version `scripts/setup_toolchain.sh` pins) on the `PATH` as `godot`, Python 3,
  `pip install -r requirements-dev.txt`. For model prep, also `pip install meshoptimizer==0.2.30a0 xatlas==0.0.11 scipy`.
- **Windows:** run the bash scripts from Git Bash, and Godot natively, not in WSL, so it uses the GPU.
  `scripts/verify.ps1` and `scripts/export_windows.ps1` are the PowerShell scripts.
- **Several heavy jobs at once** (owner, 2026-10-22: "since we dont have the limitations of the cloud session in my PC you
  can run multiple at a time"): the "one heavy job at a time" rule is for cloud machines. Here, run test shards and shots
  in parallel with private `APPDATA` and `LOCALAPPDATA` directories for each process. Run paired benchmarks one at a time.
- **Shots** render on the GPU: drop the `xvfb-run` wrapper. **Timing** measured here is real evidence; name the
  machine.
- **`.claude/settings.json`** (tracked) allows the project's own commands without a prompt: godot, lint, `scripts/`,
  git on `claude/` branches. It denies force-push, pushing to `main` and `reset --hard`. Personal settings go in
  `.claude/settings.local.json`, which is not tracked.
- **Before switching machines,** update "Where we are" and preserve the local migration changes. Keep this evaluation local until the owner authorizes publication. For production work, hand off the approved session branch.

## Toolchain in a cloud session

- On Linux, `bash scripts/setup_toolchain.sh` installs the pinned Godot 4.8 editor and gdtoolkit. Pass `--templates` to install matching export templates too.
- On Windows use the [portable toolchain](docs/boost/GODOT_4_8.md). Set `GODOT` and `GODOT_CONSOLE` to the same 4.8 console executable. For raw `godot` commands, use that executable or put a matching `godot` on PATH.
- If the environment's network policy blocks a download, say so, and rely on CI for that check. A check that
  didn't run locally is reported as "not run locally (reason)", never as passed.
- The owner may register the setup script as a SessionStart hook, so every session starts ready.

## Commits and branches

- Continue the 4.8 evaluation on `feature/godot-4-8-frame-pacing` with its local changes intact. Use a separate session branch from `origin/main` for production work. `main` changes only through an approved pull request.
- **One commit per PLAN step:** `vX.Y.Z Step N: <player-facing outcome>`. Docs-only commits start with `Docs:`.
  An unfinished session ends with a `WIP:` commit and a PROGRESS History line.
- Commit each `.uid` file with its script. **Never stage `.uid` or `.import` files you didn't cause.** Review
  `git status` before every commit.
- **Goldens change only on purpose.** Name each one in PROGRESS "Goldens changed on purpose".
- When code is ported from Deathventory, add a provenance header:
  `# Ported from riusprime/deathventory@<sha>:<path>. Changes: …`.

## Where things are

| Need | File |
|---|---|
| What went wrong last time and the rule it became | [`docs/LESSONS.md`](docs/LESSONS.md) |
| The game design | [`docs/design/GAME_BLUEPRINT.md`](docs/design/GAME_BLUEPRINT.md) |
| Versions, exit gates, release checklist | [`docs/roadmap/ROADMAP.md`](docs/roadmap/ROADMAP.md) |
| Layers, folders, loop, input, save, Deathventory reuse | [`docs/architecture/ARCHITECTURE.md`](docs/architecture/ARCHITECTURE.md) |
| Tick, `InputFrame`, events, damage, procs, caps, hashing | [`docs/architecture/SIM_CONTRACTS.md`](docs/architecture/SIM_CONTRACTS.md) |
| The native (C++) core: its kernels, intents, data model, determinism rules, how to add a kernel or an enemy kind | [`docs/architecture/NATIVE_CORE.md`](docs/architecture/NATIVE_CORE.md); the build: [`native/README.md`](native/README.md) |
| The batched display: enemies, cubes, shards, bolts and the HUD drawn as instances, and how the look is proven | [`docs/architecture/PRESENTATION_CONTRACTS.md`](docs/architecture/PRESENTATION_CONTRACTS.md) §11 |
| Measuring performance: every tool, the quiet-machine protocol, the misreadings to avoid, the evidence index | [`docs/process/PERF_TOOLS.md`](docs/process/PERF_TOOLS.md) |
| The native core's and the batched display's tests | [`docs/architecture/TEST_MATRIX.md`](docs/architecture/TEST_MATRIX.md) §7 |
| Balance metrics, bots, sim rules, gap-analysis reports | [`docs/balance/SCORECARD.md`](docs/balance/SCORECARD.md) |
| The five design pillars (the audit framework) | [`docs/design/ROGUELIKE_AUDIT_FRAMEWORK.md`](docs/design/ROGUELIKE_AUDIT_FRAMEWORK.md) |
| Palettes, shapes, lighting, art requests | [`docs/art/ART_DIRECTION.md`](docs/art/ART_DIRECTION.md) |
| PLAN, PROGRESS, evidence, patch-note templates | [`docs/process/TEMPLATES.md`](docs/process/TEMPLATES.md) |
| Everything waiting on the owner (art, decisions, tests); keep it current | [`docs/OWNER_TODO.md`](docs/OWNER_TODO.md) |

## Glossary

- **GA:** a retired citation. The owner confirmed there is no gap-analysis report; old `GA` citations resolve
  through `docs/design/ROGUELIKE_GAP_ANALYSIS_v0.1.md` (to an owner decision or an open design question). Don't
  add new ones.
- **EI / PD:** engineering invariant / product default ([`LOCKED_DECISIONS.md`](docs/architecture/LOCKED_DECISIONS.md)).
- **T:** threat, raised only by the player's choices.
- **G1 / G2:** an audit list approved row by row / mockups the owner picks from.
- **Engine:** a renewable, scaling item loop that defines a build (for example bleed or guard).
- **Starting value:** a tuning default, not a measurement.
