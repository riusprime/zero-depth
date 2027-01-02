extends GutTest
## The Heart keeps a 0 HP actor and frozen friendly effects while it collapses.
## Their presentation must leave the shaft, attacks and reward readable throughout.

const LastVolley := preload("res://src/presentation/world_view/abyss/last_volley.gd")


func _record(state: StringName, age := 0) -> Dictionary:
	return {
		"state": state,
		"age": age,
		"active": state != &"cleared",
		"center": Vector2.ZERO,
		"radius": 2.45,
	}


func test_status_counts_clear_the_vault_and_no_mist_is_held_during_the_collapse() -> void:
	var w := BossLab.world()
	w.actors.set_pos(0, Vector2(7, 0))
	var aid := w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	var i := w.actors.index_of(aid)
	var reader := WorldReader.new(w)
	var actors: ActorViews = add_child_autofree(ActorViews.new())
	var fx: StatusVisuals = add_child_autofree(StatusVisuals.new(actors))
	var layer: VfxLayer = add_child_autofree(VfxLayer.new())
	actors.sync(reader)
	var a := w.actors
	a.burn_stacks[i] = 4
	a.bleed_stacks[i] = 6
	a.shock_stacks[i] = 1
	a.frost_stacks[i] = 2
	a.frozen_t[i] = 30
	fx.sync(reader)
	assert_eq(fx.badge(aid, &"frost"), 2)
	assert_eq(fx.badge(aid, &"burn"), 4)
	for kind in [&"embers", &"sparks", &"drips", &"crystals", &"shell"]:
		assert_eq(fx.shown(aid, kind), 0)
	assert_gt(float(fx._views[aid].bar_y), reader.actor_radius(i) * 3.0)
	fx.use_vfx(layer)
	fx.sync(reader)
	fx._draw_vfx(layer)
	assert_eq(fx.statuses_drawn, 0, "no scaled status pack in the pit")
	assert_eq(fx.badge(aid, &"shock"), 1)
	layer.hero_budget = HeroFxBudget.new()
	layer.hero_budget.focus_heart(_record(&"consume"), HeroFxBudget.TICK_S)
	for kind in [&"shatter", &"burst", &"wildfire", &"exsang"]:
		fx._shots.append([kind, Vector3.ZERO, 1.6, layer.now(), 60.0, 3, []])
	fx._draw_vfx(layer)
	assert_eq(fx.shot_count(), 0, "no floor scorch or ice patch floats inside the shaft")
	a.hp[i] = 0
	fx.sync(reader)
	assert_eq(fx.view_count(), 0, "no floating status on the held victory actor")
	assert_eq(a.frost_stacks[i], 2)


func test_the_last_wave_collapses_without_a_frozen_afterimage_on_skip() -> void:
	var w := FusionLab.world(&"gun", [&"gun_wave"])
	var r := WorldReader.new(w)
	var wave: WaveView = add_child_autofree(WaveView.new())
	var budget := HeroFxBudget.new()
	wave.budget = budget
	Mx4World.run(w, 1, 0, Mx4World.S)
	wave.sync(r)
	assert_eq(wave.waves, 1)
	if wave.waves == 0:
		return
	var before := w.state_hash()
	var first := wave._crests[0]
	var full := first.transform
	var dt := HeroFxBudget.TICK_S
	budget.focus_heart(_record(&"charge", 5), dt)
	wave.sync(r)
	assert_gt(first.transparency, 0.6)
	assert_eq(first.transform.basis.z, full.basis.z, "attacking band keeps the real width")
	var win := _record(&"victory", 8)
	win.center = Vector2(20, 10)
	budget.focus_heart(win, dt)
	wave.sync(r)
	assert_between(first.transparency, 0.2, 0.9)
	assert_true(first.visible)
	assert_lt(first.transform.basis.y.length(), full.basis.y.length())
	win.age = 15
	budget.focus_heart(win, dt)
	wave.sync(r)
	assert_false(first.visible)
	budget.focus_heart(_record(&"cleared"), 0.5)
	wave.sync(r)
	assert_false(first.visible)
	assert_eq(w.state_hash(), before, "the wave is still in the simulation")
	Mx4World.run(w, 200, 0, 0)
	wave.sync(r)
	assert_true(wave._swallowed.is_empty())
	Mx4World.run(w, 1, 0, Mx4World.S)
	wave.sync(r)
	assert_true(first.visible)
	assert_eq(first.transparency, 0.0, "a fresh crest reuses the slot at full brightness")


