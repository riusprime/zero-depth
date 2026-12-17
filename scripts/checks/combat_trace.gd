extends "res://scripts/checks/frame_probe.gd"
## Use --gpu-profile before -s. With --control collect only the ordinary probe spans.
## Shared combat workloads. Use --suite to replace the weapon, biome, cards
## and enemy budget with these cases. Keep --warm and --secs configurable.
const TWIN := "gun_twin:3,split_shot:3,gun_rapid_fire:1"
const CASES := {
	"frozen_shore": [20, "none"],
	"ruins": [42, "gun_laser:1,gun_twin:1,storm_core:3"],
	"red_canyon": [60, "gun_wisps:1," + TWIN],
	"night_rocks": [60, TWIN + ",venom_core:3"],
	"starfall": [60, "gun_seekers:1," + TWIN + ",venom_core:3"]
}
var _suite := false
var _trace := true
var _folder := ""
var _gpu_reader: PerfGpuPasses
var _rows: Array[Dictionary] = []
var _passes: Array[String] = []
var _scene: PerfSceneCensus
var _scans: Dictionary = {}
var _scan_at := 0
var _gpu_names := {}
var _capture_id := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_suite = args.has("--suite")
	_trace = not args.has("--control")
	if (
		PerfRecorder.mode_of(args) != ""
		or args.has("--process")
		or args.has("--fx")
		or (
			_suite
			and (
				args.has("--projectiles")
				or args.has("--heavy")
				or Array(args).any(func(a: String) -> bool: return a.begins_with("--boss="))
			)
		)
	):
		push_error("Use one profiler and workload at a time.")
		quit(2)
		return
	super._initialize()
	_spans.on = true
	_bd = _trace
	_census = _trace
	_capture_id = "%s_%d_%d" % [_sha, int(Time.get_unix_time_from_system()), OS.get_process_id()]
	if _suite:
		_biomes = CASES.keys()
		_weapon = &"gun"


func _setup_scenario() -> void:
	if _suite:
		var row: Array = CASES[_biomes[_bi]]
		_enemies = row[0]
		_build.parse("cards=" + row[1])
	_timers.clear()
	super._setup_scenario()


func _apply_ab() -> void:
	super._apply_ab()
	if OS.get_cmdline_user_args().has("--half-3d"):
		root.scaling_3d_scale = 0.5


func _begin_measure(now: int) -> void:
	if _trace:
		_rows.clear()
		_passes.clear()
		_scans.clear()
		_gpu_names.clear()
		_scan_at = now
		_scene = PerfSceneCensus.new()
		_gpu_reader = PerfGpuPasses.new()
	super._begin_measure(now)


