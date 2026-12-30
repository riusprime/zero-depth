extends SceneTree
## Same world and tick inputs at different render cadences. Use the real
## physics clock, WorldViewRoot.note_tick and one sync per frame with ticks.
## godot --fixed-fps 60 --resolution 1600x900 --audio-driver Dummy --path .
##   -s scripts/checks/late_build_replay.gd -- out=<absolute-folder> hz=60
##   setting=high form=both ticks=480 mode=verify shots=178,318
## Repeat with hz and --fixed-fps both set to 30/60/144. setting=all
## gives each of low, high and reduced a fresh campaign view and world.
## mode=timing avoids readbacks and per-cue audits.
## mode=compare scans all eighteen verify reports without running the view.
const Battle := preload("late_build_battle.gd")
const Meter := preload("late_build_meter.gd")
const FORM_NAMES := ["rail", "roost"]
const SETTINGS := ["low", "high", "reduced"]
const RATES := [30, 60, 144]
const WARM_FRAMES := 12
const WARM_TICKS := 60
const MB := 1048576.0

var _repo: ContentRepository
var _dir := ""
var _mode := "verify"
var _setting := "high"
var _hz := 60
var _ticks := 480
var _shots := PackedInt32Array()
var _cases: Array[Dictionary] = []
var _form := ""
var _fight: Battle
var _meter: Meter
var _view: WorldViewRoot
var _running := false
var _failed := false
var _warm := 0
var _seen := 0
var _frames := 0
var _ticked := 0
var _last_us := 0
var _cpu_us := 0
var _sync_us := 0
var _max_ticks := 0
var _data: Array[Dictionary] = []
var _census: Array[Dictionary] = []
var _pictures: Array[int] = []


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_dir = str(args.get("out", ""))
	_mode = str(args.get("mode", "verify"))
	_setting = str(args.get("setting", "high"))
	_hz = int(args.get("hz", 60))
	_ticks = int(args.get("ticks", 480))
	var which := str(args.get("form", "both"))
	if (
		not _dir.is_absolute_path()
		or _hz not in RATES
		or (_setting not in SETTINGS and _setting != "all")
		or _mode not in ["verify", "timing", "compare"]
		or _ticks < 120
		or _ticks % 60 != 0
		or which not in ["rail", "roost", "both"]
	):
		printerr("Provide out=<absolute-folder>, hz=30/60/144, a valid setting and whole seconds")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(_dir) != OK:
		printerr("Cannot open results directory")
		quit(2)
		return
	if _mode == "compare":
		_compare()
		return
	if Engine.physics_ticks_per_second != 60 or DisplayServer.get_name() == "headless":
		printerr("Expected the normal 60 Hz simulation and an active renderer")
		quit(2)
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if _mode == "verify":
		for sample in str(args.get("shots", "")).split(",", false):
			_shots.append(int(sample))
	for option: String in SETTINGS:
		if option != _setting and _setting != "all":
			continue
		for form: String in FORM_NAMES:
			if which == "both" or form == which:
				_cases.append({"form": form, "setting": option})
	_repo = ContentRepository.load_all()
	RenderingServer.frame_post_draw.connect(_after_draw)
	_begin.call_deferred()


func _begin() -> void:
	if _cases.is_empty():
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)
		quit(1 if _failed else 0)
		return
	var scenario: Dictionary = _cases.pop_front()
	_form = scenario.form
	_setting = scenario.setting
	# The shipping first-run settings, including enemy VAT. Keep the requested
	# render size and the clock fixed instead of applying a display mode change.
	var profile := ProfileStore.new("")
	GameSettings._first_look(profile, true)
	var options := profile.section("settings")
	options["effects_density"] = "low" if _setting == "low" else "high"
	options["reduced_motion"] = "on" if _setting == "reduced" else "off"
	GameSettings.apply_many(
		profile, ["anti_aliasing", "texture_filtering", "shadows", "ambient_occlusion", "glow"]
	)
	ViewPrefs.apply_settings(profile)
	_fight = Battle.new()
	_meter = Meter.new()
	if not _fight.setup(_repo, _form):
		printerr("Cannot stage battle ", _fight.error)
		quit(2)
		return
	_view = WorldViewRoot.new()
	_view.stage.prop_style = _fight.biome.id
	_view.stage.mood = ArtLayers.mood_for(_fight.biome.id, _fight.biome.mood)
	_view.stage.look = _fight.biome.look
	_view.stage.lighting = GameSettings.get_value(profile, "lighting")
	_view.actors.hero_look = Wardrobe.hero_look(_repo, profile, &"")
	Main.CharacterFlow.rig(_view, &"gun")
	_view.heart_lines = _repo.get_def(&"runic_lines", &"main") as RunicLinesDefinition
	if _fight.biome.look != null:
		_view.actors.enemy_tint = _fight.biome.look.enemy_tint
	root.add_child(_view)
	var bounds := _fight.reader.floor_bounds()
	var half := maxf(maxf(-bounds.position.x, bounds.end.x), maxf(-bounds.position.y, bounds.end.y))
	var queue := ViewBuildQueue.new()
	var floor_palette := ArtLayers.palette_for(_fight.biome.id, _fight.biome.palette)
	_view.queue_pools(queue, _fight.reader, _fight.biome.palette)
	_view.queue_stage(queue, floor_palette, half + 4.0)
	queue.run_all()
	if _view.attack_forms.vfx == null or _view.pack_fx == null:
		printerr("Expected the complete pooled attack layer and the live content pack")
		quit(2)
		return
	_view.rig.snap_to(SimPlane.to_3d(_fight.center, 0.41))
	_view.rig.camera.current = true
	_meter.setup(_fight, _view)
	_data.clear()
	_census.clear()
	_pictures.clear()
	_seen = 0
	_frames = 0
	_ticked = 0
	_last_us = 0
	_cpu_us = 0
	_sync_us = 0
	_max_ticks = 0
	_warm = WARM_FRAMES
	print("STAGE ", _form, " ", _setting, " ", _hz, " ", _fight.config)


