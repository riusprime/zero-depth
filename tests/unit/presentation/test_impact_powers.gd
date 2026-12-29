extends GutTest

const Looks := preload("res://src/presentation/world_view/attack_forms/impact_powers.gd")
const Shapes := preload("res://src/presentation/world_view/attack_forms/impact_meshes.gd")
const K := RunPowers.Kind

var _quiet := false
var _density := ""


class Canvas:
	extends AttackFormCanvas
	var fx := Looks.new()
	var marks: Array[Dictionary] = []
	var allowance := 192

	func _draw_build_attacks(_now: float) -> void:
		fx.draw(self, marks, allowance)

	func impact(layer: String) -> AttackFormPool:
		return get_node("Impact_" + layer) as AttackFormPool

	func render(reader: WorldReader) -> void:
		marks = reader.power_effects()
		draw_at(reader.tick())


func before_each() -> void:
	_quiet = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _quiet
	ViewPrefs.effects_density = _density


func _canvas(reader: WorldReader) -> Canvas:
	var host := Canvas.new()
	add_child_autofree(host)
	host.fx.prepare(host, reader)
	return host


func _world() -> World:
	var w := FusionLab.world(&"gun", [], [[Vector2(3, 1), 90000], [Vector2(-1, -3), 90000]])
	w.reward_table = ContentCompiler.compile_rewards(Mx4World.repo().get_def(&"rewards", &"floor"))
	return w


func _hit(w: World, i: int) -> void:
	var pid := w.actors.ids[0]
	Damage.hit(
		w, i, 50, pid, pid, w.take_root(), SimEvent.TAG_PROJECTILE, w.player_pos(), w.actors.pos(i)
	)


func test_profiles_are_cached_lit_solids_with_normals_and_no_unbounded_tessellation() -> void:
	for id: StringName in [
		&"chime", &"quarrel", &"wake", &"stamp", &"bond", &"cleft", &"tooth", &"rupture", &"vein"
	]:
		var shape := Shapes.new().shape(id)
		assert_eq(shape, Shapes.new().shape(id))
		assert_eq(shape.get_surface_count(), 1)
		var data := shape.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		assert_eq(vertices.size(), normals.size())
		assert_eq(vertices.size(), data[Mesh.ARRAY_TEX_UV].size())
		assert_eq(vertices.size(), data[Mesh.ARRAY_COLOR].size())
		assert_gt(shape.get_aabb().get_volume(), 0.06)
		assert_lt(vertices.size(), 2500)
		assert_false(normals.has(Vector3.ZERO))


func test_preparation_follows_held_powers_and_a_real_laser_hit_rings_twice() -> void:
	var w := FusionLab.world(&"gun", [&"gun_laser", &"gun_twin"], [[Vector2(3, 0), 90000]])
	var reader := WorldReader.new(w)
	var host := _canvas(reader)
	assert_null(host.get_node_or_null("Impact_chime"))
	for j in 2:
		Offers.apply(w, Offers.power_code(K.BELL))
	host.fx.prepare(host, reader)
	assert_not_null(host.impact("chime"))
	assert_null(host.get_node_or_null("Impact_bond"))
	var warmed := host.get_child_count()
	Mx4World.run(w, 89)
	Mx4World.run(w, 1, Mx4World.S, Mx4World.S)
	Mx4World.run(w, 5)
	host.render(reader)
	assert_gt(host.impact("chime").used, 0)
	var first := host.impact("chime").instance_transform(0)
	assert_lt(first.basis.x.length(), PowerCombat.BELL_RADIUS)
	Mx4World.run(w, 10)
	host.render(reader)
	assert_gt(host.impact("chime").used, 1)
	var pulse := host.impact("chime").instance_transform(0)
	var echo := host.impact("chime").instance_transform(1)
	assert_gt(pulse.basis.x.length(), first.basis.x.length())
	assert_almost_eq(echo.basis.x.length(), first.basis.x.length(), 0.001)
	assert_eq(pulse.origin, echo.origin)
	Mx4World.run(w, 17)
	host.render(reader)
	assert_eq(host.meshes_drawn(), 0)
	assert_false(host.impact("chime").visible)
	assert_eq(host.get_child_count(), warmed)


