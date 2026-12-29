extends "fusion_review.gd"
## Render four powers against a generated room. The fixtures trigger the combat callbacks
## and advance their real clocks. Use -- out=<folder> [only=low|ice].

const K := RunPowers.Kind


func _render() -> void:
	TranslationServer.set_locale("en")
	InputDefaults.apply()
	_viewport.size = Vector2i(1600, 900)
	ViewPrefs.reduced_motion = _only == "low"
	ViewPrefs.effects_density = "low" if _only == "low" else "high"
	var repo := W.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(42, ContentCompiler.compile_run(def), &"gun")
	var biome := &"frozen_shore" if _only == "ice" else &"ruins"
	run.floor_index = 3
	run.routes = PackedInt32Array([0, 0, 0])
	run.biome_order[2] = def.biomes.find(biome)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.stage_seed = 42
	plan.build()
	if plan.world == null or plan.err != "":
		push_error(plan.err)
		quit(1)
		return
	var w := plan.world
	w.boss_flow.arrive_left = 0
	var c := _playground(w)
	w.actors.set_pos(0, c - Vector2(3.2, 0))
	var first := _foe(w, c + Vector2(2.2, -0.5))
	var second := _foe(w, c + Vector2(-0.1, 2.4), ActorStore.Kind.SWARMER)
	_foe(w, c + Vector2(2.8, 0.79), ActorStore.Kind.SWARMER)
	_foe(w, c + Vector2(1.0, -0.95), ActorStore.Kind.SWARMER)
	var a := w.actors.index_of(first)
	var b := w.actors.index_of(second)
	_mount(w, biome)
	_view.rig.snap_to(SimPlane.to_3d(c, 0.43))
	print("ROOM ", c, " ", w.floor_layout.rooms[w.floor_layout.room_of(c)])
	RunPowers.take(w, K.BELL)
	RunPowers.take(w, K.BELL)
	_advance(w, 91)
	PowerCombat.primary(w, 0, false)
	_hit(w, a)
	_advance(w, 7)
	await _beat("bell")
	_advance(w, 7)
	await _beat("echo")
	_advance(w, 24)
	await _settle()
	RunPowers.take(w, K.NEEDLES)
	_lodge(w, c)
	_advance(w, 5)
	await _beat("needles")
	_hit(w, a)
	_advance(w, 7)
	await _beat("recall")
	_advance(w, 16)
	await _settle()
	RunPowers.take(w, K.SENTENCE)
	_hit(w, a)
	_hit(w, b)
	_advance(w, 4)
	await _beat("links")
	_advance(w, 50)
	await _beat("sentence")
	_advance(w, 80)
	await _settle()
	Spells.take(w, Spells.FAULT_LINE)
	var t := Spells.table(w, Spells.FAULT_LINE)
	PowerMagic.cast(w, t, 1)
	_advance(w, 11)
	await _beat("fault")
	await _end_beat(w, "eruption")
	_advance(w, 11)
	await _beat("settle")
	_advance(w, 36)
	for n in 4:
		Spells.take(w, Spells.FAULT_LINE)
	PowerMagic.cast(w, t, 5)
	_advance(w, 13)
	await _beat("branch")
	await _end_beat(w, "pack")
	_advance(w, 98)
	await _settle()
	RunPowers.take(w, K.SENTENCE)
	_lodge(w, c)
	PowerMagic.cast(w, t, 5)
	_advance(w, 6)
	PowerCombat.primary(w, 0, false)
	_hit(w, b)
	_hit(w, a)
	_advance(w, 6)
	await _beat("overlap")
	_viewport.free()
	await process_frame
	quit(0)


func _settle() -> void:
	for i in 45:
		await process_frame


func _end_beat(w: World, file: String) -> void:
	for i in 96:
		if w.powers.cracks.is_empty():
			break
		_advance(w, 1)
	_advance(w, 7)
	await _beat(file)


func _beat(file: String) -> void:
	_view.sync()
	var host: AttackFormCanvas = _view.attack_forms
	await _grab(file, 8)
	var used := {}
	for p in host.get_children():
		if p is AttackFormPool and String(p.name).begins_with("Impact_") and p.used > 0:
			used[p.name] = p.used
	print("IMPACT ", file, " ", used)
	if used.is_empty():
		push_error("Missing visual for " + file)


func _advance(w: World, n: int) -> void:
	for tick in n:
		PowerCombat.advance(w)
		w.tick += 1


func _hit(w: World, i: int) -> void:
	var pid := w.actors.ids[0]
	Damage.hit(
		w, i, 50, pid, pid, w.take_root(), SimEvent.TAG_PROJECTILE, w.player_pos(), w.actors.pos(i)
	)


func _lodge(w: World, c: Vector2) -> void:
	for dir: Vector2 in [Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT, Vector2.UP]:
		for i in 4:
			var start := c + dir.orthogonal() * (float(i) - 1.5) * 0.68
			var end := start + dir * 12.0
			var hit := 1.0
			var wall := -1
			for j in w.walls_along(start, end, 0.05):
				var t := Collide.sweep_vs_obb(start, end, 0.05, w.walls[j])
				if t >= 0.0 and t < hit:
					hit = t
					wall = j
			if wall >= 0:
				PowerSalvos.embed_beams(
					w,
					[
						{
							"kind": LaserMods.K_MAIN,
							"lane": i,
							"hits": PackedInt32Array(),
							"end": true,
							"wall": true,
							"wall_k": wall,
							"to": start.lerp(end, hit)
						}
					]
				)
		if w.powers.needles.size() >= 4:
			break
	print("NEEDLES ", w.powers.needles.size())
