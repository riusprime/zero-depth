extends GutTest

const Encounter := preload("res://src/presentation/world_view/abyss/abyss_encounter.gd")
const Avatar := preload("res://src/presentation/world_view/abyss/heart_avatar.gd")
const Art := preload("res://src/presentation/world_view/abyss/abyss_art.gd")
const Pit := preload("res://src/presentation/world_view/abyss/sinkhole.gd")
const HERO := Vector2(3.0, -4.0)
var _calm := false
var _density := ""


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density


func _record(state: StringName, age := 0, attack := &"") -> Dictionary:
	return {
		"state": state,
		"age": age,
		"length": 180,
		"attack": attack,
		"phase": 0,
		"center": Vector2.ZERO,
		"active": state != &"cleared",
		"sealed": state not in [&"approach", &"victory", &"cleared"],
		"consumed": 0,
		"broken": 0,
		"anchors":
		PackedVector2Array(
			[Vector2.RIGHT * 12.5, Vector2.DOWN * 12.5, Vector2.LEFT * 12.5, Vector2.UP * 12.5]
		),
		"radius": 2.45,
		"anchor_radius": 1.35,
		"arena_radius": 18.0,
		"rect": Rect2(-22.0, -22.0, 44.0, 44.0),
		"need": 2,
		"remaining": 270,
		"duration": 450,
		"exposed": 0,
		"crystals": [],
		"wells": [],
		"launches": [],
		"ray": {},
		"burst_tick": 108,
		"gift_tick": 156,
	}


func _make_body() -> Avatar:
	var a := Avatar.new()
	a.setup()
	add_child_autofree(a)
	return a


func test_hero_safety_materials_and_pose_remain_local_to_the_heart() -> void:
	var a := _make_body()
	a.feed(_record(&"idle"), HERO)
	assert_true(a.lens.visible)
	assert_true(a.ruin.visible)
	assert_eq(a.ruin.multimesh.visible_instance_count, 1)
	assert_not_null(a._vault.get_shader_parameter(&"zd_pose"))
	assert_eq(a._vault.get_shader_parameter(&"abyss_hero"), SimPlane.to_3d(HERO))
	assert_eq(a._lit.size(), 3)
	for mat in a._lit:
		assert_eq(mat.get_shader_parameter(&"abyss_hero"), SimPlane.to_3d(HERO))
		assert_true(mat.shader.code.contains("float clear_view"))
	assert_gt(a.disk.mesh.surface_get_array_len(0), 1024)
	assert_true(a.disk.basis.is_conformal())
	var paused := a.orbit
	a.advance(0.034)
	assert_gt(a.orbit, paused)
	paused = a.orbit
	ViewPrefs.reduced_motion = true
	a.advance(0.035)
	assert_false(a.lens.visible)
	assert_eq(a.orbit, paused)
	assert_true(a.disk.visible)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "low"
	a.advance(0.033)
	assert_false(a.lens.visible)
	assert_gt(a.orbit, paused)


func test_disk_escalation_charge_and_a_single_internal_eruption_per_consumed_crystal() -> void:
	var a := _make_body()
	a.feed(_record(&"idle"), HERO)
	var first := float(a._gas.get_shader_parameter(&"span"))
	a.feed(_record(&"charge", 178, &"pulse"), HERO)
	assert_lt(float(a._gas.get_shader_parameter(&"span")), first)
	var meal := _record(&"consume", 34)
	a.feed(meal, HERO)
	assert_gt(float(a._gas.get_shader_parameter(&"span")), first)
	assert_eq(a._gold, 0.0)
	meal.consumed = 1
	a.feed(meal, HERO)
	assert_eq(a._gold, 1.0)
	a.advance(0.033)
	a.feed(meal, HERO)
	assert_lt(a._gold, 1.0)
	meal.consumed = 3
	a.feed(meal, HERO)
	assert_eq(a._gold, 1.0)
	var end := _record(&"idle")
	end.phase = 2
	a.feed(end, HERO)
	assert_gt(float(a._gas.get_shader_parameter(&"span")), first + 0.39)


func test_first_and_repeat_victories_freeze_then_collapse_and_reach_the_hero() -> void:
	var a := _make_body()
	for duration in [180, 75]:
		var s := _record(&"victory")
		s.length = duration
		s.burst_tick = 108 if duration == 180 else 45
		s.gift_tick = 156 if duration == 180 else 65
		a.feed(s, HERO)
		var stopped := a.orbit
		a.advance(0.042)
		assert_eq(stopped, a.orbit)
		s.age = s.burst_tick - 1
		a.feed(s, HERO)
		assert_lt(a.globe.scale.x, 0.05)
		assert_false(a.ruin.visible)
		s.age = s.gift_tick - 1
		a.feed(s, HERO)
		assert_lt(a.globe.position.distance_to(SimPlane.to_3d(HERO, 0.87)), 0.15)
		assert_false(a.lens.visible)
		s.age = s.gift_tick + 3
		a.feed(s, HERO)
		assert_false(a.globe.visible)
	a.feed(_record(&"cleared"), HERO)
	assert_false(a.visible)


