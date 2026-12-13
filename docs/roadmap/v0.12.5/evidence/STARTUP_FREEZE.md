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

## Step 45c: the long hold only on a first launch (D45b)

- **Status:** RUN (the build PC, scripted, the owner's go for timing; this agent's one Godot process at a time, no
  other agent ran Godot). The friend's PC: `OWNER ONLY`.
- **Build:** base `73ffa321` (the lead's head) plus this step's code, exported from the worktree before the commit
  (`git diff | sha1sum` = `a3c170fbedd7`, the same diff the step's commit holds; the docs came after). The step's
  commit is the `v0.12.5 Step 45c` commit on `v0125-s45c`.
- **Machine:** i7-10700K (8 cores, 16 threads), RTX 3060, Windows 11 Pro 10.0.26200; Godot 4.7.2 (Vulkan, Forward+).
  `tasklist | grep -ci game.exe` was 0 after every launch.
- **Date:** 2026-11-24. **Who ran it:** agent.

### What changed

| Piece | What |
|---|---|
| Cold or warm (`BootSplash.is_warm_start`) | A marker `user://boot_warm.cfg` holds the build id: the game's version, the engine's build hash, the executable's and its `.pck`'s file times, the video adapter and its driver version. Warm = the marker names this build **and** `user://shader_cache` is there (no renderer: the marker alone). Written only after a cold launch's jobs all reported done. An update or a new export changes the id, so it is cold again (seen below: the first launch of a re-exported pack on a warm folder came up `start=cold`). |
| Cold launch | 45b's hold unchanged: every `boot_warm` job done, then 20 frames under 40 ms, then the fade. |
| Warm launch | The title lifts once Main is in and 20 frames in a row are under 40 ms (the bar follows those frames). After the fade the title hides, lets input through, and waits (phase `TAIL`) for the jobs, which go on behind the menu with their own pacing (effect spawns by frame time, 2 scene reads, the models on one worker; the 4-thread cap kept). |
| The model job (`ViewWarmup.start_common / common_done / finish_common`) | The task now lives in ViewWarmup. Whatever reads the same caches waits for it: a load behind the cover (`CoverLoads.behind`: a new run, Continue, Restart, the Training Room) waits behind the cover before its work; the hub (`Main._show_hub`, built at once on the main thread) opens behind the cover after it when it still runs; the Playground (a dev tool) waits for it outright. The effects a floor finds not warmed yet are warmed by its own load, as before (`PackFx.pending_warm_ids`). |

### Commands

The method of step 45b, in `C:/Users/extri/Desktop/zerodepth/m45c/` (deleted after): the owner's `game.exe` and
release library from `C:\Users\extri\Desktop\game_windows_x86_64` (2026-11-23, for measuring start-up only) beside a
pack exported from the worktree; 45b's sampler (`sampler.py`, copied unchanged) and `analyze.py` (paths changed;
it also reads the warm launch's second line, `ZD_BOOT_TAIL`, for "warm-up done").

```
godot --headless --path . --export-pack "Windows Desktop" C:/Users/extri/Desktop/zerodepth/m45c/x/game.pck
bash series.sh after      # 2 cold launches (fresh APPDATA and LOCALAPPDATA), then 3 warm ones of the 2nd's folder
python -I analyze.py after_c1 after_c2 after_w1 after_w2 after_w3
```

One launch: `python -I sampler.py <m45c>/x/game.exe <m45c>/runs/<run> 40 <m45c>/ad/<folder> cold|warm --
--position -10000,-10000 -- --perf-log=light`. Menu = `lift_ms` (the fade's start); menu frames from the perf log
(it starts with Main's `_ready`; the lift is `lift_ms - main_ms` into it). CPU statistics over 0–35 s.

### Raw output (excerpts)

```
after_c1 exit 0 games=0
after_c2 exit 0 games=0
after_w1 exit 0 games=0
after_w2 exit 0 games=0
after_w3 exit 0 games=0
21943 ZD_BOOT start=cold main_ms=10410 lift_ms=21715 now_ms=21715 BootWarm_ms=20486 PackFxSessionWarm_ms=21709
21143 ZD_BOOT start=cold main_ms=9813 lift_ms=21120 now_ms=21120 BootWarm_ms=20168 PackFxSessionWarm_ms=21114
9280 ZD_BOOT start=warm main_ms=9112 lift_ms=9258 now_ms=9258
17977 ZD_BOOT_TAIL start=warm main_ms=9112 lift_ms=9258 now_ms=17955 BootWarm_ms=16648 PackFxSessionWarm_ms=17955
9327 ZD_BOOT start=warm main_ms=9155 lift_ms=9305 now_ms=9305
17856 ZD_BOOT_TAIL start=warm main_ms=9155 lift_ms=9305 now_ms=17834 BootWarm_ms=16595 PackFxSessionWarm_ms=17834
9236 ZD_BOOT start=warm main_ms=9067 lift_ms=9215 now_ms=9215
17758 ZD_BOOT_TAIL start=warm main_ms=9067 lift_ms=9215 now_ms=17737 BootWarm_ms=16519 PackFxSessionWarm_ms=17737
```

CPU by second (`second:mean %/most busy threads`):

```
after_c1 0:6/2 1:16/5 2:8/5 3:8/2 … 9:9/3 10:11/4 11:16/4 12:17/4 13:18/4 14:18/5 15:21/5 16:18/5 17:17/4 18:18/5 19:17/6 20:18/5 21:16/5 22:1/1
after_c2 0:7/5 1:13/5 2:8/2 … 9:8/4 10:16/3 11:16/4 12:18/4 13:18/4 14:19/4 15:20/4 16:18/5 17:18/5 18:16/5 19:19/5 20:15/5 21:5/4 22:0/0
after_w1 0:7/4 1:8/5 2:6/1 … 9:13/5 10:16/4 11:15/4 12:16/4 13:18/4 14:17/4 15:15/5 16:16/5 17:13/3 18:1/0
after_w2 0:7/2 1:7/1 2:6/1 … 9:12/4 10:15/3 11:14/3 12:16/4 13:18/4 14:17/4 15:14/5 16:16/4 17:12/4 18:1/1
after_w3 0:6/2 1:7/2 2:6/1 … 9:13/4 10:15/4 11:14/3 12:16/4 13:17/4 14:16/4 15:15/4 16:16/4 17:10/3 18:0/0
```

Pings with no reply in 250 ms (s since launch):

```
after_c1: 1.0 1.3 1.6 1.9 2.2 11.1 11.4 12.0 12.3 15.0 15.3 15.9
after_c2: 0.7 1.0 1.3 1.6 10.2 10.5 10.9 11.2 11.5 14.2 15.3
after_w1: 0.8
after_w2: 0.8
after_w3: 0.8
```

The warm launches' menu frames over 33 ms (perf log: `frame t_s frame_ms`; t_s from Main's arrival, the lift at
0.15–0.19 s):

```
after_w1: 64 0.569 110.6 | 91 0.801 57.8 | 169 1.354 33.8 | 337 2.587 45.0 | 439 3.372 79.6 | 441 3.419 37.4 | 495 3.816 36.8 | 975 7.245 42.5
after_w2: 63 0.503 49.0 | 99 0.780 42.1 | 307 2.239 34.2 | 454 3.312 38.3 | 1212 8.638 36.6
after_w3: 63 0.502 51.3 | 99 0.775 40.2 | 459 3.323 37.9
```

### Result

| Run | Window (s) | Menu (s) | Warm-up done (s) | Not answering (s) | CPU peak % | CPU p95 % | CPU mean % (0–35 s) | Busy threads max | Worst menu frame, first 5 s (ms) | Menu frames > 33 ms, first 5 s | Last menu frame > 33 ms (s after menu) | Peak working set (MB) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| after_c1 | 0.9 | 21.7 | 21.7 | 3.12 | 27 | 22 | 8.8 | 6 | 10 | 0 | 0.0 | 1593 |
| after_c2 | 0.6 | 21.1 | 21.1 | 2.85 | 28 | 22 | 7.9 | 5 | 10 | 0 | 0.0 | 1585 |
| after_w1 | 0.7 | 9.3 | 18.0 | 0.27 | 22 | 18 | 6.4 | 5 | 111 | 7 | 7.1 | 1563 |
| after_w2 | 0.7 | 9.3 | 17.8 | 0.26 | 21 | 18 | 5.8 | 5 | 49 | 4 | 8.5 | 1549 |
| after_w3 | 0.7 | 9.2 | 17.7 | 0.26 | 22 | 18 | 5.5 | 4 | 51 | 3 | 3.2 | 1547 |

What it shows:
- **Cold: as 45b.** The menu at 21.1–21.7 s (45b: 21.0–21.4 s), smooth from its first frame (worst 10 ms, none over
  33 ms in the 40 s), CPU level at 15–21 % a second, peak 27–28 %.
- **Warm: the menu at 9.2–9.3 s** (45b: 17.8–18.2 s; before 45b: 9.2 s). The rest of the warm-up runs behind the
  menu until 17.7–18.0 s, CPU level (12–18 % a second, peak 21–22 %, 4–5 busy threads), the window answering
  (0.26 s of late pings, all at 0.8 s, the engine's own start).
- **Warm: the smooth-menu rule is NOT MET.** Worst frame of the menu's first 5 s 49–111 ms, 3–7 frames over 33 ms
  (45b's held menu: 10–12 ms, none; before 45b: 83–88 ms, 4–5 frames). The last one 3–8.5 s after the menu.
- **The cause is the effect warm-up's spawns behind the menu.** One warm launch each, a temporary switch (removed;
  not in the commit) on the same code:

  | Trial (warm) | Menu (s) | Warm-up done (s) | Worst menu frame, first 5 s (ms) | Frames > 33 ms, first 5 s |
  |---|---|---|---|---|
  | both jobs (as shipped) | 9.2 | 17.7 | 48 | 3 |
  | the effect warm-up only | 9.3 | 16.1 | 41 | 2 |
  | the model job only | 9.3 | 16.7 | 22 | 0 |

  Frame-time pacing cannot help here: a single spawn's frame (its pipelines made from the cache) is the long one.
  Not retuned; left for the owner (`OWNER_TODO.md` D45c). The way out the numbers point to: on a warm launch, keep
  the effect scenes' reads behind the menu but leave the spawns to the first floor's load (it already warms the ids
  left), at the cost of a longer first load, `NOT YET RUN`.
- The first launch of a re-exported pack on a folder warmed by the previous export came up `start=cold` (17.1 s,
  `ZD_BOOT start=cold main_ms=9585 lift_ms=17130`, the trial pack with the effect warm-up switched off): a new
  export counts as cold.
- Not measured: a run started from a warm menu before its warm-up is done, in the export (`NOT YET RUN`; the e2e
  drives it headless: the load waits behind the cover for the model job, then the floor goes live); the friend's PC
  `OWNER ONLY`.

## Step 45d: a warm launch draws the effects under the first floor's cover (D45c)

- **Status:** RUN (the build PC, scripted, the owner's go for timing; this agent the only Godot job, one process at a
  time). The friend's PC: `OWNER ONLY`.
- **Build:** before = the lead's head `0d5a809b`; after = `0d5a809b` plus this step's code (`git diff | sha1sum` =
  `3526d5adc588`, the diff the step's commit holds; the docs came after). Both packs also carried a measuring probe
  (below; removed, not in the commit).
- **Machine:** i7-10700K (8 cores, 16 threads), RTX 3060, Windows 11 Pro 10.0.26200; Godot 4.7.2 (Vulkan, Forward+).
  `tasklist | grep -ci game.exe` was 0 after every launch.
- **Date:** 2026-11-24. **Who ran it:** agent.

### What changed

| Piece | What |
|---|---|
| `PackFxSessionWarm` | `draws`: Main starts it with `not BootSplash.is_warm_start()`. Drawing (a first launch): as 45b/45c, under the title. Reading only (a later launch): the effect scenes are queued and read behind the menu (2 at once, the 4-thread cap kept), no viewport, no spawn; its `boot_warm_progress()` is 1 once every read is asked. |
| The first floor's load (`WorldViewRoot._queue_pack_warmup`) | The same list: every id not warmed this session (`PackFx.pending_warm_ids`), so on a warm launch all 242, under the cover. Now **paced** jobs (`ViewBuildQueue.add_next_paced`): after a frame under 25 ms up to a batch start (1, doubling to 2), after a slower frame none starts and the batch halves (30 slow frames in a row at most). Was: as many as the 6 ms budget let in one frame. |
| `PackFx._scene` | A scene not read yet is read through the loader threads' path too (request, then wait for it), not `load()`: the first e2e run of the warm path (a run started while the reads went on, headless) got an instance with a null texture (`Parameter "t" is null` at `texture_2d_initialize`, from `PackFx._make`); with the change the same e2e ran clean (one run each). |

### Commands

The method of steps 45b and 45c, in `C:/Users/extri/Desktop/zerodepth/m45d/` (deleted after): the owner's `game.exe`
and release library from `C:\Users\extri\Desktop\game_windows_x86_64` (2026-11-23, for measuring start-up only)
beside a pack exported from the worktree; 45b's sampler (`sampler.py`, copied unchanged from `C:/zd45b`). The
"before" pack was exported from the same worktree with the step's files checked out at `0d5a809b`
(`git checkout -- src tests`), then the step's diff applied back (`git apply`) for the "after" pack.

A probe (`src/app/m45d_probe.gd`, measuring only, added by one line at the end of `Main._ready` in both packs and
removed after): with `--m45d-run=25000`, at 25 s after the engine started it starts a new run from the menu as the
build pick does (`loads.behind(..., _covered_start, ...)`) and on `CoverLoads.finished` (the floor live, the cover's
fade starting) prints `M45D_LOAD from_ms end_ms load_ms total_ms frames worst_ms over33 warmed` (`warmed`: the ids
warmed this session).

```
godot --headless --path . --export-pack "Windows Desktop" C:/Users/extri/Desktop/zerodepth/m45d/x/game.pck
bash series.sh before|after   # 1 cold launch (fresh APPDATA and LOCALAPPDATA), then 3 warm ones of its folder
python -I analyze.py <v>_c1 <v>_w1 <v>_w2 <v>_w3
python -I excerpt.py <v>_c1 <v>_w1 <v>_w2 <v>_w3
```

One launch: `python -I sampler.py <m45d>/x/game.exe <m45d>/runs/<run> 45 <m45d>/ad/<v>_c1 cold|warm --
--position -10000,-10000 -- --perf-log=light --m45d-run=25000`. Menu = `lift_ms`. Menu frames: the perf log's rows
whose scene is `menu`, in the 5 s from the lift. Load frames: the perf log's rows whose scene is `loading`. CPU
statistics over 0–24 s (the menu, before the run starts at 25 s).

### Raw output (excerpts)

```
before_c1 exit 0 games=0 | before_w1 exit 0 games=0 | before_w2 exit 0 games=0 | before_w3 exit 0 games=0
after_c1 exit 0 games=0  | after_w1 exit 0 games=0  | after_w2 exit 0 games=0  | after_w3 exit 0 games=0
(before)
33178 ZD_BOOT start=cold main_ms=12318 lift_ms=32901 now_ms=32901 BootWarm_ms=25044 PackFxSessionWarm_ms=32829
42799 M45D_LOAD from_ms=25002 end_ms=42522 load_ms=17520 total_ms=17479 frames=485 worst_ms=4077.1 over33=50 warmed=242
11343 ZD_BOOT start=warm main_ms=11153 lift_ms=11302 now_ms=11302
21379 ZD_BOOT_TAIL start=warm main_ms=11153 lift_ms=11302 now_ms=21338 BootWarm_ms=19878 PackFxSessionWarm_ms=21338
36466 M45D_LOAD from_ms=25004 end_ms=36425 load_ms=11421 total_ms=11408 frames=451 worst_ms=3063.4 over33=27 warmed=242
11476 ZD_BOOT start=warm main_ms=11276 lift_ms=11438 now_ms=11438
21637 ZD_BOOT_TAIL start=warm main_ms=11276 lift_ms=11438 now_ms=21599 BootWarm_ms=20036 PackFxSessionWarm_ms=21599
34817 M45D_LOAD from_ms=25002 end_ms=34780 load_ms=9778 total_ms=9763 frames=480 worst_ms=3077.0 over33=30 warmed=242
11432 ZD_BOOT start=warm main_ms=11261 lift_ms=11405 now_ms=11405
21253 ZD_BOOT_TAIL start=warm main_ms=11261 lift_ms=11405 now_ms=21226 BootWarm_ms=19829 PackFxSessionWarm_ms=21226
36527 M45D_LOAD from_ms=25002 end_ms=36500 load_ms=11498 total_ms=11484 frames=497 worst_ms=3018.8 over33=26 warmed=242
(after)
33978 ZD_BOOT start=cold main_ms=13124 lift_ms=33951 now_ms=33951 BootWarm_ms=25999 PackFxSessionWarm_ms=33883
43374 M45D_LOAD from_ms=25001 end_ms=43348 load_ms=18347 total_ms=17349 frames=546 worst_ms=3992.0 over33=56 warmed=242
11540 ZD_BOOT start=warm main_ms=11366 lift_ms=11512 now_ms=11512
21297 ZD_BOOT_TAIL start=warm main_ms=11366 lift_ms=11512 now_ms=21269 BootWarm_ms=20075 PackFxSessionWarm_ms=21269
36419 M45D_LOAD from_ms=25005 end_ms=36391 load_ms=11386 total_ms=11371 frames=643 worst_ms=3200.9 over33=32 warmed=242
11501 ZD_BOOT start=warm main_ms=11320 lift_ms=11463 now_ms=11463
21349 ZD_BOOT_TAIL start=warm main_ms=11320 lift_ms=11463 now_ms=21312 BootWarm_ms=20000 PackFxSessionWarm_ms=21312
35594 M45D_LOAD from_ms=25004 end_ms=35556 load_ms=10552 total_ms=10538 frames=636 worst_ms=3015.3 over33=29 warmed=242
11473 ZD_BOOT start=warm main_ms=11303 lift_ms=11447 now_ms=11447
21392 ZD_BOOT_TAIL start=warm main_ms=11303 lift_ms=11447 now_ms=21366 BootWarm_ms=19983 PackFxSessionWarm_ms=21366
35688 M45D_LOAD from_ms=25002 end_ms=35662 load_ms=10660 total_ms=10646 frames=632 worst_ms=3167.4 over33=27 warmed=242
```

The warm launches' menu frames over 33 ms (perf log: `frame t_s frame_ms`, t_s from Main's arrival; the lift at
0.14–0.16 s, so frame 0 is under the title):

```
before_w1: 0 0.046 45.8 | 75 0.704 148.2 | 107 1.000 89.8 | 193 1.629 38.1 | 342 2.724 43.0 | 388 3.089 59.7 | 491 3.965 138.9 | 493 4.025 57.0 | 551 4.480 56.5 | 592 4.775 34.8
before_w2: 0 0.052 52.2 | 71 0.688 150.5 | 102 0.989 97.9 | 175 1.545 43.2 | 381 3.059 64.0 | 488 3.921 106.6 | 490 3.984 59.1 | 546 4.419 52.1 | 586 4.717 39.9 | 828 6.459 47.5
before_w3: 0 0.038 38.2 | 71 0.590 72.4 | 113 0.912 46.8 | 352 2.593 40.3 | 513 3.769 55.3 | 1009 7.267 41.0
after_w1:  0 0.042 41.9
after_w2:  0 0.039 38.6
after_w3:  0 0.039 39.0
```

The 8 longest frames under the first floor's cover (ms):

```
before_w1: 3063 2321 441 280 207 130 112 105      after_w1: 3201 536 308 220 184 151 134 97
before_w2: 3077 531 244 228 206 139 122 110       after_w2: 3015 454 227 225 175 135 90 87
before_w3: 3019 2146 436 263 219 180 138 88       after_w3: 3167 459 276 248 171 129 85 82
```

CPU by second (`second:mean %/most busy threads`), one warm launch each:

```
before_w1 0:7/2 1:10/5 2:7/2 … 10:7/1 11:13/4 12:17/5 13:15/4 14:16/4 15:19/5 16:18/5 17:17/4 18:15/5 19:16/4 20:13/5 21:6/3 22:0/1 23:0/1 24:0/0 25:6/1 26:6/1 27:6/2 28:16/5 29:11/5 30:12/5 31:6/1 32:5/1 33:9/5 34:12/3 35:7/3 36:10/3 37:4/1
after_w1  0:7/4 1:11/5 2:7/2 … 10:7/1 11:10/3 12:16/5 13:15/5 14:14/3 15:16/4 16:17/4 17:18/4 18:14/4 19:16/5 20:14/4 21:6/3 22:1/1 23:0/0 24:0/1 25:6/2 26:6/2 27:6/2 28:14/5 29:14/5 30:9/6 31:6/1 32:6/1 33:4/1 34:18/5 35:7/3 36:8/3 37:10/3
```

No `ERROR` line in any launch's stdout.

### Result

| Run | Menu (s) | Warm-up done (s) | CPU peak % | CPU p95 % | CPU mean % (0–24 s) | Worst menu frame, first 5 s (ms) | Menu frames > 33 ms, first 5 s | Last menu frame > 33 ms (s after menu) | First floor load (s) | Worst load frame (ms) | Load frames > 33 ms | Load frames | Ids warmed at the lift | Peak working set (MB) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| before_c1 | 32.9 | 32.9 | 27 | 23 | 12.7 | — | — | — | (17.52) | (4077) | (49) | (485) | 242 | 2542 |
| before_w1 | 11.3 | 21.3 | 24 | 20 | 10.3 | 148 | 9 | 10.0 | 11.42 | 3063 | 27 | 451 | 242 | 2823 |
| before_w2 | 11.4 | 21.6 | 24 | 20 | 10.3 | 151 | 8 | 10.1 | 9.78 | 3077 | 30 | 480 | 242 | 2539 |
| before_w3 | 11.4 | 21.2 | 22 | 18 | 9.7 | 72 | 4 | 7.1 | 11.50 | 3019 | 26 | 497 | 242 | 2554 |
| after_c1 | 34.0 | 34.0 | 26 | 22 | 12.2 | — | — | — | (18.35) | (3992) | (56) | (546) | 242 | 2528 |
| **after_w1** | 11.5 | 21.3 | 21 | 19 | 9.9 | 30 | 0 | 0.0 | 11.39 | 3201 | 32 | 643 | 242 | 2776 |
| **after_w2** | 11.5 | 21.3 | 24 | 20 | 10.7 | 30 | 0 | 0.0 | 10.55 | 3015 | 29 | 636 | 242 | 2510 |
| **after_w3** | 11.4 | 21.4 | 22 | 19 | 10.0 | 25 | 0 | 0.0 | 10.66 | 3167 | 27 | 632 | 242 | 2474 |

The cold rows' menu-frame cells are `—` and their load cells are in brackets: the probe started the run at 25 s,
under the cold title (it lifts at 33–34 s), so there were no menu frames after the lift and that load overlapped the
title's warm-up. They are kept only to compare the title's own lift, before and after.

What it shows:
- **Warm: the menu is smooth from its lift. Target MET:** no menu frame over 33 ms in its first 5 s (and none later
  in the ~13 s of menu sampled), worst 25–30 ms. Before: 4–9 frames over 33 ms, worst 72–151 ms, the last 7–10 s
  after the lift.
- **Warm: the menu comes as early** (11.4–11.5 s against 11.3–11.4 s), and the reads behind it are over as early
  (21.3–21.4 s against 21.2–21.6 s). CPU over the menu is level as before (peak 21–24 %, p95 19–20 %, mean
  9.9–10.7 %; before 22–24 / 18–20 / 9.7–10.3).
- **Warm: the first floor's load is not measurably longer:** 10.55–11.39 s (mean 10.87 s) against 9.78–11.50 s
  (mean 10.90 s), with all 242 effects drawn under its cover before it lifts. It draws more frames (632–643 against
  451–497): the paced draws fill frames the load spent waiting on its other work. Frames over 33 ms under the cover:
  27–32 against 26–30.
- **A 3.0–3.2 s frame under the first floor's cover, before and after** (and a second one of 2.1–2.3 s in two of
  the three "before" loads). It is there without the effect draws, so it is not this step's; not chased here.
- **Cold: the same behaviour** (the title holds until every job is done, `PackFxSessionWarm_ms` just before the
  lift): 34.0 s after against 32.9 s before, one launch each. Both are much later than step 45c's cold launches
  (21.1–21.7 s), with Main in later too (12.3–13.1 s against 9.8–10.4 s), on the lead's newer head (peak working set
  ~2.5 GB; 45c ~1.6 GB) and with this run's probe loading a floor under the title from 25 s. Not investigated.
- Not measured: the friend's PC, `OWNER ONLY`.

> Note (lead, 2026-12-13): the perf-log lines above printed `ZD_BOOT` and `ZD_BOOT_TAIL`. From `lead-v0125` after
> step 45d they print `zd_boot` and `zd_boot_tail`: an upper-case literal reads as a locale key to
> `test_locale_coverage.gd`. The fields after the tag are unchanged.