func test_the_open_pit_eats_calving_ice_without_dimming_the_following_far_mark() -> void:
	var w := FusionLab.world(&"gun", [&"gun_wave", &"frost_core"])
	FusionLab.fuse(w, FusionRecipes.Recipe.CALVING_TIDE)
	for kind in [&"fin", &"ice_break", &"surge", &"fin"]:
		var p := Vector2(8, 0) if w.forge.marks.size() == 3 else Vector2(1, 0)
		var m := w.forge.add(
			FusionRecipes.Recipe.CALVING_TIDE, kind, p, p + Vector2.UP, 105, 5, 0.6
		)
		m.left = 84
	var reader := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	view.sync(reader)
	view.draw_at(w.tick)
	var pool := view.get_node("Forged_crystal") as AttackFormPool
	var wide := pool.instance_transform(2)
	var scene := _record(&"rupture", 50)
	view.budget.focus_heart(scene, HeroFxBudget.TICK_S)
	view.draw_at(w.tick)
	assert_eq(pool.instance_transform(1), wide, "paving outside the chasm is unaffected")
	assert_lt(pool.instance_transform(0).basis.y.length(), 0.6)
	assert_eq((view.get_node("Forged_plume") as AttackFormPool).used, 0)
	var rim := view.budget.chasm(Vector2(3.9, 0))
	assert_between(rim, 0.1, 0.9)
	assert_eq(view.budget.chasm(Vector2.ZERO), 1.0)
	view.budget.focus_heart({}, HeroFxBudget.TICK_S)
	assert_eq(view.budget.chasm(Vector2.ZERO), 0.0)


func _late_fight(card: StringName) -> World:
	var w := FusionLab.world(&"gun", [card] if card != &"" else [])
	w.actors.set_pos(0, Vector2(7.0, 0))
	w.set_enemy_tables(CombatLab.tables())
	w.set_boss_tables(BossLab.tables())
	var aid := w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	Mx4World.run(w, 8, 0, Mx4World.S, 2048)
	var i := w.actors.index_of(aid)
	w.actors.hp[i] = 0
	w.boss_fight.abyss.phase = 2
	AbyssGuard.landed(w, i)
	return w


func test_ordinary_floors_still_use_the_normal_reader() -> void:
	var r := WorldReader.new(BossLab.world())
	var ordinary := LastVolley.for_floor(r, false, PackedInt32Array())
	assert_false(ordinary is LastVolley)
	assert_true(LastVolley.for_floor(r, true, PackedInt32Array()) is LastVolley)
	var plan := PackedInt32Array([WorldReader.KIND_HEART_OF_THE_ABYSS])
	assert_true(LastVolley.for_floor(r, false, plan) is LastVolley)


func test_the_last_friendly_shots_disappear_by_id_only_during_heart_victory() -> void:
	var memo := LatchedReader.keep_kinds
	for card in [&"", &"gun_twin", &"gun_glaive", &"gun_seekers"]:
		var w := _late_fight(card)
		var stage := w.boss_fight.abyss
		var real := WorldReader.new(w)
		var r := LastVolley.for_floor(real, false, PackedInt32Array())
		assert_true(r is LastVolley, "resuming mid-victory")
		w.projectiles.add(
			999, stage.actor_id, WorldReader.TEAM_ENEMY, Vector2.UP, Vector2.ZERO, 0.4, 90
		)
		stage.age = 7
		var row := w.projectiles.size() - 1
		assert_gt(row, 0)
		var before := w.state_hash()
		r.settle()
		assert_eq(LatchedReader.shots(r, LatchedReader.ALL_PLAYER).size(), row)
		assert_eq(r.projectile_pos(row), real.projectile_pos(row))
		assert_eq(r.projectile_radius(row), real.projectile_radius(row))
		assert_lt(r.projectile_radius(0), real.projectile_radius(0))
		assert_eq(w.state_hash(), before)
		stage.age = 15
		r.settle()
		for keep in [false, true]:
			LatchedReader.keep_kinds = keep
			assert_true(LatchedReader.shots(r, LatchedReader.ALL_PLAYER).is_empty())
			assert_true(LatchedReader.shots(r, 0).is_empty())
			assert_false(r.swallowed.has(999))
		stage.state = AbyssState.Mode.CLEARED
		w.projectiles.add(1000, 0, 0, Vector2.DOWN, Vector2.RIGHT, 0.17, 200)
		r.settle()
		var visible := LatchedReader.shots(r, LatchedReader.ALL_PLAYER)
		assert_eq(visible, PackedInt32Array([row + 1]), "new shots use the ordinary path")
	LatchedReader.keep_kinds = memo