func test_a_wall_volley_embeds_then_releases_inside_the_clipped_lane() -> void:
	var w := _world()
	Offers.apply(w, Offers.power_code(K.NEEDLES))
	w.set_walls([Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0)])
	var reader := WorldReader.new(w)
	var host := _canvas(reader)
	var warmed := host.get_child_count()
	Mx4World.run(w, 110, Mx4World.S, Mx4World.S)
	host.render(reader)
	var shafts := host.impact("quarrel")
	assert_eq(shafts.used, 4)
	for k in shafts.used:
		var xf := shafts.instance_transform(k)
		assert_almost_eq((xf.origin + xf.basis.x * 0.5).x, 4.8, 0.08)
		if k > 0:
			assert_ne(xf.origin, shafts.instance_transform(k - 1).origin)
	_hit(w, 1)
	for j in 6:
		PowerCombat.advance(w)
	var before := w.state_hash()
	host.render(reader)
	assert_eq(shafts.used, 4)
	assert_gt(host.impact("wake").used, 0)
	for k in shafts.used:
		var xf := shafts.instance_transform(k)
		assert_lt(xf.basis.x.x, 0.0)
		assert_lt(xf.origin.x, 4.8)
	assert_eq(w.state_hash(), before)
	assert_eq(host.get_child_count(), warmed)


func test_matching_seals_follow_the_victims_and_the_chain_is_a_short_pulse() -> void:
	var w := _world()
	Offers.apply(w, Offers.power_code(K.SENTENCE))
	var reader := WorldReader.new(w)
	var host := _canvas(reader)
	_hit(w, 1)
	_hit(w, 2)
	host.render(reader)
	assert_eq(host.impact("stamp").used, 2)
	assert_gt(host.impact("bond").used, 0)
	var start := host.impact("bond").instance_transform(0)
	var old := host.impact("stamp").instance_transform(0)
	w.actors.set_pos(1, w.actors.pos(1) + Vector2.UP)
	for j in 5:
		PowerCombat.advance(w)
	host.render(reader)
	assert_gt(host.impact("bond").instance_transform(0).origin.distance_to(start.origin), 0.5)
	assert_almost_eq(
		host.impact("stamp").instance_transform(0).origin.z, old.origin.z + 1.0, 0.0001
	)
	for j in 6:
		PowerCombat.advance(w)
	host.render(reader)
	assert_eq(host.impact("bond").used, 0)
	assert_eq(host.impact("stamp").used, 2)
	for j in 120:
		PowerCombat.advance(w)
	host.render(reader)
	assert_eq(host.meshes_drawn(), 0)


func test_fault_line_turns_at_the_real_corner_and_leaves_no_pool_or_state_changes() -> void:
	var w := _world()
	w.actors.set_pos(1, Vector2(6, 0))
	w.add_dummy(Vector2(7, 0), 0.35, 90000)
	w.add_dummy(Vector2(8, 0), 0.35, 90000)
	w.set_walls([Obb.make(Vector2(3, 0), Vector2(0.6, 1.8), 0)])
	for j in 5:
		Offers.apply(w, Offers.spell_code(Spells.FAULT_LINE))
	var reader := WorldReader.new(w)
	var host := _canvas(reader)
	var warmed := host.get_child_count()
	var turns := 0
	var erupted := false
	for j in 110:
		Mx4World.run(w, 1)
		host.render(reader)
		for row in host.marks:
			if row.phase == &"eruption":
				erupted = true
				assert_gt(host.impact("tooth").used, 0)
			if row.phase == &"fissure" and row.start != w.player_pos():
				turns += 1
				assert_true(w.sees(row.start, row.end))
				assert_gt(host.impact("cleft").used, 0)
	assert_gt(turns, 0)
	assert_true(erupted)
	assert_eq(host.meshes_drawn(), 0)
	assert_eq(host.get_child_count(), warmed)