func _court(stage: StageView = null) -> Encounter:
	var q := ViewBuildQueue.new()
	var anchor := Node3D.new()
	add_child_autofree(anchor)
	var room := Encounter.mount(q, anchor, stage) as Encounter
	q.run_all()
	return room


func test_ring_yields_the_rectangular_room_and_consumption_survives_a_restore() -> void:
	var layout := StageView.new()
	add_child_autofree(layout)
	layout.floor_material = Art.optical(
		preload("res://src/presentation/world_view/fold_floor.gdshader"), 0
	)
	layout.edge = BiomeEdge.new()
	layout.add_child(layout.edge)
	var r := Rect2(-22.0, -22.0, 44.0, 44.0)
	layout.edge.build(&"fold", [r], r, Color.INDIGO, 42)
	var view := _court(layout)
	var rim := view.island
	view.feed(_record(&"approach"), HERO)
	assert_eq(rim.aperture.y, 0.0)
	assert_eq(rim.rim.multimesh.visible_instance_count, 0)
	assert_true(rim.pavers.cracks.visible)
	assert_true(rim.pavers.ledge.visible)
	assert_true(rim.pavers.shadow.visible)
	assert_eq(rim.tiles.get_shader_parameter(&"abyss_fault"), rim.fault)
	assert_eq(rim.basement.get_shader_parameter(&"abyss_fault"), rim.fault)
	assert_eq(rim.arcades.spans.multimesh.visible_instance_count, 0)
	assert_eq(rim.arcades.feet.multimesh.visible_instance_count, 4)
	assert_eq(view.anchors.light.multimesh.visible_instance_count, 0)
	var s := _record(&"consume", 260)
	s.broken = 1
	s.crystals = [
		{"index": 0, "age": 20, "length": 45, "pos": Vector2(7.23, 0), "from": Vector2(12.5, 0)}
	]
	view.feed(s, HERO)
	assert_eq(rim.aperture.y, 1.0)
	assert_eq(rim.aperture.x, s.arena_radius)
	assert_same(rim.basement, layout.edge.underside.material_override)
	assert_eq(rim.basement.get_shader_parameter(&"abyss_stage"), rim.aperture)
	assert_eq(rim.tiles.get_shader_parameter(&"abyss_stage"), rim.aperture)
	assert_eq(rim.rim.multimesh.visible_instance_count, 12)
	assert_eq(rim.arcades.spans.multimesh.visible_instance_count, 7)
	assert_true(rim.arcades.backdrop.visible)
	assert_eq(view.anchors.stones.multimesh.visible_instance_count, 4)
	assert_eq(view.anchors.light.multimesh.visible_instance_count, 3)
	assert_eq(view.anchors.keys.multimesh.visible_instance_count, 1)
	assert_eq(view.anchors.links.multimesh.visible_instance_count, 4)
	s.crystals = []
	s.consumed = 1
	s.age = 0
	view.feed(s, HERO)
	assert_eq(view.anchors.links.multimesh.visible_instance_count, 3)
	assert_eq(view.anchors.keys.multimesh.visible_instance_count, 0)
	view.feed(_record(&"victory", 4), HERO)
	assert_eq(rim.rim.multimesh.visible_instance_count, 12)
	view.feed(_record(&"victory", 63), HERO)
	assert_between(rim.seal, 0.01, 0.99)
	view.feed(_record(&"victory", 111), HERO)
	assert_eq(rim.scar, 1.0)
	assert_false(rim.pavers.cracks.visible)
	assert_false(rim.pavers.ledge.visible)
	assert_false(rim.pavers.shadow.visible)
	assert_eq(rim.fault, Vector4.ZERO)
	assert_eq(rim.tiles.get_shader_parameter(&"abyss_scar"), 1.0)
	assert_eq(rim.rim.multimesh.visible_instance_count, 0)
	assert_eq(rim.aperture.y, 0.0)
	assert_eq(view.anchors.links.multimesh.visible_instance_count, 0)
	view.feed({}, HERO)
	assert_false(view.visible)


func test_floor_starts_broken_outside_the_target_and_only_dash_objectives_get_markers() -> void:
	var a := _make_body()
	var view := _court()
	var s := _record(&"idle")
	a.feed(s, HERO)
	view.feed(s, HERO)
	var blocks := view.island.pavers
	assert_almost_eq(a.globe.scale.x, 1.34 * 1.58, 0.0001)
	assert_almost_eq(a.globe.position.y, 2.67 * 1.58, 0.0001)
	assert_gt(float(Pit.LIP.min()), a.globe.scale.x)
	assert_between(float(Pit.LIP.min()), 2.45, 2.51)
	assert_gt(float(Pit.LIP.max()) - float(Pit.LIP.min()), 0.61)
	assert_lt(blocks.ledge.mesh.get_aabb().position.y, -3.0)
	assert_eq(blocks.paving.multimesh.visible_instance_count, blocks.stones.size() + Pit.LIP.size())
	assert_gt(blocks.loose, 12)
	for stone in blocks.stones:
		assert_gte(stone.origin.length(), Pit.CUT - 0.001)
	for slab in blocks.fragments:
		assert_gte(slab.origin.length(), 2.50)
	assert_eq(view.anchors.light.multimesh.visible_instance_count, 0)
	s.state = &"consume"
	view.feed(s, HERO)
	assert_eq(view.anchors.light.multimesh.visible_instance_count, 4)
	s.state = &"rupture"
	s.exposed = 170
	view.feed(s, HERO)
	assert_eq(view.anchors.light.multimesh.visible_instance_count, 0)
	var original := _record(&"idle")
	original.radius = 1.55
	original.arena_radius = 13.0
	original.anchor_radius = 1.15
	view.feed(original, HERO)
	a.feed(original, HERO)
	assert_almost_eq(a.globe.scale.x, 1.34, 0.0001)
	assert_almost_eq(blocks.cell, 0.92 * 13.0 / 18.0, 0.0001)


