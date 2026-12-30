extends GutTest

const Shapes := preload("res://src/presentation/world_view/attack_forms/guard_shapes.gd")
const Guard := preload("res://src/presentation/world_view/attack_forms/guard_powers.gd")
const W := preload("res://tests/support/mx4_world.gd")
const K := RunPowers.Kind
const DIAG := 512


func test_the_valve_front_reuses_vents_crest_inside_the_actual_steam_cone() -> void:
	var mesh := Shapes.new().create(&"front")
	var lo := 100.0
	var hi := -100.0
	var radius := 0.0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var a := atan2(v.z, v.x)
		lo = minf(lo, a)
		hi = maxf(hi, a)
		radius = maxf(radius, Vector2(v.x, v.z).length())
	assert_almost_eq(-lo, Shapes.SECTOR, 0.0001)
	assert_almost_eq(hi, Shapes.SECTOR, 0.0001)
	assert_almost_eq(radius, 1.0, 0.0001)
	assert_eq(WorldReader.PRESSURE_HALF_TURN, PowerCombat.STEAM_HALF_TURN)


func test_guard_surfaces_have_real_height_and_depth_and_share_their_mesh() -> void:
	for layer: StringName in Shapes.SHEETS + [&"vent", &"guard", &"sabre"]:
		var mesh := Shapes.new().create(layer)
		assert_same(mesh, Shapes.new().create(layer))
		assert_eq(mesh.get_surface_count(), 1)
		var bounds := mesh.get_aabb()
		assert_gt(minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)), 0.01, layer)
		for p: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			assert_true(p.is_finite(), layer)


func _world(build: StringName) -> World:
	var w := W.world(build, [], [[Vector2(1.0, 0), 90000]], [], build == &"gun", 72)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.set_enemy_tables(ContentCompiler.compile_enemies(W.repo()))
	w.actors.kinds[1] = ActorStore.Kind.CHARGER
	return w


func _take(w: World, kind: int) -> void:
	Offers.apply(w, Offers.power_code(kind))


func test_the_live_canvas_prepares_only_held_layers_and_drops_the_empty_pools() -> void:
	var w := _world(&"gun")
	var reader := WorldReader.new(w)
	var view := AttackFormView.new()
	add_child_autofree(view)
	view.sync(reader)
	var fx := view.power_fx.guard
	assert_true(fx._pools.is_empty())
	_take(w, K.VALVE)
	view.sync(reader)
	assert_eq(fx._pools.size(), Guard.EXTRAS.size() + Guard.LAYERS[&"pressure_valve"].size())
	w.heat.milli = w.heat.table.perfect_vent_milli
	view.sync(reader)
	view.draw_at(w.tick)
	assert_eq(fx._pools[&"vent"].used, 2)
	assert_true(Heat.vent(w))
	PowerCombat.primary(w, DIAG, false)
	var before := view.get_child_count()
	view.sync(reader)
	view.draw_at(w.tick)
	assert_eq(view.get_child_count(), before)
	assert_eq(fx._pools[&"vent"].used, 0)
	assert_eq(fx._pools[&"front"].used, 1)
	assert_gte(fx._pools[&"jet"].used, 3)
	var push: Transform3D = fx._pools[&"front"].instance_transform(0)
	assert_almost_eq(push.basis.x.normalized(), SimPlane.to_3d(Kin.dir(DIAG)), Vector3.ONE * 0.001)
	w.powers.fx.clear()
	view.sync(reader)
	view.draw_at(w.tick)
	assert_false(fx._pools[&"front"].visible)
	assert_eq(fx._pools[&"jet"].used, 0)