func test_shared_budget_preserves_primary_shapes_before_dust_and_culls_other_marks() -> void:
	var w := _world()
	var host := _canvas(WorldReader.new(w))
	var rows: Array[Dictionary] = []
	var ids := [Looks.CHIME, Looks.NEEDLES, Looks.SENTENCE, Looks.FAULT]
	var phases := [&"wave", &"embedded", &"seal", &"eruption"]
	for k in 4:
		rows.append(
			PowerState.row(
				k,
				ids[k],
				phases[k],
				Vector2.ZERO,
				Vector2.RIGHT,
				Vector2.RIGHT,
				5,
				20,
				1.8,
				0,
				k,
				1
			)
		)
	var stray := rows[0].duplicate()
	stray.id = &"crossfire"
	rows.push_front(stray)
	host.allowance = 4
	host.marks = rows.duplicate()
	for low: bool in [true, false]:
		host.set_density("low" if low else "high")
		ViewPrefs.reduced_motion = low
		host.draw_at(5)
		assert_eq(host.meshes_drawn(), 4)
		for tag: String in ["chime", "quarrel", "stamp", "rupture"]:
			assert_eq(host.impact(tag).used, 1)
			assert_true(host.impact(tag).instance_transform(0).is_finite())
		assert_eq(host.impact("spark").used, 0)
	host.allowance = 96
	for i in 5:
		host.marks.append_array(rows.duplicate())
	host.draw_at(5)
	assert_lte(host.meshes_drawn(), 96)
	assert_eq(host.impact("spark").used, 0, "busy frames omit cosmetic sprays")
	var rig := IsoRig.new()
	add_child_autofree(rig)
	rig.snap_to(Vector3(1000, 0, 1000))
	host.cull = ScreenCull.new()
	host.cull.refresh(rig.camera)
	host.draw_at(5)
	assert_eq(host.meshes_drawn(), 0)


func test_all_four_inside_the_live_attack_view_keep_space_for_forged_and_ordinary_attacks() -> void:
	var w := _world()
	for id: int in [K.BELL, K.SENTENCE, K.NEEDLES]:
		Offers.apply(w, Offers.power_code(id))
	Spells.take(w, Spells.FAULT_LINE)
	var reader := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	view.sync(reader)
	var layers := ["chime", "quarrel", "stamp", "bond", "cleft", "tooth"]
	for id in layers:
		assert_not_null(view.get_node_or_null("Impact_" + id), "prewarm " + id)
	var size := view.get_child_count()
	_hit(w, 1)
	w.set_walls([Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0)])
	PowerSalvos.embed_beams(
		w,
		[
			{
				"kind": LaserMods.K_MAIN,
				"lane": 0,
				"hits": PackedInt32Array(),
				"end": true,
				"wall": true,
				"wall_k": 0,
				"to": Vector2(4.79, 0)
			}
		]
	)
	w.powers.clock = RunPowers.BELL_WAIT
	PowerCombat.primary(w, 0, false)
	_hit(w, 2)
	PowerMagic.cast(w, Spells.table(w, Spells.FAULT_LINE), 1)
	for j in 5:
		PowerCombat.advance(w)
	var before := w.state_hash()
	for mode: String in ["low", "high"]:
		ViewPrefs.effects_density = mode
		ViewPrefs.reduced_motion = mode == "low"
		view.sync(reader)
		view.draw_at(w.tick)
		for id in layers:
			var pool := view.get_node("Impact_" + id) as AttackFormPool
			assert_true(pool.visible, id)
			assert_gt(pool.used, 0, id)
		var bell := view.get_node("Impact_chime") as AttackFormPool
		var start := bell.instance_transform(0)
		view.draw_at(w.tick + 0.5)
		var half := bell.instance_transform(0)
		assert_gt(half.basis.x.length(), start.basis.x.length())
		assert_eq(half.origin, start.origin)
		view.draw_at(w.tick)
		assert_eq(bell.instance_transform(0), start)
		assert_lt(view.meshes_drawn(), view.mesh_cap() * 3 / 4)
		assert_eq(w.state_hash(), before)
		assert_eq(view.get_child_count(), size)
	view.clear()
	view.draw_at(w.tick)
	for id in layers:
		assert_false((view.get_node("Impact_" + id) as AttackFormPool).visible)