func _physics_process(_delta: float) -> bool:
	if not _running or _fight.clock >= _ticks:
		return false
	var t0 := Time.get_ticks_usec()
	_fight.step()
	_view.note_tick()
	_cpu_us += Time.get_ticks_usec() - t0
	_ticked += 1
	var detailed := _mode == "verify"
	var checkpoint := detailed and _fight.clock % 60 == 0
	_meter.tick(checkpoint, detailed)
	return false


func _process(delta: float) -> bool:
	if not _running:
		return false
	if not is_equal_approx(delta, 1.0 / _hz):
		printerr("Use --fixed-fps matching hz. Observed delta ", delta)
		quit(2)
		return false
	if _fight.clock > _seen:
		_seen = _fight.clock
		var t0 := Time.get_ticks_usec()
		_view.sync()
		_sync_us = Time.get_ticks_usec() - t0
		_meter.sync(_mode == "verify")
	_max_ticks = maxi(_max_ticks, _ticked)
	return false


func _after_draw() -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			_running = true
			_last_us = Time.get_ticks_usec()
		return
	if not _running or _seen == 0:
		return
	var now := Time.get_ticks_usec()
	_frames += 1
	if _mode == "verify":
		_meter.after_draw(_view.fireballs)
	if _mode == "verify" and _seen in _shots and _seen not in _pictures:
		var file := _dir.path_join(_name() + "_%04d.png" % _seen)
		if root.get_texture().get_image().save_png(file) == OK:
			_pictures.append(_seen)
		else:
			_failed = true
			printerr("Failed capture ", file)
	if _seen > WARM_TICKS:
		var sample := _meter.sample()
		_census.append(sample)
		if _mode == "timing":
			_timing(now, sample)
	_last_us = now
	_ticked = 0
	_cpu_us = 0
	_sync_us = 0
	if _seen == _ticks:
		_running = false
		_finish.call_deferred()


func _timing(now: int, sample: Dictionary) -> void:
	var vp := root.get_viewport_rid()
	var row := {
		"tick": _seen,
		"steps": _ticked,
		"frame_ms": (now - _last_us) / 1000.0,
		"sim_ms": _cpu_us / 1000.0,
		"sync_ms": _sync_us / 1000.0,
		"render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(vp),
		"render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(vp),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / MB,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MB,
	}
	row.merge(sample)
	_data.append(row)


func _name() -> String:
	return "%s_%s_%d_%s" % [_form, _setting, _hz, _mode]


func _save_csv() -> bool:
	var file := FileAccess.open(_dir.path_join(_name() + ".csv"), FileAccess.WRITE)
	if file == null:
		return false
	var names := PackedStringArray(_data[0].keys())
	file.store_csv_line(names)
	for row in _data:
		var values := PackedStringArray()
		for key in names:
			values.append(str(row[key]))
		file.store_csv_line(values)
	file.close()
	return true


static func _summary(rows: Array[Dictionary]) -> Dictionary:
	var out := {}
	if rows.is_empty():
		return out
	for k: String in rows[0]:
		var vals := PackedFloat64Array()
		var total := 0.0
		for row in rows:
			var v := float(row[k])
			vals.append(v)
			total += v
		vals.sort()
		var n := vals.size()
		out[k] = {
			"min": vals[0],
			"max": vals[-1],
			"sum": snappedf(total, 0.001),
			"mean": snappedf(total / n, 0.001),
			"p50": vals[ceili(n * 0.50) - 1],
			"p95": vals[ceili(n * 0.95) - 1],
			"p99": vals[ceili(n * 0.99) - 1],
		}
	return out