func test_subframe_vapor_advances_smoothly_and_stops_with_the_render_clock() -> void:
	var w := _world(&"gun")
	_take(w, K.VALVE)
	w.heat.milli = w.heat.table.perfect_vent_milli
	assert_true(Heat.vent(w))
	PowerCombat.primary(w, DIAG, false)
	var before := w.state_hash()
	var reader := WorldReader.new(w)
	var view := AttackFormView.new()
	add_child_autofree(view)
	view.sync(reader)
	var fx := view.power_fx.guard
	var calm := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	var reach := 0.0
	for part: float in [0.0, 0.25, 0.50, 0.75, 1.0]:
		view.draw_at(w.tick + part)
		var front: AttackFormPool = fx._pools[&"front"]
		var width := front.instance_transform(0).basis.x.length()
		assert_gt(width, reach)
		reach = width
		assert_eq(fx.fraction, part)
		view.draw_at(w.tick + part)
		assert_eq(front.instance_transform(0).basis.x.length(), reach)
	ViewPrefs.reduced_motion = true
	view.draw_at(w.tick + 0.25)
	var still: Transform3D = fx._pools[&"front"].instance_transform(0)
	view.draw_at(w.tick + 0.75)
	assert_eq(still, fx._pools[&"front"].instance_transform(0))
	ViewPrefs.reduced_motion = calm
	assert_eq(before, w.state_hash())


func test_two_interceptions_break_the_right_sectors_and_leave_the_other_orb_intact() -> void:
	var w := _world(&"gun")
	_take(w, K.HOSPITAL)
	_take(w, K.HOSPITAL)
	var reader := WorldReader.new(w)
	var view := AttackFormView.new()
	add_child_autofree(view)
	w.orbs.add(w.take_root(), Vector2.ZERO)
	for v: Vector2 in [Vector2.RIGHT, Vector2.UP]:
		w.projectiles.add(
			w.take_root(), w.actors.ids[1], ActorStore.TEAM_ENEMY, v * 3, -v * 2, 0.1, 5, 8
		)
	PowerGuard.intercept(w)
	assert_eq(w.projectiles.size(), 0)
	view.sync(reader)
	view.draw_at(w.tick)
	var fx := view.power_fx.guard
	assert_eq(fx._holes, 1 | (1 << (Shapes.TILES / 4)))
	var canopy: AttackFormPool = fx._pools[&"canopy"]
	assert_eq(canopy.used, 1)
	assert_almost_eq(canopy.instance_transform(0).basis.x.length(), PowerGuard.SANCTUARY_R, 0.0001)
	assert_lt(canopy.instance_color(0).a, 0.3)
	assert_gte(fx._pools[&"splinter"].used, 2)
	w.orbs.add(w.take_root(), Vector2(0, 1.65))
	w.actors.hp[0] = 4
	HealOrbs.advance(w)
	assert_eq(w.orbs.size(), 1)
	view.sync(reader)
	view.draw_at(w.tick)
	assert_eq(fx._holes, 0)
	w.actors.set_pos(0, Vector2(4, 4))
	view.sync(reader)
	view.draw_at(w.tick)
	assert_eq(canopy.used, 0, "orbs out of reach provide no shelter")


func test_the_riposte_blade_tracks_its_melee_owner_then_slices_from_behind() -> void:
	var w := _world(&"blade")
	_take(w, K.CUT)
	var reader := WorldReader.new(w)
	var view := AttackFormView.new()
	add_child_autofree(view)
	PowerGuard.evaded(w, w.actors.ids[1])
	view.sync(reader)
	view.draw_at(w.tick)
	var fx := view.power_fx.guard
	assert_eq(fx._pools[&"sabre"].used, 1)
	var ready: Transform3D = fx._pools[&"sabre"].instance_transform(0)
	assert_gt(ready.origin.x, 1.0)
	w.combo_step = 0
	PowerCombat.primary(w, 0, true)
	view.sync(reader)
	view.draw_at(w.tick)
	assert_eq(fx._pools[&"sabre"].used, 0)
	assert_gt(fx._pools[&"passage"].used, 0)
	var span: Transform3D = fx._pools[&"passage"].instance_transform(0)
	assert_gt(span.basis.x.length(), 1.0)
	for tick in 50:
		w.step(InputFrame.new())
		view.sync(reader)
		view.draw_at(w.tick)
		if fx._pools[&"edge"].used > 0:
			break
	assert_gt(fx._pools[&"edge"].used, 0)
	var slash: Transform3D = fx._pools[&"edge"].instance_transform(0)
	assert_lt(slash.basis.x.x, 0.0, "the slash returns from behind")


