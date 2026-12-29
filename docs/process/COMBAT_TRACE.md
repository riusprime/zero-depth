# Combat profiling and the 100 FPS target

Use [the play recorder](PERF_LOG.md) for a normal session with F9 marks. Use the combat trace for repeatable comparisons. Each recorder owns the timing counters during its run. Combining them clears counters twice.

## Capture

Use the Godot 4.8 console executable as `godot`. From the repository root in PowerShell, run one process at a time. This uses a separate settings directory for the session.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Force build/codex-perf-profile).FullName
$env:LOCALAPPDATA = (New-Item -ItemType Directory -Force build/codex-perf-profile/Local).FullName
$window = @('--path', '.', '--resolution', '2560x1440', '--windowed')
$probe = @('-s', 'scripts/checks/combat_trace.gd', '--', '--size=2560x1440', '--warm=3', '--secs=8', '--suite')
godot @window --fixed-fps 60 --gpu-profile @probe --fixed-run
godot @window --fixed-fps 60 @probe --fixed-run --control
godot @window @probe --control
godot @window --fixed-fps 60 @probe --fixed-run --control --half-3d
```

The first invocation records the expensive timers. The second keeps the benchmark's frame boundaries and counters with detailed profiling off. These two runs use one simulation tick per rendered frame, uncapped wall time and fixed inputs. Compare simulation hashes and frame counts. The third uses ordinary engine timing and scripted input. Its tick counts and fights can differ. The fourth halves internal 3D dimensions solely for a diagnostic. Check the actual sizes and options in each run.json. The settings path is local to this PowerShell session.

The five cases are the basic gun, Laser with Storm, Wisps, Double Fire with Venom, and stacked Seekers. The biomes and enemy counts differ, so use the same case for before/after comparisons. For a single workload, replace `--suite` with the frame probe's biome, enemies and card flags. Avoid `--process`, which changes callback ownership, and `--fx`, which runs a separate light census. The trace already collects attack, effect and scene counts. Leave the game recorder flag off.

## Read the results

Each launch prints its own directory below `build/perf/trace_<revision>_<time>_<pid>`. Keep these ignored files locally. Feed the four directory names to the report generator. The control, half-resolution and real-time inputs are optional.

```powershell
python scripts/perf/combat_trace.py build/perf/trace_FULL --control build/perf/trace_BASE --realtime build/perf/trace_LIVE --half build/perf/trace_HALF
```

Open `profile.html` inside the full capture. All data needed to read the charts is embedded. The plot and top row use the matched control where available. Tables below it use the instrumented run. The report checks frame totals and rejects mismatched fixed workloads.

- **frames.csv** has one row per sample. Wall time and timing buckets use microseconds. The eight `span.*` columns partition the wall interval. Render submission includes waits. Each scene callback can include nested calls. For example, `frame_synced` includes `sync_all`, which includes `view.actors`. The avatar callback can also run inside a batch. Never add nested timers. The measured `capture_us` records work done at readout that lands in the following probe interval. Prefer `wall_us` over the legacy `frame_total` which includes some of the following readout.
- **passes.csv** records CPU and GPU microseconds between renderer timestamps. These are elapsed times. The report aligns by renderer frame, excludes late warm-up results and drops unobserved frames from the pass denominator. The viewport timers are recent readings and can lag. CPU and GPU can overlap. Their durations cannot be summed to get frame time.
- **run.json** holds the actual settings, system, build and simulation information. The scene census runs in slices every two wall seconds. Its visible counts precede camera culling. Compare submitted draws, primitives, shadow and canvas counts using the frame log. The probe's text report includes the end-of-fight geometry owners.
- **Slow** averages only the slowest 5% of instrumented frames. Inspect individual spikes and recurrence separately. One frame with a large call count can dominate the maximum and still contribute little to the mean. GPU pass capture, GDScript timers and the scene walk add overhead. Use controls for FPS and repeat before making a performance claim.