func test_masonry_renews_below_the_floor_and_falls_into_the_heart_on_a_curved_path() -> void:
	var view := _court()
	view.feed(_record(&"idle"), HERO)
	var blocks := view.island.pavers
	var piece := blocks.stones[8]
	piece.detached = true
	var fresh := blocks._pose(blocks.paving, 8, piece, 0.0)
	var seat := blocks._pose(blocks.paving, 8, piece, 0.21)
	var rising := blocks._pose(blocks.paving, 8, piece, 0.59)
	var turning := blocks._pose(blocks.paving, 8, piece, 0.82)
	var caught := blocks._pose(blocks.paving, 8, piece, 0.999)
	assert_lt(fresh.origin.y, -0.61)
	assert_lt(fresh.basis.x.length(), 0.001)
	assert_lt(caught.basis.x.length(), 0.001)
	assert_lt(SimPlane.to_sim(seat.origin).distance_to(SimPlane.to_sim(piece.origin)), 0.001)
	assert_gt(rising.origin.y, seat.origin.y + 0.33)
	assert_gt(turning.origin.y, rising.origin.y)
	assert_gt(absf(SimPlane.to_sim(turning.origin).angle_to(SimPlane.to_sim(rising.origin))), 0.4)
	assert_lt(SimPlane.to_sim(turning.origin).length(), SimPlane.to_sim(seat.origin).length())
	assert_lt(caught.origin.distance_to(Vector3.UP * 2.67 * 1.58), 0.07)


func test_gravity_reversal_ray_alignment_release_and_the_implosion_obey_combat_state() -> void:
	var view := _court()
	view.feed(_record(&"idle"), HERO)
	var blocks := view.island.pavers
	var steady := blocks.loose
	var meal := _record(&"consume", 110)
	for i in 115:
		view.clock += 1.0 / 60.0
		view.feed(meal, HERO)
	assert_eq(blocks.consume, 1.0)
	assert_gt(blocks.loose, steady)
	assert_gt(blocks.flow, 3.8)
	var exposed := _record(&"rupture", 39)
	exposed.exposed = 73
	view.feed(exposed, HERO)
	assert_eq(blocks.fall, 1.0)
	var s := _record(&"lock", 17, &"ray")
	s.ray = {"from": s.center, "angle": 725, "length": 18.0, "half": 0.41, "turn": 1, "sweep": 341}
	view.feed(s, HERO)
	assert_eq(blocks.align, 1.0)
	assert_eq(blocks.release, 0.0)
	s.state = &"fire"
	view.feed(s, HERO)
	assert_gt(blocks.release, 0.9)
	var t := blocks.flow
	ViewPrefs.reduced_motion = true
	view.clock += 0.041
	view.feed(meal, HERO)
	assert_eq(blocks.flow, t)
	assert_eq(blocks.ruins.multimesh.visible_instance_count, 0)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "low"
	view.feed(meal, HERO)
	assert_eq(blocks.ruins.multimesh.visible_instance_count, 3)
	view.feed(_record(&"victory", 74), HERO)
	assert_between(blocks.dive, 0.35, 0.99)
	view.feed(_record(&"victory", 106), HERO)
	assert_eq(blocks.paving.multimesh.visible_instance_count, 0)
	assert_eq(blocks.ruins.multimesh.visible_instance_count, 0)


func test_live_guardian_comes_from_the_warmed_boss_stock() -> void:
	var kind := WorldReader.KIND_HEART_OF_THE_ABYSS
	var w := BossLab.world()
	w.actors.set_pos(0, Vector2(7, 0))
	var aid := w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	var i := w.actors.index_of(aid)
	assert_gte(i, 1)
	var reader := WorldReader.new(w)
	var stock := BossAvatars.new()
	var staged: Array[BossAvatar] = []
	ShaderWarmup.prepare_bosses(PackedInt32Array([kind]), staged)
	assert_eq(staged.size(), 1)
	var parent := Node3D.new()
	add_child_autofree(parent)
	stock.keep(parent, kind, staged[0])
	var body := stock.take(kind) as Avatar
	add_child_autofree(body)
	assert_same(body, staged[0])
	var view := _court()
	w.step(InputFrame.new())
	body.sync(reader, i)
	view.sync(reader)
	assert_true(body.visible)
	assert_true(view.scene.sealed)
	assert_eq(view.scene.state, &"rise")
	assert_eq(view.scene.center, reader.actor_pos(i))
	assert_eq(view.position, SimPlane.to_3d(reader.actor_pos(i)))
	assert_eq(view.anchors.stones.multimesh.visible_instance_count, 4)