func test_void_projectile_drifts_then_leaves_without_a_second_flash() -> void:
	var w := _late_fight(&"gun_void")
	var stage := w.boss_fight.abyss
	var r := LastVolley.for_floor(WorldReader.new(w), true, PackedInt32Array())
	var view: VoidView = add_child_autofree(VoidView.new())
	var calm := ViewPrefs.reduced_motion
	for still in [true, false]:
		ViewPrefs.reduced_motion = still
		stage.age = 7
		r.settle()
		var active := r.void_shots()
		assert_eq(active.size(), 1)
		assert_eq(active[0].pos == WorldReader.new(w).projectile_pos(0), still)
		view.sync(r)
		assert_eq(view.voids, 1)
	stage.age = 15
	r.settle()
	view.sync(r)
	assert_eq(view.voids, 0)
	assert_eq(view.collapses, 0)
	assert_eq(w.projectiles.size(), 1)
	ViewPrefs.reduced_motion = calm


func test_retired_tidelines_stay_gone_across_skip_and_fresh_ice_can_still_form() -> void:
	var w := _late_fight(&"gun_wave")
	var stage := w.boss_fight.abyss
	var r := LastVolley.for_floor(WorldReader.new(w), true, PackedInt32Array())
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	var old := w.forge.add(
		FusionRecipes.Recipe.CALVING_TIDE, &"fin", Vector2(8, 0), Vector2(10, 0), 208, 5, 0.36
	)
	old.target = 900
	old.left = 105
	stage.age = 7
	r.settle()
	view.sync(r)
	view.draw_at(w.tick)
	var pool := view.get_node("Forged_crystal") as AttackFormPool
	assert_gt(pool.used, 0)
	stage.state = AbyssState.Mode.CLEARED
	r.settle()
	view.sync(r)
	view.draw_at(w.tick)
	assert_eq(pool.used, 0)
	var planted := w.forge.add(
		FusionRecipes.Recipe.CALVING_TIDE, &"fin", Vector2(8, 0), Vector2(10, 0), 208, 5, 0.36
	)
	planted.target = 910
	planted.left = 105
	r.settle()
	view.sync(r)
	view.draw_at(w.tick)
	assert_gt(pool.used, 0)
	assert_eq(old.left, 105)


func _final_wave(w: World) -> int:
	var z := w.boss_fight.abyss
	w.actors.set_pos(0, z.center + Vector2(9.5, 0))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	Mx4World.run(w, 1, 0, Mx4World.S)
	var waves := WaveShots.read(w)
	assert_eq(waves.size(), 1)
	if waves.is_empty():
		return -1
	var actor := w.actors.index_of(z.actor_id)
	z.phase = 2
	z.shift(AbyssState.Mode.RUPTURE, 540)
	w.bosses.phase[0] = 2
	Damage.share(w, actor, w.actors.max_hp[actor], w.actors.ids[0], z.center, &"echo")
	assert_eq(z.state, AbyssState.Mode.VICTORY)
	CombatLab.idle(w, AbyssState.SKIP_AFTER)
	return int(waves[0].id)


