# Handover: Zero Depth, after the first v0.12.5 playtest

Written 2026-12-16 by the v0.12.5 lead session, for a new session that knows nothing about this project.
Read this first. Then read [`../CLAUDE.md`](../CLAUDE.md), whose rules win over this file, and
[`process/LEAD_PLAYBOOK.md`](process/LEAD_PLAYBOOK.md).

## 1. Where things stand

- **The game:** Zero Depth, a low-poly isometric action roguelike in Godot 4.7.2. The gameplay simulation is
  deterministic, runs at 60 ticks a second, and its heaviest loops are C++ (`native/`).
- **The version in work:** v0.12.5. It is built and waits for **the owner's second playtest**.
- **The only working copy:** `C:\Users\extri\Desktop\zerodepth\zero-depth-v090`, branch `claude/v0125`. The folder name
  is old; the content is v0.12.5. Every other worktree was merged and deleted on 2026-12-16.
- **GitHub:** `riusprime/zero-depth` is a **public** repository. `main` holds v0.12.0 (PR #13). `claude/v0125` is
  pushed as a backup, with **no PR**. The owner wants the PR only after their playtest, and says when.
- **Tests:** the seams (the lead's check after merges) last ran on `65d1fd1a`: 765 of 766 passing, exit 0. The one
  other is a known missed target: an extreme Blade build ends the final boss's first body in 40.1 s, under the 40.128 s
  floor. One code change came after that run, step 45e (§4). Its own e2e passes; the seams are `NOT YET RUN` on it.

## 2. How we work

**The owner is Rius.** They decide what the game is. You build it, prove it and report honestly. They write in quick,
informal English, often by voice ("card" was "cart", "tide color" was the Tidecaller). When a word looks wrong, work out
what they meant and say how you read it. They like being shown pictures and being given a recommendation.

**The loop for feedback:**
1. Record every line the same day, in their words, in the version's docs. Give each one an id and a step.
2. If they said what to do, build it. If it is open ("we need to find a way…"), ask first. A visual choice gets 2–3
   mockup pictures (a "G2"); a balance change gets a measured table. Never retune blind.
3. Build in small steps, one commit each, with a test that proves it in the real game (`main.tscn`, real input events).
4. Merge, run the seams, update PROGRESS, then tell the owner in plain words what changed, with pictures.

**Agents.** You lead; agents build.
- At most 3 Opus (heavy or visual work) and 3 Sonnet (light, well-specified work) at once. Always pass `model`. (The
  owner allowed 8 for the last wave only.)
- Each agent makes its own worktree from your current commit, beside the main folder:
  `git worktree add ../wt-<id> -b v0125-<id> <sha>`. Don't use the Agent tool's `isolation` option: it has cut
  worktrees from an old `main`.
- One Godot process per agent. Twelve at once froze the owner's PC.
- Copy an agent's pictures out of its worktree **before** removing it. Three were lost that way.

**Rules the owner cares about most** (the full list is in CLAUDE.md):
- No text that explains a mechanic. Use arrows, glows and light.
- New effects reuse or modify the premade effect packs.
- Every visible string goes through `tr()`, in English and Spanish.
- Never write a result you didn't produce. `NOT YET RUN` is a fine answer.
- Don't build in, or merge into, the owner's folder while their Godot is open. Timing runs need their go and a quiet PC.

## 3. This PC

Windows 11, i7-10700K, RTX 3060. Use Git Bash. Godot and the Python tools are **not** on the PATH:

```bash
cd /c/Users/extri/Desktop/zerodepth/zero-depth-v090
export PATH=$PWD/build/bin:/c/Users/extri/AppData/Local/Python/pythoncore-3.14-64/Scripts:/c/Users/extri/AppData/Local/Python/pythoncore-3.14-64:$PATH
export APPDATA=<a scratch folder>      # keeps test saves away from the owner's; give each agent its own
```

`build/bin/godot` is a small wrapper round
`C:/Users/extri/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`. `build/` is git-ignored.

- **The C++ library can be built here.** `scons` is in that `Scripts` folder. Agents in November reported it missing,
  and several evidence notes repeat that; it was only missing from the PATH. `bash scripts/native/build.sh all` took
  33 s on 2026-12-16 and both libraries are current.
- **After a merge, import before testing:** `godot --headless --path . --editor --import --quit`, twice. A stale class
  cache makes test files fail to compile, and the run can still look green.
- **Check the number of tests that ran, not only the exit code.** The test runner can exit 0 having run nothing.
- **Merging PROGRESS.md:** `python scripts/ci/union_merge.py <file>` keeps both sides, and can leave step rows under
  "Goldens" or repeat that section. Look at the result. Never use it on code.
- **Translation conflicts:** merge `locale/strings.csv`, then import; the import rebuilds the `.translation` files.
- **Godot's editor rewrites `project.godot`** when it saves, and drops settings such as the render thread model. If that
  file shows as changed and nobody edited it, restore it.
- **Stopping a background test run** leaves its script and Godot alive. Stop them by process id, never by name: a
  Godot process may be the owner's.

## 4. What v0.12.5 changed

The full table, with commits, is in [`roadmap/v0.12.5/PROGRESS.md`](roadmap/v0.12.5/PROGRESS.md) "Done".

**Steps 0–30 and R** answered the v0.12.0 feedback: each boss fights to a clear rhythm, one big mechanic at a time; bosses
have 12 % less HP; the Aegis is a bubble; the Blade throws a slash wave; cards show their role; the minimap is new.

**Steps 31–47** answered the owner's first playtest of v0.12.5. Their words, the plan and their answers are in
[`roadmap/v0.12.5/PLAYTEST1_FEEDBACK.md`](roadmap/v0.12.5/PLAYTEST1_FEEDBACK.md).

| Area | What changed |
|---|---|
| Effects | Fire and frost no longer hide enemies; Gun, Wisps and Siege trails are about half as long |
| Bosses, all | Empty rooms, apart from each boss's own mechanic pieces; off-screen arrows near the centre, larger, pulsing |
| Tidecaller, Foundry | 4 s to reach the Tidecaller's dry circle; a light pillar marks it and the Foundry's safe slab |
| Clockwork Judge | The teleport shows a closing ring and where you land, and lands you clear of shots |
| Siege Engine | Boulders protect from the blast in every phase. The cart starts slowly; breaking it costs him 30 % HP and never hurts you; one that reaches him gives 10 s of rage and no Doom Shell |
| HUD | Bottom corner: stats, build, cooldowns, with the new icons. A red "Threat" line with curse icons. The big map has no window and no legend. Element pairs wear a combined medallion |
| Balance | Void hits twice as big, half as often (top of tier S). Wave reaches twice as far (tier A). The Laser's beam is 20 % wider and shows its cooldown |
| Hub, options | The Wardrobe previews robes like a character select, the two epic ones as "???" silhouettes. Options wait for Apply |
| Feel | A louder boss door; the hero blinks orange above 90 % heat; a weaker portal tint |
| Start-up | A title splash instead of the Godot logo; at most 4 worker threads; a long paced load on a first launch only |

**Since then:**
- Two small fixes from an outside code analysis the owner brought: the hero's effects dim at the same pace at any
  frame rate, and the projectile profile counts the forms' on-hit work.
- **Step 45e** (`38d3de9f`): on a first launch the title could stay up for ever in a debug build, if a warm-up job had
  already freed itself. The fix was found uncommitted in a worktree on 2026-12-16, probably from a side chat on 12-13.
  Its test never lifts the title on the old code and passes on the new.

## 5. What is pending

### Next, in this order
1. **No seams run is needed now** (owner, 2026-12-16: "dont run them because they are already run"). They passed on
   `65d1fd1a`; only step 45e came after, and its own e2e passes. The PR's full suite on GitHub will cover it. Run them
   again after the next merge of code.
2. **Write the owner's second playtest sheet.** [`roadmap/v0.12.5/PLAYTEST.md`](roadmap/v0.12.5/PLAYTEST.md) covers only
   the v0.12.0 feedback, not steps 31–47.
3. **The owner plays.** Record what they say as a new feedback file and go round the loop in §2.
4. **Finish the release text.** The patch notes (`docs/patch-notes/v0.12.5.md` and `.es.md`, and the in-game What's New)
   were written before steps 31–47. Some lines may now be wrong, for example on the Siege Engine's cart and cover.
   After editing: `godot --headless --path . -s scripts/content/build_patch_notes.gd`. Update the ROADMAP status line.
5. **Open the PR into `main`, when the owner says so.** GitHub runs the full suite there. The 1,000-seed runs and the
   Linux build's golden check happen only there, so expect to fix something. Then raise `tests/MIN_TEST_COUNT` (5427 now)
   from the green total.

### Start-up work left open
The numbers and methods are in [`roadmap/v0.12.5/evidence/STARTUP_FREEZE.md`](roadmap/v0.12.5/evidence/STARTUP_FREEZE.md).
- **A 3-second frame under the first floor's loading screen,** on every later launch measured. The cause is unknown.
- **The step 45d numbers are slower than step 45c's:** a first launch reached the menu in 33–34 s against 21 s, later ones
  in 11.4 s against 9.2 s, and memory peaked near 2.5 GB against 1.6 GB. The test itself explains part of the first one.
  The rest needs a clean measurement on a quiet PC.
- **About 8 s of script compiling before the menu.** Cutting it means changing what loads first, a larger job.
- **Boss entry** was measured from Godot, never in an exported build.

### Bugs seen and not solved
- **The options crash.** The owner saw it in a Windows export; it was never reproduced. Fast graphics changes did stall
  the game, and that is fixed. A window-mode or resolution change on a real monitor is the main suspect left.
- **An intermittent test failure:** `tests/e2e/test_e2e_boot_splash.gd`, the later-launch test, failed 2 times in 5 on
  2026-12-16, then passed 3 times in a row with the rest of its file. One failure was an engine error ("Attempting to
  initialize the wrong RID") while effects load on threads. The other was the test's own 1.5 s timer running out.
- **`scripts/shots/style_audit.gd boss=siege_engine`** crashed in November ("Invalid access 'source' on Nil"). It is a
  picture tool, not the game. Not looked at.

### Waiting on the owner
The full list is [`OWNER_TODO.md`](OWNER_TODO.md). For this version:
- **A fresh Windows export.** Their last one (2026-11-23) carried an old C++ library. No export templates are installed
  in this user's Godot folder, so `scripts/export_windows.ps1` needs them first.
- On that export: try the options, and have their friend launch it for the first time with Discord in a call.
- Art: the Scatter Blast icon, eight stat icons, and their own recordings for the proximity sounds.
- Their notes on the Blade against bosses (F12), and perhaps a studio name and logo for the splash.
- **Their own files in this folder, not committed** because the repository is public: `docs/audio/SOUND_LIST.*` and the line
  for it in `docs/audio/README.md`, `docs/design/GAME_DESIGN_BOOK_TAKEAWAYS.md`, and two prop sheets in
  `unprocessed_images/references/`. Ask before committing them.

### Ideas from the outside analysis, not started
The owner's target is **never under 60 fps, with 144 as the ceiling**, and they said performance is good. So nothing here
is agreed work. If they want a performance version, our own measurements point first at five enemy kinds that aren't
batched, the Needle's bent warning lines (computed every tick) and the Seekers' steering
([`COMBAT_FRAME_TIME.md`](roadmap/v0.12.0/evidence/COMBAT_FRAME_TIME.md)). Take a fresh GPU capture before touching transparency. Three final-boss textures are
identical (about 37 MB); sharing them means preparing the three models again.

## 6. Where older things went

- **`build/old_logs/`** (git-ignored, safe to delete): November's logs and patches, and 39 performance recordings.
- **`build/shots_lead/`** (git-ignored): the pictures shown to the owner in the last wave.
- **The VFX lab** (2026-11-08) was never merged: a recipe for making effects in the packs' style. It is on the branch
  `claude/v0110-vfxlab-317952`, with a worktree in `.claude/worktrees/` that the owner chose to keep. The branch is only on
  this PC.
- **Local branches:** about 160 are merged and could be deleted with `git branch -d`. Not merged: the VFX lab,
  `v0105-o4b`, `v0110-f10`, `v0111-s7`. `claude/v0110` and `worktree-agent-a62829d67666d17c0` also show as not merged, but
  the same changes are already in.
- **Five git stashes** from November are left over from finished work. Nobody has gone through them.
- **`C:\zd45b`** (0.9 GB) is leftover measuring data. The owner agreed to delete it and has to do it by hand.