func test_four_overlapping_fault_bursts_leave_one_exposed_rim_and_a_low_centre() -> void:
	var w := _world()
	var host := _canvas(WorldReader.new(w))
	for i in 4:
		host.marks.append(
			PowerState.row(
				i + 1,
				Looks.FAULT,
				&"eruption",
				Vector2.ZERO,
				Vector2.ZERO,
				Vector2.ZERO,
				7,
				26,
				2.4,
				0,
				i,
				45
			)
		)
	for mode: String in ["high", "low"]:
		host.set_density(mode)
		ViewPrefs.reduced_motion = mode == "low"
		host.draw_at(7)
		var peaks := host.impact("tooth")
		assert_gt(peaks.used, 1)
		assert_lte(peaks.used, 6, "coincident casts share the exposed rim")
		for i in peaks.used:
			var xf := peaks.instance_transform(i)
			assert_gt(xf.origin.length(), 1.4)
			if xf.origin.x + xf.origin.z > 1.8:
				assert_lt(xf.basis.y.length(), 0.72, "front rocks stay below the target")
		var cracks := host.impact("rupture")
		assert_gte(cracks.used, 4)
		for j in 4:
			assert_lt(cracks.instance_transform(j).basis.y.length(), 0.20)
		if mode == "low":
			assert_eq(host.impact("chip").used, 0)
			assert_eq(host.impact("spark").used, 0)


func test_twin_live_rail_can_ring_once_and_leave_both_gameplay_silhouettes_on_screen() -> void:
	var w := FusionLab.world(
		&"gun",
		[&"gun_laser", &"storm_core", &"gun_twin", &"gun_homing"],
		[[Vector2(4, 1), 90000], [Vector2(4, -1), 90000]]
	)
	FusionLab.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	RunPowers.take(w, K.BELL)
	var reader := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	Mx4World.run(w, RunPowers.BELL_WAIT)
	Mx4World.run(w, 1, Mx4World.S, Mx4World.S)
	Mx4World.run(w, 6)
	var pulses := reader.power_effects().filter(
		func(e: Dictionary) -> bool: return e.id == Looks.CHIME
	)
	assert_eq(pulses.size(), 1)
	assert_eq(FusionLab.marks(w, &"rail").size(), 2)
	var hash_before := w.state_hash()
	for mode: String in ["low", "high"]:
		ViewPrefs.effects_density = mode
		view.sync(reader)
		view.draw_at(w.tick)
		for layer: String in ["Impact_chime", "Forged_rail"]:
			var pool := view.get_node_or_null(layer) as AttackFormPool
			assert_not_null(pool, layer)
			if pool != null:
				assert_gt(pool.used, 0)
				assert_true(pool.visible)
		assert_eq(w.state_hash(), hash_before)


func test_a_crowd_keeps_both_seals_and_only_one_active_link_per_recipient() -> void:
	var w := _world()
	for i in 3:
		RunPowers.take(w, K.SENTENCE)
	for i in 30:
		_hit(w, 1 + i % 2)
	var reader := WorldReader.new(w)
	var marks := reader.power_effects()
	var shares := 0
	for m in marks:
		if m.phase == &"share":
			shares += 1
	assert_gt(shares, Looks.LINK_LIMIT)
	var before := w.state_hash()
	var host := _canvas(reader)
	for frame in 2:
		host.render(reader)
		assert_eq(host.impact("stamp").used, 2)
		assert_eq(host.impact("bond").used, 2)
		assert_eq(host.fx.links_combined, shares - 2)
		assert_eq(host.fx.links_thinned, 0)
		assert_eq(w.state_hash(), before, "all hit events and damage remain untouched")