func test_playground_reserves_a_hidden_arena_before_the_boss_picker_can_place_one() -> void:
	var repo := SharedContent.repo()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"ruins")
	var w := PlaygroundScenario.build(repo, &"gun", biome)
	var api := PlaygroundApi.new(w)
	var reader := WorldReader.new(w)
	var v := WorldViewRoot.new()
	add_child_autofree(v)
	assert_false(v.reserve_heart)
	v.reserve_heart = true
	v.stage.prop_style = biome.id
	v.stage.mood = biome.mood
	v.stage.look = biome.look
	assert_true(reader.floor_boss_kinds().is_empty())
	assert_true(reader.abyss().is_empty())
	v.setup(reader, biome.palette, 36.0)
	var court := v.abyss as Encounter
	assert_not_null(court)
	assert_true(v.fireballs.abyss_owned)
	assert_false(court.visible)
	var at := w.floor_layout.rooms[0].get_center()
	var kind := BossLab.table_index(w, &"heart_of_the_abyss")
	for offset in [Vector2(6, 0), Vector2(0, 6)]:
		var pos: Vector2 = at + offset
		assert_true(api.place_boss_now(kind, pos))
		v.sync()
		assert_true(court.visible)
		assert_eq(court.position, SimPlane.to_3d(pos))
		assert_eq(court.anchors.stones.multimesh.visible_instance_count, 4)
		assert_true(court.bursts._live.is_empty())
		w.step(InputFrame.new())
		v.sync()
		assert_true(court.scene.sealed)
		assert_false(court.bursts._live.is_empty())
		assert_true(api.remove_at_now(pos))
		v.sync()
		assert_false(court.visible)
		assert_true(court.bursts._live.is_empty())


func test_heart_dimming_follows_the_real_clock_and_survives_timeout_and_skip() -> void:
	var budget := HeroFxBudget.new()
	var dt := HeroFxBudget.TICK_S
	budget.settle(HeroFxBudget.DIM_FULL, 1.0)
	var other := budget.alpha
	for age in [0, 6, 12, 72]:
		budget.focus_heart(_record(&"consume", age), dt)
		assert_eq(budget.alpha, other, "unrelated threats keep their own weight")
		if age == 0:
			assert_eq(budget.spell_scale, 1.0)
		elif age == 6:
			assert_between(budget.spell_scale, 0.51, 0.99)
		else:
			assert_eq(budget.spell_scale, 0.5)
	var retry := _record(&"consume")
	retry.retry_remaining = 120
	budget.focus_heart(retry, dt)
	assert_eq(budget.spell_scale, 0.5, "a timeout does not brighten the room")
	budget.focus_heart(_record(&"rupture"), dt)
	assert_eq(budget.spell_scale, 0.5)
	budget.focus_heart(_record(&"rupture", 9), dt)
	assert_between(budget.spell_scale, 0.51, 0.99)
	budget.focus_heart(_record(&"rupture", 18), dt)
	assert_eq(budget.spell_scale, 1.0)
	budget.focus_heart(_record(&"victory", 15), dt)
	assert_eq(budget.spell_gain, 0.0, "the earliest skip leaves a clear gift")
	budget.focus_heart(_record(&"cleared"), dt)
	assert_between(budget.spell_scale, 0.001, 0.1)
	budget.focus_heart(_record(&"cleared"), 0.4)
	assert_eq(budget.spell_scale, 1.0)


func test_calving_tide_keeps_its_motion_but_leaves_the_gold_crystals_clear() -> void:
	var w := FusionLab.world(&"gun", [&"gun_wave", &"frost_core"])
	FusionLab.fuse(w, FusionRecipes.Recipe.CALVING_TIDE)
	for kind in [&"fin", &"surge"]:
		var m := w.forge.add(
			FusionRecipes.Recipe.CALVING_TIDE, kind, Vector2(8, 0), Vector2(10, 0), 208, 5, 0.36
		)
		m.left = 112
	var reader := WorldReader.new(w)
	var before := w.state_hash()
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	view.sync(reader)
	view.draw_at(w.tick)
	var pool := view.get_node("Forged_crystal") as AttackFormPool
	var glow := view.get_node("Forged_glow") as AttackFormPool
	var full := pool.instance_transform(0)
	var moving := pool.instance_transform(1)
	var count := pool.used
	assert_gt(count, 2)
	view.budget.focus_heart(_record(&"consume", 15), HeroFxBudget.TICK_S)
	view.draw_at(w.tick)
	assert_eq(pool.used, 2, "one silhouette per moving or planted fin")
	assert_eq(glow.used, 0)
	assert_lt(pool.instance_transform(0).origin.y, full.origin.y)
	assert_lt(pool.instance_transform(0).basis.y.length(), 0.25 * full.basis.y.length())
	assert_eq(pool.instance_transform(1).origin, moving.origin)
	assert_almost_eq(
		pool.instance_transform(1).basis.y.length(), 0.5 * moving.basis.y.length(), 0.001
	)
	assert_lt(pool.instance_color(1).a, 0.5)
	view.budget.focus_heart(_record(&"rupture", 20), HeroFxBudget.TICK_S)
	view.draw_at(w.tick)
	assert_eq(pool.used, count)
	assert_eq(pool.instance_transform(0), full)
	view.budget.focus_heart(_record(&"victory", 42), HeroFxBudget.TICK_S)
	view.draw_at(w.tick)
	assert_eq(pool.used, 0)
	assert_eq(w.state_hash(), before, "the simulation retains every cast and contact")


