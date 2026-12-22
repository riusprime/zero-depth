extends GutTest
## Campaign spell geometry is presentation data. Check the meshes that
## actually reach the renderer in addition to the simulation's event counts.

const W := preload("res://tests/support/mx4_world.gd")
const Crests := preload("res://src/presentation/world_view/attack_forms/spell_crests.gd")
const Facets := preload("res://src/presentation/world_view/attack_forms/spell_facets.gd")


## Godot's dummy renderer only returns identity transforms on readback.
## Record what reaches each batch before passing it on to that renderer.
class Recorded:
	extends Crests
	var poses := {}
	var clocks := {}

	func _add(form: Facets.Form, pose: Transform3D, clock: Color) -> void:
		var key := Vector2i(form, count(form))
		poses[key] = pose
		clocks[key] = clock
		super._add(form, pose, clock)


func _zones() -> Dictionary:
	return {"kind": [], "spell": [], "pos": [], "left": [], "r": []}


func _batch(view: Crests, label: String) -> MultiMesh:
	return (view.get_node(label) as MultiMeshInstance3D).multimesh


func test_lances_that_pierce_the_same_enemy_keep_separate_crests() -> void:
	var marks := [Vector2(2.0, -0.9), Vector2(2.5, 0.9), Vector2(4.5, 0.9), Vector2(4.75, -0.8)]
	var enemies := []
	for p: Vector2 in marks:
		enemies.append([p, 100000])
	var w := W.world(&"gun", [&"frost_core"], enemies)
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	Offers.apply(w, Offers.spell_code(Spells.ICE_LANCES))
	w.step(W.frame())
	var casts := WorldReader.new(w).spell_fx()
	var ends := {}
	for k in casts.kind.size():
		if casts.kind[k] == WorldReader.SPELL_FX_LANCE:
			ends[casts.to[k]] = true
	assert_eq(ends.size(), 3, "one ice fan at each selected target")


func test_a_piercing_kill_reaches_the_last_target_when_it_gets_no_lance_of_its_own() -> void:
	var last := Vector2(4.0, 0.0)
	var w := W.world(&"gun", [&"frost_core"], [[Vector2(2.0, 0.0), 100000], [last, 1]])
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	Offers.apply(w, Offers.spell_code(Spells.ICE_LANCES))
	w.step(W.frame())
	var casts := WorldReader.new(w).spell_fx()
	var ends: Array[Vector2] = []
	for k in casts.kind.size():
		if casts.kind[k] == WorldReader.SPELL_FX_LANCE:
			ends.append(casts.to[k])
	assert_eq(ends.size(), 1, "the first lance killed the farther enemy")
	if ends.size() == 1:
		assert_eq(ends[0], last, "the only lance still reaches the final hit")


func test_maximum_level_sends_six_lances_even_when_three_pierce_one_target() -> void:
	var enemies := []
	for p: Vector2 in [
		Vector2(2.0, -0.9),
		Vector2(2.5, 0.9),
		Vector2(4.5, 0.9),
		Vector2(4.75, -0.8),
		Vector2(0, 2),
		Vector2(0, -4),
		Vector2(-1.5, 0.6)
	]:
		enemies.append([p, 100000])
	var w := W.world(&"gun", [&"frost_core"], enemies)
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.loop = 2
	for j in 5:
		Offers.apply(w, Offers.spell_code(Spells.ICE_LANCES))
	assert_eq(Spells.level(w, Spells.ICE_LANCES), 5)
	w.step(W.frame())
	var casts := WorldReader.new(w).spell_fx()
	var ends := {}
	for k in casts.kind.size():
		if casts.kind[k] == WorldReader.SPELL_FX_LANCE:
			ends[casts.to[k]] = true
	assert_eq(ends.size(), 6, "all six fans %s" % [casts.to])


