# STARTUP_FREEZE: why the Windows export froze at start-up and on a boss's entry, and what the fixes changed

- **Status:** RUN (the build PC, scripted). The friend's PC: `OWNER ONLY` (`OWNER_TODO.md`).
- **Build:** base `f993e664` (`v0125-s45`, cut from the lead's `lead-v0125`); after: step 45's commit on `v0125-s45`.
  The owner's export, `C:\Users\extri\Desktop\game_windows_x86_64` (built 2026-11-23 17:46), was copied to
  `build/owner_export/` and run from there (the owner's folder untouched). Godot `4.7.2.stable.official.ed1daf0bf`.
- **Machine:** the owner's PC: i7-10700K (8 cores, 16 threads), RTX 3060, Windows 11 Pro 10.0.26200. The owner gave
  the go for timing; one process of this agent at a time, no other agent ran. `tasklist | grep -ci -E "godot|game.exe"`
  was 0 before and after each series. Nothing else heavy was started.
- **Date:** 2026-11-24
- **Who ran it:** agent

## How the exports were made

No export templates are installed on this PC (`%APPDATA%\Godot\export_templates` is empty) and scons is missing (no
release native build). The preset sets `application/modify_resources=false`, so the owner's `game.exe` is the 4.7.2
release template unchanged. Each re-export is that `game.exe`, the owner's release library and a pack exported from
the worktree:

```
godot --headless --path . --export-pack "Windows Desktop" <abs>/build/s45/exp_<variant>/game.pck
cp build/owner_export/game.exe build/owner_export/zd_native.windows.template_release.x86_64.dll build/s45/exp_<variant>/
```

The release library (2026-11-23 17:46) is older than the last native commit (`68698e79`, 2026-11-23 22:41, Step 2:
the Big Shot lance's walls, `native/src/zd_shots.*`, `zd_world.*`). These exports may carry the old lance kernel: they
are for measuring start-up and boss entry only, not for shipping. Nothing measured here runs that kernel.

| Variant | Pack | Settings |
|---|---|---|
| `owner` | the owner's export | as built |
| `base` | `f993e664` | unchanged |
| `fix1` | title splash, threaded boot, boss warm-up | worker pool as before (16 threads, 4 low-priority) |
| `fix2` | as fix1 | `threading/worker_pool/max_threads=4` |
| `fix3` (shipped) | fix2 + the effect scenes read two at a time | `max_threads=4` |
| `fix4` | fix3's code | worker pool as before |

## Commands

Start-up, one launch (a fresh user folder each time: no shader or pipeline cache, as on a first launch or after an
update; `-ColdDriverCache` also points `LOCALAPPDATA` at an empty folder and sets `__GL_SHADER_DISK_CACHE=0`):

```
powershell -NoProfile -ExecutionPolicy Bypass -File build/s45/sample_launch.ps1 -Exe <exp>/game.exe \
  -ArgsLine "--position -10000,-10000 -- --perf-log=light" -AppData build/s45/ad_<run> -Out build/s45/<run>.csv \
  -Secs 25 -ColdDriverCache
bash build/s45/table_all.sh <runs...>      # one table row a launch (build/s45/table.py)
```

`sample_launch.ps1` samples the process every ~220 ms: CPU of the whole machine (`TotalProcessorTime` deltas / 16
logical cores), threads that used over a quarter of the interval, working set, private bytes, GPU memory
(`nvidia-smi --query-gpu=memory.used`, every 1 s, minus the value before launch), and the window's reply to a
`WM_NULL` message (`SendMessageTimeout`, 250 ms: no reply counts as not answering). The first menu frame is the
perf log's file creation (Main's `_ready`, after the menu is built) plus the first row's frame. The menu columns come
from the game's own `--perf-log=light` CSV. Runs alternated (base, fix1, fix2, base, …; then fix3, fix4, …).

Where the 8 s before the menu go (the export, `--verbose`, each stdout line stamped on arrival):

```
APPDATA=build/s45/ad_owner_cold3 timeout 16 build/owner_export/game.exe --verbose --position -10000,-10000 \
  -- --perf-log=light 2>&1 | perl -MTime::HiRes=time -ne '…printf "%7.0f %s", (time-$T0)*1000, $_' 
godot --headless --path . -s build/s45/tools/script_load_times.gd      # load main.gd, then every script
godot --headless --path . -s build/s45/tools/main_load_mem.gd          # memory of loading main.gd
```

Boss entry (the export cannot run a probe script: `game.exe -s <probe>` printed the engine banner and nothing else in
6 min; so this is the editor binary running the project, a fresh user folder each run):

```
APPDATA=<fresh> godot --path . --position -10000,-10000 --resolution 2560x1440 --windowed \
  -s scripts/checks/ui_spike_probe.gd -- --rounds=8 --only=boss
```

## Raw output (excerpts)

The owner's export, `--verbose`, ms since launch: main.gd and every script it reaches compile in one 7.8 s block on
the main thread, before the first frame of the game:

```
   1357 Loading resource: res://src/app/main.gdc remapped: res://src/app/main.gdc
   9188 Completed load for: 'res://src/app/main.gd' remapped 'res://src/app/main.gdc' at thread -1
```

`script_load_times.gd` (editor binary, headless): `MAIN main.gd total_ms=20840`; then every other one of the 1,077
scripts loads in 0.0–14.7 ms (already loaded): main.gd pulls in the whole game. `main_load_mem.gd`:
`MEM load_ms=20738 static_mb 27 -> 313 resources 4 -> 1080`.

`base_c2` (sampler; t_ms, CPU %, busy threads, working set MB, reply ms; every other row): one core for 8 s and a
window that does not answer, then every core at the menu:

```
1856,4.9,1,579,250
2805,6.3,1,773,250
…
8895,6.3,1,939,250
9378,7.3,1,939,250
9825,40.9,17,985,54
10314,52.9,13,1036,70
10877,61.6,15,1131,39
```

`fix3_c2` (the same columns, every third row): the window answers in 1–10 ms through the load, then at most 4 busy
threads:

```
2103,5.4,1,472,10
…
9618,6.3,1,840,4
10272,8.5,2,846,106
11190,16.7,4,924,94
11999,19.5,4,969,65
```

`fix2` (pool capped, every effect scene requested at once): one menu frame of 9.3–9.6 s, 4.1 s after the menu,
every run (`top frames: 9260ms@13.38s(menu), 417ms@4.12s(menu) …`). The perf log's write is a low-priority pool task
that its next flush waits for; with 4 threads only one runs low-priority tasks, and it was busy with ~100 effect scene
reads. A run save's write uses the same kind of task. `fix3` reads the scenes two at a time: no such frame.

Boss appearing, editor binary, cold caches, slowest frame of the 14 after the spawn (`ui_spike_probe`, first
buckets):

```
before (f993e664), cold:   boss 2 appears round 2: yes  slowest frame 139.3 ms  frame_synced 14.1, sync_all 12.6
before (f993e664), warm:   boss 2 appears round 2: yes  slowest frame 36.5 ms  frame_synced 26.0, sync_all 25.2
after, cold, run 1:        floor boss index 2
                           boss 2 appears round 2: yes  slowest frame 33.5 ms  frame_synced 22.9, sync_all 21.9
after, cold, run 2:        boss 2 appears round 2: yes  slowest frame 34.3 ms  frame_synced 23.1, sync_all 22.3
```

## Result

### Start-up, cold caches (a first launch, or the first after an update)

| Run | First menu frame (s) | Window not answering (s) | CPU peak (% of 16 threads) | CPU mean, menu's first 6 s (%) | Busy threads max | Menu's longest frame (ms) | Menu frames > 50 ms | Last menu frame > 33 ms (s after menu) | Peak working set (MB) | GPU memory (+MB) |
|---|---|---|---|---|---|---|---|---|---|---|
| owner_cold1 | 10.1 | — | 74 | 30 | 17 | 358 | 12 | 7.9 | 1419 | 621 |
| owner_cold2 | 10.1 | — | 86 | 31 | 17 | 227 | 13 | 7.9 | 1464 | 634 |
| owner_cold3 | 10.1 | — | 90 | 32 | 17 | 331 | 12 | 8.0 | 1479 | 630 |
| base_c1 | 10.6 | 8.4 | 75 | 31 | 16 | 273 | 12 | 8.0 | 1434 | 617 |
| base_c2 | 9.8 | 8.0 | 80 | 29 | 17 | 227 | 9 | 7.8 | 1422 | 627 |
| base_c3 | 9.9 | 8.0 | 76 | 29 | 17 | 235 | 11 | 7.9 | 1489 | 582 |
| fix1_c1 | 10.6 | 0 | 76 | 28 | 17 | 242 | 13 | 7.9 | 1422 | 653 |
| fix1_c2 | 10.2 | 0 | 82 | 29 | 16 | 203 | 10 | 7.9 | 1413 | 627 |
| fix1_c3 | 9.9 | 0 | 74 | 29 | 17 | 219 | 10 | 7.8 | 1488 | 634 |
| fix2_c1 | 10.5 | 9.2 | 26 | 14 | 5 | 9260 | 8 | 13.4 | 1198 | 602 |
| fix2_c2 | 9.9 | 9.6 | 27 | 15 | 5 | 9592 | 8 | 13.7 | 1196 | 645 |
| fix2_c3 | 9.9 | 9.2 | 26 | 14 | 5 | 9257 | 11 | 14.1 | 1195 | 581 |
| **fix3_c1** | 10.9 | 0 | 26 | 13 | 4 | 419 | 12 | 14.3 | 1276 | 675 |
| **fix3_c2** | 10.4 | 0 | 27 | 14 | 5 | 339 | 14 | 15.0 | 1287 | 751 |
| **fix3_c3** | 10.0 | 0 | 26 | 13 | 5 | 356 | 13 | 14.0 | 1263 | 652 |
| fix4_c1 | 10.3 | 0 | 76 | 24 | 16 | 242 | 9 | 8.6 | 1426 | 621 |
| fix4_c2 | 10.1 | 0 | 62 | 23 | 16 | 207 | 8 | 8.6 | 1416 | 617 |
| fix4_c3 | 11.0 | 0 | 50 | 26 | 16 | 253 | 11 | 8.9 | 1425 | 1046 |

The owner's runs used the first sampler, which had no reply column (—). The window appears 0.7–3.0 s after launch in
every run (the engine's splash). fix4_c3's GPU +1046 MB is one sample; the other 17 runs read 581–751 MB.

Warm caches (the same user folder launched a second time), the owner's export: first menu frame 9.5 s, CPU peak 28 %,
5 busy threads, the menu's longest frame 65 ms, 1 frame over 50 ms, settled 0.5 s after the menu, peak working set
1289 MB.

The editor binary running the project (not exported; first sampler, 25 s, so the menu's warm-up is cut off): the
menu at 23.4 s (three cold runs: 23,397 / 23,463 / 23,398 ms to the perf log; warm 22,681 ms), CPU peak 72–80 %
cold and 75 % warm, peak working set 1323–1417 MB, GPU +341–348 MB. The 8 s single-core block is 21 s there (the
scripts compile from source): the editor run is slower, not freer. What differs for the owner is the caches: runs from
the editor reuse a warm shader cache, while an export's first launch (and the friend's) starts with none.

### Boss entry, cold caches (editor binary)

| Boss index (floor 1, seed `STAGE_SEED`) | before, cold (ms) | before, warm (ms) | after, cold run 1 (ms) | after, cold run 2 (ms) |
|---|---|---|---|---|
| **2 (the floor's boss room boss)** | 139.3 | 36.5 | **33.5** | **34.3** |
| 0 | 60.8 | 45.2 | 52.8 | 40.2 |
| 1 | 124.9 | 33.3 | 145.4 | 151.3 |
| 6 | 121.8 | 45.8 | 155.7 | 140.2 |

Only the floor's own boss is warmed (a floor brings one boss room boss; the probe also spawns the other tables, which
no real floor 1 does). Its first frame went from 139 ms to the warm level. The rest of that frame (22–26 ms of
`sync_all`, mostly `actors.spawn` building the avatar) is script time with warm caches too, and was not changed. Boss
entry in the export itself: `NOT YET RUN` (no probe runs in an export; see Commands).

## Causes found

1. **The whole game's scripts compile before the first frame, on the main thread.** Loading `main.tscn` compiles
   main.gd and the 1,076 scripts it reaches (246,292 lines): 7.8 s in the export, 20.8 s from the editor binary,
   +286 MB of static memory. During it the window does not answer (8.0–8.4 s with no reply to a message), so Windows
   shows it as not responding, over the engine's default splash (the Godot logo). One core only.
2. **Shader and pipeline compiles take every core at the menu on a cold cache.** In the first 4–5 s of the menu:
   up to 90 % of all 16 threads (17 busy), 30 % mean over 6 s, menu frames of 200–360 ms. With a warm cache the same
   moment is 28 % and 5 threads. The worker pool is as large as the machine (16 threads), so the compiles and the
   effect scenes' reads (PackFxSessionWarm asked for ~100 at once) take every core. This is the spike that can starve
   a call on a smaller PC.
3. **Requesting every effect scene at once starves other low-priority tasks.** Harmless with 16 threads; with the
   pool capped it held one menu frame for 9.3 s (fix2).
4. **A boss's model compiles its pipelines the first time it is drawn,** on the boss room's entry: 125–140 ms on a
   cold cache. ShaderWarmup drew the floor's enemies behind the loading cover but no boss.
5. Not causes: the menu does not run uncapped (vsync on by default, mean menu frame 7.8 ms); no content `.tres` or
   model is read before the menu (the verbose log shows only fonts, the theme and the menu's pictures after
   main.gd).

## Fixes

| Fix | What | Effect measured |
|---|---|---|
| Title splash (Q45a) | `application/boot_splash/image` = `assets/ui/menu/boot_splash.png` (the menu logo, 640 px on 1920 × 1080, on the loading cover's ink `#070913`; made by `scripts/art/make_boot_splash.gd`), `bg_color` the same ink | no Godot logo; the Godot licence stays in the Credits |
| Threaded boot | `run/main_scene` = `src/app/boot.tscn` (`BootSplash`): the same title drawn while `main.tscn` loads on a loader thread, then Main takes its place | the window answers through the load: 8.0–8.4 s not answering → 0 s; the menu at the same time (10.0–10.9 s against 9.8–10.6 s) |
| Worker pool cap | `threading/worker_pool/max_threads=4` | CPU peak 74–90 % → 26–27 %; busy threads 16–17 → 4–5; working set −150 to −200 MB. Cost: the cold menu warm-up settles at 14–15 s after the menu instead of 8–9 s, and its longest frame is 339–419 ms instead of 203–253 ms |
| Effect scenes two at a time | `PackFx.request_scenes` queues, `pump_requests` reads at most 2 at once | with the cap, the 9.3 s menu frame is gone |
| Boss warm-up | `ShaderWarmup` builds the floor's bosses (`WorldReader.floor_boss_kinds`: the boss room's, the final fight's bodies, the Twin Wardens' second body) behind the loading cover | the floor's boss's first frame, cold: 139 ms → 34 ms |

Not fixed, left for the owner's call: the 8 s of script compiling itself (one core, behind the title now). Making it
shorter means loading fewer scripts before the menu (the menu reaches every script through Main's types); that is a
restructure, not part of this step.

The friend's PC: `OWNER ONLY`. The cap's choice (4) is a starting value measured only on this 16-thread PC; on a
machine with 4 threads or fewer it changes nothing.

## Step 45b: the title holds until the menu is warm, the work paced (P26)

- **Status:** RUN (the build PC, scripted, the owner's go for timing; this agent's one process at a time, no other
  agent ran Godot). The friend's PC: `OWNER ONLY`.
- **Build:** before = the lead's head `08db162d` (step 45 merged); after = this step's commit on `v0125-s45b`. The
  after pack was exported from the tree before one last refactor (the effect warm-up names its group `&"boot_warm"`
  by value instead of through `BootSplash.WARM_GROUP`, which the arch test forbids; same value, same behaviour).
- **Machine:** i7-10700K (8 cores, 16 threads), RTX 3060, Windows 11 Pro 10.0.26200; Godot
  `4.7.2.stable.official.ed1daf0bf` (Vulkan 1.4.351, Forward+). `tasklist | grep -ci game.exe` was 0 after every
  launch.
- **Date:** 2026-11-24. **Who ran it:** agent.

### What changed

| Piece | What |
|---|---|
| `BootSplash` (`src/app/boot_splash.gd`, `boot.tscn`) | Now a `CanvasLayer` on layer 128: the title (logo on the ink) and a thin bar under it (320 × 2 px, the card art's line colours, no text). It loads `main.tscn` on a thread (as in step 45), then puts Main in **under** the title and waits for every node in the group `boot_warm` to answer `boot_warm_progress() == 1`, then for 20 frames in a row under 40 ms, then fades out (0.3 s). Input is swallowed until it is gone; 120 s at most under it. It still names no game class (the boot scene compiles nothing of the game before its first frame) and starts `BootWarm` by path. |
| `BootWarm` (`src/app/boot_warm.gd`) | One high-priority worker task reads the model files every first floor reads (`ViewWarmup.warm_common`: the bosses but the final three, the enemies, the Loop device, the portal, the kit's pieces and the chest, the shop's tent and wares). The floor's own part (its door, wall textures, vendor, the final three) stays in the floor's load. |
| `PackFxSessionWarm` | Paced by frame time: after a frame under 25 ms, up to 2 ids start (the batch doubles 1 → 2), the spawning stops after 6 ms of the frame and only while the id's family has room; after a slower frame none starts (30 frames in a row at most). In the `boot_warm` group with its share of ids warmed. Was: one id every 4 frames behind a live menu, whatever the frames did. |
| `threading/worker_pool/low_priority_thread_ratio=0.5` | 2 of the 4 pool threads take low-priority tasks (the effect scenes' reads); at the default 0.3 there was 1, and the 2 reads `PackFx.IN_FLIGHT` allows ran one by one. The 4-thread cap is kept. |

Tried and dropped (one trial launch each, cold then warm, the same scripts; "lift" is `lift_ms - main_ms`):

| Trial | Lift after Main is in, cold / warm (s) | Why dropped |
|---|---|---|
| ratio 0.3 (default), batch up to 16 | 16.3 / 15.4 | the reads ran one at a time; frames up to 0.5 s under the title |
| ratio 0.75, 3 reads at once, 1 model task | 10.7 / 7.9 | every pool thread busy with reads and models; kept one free instead (below) |
| ratio 0.75, 3 reads, the models as 2 tasks | — | **hung at the title, cold and warm** (CPU 0 %, no window reply for 30 s, killed by the sampler) |
| **kept:** ratio 0.5, 2 reads, 1 model task, batch up to 2 | 11.3 / 9.0 | |

### Commands

The export (no export templates on this PC, scons missing; the method of step 45): the owner's `game.exe` (the 4.7.2
release template, `application/modify_resources=false`) and the owner's release library from
`C:\Users\extri\Desktop\game_windows_x86_64` (both 2026-11-23 17:46, older than the last native commit `68698e79`:
for measuring start-up only, not for shipping), beside a pack exported from the worktree:

```
godot --headless --path . --export-pack "Windows Desktop" C:/zd45b/x/game.pck
cp <owner export>/game.exe <owner export>/zd_native.windows.template_release.x86_64.dll C:/zd45b/x/
```

One launch (a Python sampler with ctypes written for this step, `C:/zd45b/sampler.py`, deleted after):

```
python sampler.py C:/zd45b/x/game.exe C:/zd45b/runs/<run> 40 C:/zd45b/ad/<folder> cold|warm \
  -- --position -10000,-10000 -- --perf-log=light
```

- Every 100 ms: the game's CPU (`GetProcessTimes` delta over 16 logical cores), busy threads (a thread whose
  `GetThreadTimes` delta is over a quarter of the interval), the working set.
- A second thread sends `WM_NULL` to the game's visible window (`SendMessageTimeout`, 250 ms) every ~50 ms; "not
  answering" is the time of the pings with no reply in 250 ms.
- `cold`: a fresh `APPDATA` (no `user://` shader or pipeline cache), `LOCALAPPDATA` pointed at an empty folder and
  `__GL_SHADER_DISK_CACHE=0` (that folder stayed empty: the driver's own cache may still be warm). `warm`: the third
  cold run's folder launched twice more.
- Window: the first sample with a visible window. Menu: before, the perf log's creation (Main's `_ready` shows the
  menu) plus its first row; after, the title's lift, which the game prints with `--perf-log`
  (`BootSplash._lift`): `ZD_BOOT main_ms=<Main in> lift_ms=<fade starts> <job>_ms=<job done>`.
- Menu frames: the perf log's `frame_ms` in the 5 s from the menu; the last frame over 33 ms at any time after it.
- CPU statistics over 0–35 s from the launch (every run's work is over by 25 s).
- `bash series.sh before|after`: 3 cold then 2 warm launches in a row; `analyze.py` made the table; `plot.py` (PIL)
  drew `startup_cpu_45b.png`.

### Raw output (excerpts)

The title's line, after (stdout, ms since the engine started):

```
after_c1  ZD_BOOT main_ms=9841 lift_ms=21177 BootWarm_ms=19919 PackFxSessionWarm_ms=21177
after_c2  ZD_BOOT main_ms=9782 lift_ms=21408 BootWarm_ms=20464 PackFxSessionWarm_ms=21408
after_c3  ZD_BOOT main_ms=9717 lift_ms=20999 BootWarm_ms=20005 PackFxSessionWarm_ms=20999
after_w1  ZD_BOOT main_ms=9106 lift_ms=18154 BootWarm_ms=16889 PackFxSessionWarm_ms=18154
after_w2  ZD_BOOT main_ms=9038 lift_ms=17824 BootWarm_ms=16664 PackFxSessionWarm_ms=17824
```

CPU by second (`second:mean %/most busy threads`), the first cold and the first warm run:

```
before_c1 0:8/5 1:13/5 2:7/2 … 9:8/2 10:19/5 11:14/5 12:9/4 13:13/4 14:17/4 15:12/4 16:7/1 17:7/2 18:11/4 19:7/2 20:10/4 21:11/4 22:7/1 23:8/4 24:6/4 25:0/0
after_c1  0:7/5 1:14/5 2:8/2 … 9:9/4 10:17/4 11:16/4 12:21/5 13:19/5 14:20/4 15:19/5 16:18/5 17:18/5 18:14/5 19:19/4 20:14/5 21:6/4 22:0/0
before_w1 0:7/2 1:9/5 2:7/1 … 9:8/4 10:8/2 11:7/1 12:7/2 13:8/4 … 20:8/3 21:7/1 22:6/2 23:1/0
after_w1  0:7/2 1:9/5 2:6/1 … 9:13/5 10:16/3 11:14/4 12:16/5 13:18/4 14:17/5 15:13/4 16:16/5 17:14/4 18:3/4 19:1/1
```

Pings with no reply in 250 ms (s since launch):

```
before_c1: 0.8 1.1 1.4 1.7 14.1          after_c1: 0.8 1.1 1.4 1.7 10.3 10.6 11.2 11.5 14.2 15.1
before_c2: 0.7 1.0 1.3 1.6 13.7          after_c2: 0.7 1.0 1.3 1.6 10.2 10.5 10.8 11.1 11.5 14.3 15.4
before_c3: 0.7 1.0 1.3 1.6 13.8          after_c3: 0.7 1.0 1.3 1.6 10.1 10.4 11.0 11.3 14.1 15.2
```

The first four in every run are the engine's own start (the window is up at 0.6–0.7 s, before the first scene
draws). After, the 10–11.5 s ones are Main's first frames under the title (frames of 0.6–0.9 s in a trial's perf log:
the menu's first draw and the first effects' compiles).

### Result

| Run | Window (s) | Menu (s) | Not answering (s) | CPU peak % | CPU p95 % | CPU mean % (0–35 s) | Busy threads max | Worst menu frame, first 5 s (ms) | Menu frames > 33 ms, first 5 s | Last menu frame > 33 ms (s after menu) | Peak working set (MB) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| before_c1 | 0.7 | 10.0 | 1.28 | 28 | 20 | 6.7 | 5 | 351 | 10 | 14.3 | 1262 |
| before_c2 | 0.6 | 9.8 | 1.29 | 29 | 20 | 7.3 | 5 | 344 | 10 | 14.0 | 1256 |
| before_c3 | 0.6 | 9.9 | 1.28 | 28 | 21 | 6.7 | 5 | 333 | 9 | 14.2 | 1259 |
| before_w1 | 0.7 | 9.2 | 0.51 | 21 | 9 | 4.9 | 5 | 88 | 4 | 4.8 | 1235 |
| before_w2 | 0.7 | 9.2 | 0.25 | 22 | 11 | 6.0 | 5 | 83 | 5 | 13.8 | 1237 |
| **after_c1** | 0.7 | 21.2 | 2.59 | 29 | 22 | 8.3 | 5 | 16 | 0 | 0.0 | 1581 |
| **after_c2** | 0.6 | 21.4 | 2.85 | 28 | 22 | 8.5 | 5 | 11 | 0 | 0.0 | 1580 |
| **after_c3** | 0.6 | 21.0 | 2.58 | 27 | 22 | 8.4 | 6 | 9 | 0 | 0.0 | 1585 |
| **after_w1** | 0.6 | 18.2 | 0.51 | 22 | 18 | 6.0 | 5 | 12 | 0 | 0.0 | 1561 |
| **after_w2** | 0.6 | 17.8 | 0.51 | 22 | 18 | 5.7 | 5 | 10 | 0 | 0.0 | 1548 |

![CPU over time, cold launches, before and after](startup_cpu_45b.png)

What it shows:
- **The menu is smooth from its first frame:** the worst frame of its first 5 s is 9–16 ms (was 333–351 ms cold,
  83–88 ms warm), and no frame after it is over 33 ms in the 40 s sampled (before, cold, the last was 14 s after it).
- **The load is level, not in bursts:** cold, from Main's arrival (~10 s) to the lift, the CPU holds at 14–21 % a
  second (4–5 busy threads), where before it swung 7–19 % behind the menu. The peak is unchanged (27–29 %: the
  4-thread cap); p95 22 % against 20–21 %. All the work is over at ~21 s instead of ~24 s.
- **The menu comes later:** cold 21.0–21.4 s (was 9.8–10.0 s, with the work running behind it until ~24 s).
  **Warm 17.8–18.2 s (was 9.2 s): the brief's "warm launches not slowed noticeably" is NOT MET.** On a warm cache
  the effect scenes' reads (~9 s on 2 threads) and the model files (~8 s on 1 thread) still take that long; before,
  they ran behind a menu with 83–88 ms frames. Left for the owner (`OWNER_TODO.md`); not retuned further.
- **Window replies:** Windows' "not responding" (5 s without a reply) never happened. Pings over 250 ms: 2.6–2.85 s
  cold (was 1.3 s), from Main's arrival under the title (frames of 0.6–0.9 s). Warm: 0.51 s, as before.
- The peak working set is ~320 MB higher: the run's models are read at the title (before, at the first floor's load).
- Not measured: the first floor's load time now that it reads fewer models, `NOT YET RUN`; the friend's PC
  `OWNER ONLY`.
