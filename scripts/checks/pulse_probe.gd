extends SceneTree
## Ordinary pulses only. Time routing, gathering, interpolation and submission together.
## Run headless at fixed 60 fps. Renderer and pixel costs belong to frame_probe.


func _initialize() -> void:
	call_deferred("_measure")


func _measure() -> void:
	var repo := ContentRepository.load_all()
	var build := preload("res://scripts/checks/probe_build.gd").new()
	build.matrix = true
	for index in build.LOADOUTS.size():
		var world := PlaygroundScenario.build(repo, &"gun", repo.get_def(&"biomes", &"starfall"))
		build.select_case(index)
		var errors := build.grant(PlaygroundApi.new(world))
		print(build.describe())
		if not errors.is_empty():
			printerr(errors)
			quit(1)
			return
	var player := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(player, repo.get_def(&"build", &"gun"))
	for count in [8, 24, 50, 200, 400, 800, 1600]:
		var w := World.new(5, player)
		w.set_item_tables(ContentCompiler.compile_items(repo))
		for i in count:
			var dir := Kin.dir(i * 4096 / count)
			w.queue_projectile(0, ActorStore.TEAM_PLAYER, dir, dir * 0.05, 0, 0.2, 30, 0)
		w.step(InputFrame.new())
		var reader := LatchedReader.new(WorldReader.new(w))
		var view := HeroPulseViews.new()
		view.draw_on_sync = false
		root.add_child(view)
		var samples := [[], []]
		for rep in 66:
			var mode := rep % 2
			view.native_min = 1 if mode == 1 else count + 1
			var start := Time.get_ticks_usec()
			reader.settle()
			view.sync(reader)
			view._draw(0.5)
			var elapsed := Time.get_ticks_usec() - start
			if view.count() != count or (mode == 1) != (not view._packed.is_empty()):
				printerr("Unexpected pulse count or path at ", count, " actual ", view.count())
				quit(1)
				return
			if rep >= 6:
				samples[mode].append(elapsed)
		for row: Array in samples:
			row.sort()
		print(
			(
				"pulses=%d median_us gd=%d native=%d p95_us gd=%d native=%d"
				% [count, samples[0][15], samples[1][15], samples[0][28], samples[1][28]]
			)
		)
		view.free()
	quit()