func test_six_lances_keep_their_ends_and_expire_even_after_a_repeat_frame() -> void:
	var view: Recorded = add_child_autofree(Recorded.new())
	var casts := []
	var z := _zones()
	for j in 6:
		var p := Vector2(2.0 + j, 1.0 - j)
		casts.append([Spells.FX_LANCE, Vector2.ZERO, p, 10, 0.0, Spells.ICE_LANCES, j + 1])
	view.sync(casts, z, 10)
	view.sync(casts, z, 10)
	var shafts := _batch(view, "Lance")
	var fans := _batch(view, "Shards")
	assert_eq(shafts.visible_instance_count, 6)
	assert_eq(fans.visible_instance_count, 6)
	for j in 6:
		var p: Transform3D = view.poses[Vector2i(Facets.Form.SHARDS, j)]
		assert_almost_eq(SimPlane.to_sim(p.origin), Vector2(2.0 + j, 1.0 - j), Vector2.ONE * 0.001)
		assert_almost_eq(p.basis.x.length(), 1.0, 0.001, "the fan never stretches with reach")
	view.sync([], z, 24)
	assert_eq(shafts.visible_instance_count, 0)
	assert_eq(fans.visible_instance_count, 0)


func test_thorn_wall_uses_the_centre_and_radius_of_the_pulse_exactly_once() -> void:
	var view: Recorded = add_child_autofree(Recorded.new())
	var z := _zones()
	var at := Vector2(13.5, 2.0)
	var pulse := [Spells.FX_THORNS, at, at, 10, 4.0, Spells.BLOOD_THORNS, 1]
	z.kind = [WorldReader.SPELL_ZONE_THORN_WALL]
	z.spell = [Spells.BLOOD_THORNS]
	z.pos = [at]
	z.r = [4.0]
	z.left = [1000]
	view.sync([pulse], z, 10)
	var band := _batch(view, "Thorns")
	assert_eq(band.visible_instance_count, 1)
	var pose: Transform3D = view.poses[Vector2i(Facets.Form.THORNS, 0)]
	assert_almost_eq(SimPlane.to_sim(pose.origin), at, Vector2.ONE * 0.001)
	var verts: PackedVector3Array = band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# The first quad is the transparent fill between the two lit edges.
	assert_almost_eq((pose.basis * verts[0]).length(), 2.0, 0.01)
	assert_almost_eq((pose.basis * verts[1]).length(), 4.0, 0.01)
	view.sync([], z, 44)
	assert_eq(band.visible_instance_count, 1, "wall survives the first cast")
	view.sync([], _zones(), 260)
	assert_eq(band.visible_instance_count, 0)


func test_only_burning_ground_uses_the_new_rim_and_motion_can_be_disabled() -> void:
	var view: Recorded = add_child_autofree(Recorded.new())
	var z := _zones()
	z.kind = [
		WorldReader.SPELL_ZONE_FIRE, WorldReader.SPELL_ZONE_FIRE, WorldReader.SPELL_ZONE_STATIC
	]
	z.spell = [Spells.FIREBALL, Spells.BURNING_GROUND, Spells.STATIC_FIELD]
	z.pos = [Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO]
	z.r = [1.0, 3.0, 2.5]
	z.left = [1000, 1000, 1000]
	var before := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	view.sync([], z, 28)
	var key := Vector2i(Facets.Form.FIRE, 0)
	var clock: Color = view.clocks[key]
	view.sync([], z, 100)
	ViewPrefs.reduced_motion = before
	assert_eq(clock.b, 0.0, "flame drift and sparks disabled")
	assert_eq(clock, view.clocks[key])
	assert_eq(view.count(Facets.Form.FIRE), 1)
	assert_eq(view.count(Facets.Form.STATIC_RING), 1)
	assert_almost_eq(view.poses[key].basis.x.length(), 3.0, 0.001)