func test_fading_the_forge_keeps_links_whole_and_both_halves_of_the_mill_together() -> void:
	var w := FusionLab.world(&"gun", [])
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	for kind in [&"rail", &"rail_arc", &"crack", &"mill"]:
		var m := w.forge.add(0, kind, Vector2.LEFT * 2.0, Vector2.RIGHT * 2.0, 60, 5, 0.6)
		m.points = PackedVector2Array([m.a, Vector2.ZERO, m.b])
		m.left = 30
		m.n = 2
	view.sync(WorldReader.new(w))
	view.draw_at(w.tick)
	var first := {}
	for layer_id in [&"rail", &"arc", &"seam", &"crystal", &"teeth"]:
		var pool := view.get_node("Forged_" + String(layer_id)) as AttackFormPool
		assert_gt(pool.used, 0)
		first[layer_id] = pool.instance_transform(0)
	view.budget.focus_heart(_record(&"consume", 90), HeroFxBudget.TICK_S)
	view.draw_at(w.tick)
	for layer_id in first:
		var pool := view.get_node("Forged_" + String(layer_id)) as AttackFormPool
		var before: Transform3D = first[layer_id]
		var current := pool.instance_transform(0)
		assert_almost_eq(current.basis.y.length(), before.basis.y.length() * 0.5, 0.001)
		if layer_id in [&"rail", &"arc", &"seam"]:
			assert_eq(current.origin, before.origin)
			assert_eq(current.basis.x, before.basis.x, "preserve joined endpoints")
		else:
			assert_almost_eq(current.basis.x.length(), before.basis.x.length() * 0.5, 0.001)


func test_ball_lightning_stays_on_its_sim_path_and_reuses_the_original_glow() -> void:
	var w := FusionLab.world(&"gun", [&"storm_core"], [[Vector2(2, 0), 10000]])
	Offers.apply(w, Offers.spell_code(Spells.BALL_LIGHTNING))
	w.step(InputFrame.new())
	var reader := WorldReader.new(w)
	var fx: SpellFx = add_child_autofree(SpellFx.new())
	fx.vfx_on = true
	var layer: VfxLayer = add_child_autofree(VfxLayer.new())
	layer.pack_fx = add_child_autofree(PackFx.new())
	var budget := HeroFxBudget.new()
	var pos: Vector2 = reader.spell_zones().pos[0]
	var before := w.state_hash()
	for state in [&"consume", &"idle", &"victory"]:
		budget.focus_heart(_record(state, 20), HeroFxBudget.TICK_S)
		fx.sync(reader, budget)
		layer.begin(float(w.tick))
		fx.draw_fx(layer)
		layer.finish()
		if state == &"victory":
			assert_eq(fx._hold.held, 0)
			continue
		assert_eq(fx._hold.held, 1)
		var orb: Node3D = fx._hold._items.values()[0].node
		assert_eq(orb.global_position, SimPlane.to_3d(pos, 1.0))
		assert_almost_eq(orb.scale.x, 0.4 if state == &"consume" else 0.8, 0.001)
		assert_almost_eq(float(orb.get_meta(PackFx.GLOW_K)), budget.spell_gain, 0.001)
	assert_eq(w.state_hash(), before)


func test_ray_warns_at_the_real_width_and_the_final_swept_heading() -> void:
	var view := _court()
	var s := _record(&"lock", 17, &"ray")
	s.center = Vector2(-4, 17)
	s.ray = {"from": s.center, "angle": 725, "length": 18.0, "half": 0.41, "turn": 1, "sweep": 341}
	view.feed(s, HERO)
	var beam := view.ray
	assert_true(beam.path.visible)
	assert_false(beam.belt.visible)
	var yaw := SimPlane.yaw_of(s.ray.angle)
	var origin := SimPlane.to_3d(s.center, 0.049)
	var lane := beam.path.global_transform
	assert_lt((lane * Vector3.LEFT).distance_to(origin), 0.0001)
	assert_lt(
		(lane * Vector3.RIGHT).distance_to(origin + Vector3.RIGHT.rotated(Vector3.UP, yaw) * 18),
		0.0001
	)
	assert_almost_eq(lane.basis.z.length() * 0.4, float(s.ray.half), 0.0001)
	s.state = &"fire"
	s.ray.angle += s.ray.sweep
	view.feed(s, HERO)
	assert_true(beam.belt.visible)
	assert_eq(beam.shafts.multimesh.visible_instance_count, 6)
	assert_gt(beam.fragments.multimesh.visible_instance_count, 0)
	var end := beam.path.transform
	ViewPrefs.reduced_motion = true
	view.feed(s, HERO)
	assert_false(beam.belt.visible)
	assert_eq(beam.fragments.multimesh.visible_instance_count, 0)
	assert_eq(beam.shafts.multimesh.visible_instance_count, 4)
	assert_eq(beam.path.transform, end)
	s.state = &"recover"
	view.feed(s, HERO)
	assert_eq(beam.shafts.multimesh.visible_instance_count, 0)
	assert_eq(beam.path.transform, end)
	s.state = &"consume"
	view.feed(s, HERO)
	assert_false(beam.path.visible)