func _finish() -> void:
	var report := _meter.result()
	report.hashes[str(_seen)] = _fight.w.state_hash()
	(
		report
		. merge(
			{
				"godot": Engine.get_version_info()["string"],
				"platform": OS.get_name(),
				"cpu": OS.get_processor_name(),
				"renderer": RenderingServer.get_current_rendering_method(),
				"gpu": RenderingServer.get_video_adapter_name(),
				"resolution": str(root.size),
				"native": ClassDB.class_exists(&"ZdCrowd"),
				"setting": _setting,
				"density": _view.attack_forms.density,
				"reduced": ViewPrefs.reduced_motion,
				"enemy_vat": ViewPrefs.enemy_vat,
				"anti_aliasing": GraphicsSettings.anti_aliasing,
				"shadows": GraphicsSettings.shadows,
				"ao": GraphicsSettings.ambient_occlusion,
				"glow": GraphicsSettings.glow,
				"hz": _hz,
				"mode": _mode,
				"frames": _frames,
				"max_steps": _max_ticks,
				"ticks": _seen,
				"sample_count": _census.size(),
				"warm_ticks": WARM_TICKS,
				"captures": _pictures,
				"values": _summary(_data if _mode == "timing" else _census),
			}
		)
	)
	if (
		report.density != ("low" if _setting == "low" else "high")
		or report.reduced != (_setting == "reduced")
	):
		report.errors.append("Requested effect settings did not reach gameplay")
	if not report.enemy_vat or report.values.vat_instances.max <= 0:
		report.errors.append("Enemy VAT crowd inactive")
	if _mode == "timing" and not _save_csv():
		report.errors.append("Cannot write frame data")
	if absi(_frames - _ticks * _hz / 60) > 3 or _max_ticks != ceili(60.0 / _hz):
		report.errors.append("Unexpected tick cadence")
	if report.checks.overlap_syncs == 0 or report.checks.ground_samples == 0:
		report.errors.append("No simultaneous powers, fusion and attacks")
	if report.shots.lost_primary or report.shots.tick_cap_excess or report.shots.limit_signals:
		report.errors.append("Simulation limit reached")
	if not report.errors.is_empty():
		_failed = true
		printerr("AUDIT ", report.errors)
	if not _write(_name(), report):
		_failed = true
	print(
		"REPLAY ",
		_name(),
		" frames=",
		_frames,
		" hashes=",
		report.hashes[str(_seen)],
		" shots=",
		report.shots,
		" checks=",
		report.checks
	)
	if _cases.is_empty():
		_begin()
		return
	_view.queue_free()
	_view = null
	_fight = null
	_meter = null
	process_frame.connect(_begin, CONNECT_ONE_SHOT)


func _write(id: String, data: Dictionary) -> bool:
	var file := FileAccess.open(_dir.path_join(id + ".json"), FileAccess.WRITE)
	if file == null:
		printerr("Cannot write ", id)
		return false
	file.store_line(JSON.stringify(data, "\t", true))
	file.close()
	return true


func _compare() -> void:
	var out := {}
	var failures: Array[String] = []
	for form: String in FORM_NAMES:
		var baseline := {}
		for setting: String in SETTINGS:
			for rate: int in RATES:
				var name := "%s_%s_%d_verify" % [form, setting, rate]
				var path := _dir.path_join(name + ".json")
				if not FileAccess.file_exists(path):
					failures.append(name + " missing")
					continue
				var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
				if report.mode != "verify" or report.setting != setting or report.hz != rate:
					failures.append(name + " wrong capture metadata")
				if report.hashes.size() != 1 + _ticks / 60 or not report.hashes.has(str(_ticks)):
					failures.append(name + " missing checkpoints")
					continue
				if not report.errors.is_empty() or report.ticks != _ticks:
					failures.append(name + " has audit issues or a different length")
				if baseline.is_empty():
					baseline = report
				for key in ["config", "hashes", "shots", "kills", "damage_dealt", "damage_taken"]:
					if baseline[key] != report[key]:
						failures.append(name + " diverged on " + key)
				out[name] = {
					"hash": report.hashes[str(_ticks)],
					"frames": report.frames,
					"checks": report.checks,
					"settings": report.setting,
				}
	var result := {"reports": out, "failures": failures}
	if not _write("compare", result):
		quit(2)
		return
	print("Compared ", out.size(), " late encounters. Failures ", failures)
	quit(0 if failures.is_empty() else 1)