func test_cold_continue_uses_the_retained_altar_after_skip_and_pickup() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(42, 3, &"gun")
	run.fusion_floor = 3  # Exercise a run that rolled a Fusion Altar on this Void floor.
	run.routes[2] = Routes.Route.DEEP
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	var w := plan.world
	w.boss_flow.arrive_left = 0
	var shrine := FusionShrine.read(w)
	w.actors.set_pos(0, Gamble.front(shrine.pos, w.floor_layout.start_pos))
	assert_true(BuildSlots.take(w, Mx4World.item(w, &"gun_wave")))
	assert_true(BuildSlots.take(w, Mx4World.item(w, &"frost_core")))
	FusionLab.fuse(w, FusionRecipes.Recipe.CALVING_TIDE)
	assert_eq(FusionShrine.read(w).result, &"fusion_calving_tide")
	var earlier := w.take_id()
	var old := _final_wave(w)
	if old < 0:
		return
	# The preceding cast has no projectile row left, only the ice it planted.
	var at := w.floor_layout.boss_spawn + Vector2.UP * 5.0
	var fin := w.forge.add(
		FusionRecipes.Recipe.CALVING_TIDE, &"fin", at, at + Vector2.UP, 208, 5, 0.36
	)
	fin.target = earlier
	fin.left = 105
	Mx4World.run(w, 2, InputFrame.INTERACT)
	var altar := w.legendary_id
	assert_gt(altar, old)
	w.actors.set_pos(0, w.floor_layout.boss_spawn + Vector2.RIGHT)
	Mx4World.run(w, 1, InputFrame.INTERACT)
	assert_eq(w.choosing, altar)
	var frame := InputFrame.new()
	var cards := w.rewards.offer_of(w.rewards.index_of(altar))
	for i in cards.size():
		if Offers.type_of(cards[i]) == Offers.STAT:
			frame.pick = i + 1
	w.step(frame)
	assert_eq(w.rewards.index_of(altar), -1)
	assert_eq(w.legendary_id, altar)
	var fresh := w.take_id()
	w.projectiles.add(fresh, w.actors.ids[0], 0, Vector2.RIGHT, Vector2.UP, 0.1, 60)
	var data := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
	var decoded := RunSaveStore.decode(RunSaveStore.encode(data))
	assert_eq(decoded[1], "")
	var resumed := FloorPlan.continued(RunSaver.RUN_ID, decoded[0].payload, false)
	resumed.repo = repo
	resumed.build()
	assert_eq(resumed.err, "")
	var real := WorldReader.new(resumed.world)
	var reader := LastVolley.for_floor(real, false, PackedInt32Array())
	reader.settle()
	assert_eq(reader.abyss().state, &"cleared")
	assert_eq(reader.abyss().altar_id, altar)
	assert_eq(real.wave_shots().size(), 1)
	assert_true(reader.wave_shots().is_empty())
	assert_false(real.projectile_ids_column().has(earlier))
	assert_true(reader.swallowed.has(earlier))
	assert_true(reader.swallowed.has(old))
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	view.sync(reader)
	view.draw_at(resumed.world.tick)
	var pool := view.get_node("Forged_crystal") as AttackFormPool
	assert_eq(pool.used, 0, "orphaned ice cannot reappear on Continue")
	assert_false(reader.swallowed.has(fresh))
	assert_eq(LatchedReader.shots(reader, LatchedReader.ALL_PLAYER).size(), 1)
	assert_eq(resumed.world.state_hash(), w.state_hash())


func test_playground_without_an_altar_retires_only_the_seen_volley() -> void:
	var repo := SharedContent.repo()
	var w := PlaygroundScenario.build(repo, &"gun", repo.get_def(&"biomes", &"ruins"))
	var api := PlaygroundApi.new(w)
	var center := w.floor_layout.rooms[0].get_center()
	var kind := BossLab.table_index(w, &"heart_of_the_abyss")
	assert_true(api.place_boss_now(kind, center + Vector2(6, 0)))
	assert_true(api.grant_now(Mx4World.item(w, &"gun_wave")))
	var old := _final_wave(w)
	if old < 0:
		return
	var reader := LastVolley.for_floor(WorldReader.new(w), true, PackedInt32Array())
	reader.settle()
	Mx4World.run(w, 2, InputFrame.INTERACT)
	var fresh := w.take_id()
	w.projectiles.add(fresh, w.actors.ids[0], 0, Vector2.UP, Vector2.RIGHT, 0.1, 60)
	reader.settle()
	assert_eq(reader.abyss().state, &"cleared")
	assert_eq(reader.abyss().altar_id, -1)
	assert_true(reader.swallowed.has(old))
	assert_false(reader.swallowed.has(fresh))
	assert_eq(LatchedReader.shots(reader, LatchedReader.ALL_PLAYER).size(), 1)
