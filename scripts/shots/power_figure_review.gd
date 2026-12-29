extends "impact_power_review.gd"
## Follow actual trigger rows through the game camera. No hand-placed visuals.
## Use -- out=<folder> only=ice|normal|low|movie with the Vulkan renderer.

var _focus := Vector2.ZERO
var _failed := false
var _close := 9.0
var _regular := 17.0


func _render() -> void:
	TranslationServer.set_locale("en")
	InputDefaults.apply()
	ViewPrefs.reduced_motion = _only == "low"
	ViewPrefs.effects_density = "low" if _only == "low" else "high"
	_viewport.size = Vector2i(1600, 900)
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
	_focus = _playground(w)
	w.actors.set_pos(0, _focus - Vector2(3.2, 0))
	w.aim_angle = 0
	var a := w.actors.index_of(_foe(w, _focus + Vector2(1.86, 0)))
	var b := w.actors.index_of(_foe(w, _focus + Vector2(0, 2.4), ActorStore.Kind.SWARMER))
	var elite := w.actors.index_of(_foe(w, _focus + Vector2(0.37, -3.36), ActorStore.Kind.BREAKER))
	_mount(w, biome)
	_view.rig.view_size = _close
	_view.rig.camera.size = _close
	_view.rig.snap_to(SimPlane.to_3d(_focus, 0.58))
	await _settle()
	for level in 5:
		for k in [Spells.RUNE_BEETLE, Spells.SECOND_HAND]:
			Spells.take(w, k)
	var scarab := Spells.table(w, Spells.RUNE_BEETLE)
	var clock := Spells.table(w, Spells.SECOND_HAND)
	PowerMagic.cast(w, scarab, 5)
	_advance(w, 6)
	await _model_beat(w, "ram")
	PowerMagic.coat(w, &"fire")
	PowerMagic.coat(w, &"frost")
	_advance(w, 6)
	await _model_beat(w, "coating")
	while w.powers.fx.is_empty() and not w.powers.beetle.is_empty():
		_advance(w, 1)
	_advance(w, 3)
	await _model_beat(w, "ram-effect")
	_advance(w, 260)
	for n in 2:
		RunPowers.take(w, K.CROSS)
	for i in 8:
		_advance(w, 5)
		PowerCombat.primary(w, 0, false)
	_advance(w, 2)
	await _model_beat(w, "fire")
	_advance(w, 5)
	await _model_beat(w, "barrels")
	_advance(w, 130)
	PowerMagic.cast(w, clock, 5)
	_hit(w, b)
	_hit(w, elite)
	_hit(w, a)
	_hit(w, a)
	_advance(w, 28)
	await _model_beat(w, "imprints")
	_advance(w, w.powers.record_until - w.powers.clock - 7)
	await _model_beat(w, "windup")
	_advance(w, 7)
	await _model_beat(w, "contact")
	_advance(w, 9)
	await _model_beat(w, "reverse")
	_advance(w, 36)
	RunPowers.take(w, K.CHARM)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 1)
	_hit(w, elite)
	_advance(w, 12)
	await _model_beat(w, "tumble")
	_advance(w, 10)
	await _model_beat(w, "roll")
	_advance(w, 5)
	await _model_beat(w, "claws")
	_advance(w, 42)
	for n in 10:
		RunPowers.take(w, K.FLEET)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	_hit(w, a)
	_advance(w, 3)
	await _model_beat(w, "lid")
	_advance(w, 8)
	await _model_beat(w, "salvo")
	_advance(w, 9)
	await _model_beat(w, "burst")
	_view.rig.view_size = _regular
	_view.rig.camera.size = _regular
	await _model_beat(w, "salvo-game")
	if _only == "movie":
		for k in 80:
			_advance(w, 1)
			_view.sync()
			await _grab("volley-%03d" % k, 1)
	for i in 4:
		RunPowers.take(w, K.CROSS)
	for i in 8:
		PowerCombat.primary(w, 0, false)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 5)
	_hit(w, elite)
	PowerMagic.cast(w, scarab, 5)
	_advance(w, 3)
	await _model_beat(w, "crowd")
	_advance(w, 18)
	await _model_beat(w, "crowd2")
	_advance(w, 300)
	_view.sync()
	await _grab("settled", 3)
	for node: MultiMeshInstance3D in _view.attack_forms.power_fx.figures.models.batches.values():
		if node.multimesh.visible_instance_count != 0:
			_failed = true
			push_error("Stale model " + node.name)
	_viewport.free()
	await process_frame
	quit(1 if _failed else 0)


func _model_beat(w: World, file: String) -> void:
	_view.sync()
	var host := _view.attack_forms
	await _grab(file, 4)
	var seen := {}
	var active := {}
	for node: MultiMeshInstance3D in host.power_fx.figures.models.batches.values():
		if node.multimesh.visible_instance_count > 0:
			seen[node.name] = node.multimesh.visible_instance_count
	for row in WorldReader.new(w).power_effects():
		active[row.phase] = active.get(row.phase, 0) + 1
	var parts := {}
	for pool in host.power_fx.figures._pools.values():
		if pool.used > 0:
			parts[pool.name] = pool.used
	print(
		"FIGURE ",
		file,
		" rows ",
		active,
		" models ",
		seen,
		" fx ",
		parts,
		" mesh budget ",
		host.meshes_drawn(),
		"/",
		host.mesh_cap()
	)
	if parts.is_empty() and seen.is_empty():
		_failed = true
		push_error("No power visible during " + file)