func _collect(now: int) -> void:
	if not _trace:
		super._collect(now)
		return
	# One consumer of the timing buckets. Preserve invocation counts before
	# the parent clears them. Normal callbacks stay on the engine's list.
	var row := {
		"frame": _frames.size() + 1,
		"wall_us": now - _last_us,
		"elapsed_us": now - _t0,
		"tick": _main.driver.world.tick,
		"drawn": Engine.get_frames_drawn()
	}
	for k: StringName in PerfMarks.calls:
		row["calls." + String(k)] = PerfMarks.calls[k]
	super._collect(now)
	var vp := root.get_viewport_rid()
	row["viewport_gpu_us"] = roundi(
		RenderingServer.viewport_get_measured_render_time_gpu(vp) * 1000
	)
	row["viewport_cpu_us"] = roundi(
		RenderingServer.viewport_get_measured_render_time_cpu(vp) * 1000
	)
	row["setup_us"] = roundi(RenderingServer.get_frame_setup_time_cpu() * 1000)
	row["draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	row["primitives"] = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	row["objects_drawn"] = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	row["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	row["vram_bytes"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	row["pipelines"] = Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	for pass_type in [
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	]:
		var prefix := (
			"visible."
			if pass_type == RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
			else "shadow."
		)
		row[prefix + "draw_calls"] = RenderingServer.viewport_get_render_info(
			vp, pass_type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
		)
		row[prefix + "primitives"] = RenderingServer.viewport_get_render_info(
			vp, pass_type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
		)
	var view := _main.view
	row["damage_numbers"] = view.damage_numbers.showing()
	row["status_views"] = view.status_fx.view_count()
	row["forms_meshes"] = view.attack_forms.meshes_drawn()
	row["forms_particles"] = view.attack_forms.particles_drawn()
	row["telegraphs"] = view.telegraphs.count()
	if view.pack_fx != null:
		row["pack.total"] = view.pack_fx.live_count()
		row["spawned"] = view.pack_fx.spawned
		row["reused"] = view.pack_fx.reused
		for family in HERO_PACK_FAMILIES:
			row["pack." + String(family)] = view.pack_fx.live_count(family)
		row["pack.enemy_shot"] = view.pack_fx.live_count(&"enemy_shot")
	if now >= _scan_at and not _scene.busy:
		_scene.begin(root, view)
		_scan_at = now + 2000000
	if _scene.busy and _scene.step():
		_scans[row.frame] = _scene.result()
	var passes := _gpu_reader.frame_column()
	_passes.append(passes)
	for pair in _gpu_reader.take_new_names().split("|", false):
		_gpu_names[pair.get_slice("=", 0)] = pair.get_slice("=", 1)
	row["capture_us"] = Time.get_ticks_usec() - now
	_rows.append(row)


func _finish_biome() -> void:
	if not _spans.tick_matches(_main.driver.world.tick) or (_boss >= 0 and not _boss_frames):
		super._finish_biome()
		return
	var base := OUT_DIR + "trace_" + _capture_id
	_folder = "%s/%02d_%s" % [base, _bi + 1, _biomes[_bi]]
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	if err != OK or not _write_trace():
		push_error("Cannot save profile to " + _folder)
		_restore()
		quit(2)
		return
	print("combat trace: ", ProjectSettings.globalize_path(_folder))
	super._finish_biome()


func _write_trace() -> bool:
	var w := _main.driver.world
	var meta := {
		"revision": _sha,
		"engine": Engine.get_version_info().string,
		"cpu": OS.get_processor_name(),
		"debug": OS.is_debug_build(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"biome": _biomes[_bi],
		"build": _build.describe(),
		"enemy_target": _enemies,
		"flags": OS.get_cmdline_user_args(),
		"warm": _warm,
		"seconds": _secs,
		"ticks_end": w.tick,
		"hash": w.state_hash() if _spans.fixed_run else "",
		"settings": PerfSceneCensus.config_string(root, _trace and _gpu_reader.passes_on),
		"census": _scans,
		"instrumented": _trace,
		"frames": _frames.size(),
		"gpu_passes": _trace and _gpu_reader.passes_on,
		"mean_calls": _draw_sum / _rs_n,
		"mean_primitives": _primitive_sum / _rs_n,
		"gpu_ms": _gpu / _rs_n,
		"render_cpu_ms": _cpu / _rs_n
	}
	var info := FileAccess.open(_folder + "/run.json", FileAccess.WRITE)
	if info == null:
		return false
	info.store_string(JSON.stringify(meta, "\t"))
	info.flush()
	if info.get_error() != OK:
		return false
	var file := FileAccess.open(_folder + "/frames.csv", FileAccess.WRITE)
	if file == null:
		return false
	var keys := {"frame": true, "wall_us": true}
	for row in _rows:
		for key in row:
			keys[key] = true
	var fields := keys.keys()
	var header := PackedStringArray(fields)
	var buckets := _bk.keys()
	header.append_array(PackedStringArray(buckets))
	file.store_csv_line(header)
	for i in _frames.size():
		var vals := PackedStringArray()
		var row := _rows[i] if _trace else {"frame": i + 1, "wall_us": roundi(_frames[i] * 1000)}
		for key in fields:
			vals.append(str(row.get(key, 0)))
		for k in buckets:
			vals.append(str(roundi(_bk[k][i])))
		file.store_csv_line(vals)
	file.flush()
	if file.get_error() != OK or not _trace:
		return file.get_error() == OK
	return _write_passes()


## Pass timestamps arrive after the CPU interval. Retain the renderer frame
## and the sample that read it. Never fill missing readbacks with zeros.
func _write_passes() -> bool:
	var file := FileAccess.open(_folder + "/passes.csv", FileAccess.WRITE)
	if file == null:
		return false
	file.store_csv_line(["read_at", "renderer_frame", "lag", "pass", "gpu_us", "cpu_us"])
	for i in _passes.size():
		var parts := _passes[i].split(";", false)
		if parts.is_empty():
			continue
		var lag := int(parts[0].trim_prefix("@"))
		for j in range(1, parts.size()):
			var p := parts[j].split(":")
			file.store_csv_line(
				[str(i + 1), str(int(_rows[i].drawn) - lag), str(lag), _gpu_names[p[0]], p[1], p[2]]
			)
	file.flush()
	return file.get_error() == OK
