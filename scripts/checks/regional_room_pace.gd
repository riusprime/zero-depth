extends SceneTree
## Compare the same seed and room count on both generation paths. This measures
## CPU floor planning alone, excluding rendering, loading content and navigation.
## godot --headless --path . -s scripts/checks/regional_room_pace.gd -- pairs=30


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var repo := ContentRepository.load_all()
	var def := repo.get_def(&"run", RunSaver.RUN_ID) as RunDefinition
	var run := RunState.start(241, ContentCompiler.compile_run(def))
	var count := maxi(1, int(ScriptArgs.parse().get("pairs", "30")))
	var biomes := RegionalRooms.LANDMARKS.keys()
	var params: FloorParams = RunSaver.floor_tables(run, repo)[&"map"]
	var original := PackedFloat64Array()
	var current := PackedFloat64Array()
	var rooms := 0
	var walls := [0, 0]
	var fingerprint := PackedInt32Array()
	# Warm up both paths. Alternate which path runs first to limit timing bias.
	for j in range(-1, count):
		var floor_index := 1 + posmod(j, run.table.floors)
		FloorShape.size_floor(run, params, floor_index)
		var biome: StringName = biomes[posmod(j, biomes.size())]
		var topology: Array[Rect2i] = []
		for k in 2:
			var district := (j + k) & 1
			params.district = biome if district == 1 else &""
			var start := Time.get_ticks_usec()
			var f := FloorGenerator.generate(7193 + j * 17497, params)
			var ms := (Time.get_ticks_usec() - start) / 1000.0
			if j < 0:
				continue
			if k == 0:
				rooms += f.room_count()
				topology = f.room_cells
			elif f.room_cells != topology:
				push_error("Room topology drifted for sample %d" % j)
				quit(1)
				return
			walls[district] += f.walls.size() - f.slab_first
			if district == 1:
				current.append(ms)
				var layout := [
					f.room_cells, f.room_layout, f.piece_tags, f.item_spots, f.spawn_points
				]
				fingerprint.append(hash(layout))
			else:
				original.append(ms)
	print("Paired floors %d, total rooms %d" % [count, rooms])
	_report("Original", original, walls[0])
	_report("Regional", current, walls[1])
	print("Regional geometry and spawn fingerprint ", hash(fingerprint))
	quit()


func _report(label: String, ms: PackedFloat64Array, walls: int) -> void:
	ms.sort()
	var total := 0.0
	for t in ms:
		total += t
	var n := ms.size()
	print(
		(
			"%s generation mean %.2f ms, median %.2f ms, p95 %.2f ms, %.1f cover pieces per floor"
			% [label, total / n, ms[n / 2], ms[ceili(0.95 * n) - 1], float(walls) / n]
		)
	)