func test_wells_keep_separate_pull_and_damage_indicators_until_the_real_removal() -> void:
	var view := _court()
	var s := _record(&"fire", 0, &"wells")
	for i in 3:
		s.wells.append(
			{
				"pos": Vector2(7.7, 0).rotated(i * 1.73),
				"radius": 3.5,
				"core": 0.8,
				"age": 81,
				"warning": 90,
				"length": 810
			}
		)
	view.feed(s, HERO)
	var pool := view.wells.pool.multimesh
	assert_eq(pool.visible_instance_count, 3)
	assert_eq(view.wells.dust.multimesh.visible_instance_count, 0)
	for i in 3:
		var frame := Encounter.Wells.area(s.wells[i], s.center)
		assert_eq(frame.origin, SimPlane.to_3d(s.wells[i].pos, 0.036))
		assert_almost_eq(frame.basis.x.length(), 3.5, 0.001)
		assert_almost_eq(Encounter.Wells.appearance(s.wells[i], 0.0).x * 3.5, 0.8, 0.001)
		s.wells[i].age = 104
	view.feed(s, HERO)
	var count := view.wells.dust.multimesh.visible_instance_count
	assert_gt(count, 0)
	ViewPrefs.effects_density = "low"
	s.wells.pop_front()
	view.feed(s, HERO)
	assert_eq(pool.visible_instance_count, 2)
	assert_between(view.wells.dust.multimesh.visible_instance_count, 1, count - 1)
	s.state = &"consume"
	view.feed(s, HERO)
	assert_eq(pool.visible_instance_count, 0)
	assert_eq(view.wells.dust.multimesh.visible_instance_count, 0)


func test_live_projectiles_render_once_and_disappear_with_the_consumption() -> void:
	var w := BossLab.world()
	w.actors.set_pos(0, Vector2(6.6, -2.8))
	w.actors.invuln[0] = 100000
	var uid := w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	var i := w.actors.index_of(uid)
	w.step(InputFrame.new())
	var reader := WorldReader.new(w)
	var view := _court()
	var ordinary := FireballViews.new()
	add_child_autofree(ordinary)
	ordinary.abyss_owned = true
	var z := w.boss_fight.abyss
	for move in [AbyssState.Move.PULSE, AbyssState.Move.SPIRAL, AbyssState.Move.BARRAGE]:
		AbyssGuard.clear_danger(w)
		z.quiet()
		z.phase = 2
		AbyssAttacks.propose(w, z, move)
		z.shift(AbyssState.Mode.CHARGE, z.data(w).attacks[move].windup_ticks)
		for _warm in z.length - 12:
			w.step(InputFrame.new())
		view.sync(reader)
		assert_gt(view.shots.tell.multimesh.visible_instance_count, 0)
		for _travel in 21:
			w.step(InputFrame.new())
		view.sync(reader)
		ordinary.sync(reader)
		assert_eq(ordinary.count(), 0)
		assert_gt(view.shots._v.size(), 0)
		assert_eq(view.shots._v.size(), w.projectiles.size())
		assert_eq(view.shots.tail.multimesh.visible_instance_count, 3 * w.projectiles.size())
		ViewPrefs.effects_density = "low"
		view.sync(reader)
		assert_eq(view.shots.tail.multimesh.visible_instance_count, 0)
		assert_gte(view.shots.glow.multimesh.visible_instance_count, w.projectiles.size())
		ViewPrefs.effects_density = "high"
	z.phase = 0
	z.cycle = 0  # Older saves close at the threshold mid-flight.
	w.actors.hp[i] = BossGates.floor_hp(w, i)
	AbyssGuard.landed(w, i)
	AbyssGuard.clear_danger(w)
	view.sync(reader)
	assert_eq(view.shots.glow.multimesh.visible_instance_count, 0)
	assert_eq(view.shots.tell.multimesh.visible_instance_count, 0)
	assert_true(AbyssGuard.blocked(w, i, HERO))
	view.sync(reader)
	assert_eq(view.bursts.tails.multimesh.visible_instance_count, 1)
	view.sync(reader)
	assert_eq(view.bursts.tails.multimesh.visible_instance_count, 1)
	for _live in 22:
		w.step(InputFrame.new())
	view.sync(reader)
	assert_eq(view.bursts.tails.multimesh.visible_instance_count, 0)
	assert_eq(view.anchors.glints.multimesh.visible_instance_count, 4)
	assert_gt(view.anchors.gems.multimesh.visible_instance_count, 0)


