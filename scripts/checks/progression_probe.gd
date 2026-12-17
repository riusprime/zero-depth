extends "res://scripts/checks/floor_fight_probe.gd"
## Walk a generated campaign floor through SimDriver, with the regular
## starter build, damage, waves, loot and camera. No teleport or injected
## enemies. Use --fixed-fps 60 -- --floor=1 --biome=frozen_shore --secs=24.
var _path := PackedVector2Array()
var _visited := {}
var _samples := PackedStringArray()
var _last_us := 0
var _start_tick := 0
var _fighting := 0
var _distance := 0.0
var _previous := Vector2.ZERO


func _process(delta: float) -> bool:
	if not is_equal_approx(delta, 1.0 / 60.0):
		push_error("Use --fixed-fps 60 for the progression probe.")
		quit(2)
		return false
	return super._process(delta)


func _begin_fights() -> void:
	var w: World = _main.driver.world
	_previous = w.player_pos()
	_start_tick = w.tick
	_plan(w.floor_layout)
	# Only the scripted controller can change button state during the replay.
	_main.driver.set_process_input(false)
	_main.driver.latch = InputLatch.new()
	_main.driver.input_source = _input_for_tick
	_main.driver.latch.note_pressed(InputFrame.SHOOT)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_phase = 3
	_last_us = Time.get_ticks_usec()


func _plan(f: FloorLayout) -> void:
	var queue := [f.start_room]
	var parents := {f.start_room: -1}
	for i in f.room_count():
		if i >= queue.size():
			break
		var room: int = queue[i]
		for n in f.neighbours(room):
			if n != f.boss_room and not parents.has(n):
				queue.append(n)
				parents[n] = room
	var route: Array[int] = []
	var last: int = queue.back()
	while last >= 0:
		route.push_front(last)
		last = parents[last]
	for i in range(1, route.size()):
		var a := route[i - 1]
		var b := route[i]
		for k in f.door_rooms.size():
			var pair := f.door_rooms[k]
			if pair != Vector2i(a, b) and pair != Vector2i(b, a):
				continue
			var dir := Kin.dir(f.door_angles[k]) * (1.0 if pair.x == a else -1.0)
			var step := dir * (f.door_depths[k] * 0.5 + 1.0)
			_path.append(f.door_centers[k] - step)
			_path.append(f.door_centers[k] + step)
			break


func _input_for_tick() -> Array:
	var w: World = _main.driver.world
	var p := w.player_pos()
	while not _path.is_empty() and p.distance_to(_path[0]) < 0.45:
		_path.remove_at(0)
	var move := (_path[0] - p).normalized() if not _path.is_empty() else Vector2.ZERO
	var best := 16.0
	var aim := move
	for i in range(1, w.actors.size()):
		if w.actors.teams[i] == ActorStore.TEAM_ENEMY and not w.actors.dead[i]:
			var d := w.actors.pos(i) - p
			if d.length() < best and w.sees(p, w.actors.pos(i)):
				best = d.length()
				aim = d.normalized()
	if best < 16.0:
		_fighting += 1
		if best < 4.0:
			move = -aim
	return [move.rotated(-PI / 4.0), aim, best]


func _fight() -> void:
	var now := Time.get_ticks_usec()
	var w: World = _main.driver.world
	var pos := w.player_pos()
	_distance += pos.distance_to(_previous)
	_previous = pos
	var room := w.floor_layout.room_of(pos)
	if room >= 0:
		_visited[room] = true
	_samples.append(
		(
			"%d,%d,%d,%d,%d,%d,%d,%.4f,%.5f,%.5f,%d"
			% [
				w.tick - _start_tick,
				now - _last_us,
				room,
				w.actors.size(),
				w.projectiles.size(),
				w.actors.hp[0],
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),
				pos.x,
				pos.y,
				_main.driver.last_frame.held
			]
		)
	)
	_last_us = now
	if _samples.size() < roundi(_secs * 60):
		return
	if w.tick - _start_tick != _samples.size() or _visited.size() < 2 or _fighting == 0:
		push_error(
			"Discarding incomplete route. Expected one tick per frame, room movement and combat."
		)
		quit(2)
		return
	var dir := (
		"res://build/perf/progression_%d_%d"
		% [Time.get_unix_time_from_system(), OS.get_process_id()]
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := FileAccess.open(dir + "/frames.csv", FileAccess.WRITE)
	if out == null:
		push_error("Cannot write progression samples to " + dir)
		quit(2)
		return
	out.store_line("tick,wall_us,room,actors,projectiles,hp,draw_calls,gpu_ms,x,y,held")
	out.store_line("\n".join(_samples))
	out.close()
	var summary := {
		"seed": _seed,
		"floor": _floor,
		"biome": _biome,
		"rooms": _visited.keys(),
		"ticks": w.tick - _start_tick,
		"fight_ticks": _fighting,
		"distance": _distance,
		"frames": _samples.size(),
		"hash": w.state_hash(),
		"size": str(root.size)
	}
	out = FileAccess.open(dir + "/run.json", FileAccess.WRITE)
	if out == null:
		push_error("Cannot write progression metadata to " + dir)
		quit(2)
		return
	out.store_line(JSON.stringify(summary))
	out.close()
	print("progression: ", dir, " ", summary)
	_main.driver.latch.note_released(InputFrame.SHOOT)
	_phase = 99
