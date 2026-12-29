extends "impact_power_review.gd"
## Observe each phase of a controlled encounter, one combat tick per rendered
## frame. The camera, enemies and effect pools come from the rendered game.
## See review_sequence.gd. Run with -- out=FOLDER only=normal|ice|low|night --film.

const Reel := preload("review_sequence.gd")
var _film := Reel.new()
var _w: World
var _focus := Vector2.ZERO
var _victims := PackedInt32Array()
var _failed := false


func _render() -> void:
	TranslationServer.set_locale("en")
	InputDefaults.apply()
	ViewPrefs.reduced_motion = _only == "low"
	ViewPrefs.effects_density = "low" if _only == "low" else "high"
	_viewport.size = Vector2i(1600, 900)
	var repo := W.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(42, ContentCompiler.compile_run(def), &"gun")
	var biome := _film_biome()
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
	_w = plan.world
	_w.boss_flow.arrive_left = 0
	_focus = _playground(_w)
	_w.actors.set_pos(0, _focus - Vector2(3.2, 0))
	_w.aim_angle = 0
	var spots := [Vector2(1.86, 0), Vector2(0, 2.4), Vector2(-2.31, -3.51), Vector2(2.6, 1.83)]
	var kinds := [
		ActorStore.Kind.CHARGER,
		ActorStore.Kind.SWARMER,
		ActorStore.Kind.BREAKER,
		ActorStore.Kind.SWARMER
	]
	for i in spots.size():
		var victim := _foe(_w, _focus + spots[i], kinds[i])
		var target := _w.actors.index_of(victim)
		_victims.append(target)
		_w.actors.max_hp[target] = 90000
		_w.actors.hp[target] = 90000
	_mount(_w, biome)
	_view.rig.view_size = 17.0
	_view.rig.camera.size = 17.0
	_view.rig.snap_to(SimPlane.to_3d(_focus, 0.46))
	await _settle()
	for level in 5:
		for k in [Spells.RUNE_BEETLE, Spells.SECOND_HAND, Spells.FAULT_LINE]:
			Spells.take(_w, k)
	await _rhythm()
	await _machinery()
	await _barrage()
	await _frames(105)
	for node: MultiMeshInstance3D in _view.attack_forms.power_fx.figures.models.batches.values():
		if node.multimesh.visible_instance_count != 0:
			_failed = true
			push_error("Stale model " + node.name)
	_viewport.free()
	await process_frame
	quit(1 if _failed else 0)


func _frames(n: int) -> void:
	for i in n:
		_advance(_w, 1)
		_view.sync()
		await RenderingServer.frame_post_draw
		_film.write(_viewport)


func _cast(k: int) -> void:
	PowerMagic.cast(_w, Spells.table(_w, k), 5)


func _rhythm() -> void:
	for i in 3:
		RunPowers.take(_w, K.BELL)
	_advance(_w, 91)
	_film.begin(_out, "bell")
	await _frames(24)
	PowerCombat.primary(_w, 0, false)
	_hit(_w, _victims[0])
	await _frames(64)
	# Keep the solo passes independent. Restore the complete loadout
	# for the last, deliberately crowded volley.
	_w.power_counts[K.BELL] = 0
	_film.begin(_out, "needles")
	for i in 4:
		RunPowers.take(_w, K.NEEDLES)
	_lodge(_w, _focus)
	await _frames(47)
	_hit(_w, _victims[0])
	await _frames(58)
	_film.begin(_out, "sentence")
	for i in 3:
		RunPowers.take(_w, K.SENTENCE)
	for i in [3, 0, 1, 2]:
		_hit(_w, _victims[i])
		await _frames(16)
	await _frames(108)
	_w.power_counts[K.SENTENCE] = 0
	_film.begin(_out, "fault")
	await _frames(16)
	_cast(Spells.FAULT_LINE)
	await _frames(115)
	_film.finish()


func _machinery() -> void:
	_film.begin(_out, "beetle")
	await _frames(15)
	_cast(Spells.RUNE_BEETLE)
	await _frames(9)
	PowerMagic.coat(_w, &"fire")
	await _frames(14)
	PowerMagic.coat(_w, &"frost")
	await _frames(125)
	_film.begin(_out, "clock")
	_cast(Spells.SECOND_HAND)
	for i in [2, 1, 0, 3]:
		await _frames(25)
		_hit(_w, _victims[i])
	await _frames(150)
	_film.begin(_out, "charm")
	RunPowers.take(_w, K.CHARM)
	RunPowers.deposit(_w, RunPowers.DIE_BANK, 1)
	await _frames(19)
	_hit(_w, _victims[2])
	await _frames(91)
	_film.finish()


func _barrage() -> void:
	_film.begin(_out, "barrels")
	for i in 3:
		RunPowers.take(_w, K.CROSS)
	for i in 8:
		PowerCombat.primary(_w, 0, false)
		await _frames(6)
	await _frames(140)
	_film.begin(_out, "fleet")
	for i in 10:
		RunPowers.take(_w, K.FLEET)
	RunPowers.deposit(_w, RunPowers.ROCKET_BANK, 30)
	await _frames(18)
	_hit(_w, _victims[0])
	await _frames(164)
	for i in 3:
		RunPowers.take(_w, K.BELL)
		RunPowers.take(_w, K.SENTENCE)
	_film.begin(_out, "overlap")
	RunPowers.deposit(_w, RunPowers.ROCKET_BANK, 27)
	RunPowers.deposit(_w, RunPowers.DIE_BANK, 4)
	_lodge(_w, _focus)
	for i in 8:
		PowerCombat.primary(_w, 0, false)
		await _frames(4)
	_hit(_w, _victims[2])
	_cast(Spells.RUNE_BEETLE)
	await _frames(8)
	_cast(Spells.FAULT_LINE)
	_hit(_w, _victims[0])
	await _frames(170)
	_film.finish()