func test_budget_camera_and_accessibility_settings_preserve_combat_information() -> void:
	var canvas := AttackFormCanvas.new()
	add_child_autofree(canvas)
	var fx := Guard.new()
	var a := Vector2.ZERO
	var b := Vector2(4, 0)
	var marks: Array[Dictionary] = [
		PowerState.row(1, &"pressure_valve", &"steam", a, b, b, 7, 24, 4.0, 0, 0, 18),
		PowerState.row(2, &"field_hospital", &"shelter", a, a, a, 0, 0, 1.95, 0, 0, 2),
		PowerState.row(3, &"draw_cut", &"slash", a, b, b, 5, 13, 1.25, 0, 0, 14),
		PowerState.row(4, &"bellringer", &"wave", a, a, a, 0, 20, 2.45, 0, 0, 1)
	]
	var unchanged := marks.duplicate(true)
	var density := ViewPrefs.effects_density
	var calm := ViewPrefs.reduced_motion
	var previous := 0
	for mode: String in ["high", "low"]:
		ViewPrefs.effects_density = mode
		ViewPrefs.reduced_motion = mode == "low"
		canvas.set_density(mode)
		canvas.draw_at(42)
		fx.draw(canvas, marks, 64)
		var count := canvas.mesh_cap() - canvas._mesh_left
		assert_between(count, 3, 64)
		if previous:
			assert_lt(count, previous)
		previous = count
		for layer: StringName in [&"front", &"canopy", &"edge"]:
			assert_gt(fx._pools[layer].used, 0)
		for p: AttackFormPool in fx._pools.values():
			for j in p.used:
				assert_true(p.instance_transform(j).is_finite())
				assert_gt(p.instance_transform(j).basis.determinant(), 0.0)
		assert_eq(marks, unchanged)
	ViewPrefs.effects_density = density
	ViewPrefs.reduced_motion = calm
	canvas.draw_at(43)
	fx.draw(canvas, marks, 3)
	assert_eq(canvas.mesh_cap() - canvas._mesh_left, 3)
	for layer: StringName in [&"front", &"canopy", &"edge"]:
		assert_eq(fx._pools[layer].used, 1)
	canvas.cull = ScreenCull.new()
	canvas.cull.active = true
	canvas.cull._origin = Vector3(99, 0, 0)
	canvas.draw_at(44)
	fx.draw(canvas, marks, 64)
	assert_eq(canvas._mesh_left, canvas.mesh_cap())


func test_a_continue_into_the_void_reconstructs_both_surfaces_without_touching_the_run() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(42, 3, &"gun")
	run.routes[2] = Routes.Route.DEEP
	run.purple_floors.append(2)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.build()
	var w := plan.world
	CombatLab.idle(w, w.boss_flow.arrive_left + 1)
	_take(w, K.VALVE)
	_take(w, K.HOSPITAL)
	w.heat.milli = w.heat.table.perfect_vent_milli
	assert_true(Heat.vent(w))
	PowerCombat.primary(w, DIAG, false)
	w.orbs.add(w.take_root(), w.player_pos())
	CombatLab.idle(w, 6)
	var frozen := w.state_hash()
	var data := RunSaver.payload_of(w, run, run.floor_seed(), PackedByteArray())
	var copy := FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(data)), false)
	copy.repo = repo
	copy.build()
	assert_eq(copy.err, "")
	assert_eq(copy.biome.id, &"void")
	assert_eq(copy.world.state_hash(), frozen)
	var expected := {}
	for real: World in [w, copy.world]:
		var reader := WorldReader.new(real)
		var view := AttackFormView.new()
		add_child_autofree(view)
		view.sync(reader)
		view.draw_at(real.tick)
		for layer: StringName in [&"front", &"canopy", &"guard"]:
			var pool: AttackFormPool = view.power_fx.guard._pools[layer]
			assert_eq(pool.used, 1)
			if real == w:
				expected[layer] = pool.instance_transform(0)
			else:
				assert_eq(pool.instance_transform(0), expected[layer])
		assert_eq(real.state_hash(), frozen)