func test_shattering_rock_stops_before_the_gift_even_on_skip_and_repeat() -> void:
	for short in [false, true]:
		var w := BossLab.world()
		w.actors.set_pos(0, HERO)
		var uid := w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
		var i := w.actors.index_of(uid)
		w.step(InputFrame.new())
		var z := w.boss_fight.abyss
		z.phase = 2
		z.first_clear = not short
		w.actors.hp[i] = 0
		AbyssGuard.landed(w, i)
		var reader := WorldReader.new(w)
		var view := _court()
		view.sync(reader)
		for _warm in z.burst_tick() + 3:
			w.step(InputFrame.new())
		view.sync(reader)
		assert_eq(z.state, AbyssState.Mode.VICTORY)
		assert_eq(view.bursts.blasts.multimesh.visible_instance_count, 2)
		assert_eq(view.bursts.drift.multimesh.visible_instance_count, Encounter.Ruptures.EJECTA)
		ViewPrefs.effects_density = "low"
		view.sync(reader)
		assert_eq(view.bursts.blasts.multimesh.visible_instance_count, 1)
		assert_eq(view.bursts.drift.multimesh.visible_instance_count, 0)
		ViewPrefs.effects_density = "high"
		ViewPrefs.reduced_motion = true
		view.sync(reader)
		assert_eq(view.bursts.drift.multimesh.visible_instance_count, 0)
		assert_eq(view.bursts.dust.multimesh.visible_instance_count, 0)
		ViewPrefs.reduced_motion = false
		if short:
			for _travel in z.gift_tick() - z.age:
				w.step(InputFrame.new())
		else:
			var frame := InputFrame.new()
			frame.pressed = InputFrame.INTERACT
			w.step(frame)
		view.sync(reader)
		assert_gte(z.age, z.gift_tick())
		assert_eq(view.bursts.drift.multimesh.visible_instance_count, 0)
		assert_eq(view.island.rim.multimesh.visible_instance_count, 0)
		assert_eq(view.bursts.blasts.multimesh.visible_instance_count, 1)
		assert_eq(view.bursts._live[0].key, &"abyss_gift")


func test_core_defense_rifts_and_exposed_disk_read_in_both_effect_modes() -> void:
	_check_combined_tells()
	_check_live_facets()
	var host: Node3D = add_child_autofree(Node3D.new())
	var rifts := Encounter.Incursions.new()
	rifts.build(host)
	var tethers := Encounter.Tethers.new()
	tethers.build(host)
	var actor := _make_body()
	var w := BossLab.world()
	BossLab.ready_boss(w, &"heart_of_the_abyss")
	var z := w.boss_fight.abyss
	for calm in [false, true]:
		ViewPrefs.reduced_motion = calm
		ViewPrefs.effects_density = "low" if calm else "high"
		# Each density starts with four intact anchors, as in AbyssSiege.reset.
		z.consumed = 0
		z.broken = 0
		AbyssSiege.begin(w, z)
		z.age = 44
		var stage := AbyssReader.read(w)
		rifts.draw(stage, Vector3.ZERO, 0.3, 0.0)
		tethers.feed(stage, Vector3.ZERO, 0.3, 0.0)
		for i in 4:
			assert_eq(tethers.stones.multimesh.get_instance_custom_data(i).g, 0.0)
		assert_eq(tethers.light.multimesh.visible_instance_count, 0)
		assert_eq(rifts.mouths.multimesh.visible_instance_count, 1)
		assert_gt(rifts.shards.multimesh.visible_instance_count, 24)
		assert_lte(
			rifts.shards.multimesh.visible_instance_count, rifts.shards.multimesh.instance_count
		)
		z.trial = AbyssState.Trial.PATTERNS
		z.shift(AbyssState.Mode.RUPTURE, 540)
		z.age = 81
		z.exposed = 459
		z.consumed = 3
		z.broken = 3
		stage = AbyssReader.read(w)
		rifts.draw(stage, Vector3.ZERO, 0.3, 0.0)
		tethers.feed(stage, Vector3.ZERO, 0.3, 0.0)
		actor.feed(stage, HERO)
		assert_eq(rifts.mouths.multimesh.visible_instance_count, 0)
		assert_eq(tethers.keys.multimesh.visible_instance_count, 2)
		if DisplayServer.get_name() != "headless":
			for i in 4:
				var broken := tethers.stones.multimesh.get_instance_custom_data(i).g
				assert_eq(broken, 1.0 if i < 2 else 0.0)
		assert_eq(actor._gas.get_shader_parameter(&"breach"), 1.0)