func test_mixed_fireball_follows_its_root_until_impact_and_solo_casts_keep_the_pack() -> void:
	var view: Crests = add_child_autofree(Crests.new())
	var fx := {
		"balls": [Vector2(1, 0)],
		"ball_to": [Vector2(5, 0)],
		"ball_root": [13],
		"ball_spell": [Spells.FIREBALL],
	}
	var z := _zones()
	view.sync([], z, 0, fx)
	assert_true(view.compact.is_empty())
	z.kind = [WorldReader.SPELL_ZONE_FIRE]
	z.spell = [Spells.BURNING_GROUND]
	z.pos = [Vector2.ZERO]
	z.r = [3.0]
	z.left = [1000]
	var strikes := []
	for k in 3:
		strikes.append([Spells.FX_BOLT, Vector2(k, 2), Vector2.ZERO, 7, 0.0, Spells.SKY_STRIKE, k])
	view.sync(strikes, z, 7, fx)
	assert_eq(view.count(Facets.Form.CINDER), 1)
	assert_has(view.compact, 0)
	view.sync([], z, 18, fx)
	assert_eq(view.count(Facets.Form.CINDER), 1)
	fx.ball_root[0] = 28
	view.sync([], z, 19, fx)
	assert_eq(view.count(Facets.Form.CINDER), 0)
	assert_true(view.compact.is_empty())


func test_heartbloom_lights_the_inner_hit_and_the_reward_clears_the_whole_mark() -> void:
	var w := W.world(&"gun")
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.trial_spells = TrialSpells.new(15.0)
	var reader := WorldReader.new(w)
	var view: SpellFx = add_child_autofree(SpellFx.new())
	var accents: SpellShapes = view.get_node("SpellShapes")
	for packed in [false, true]:
		view.vfx_on = packed
		for centre in [false, true]:
			w.trial_spells.begin_wave(w, [&"heartbloom"] if centre else [])
			var at := w.player_pos()
			Spells.fx(w, Spells.FX_THORNS, at, at, 4.0, Spells.BLOOD_THORNS)
			view.sync(reader)
			view.sync(reader)
			assert_eq(view.crests.count(Facets.Form.THORNS), 1)
			assert_eq(accents.count(SpellShapes.Form.LIGHT) > 0, centre)
			w.trial_spells.clear_phase(w)
			view.sync(reader)
			assert_eq(view.crests.count(Facets.Form.THORNS), 0)
			assert_eq(accents.count(), 0)


func test_only_a_fireball_hitting_both_fields_loses_the_extra_cloud() -> void:
	var z := _zones()
	z.kind = [WorldReader.SPELL_ZONE_FIRE, WorldReader.SPELL_ZONE_STATIC]
	z.spell = [Spells.BURNING_GROUND, Spells.STATIC_FIELD]
	z.pos = [Vector2.ZERO, Vector2(1, 0)]
	z.r = [3.0, 2.5]
	assert_true(Crests.intersects_fields(z, Vector2.RIGHT * 4.1, 1.5))
	assert_false(Crests.intersects_fields(z, Vector2.LEFT * 4.1, 1.5))
	assert_false(Crests.intersects_fields(z, Vector2.RIGHT * 8.0, 1.5))
	z.spell[0] = Spells.FIREBALL
	assert_false(Crests.intersects_fields(z, Vector2.ZERO, 1.5))


func test_sparks_and_fire_remain_when_the_cloud_would_hide_both_field_edges() -> void:
	for fields in [false, true]:
		for meteor in [false, true]:
			var w := W.world(&"gun")
			w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
			w.spell_rules = SpellCompiler.compile_rules(W.repo())
			var at := w.player_pos()
			if fields:
				var fire := Spells.table(w, Spells.BURNING_GROUND)
				var storm := Spells.table(w, Spells.STATIC_FIELD)
				SpellZones.add(w, SpellZones.FIRE, fire, 1, at, 3.0, 60, 0)
				SpellZones.add(w, SpellZones.STATIC, storm, 1, at, 2.5, 60, 0)
			var spell := Spells.METEOR if meteor else Spells.FIREBALL
			var kind := Spells.FX_STRIKE if meteor else Spells.FX_BURST
			Spells.fx(w, kind, at, at, 2.0, spell)
			var reader := WorldReader.new(w)
			var view: SpellFx = add_child_autofree(SpellFx.new())
			var accents: SpellShapes = view.get_node("SpellShapes")
			for packed in [true, false]:
				view.vfx_on = packed
				view.sync(reader)
				assert_gt(accents.count(SpellShapes.Form.FLAME), 0)
				assert_gt(accents.count(SpellShapes.Form.SPARK), 0)
				assert_eq(accents.count(SpellShapes.Form.VAPOR) > 0, meteor or not fields)