func _check_live_facets() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"heart_of_the_abyss", Vector2(6, 0))
	var z := w.boss_fight.abyss
	var reader := WorldReader.new(w)
	var view := _court()
	AbyssWaves.begin(w, z)
	z.defense_ticks = AbyssWaves.TELL
	AbyssWaves.resolve(w, z)
	var first := w.actors.index_of(z.invaders[6])
	var other := w.actors.index_of(w.add_enemy(ActorStore.Kind.VOID_MOTE, Vector2(3, -2)))
	assert_gt(first, 0)
	assert_gt(other, 0)
	for calm in [false, true]:
		ViewPrefs.reduced_motion = calm
		ViewPrefs.effects_density = "low" if calm else "high"
		var offset := Vector2(3.0, -6.0) if calm else Vector2(-2.0, 4.0)
		w.actors.set_pos(first, z.center + offset)
		w.actors.dead[other] = 0
		view.sync(reader)
		var rifts := view.rifts
		assert_eq(rifts._motes.size(), 2)
		assert_eq(rifts._motes[0], SimPlane.to_3d(offset, 0.36 + 0.112))
		assert_true(view.scene.incursions[0].alive)
		var count := rifts.shards.multimesh.visible_instance_count
		assert_lte(count, rifts.shards.multimesh.instance_count)
		w.actors.dead[other] = 1
		view.sync(reader)
		assert_eq(rifts._motes.size(), 1)
		assert_eq(rifts.shards.multimesh.visible_instance_count, count - 2)
		view.scene.incursions[0].alive = false
		rifts.draw(view.scene, view.hero, 0.0, 0.0)
		assert_eq(rifts.shards.multimesh.visible_instance_count, count - 4 - (5 if calm else 10))
		rifts.sample(reader, {})
		assert_true(rifts._motes.is_empty())


func _check_combined_tells() -> void:
	var w := BossLab.world()
	w.actors.set_pos(0, HERO)
	w.actors.invuln[0] = 100000
	w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	var z := w.boss_fight.abyss
	var view := _court()
	var reader := WorldReader.new(w)
	var body := _make_body()
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 1 + 76)
	for reduced in [false, true]:
		ViewPrefs.reduced_motion = reduced
		ViewPrefs.effects_density = "low" if reduced else "high"
		view.sync(reader)
		assert_eq(view.rifts.mouths.multimesh.visible_instance_count, 2)
		assert_eq(view.scene.incursions[1].hunters, 3)
		var debris := view.rifts.shards.multimesh
		assert_gte(debris.visible_instance_count, 20 + (15 if reduced else 24))
		assert_lte(debris.visible_instance_count, debris.instance_count)
		var base := debris.visible_instance_count
		var extras := PackedInt32Array()
		for k in 8:
			extras.append(w.add_enemy(ActorStore.Kind.VOID_MOTE, Kin.dir(k * 512) * 10.0))
		view.sync(reader)
		assert_eq(view.rifts._motes.size(), 8)
		assert_eq(
			debris.visible_instance_count, base + 16, "both facets survive two rifts and lift"
		)
		for id in extras:
			w.actors.dead[w.actors.index_of(id)] = 1
		w._remove_dead()
		assert_eq(view.scene.drift, 0.0, "lift before inward travel")
		assert_gt(view.scene.lift, 0.0)
		assert_eq(view.scene.gravity, 0.0)
		body.feed(view.scene, HERO)
		assert_gt(view.shots.tell.multimesh.visible_instance_count, 0)
	z.defense_ticks = 1290
	AbyssHunters.warn(w, z)
	z.defense_ticks = 1368
	for reduced in [false, true]:
		ViewPrefs.reduced_motion = reduced
		ViewPrefs.effects_density = "low" if reduced else "high"
		view.sync(reader)
		var mouths := view.rifts.mouths.multimesh
		assert_eq(mouths.visible_instance_count, 3, "gold lane and two flank warnings")
		assert_lte(mouths.visible_instance_count, mouths.instance_count)
		assert_eq(view.scene.incursions[1].hunters, 3)
		assert_eq(view.scene.incursions[2].hunters, 2)
		var left: Vector2 = view.scene.incursions[1].mouth
		var right: Vector2 = view.scene.incursions[2].mouth
		assert_gt(left.distance_to(right), 20.0)
		# The headless dummy renderer returns identity for every instance.
		if DisplayServer.get_name() != "headless":
			var origin := mouths.get_instance_transform(1).origin
			assert_gt(origin.distance_to(mouths.get_instance_transform(2).origin), 20.0)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"
	z.quiet()
	z.attack = AbyssState.Move.RAY
	z.shift(AbyssState.Mode.FIRE, 120)
	view.sync(reader)
	assert_eq(view.scene.state, &"defense")
	assert_eq(view.scene.cast_state, &"fire")
	assert_true(view.ray.path.visible)
	assert_true(view.ray.belt.visible)
	z.defense_ticks = AbyssWaves.DURATION - 1
	w.step(InputFrame.new())
	assert_true(z.traversing())
	CombatLab.idle(w, 60)
	view.sync(reader)
	assert_gt(view.shots.tell.multimesh.visible_instance_count, 0)
	CombatLab.idle(w, 54)
	view.sync(reader)
	assert_eq(view.shots._v.size(), 8)
	assert_false(view.ray.path.visible)
	CombatLab.idle(w, 60)
	view.sync(reader)
	assert_gt(view.scene.drift, 0.0)
	assert_gt(
		view.rifts.shards.multimesh.visible_instance_count, 0, "debris even after the tears close"
	)
