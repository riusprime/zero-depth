extends GutTest
## v0.8.0 BD (owner O82, O83): each biome's boss room door is the owner's model for that biome (BossDoorModels),
## its jambs at the gap's sides and its slab exactly the gap's width; no model (an unknown biome, or the file missing)
## is the code-made door, as before. On a floor with the press the slab follows the sim's opening; on a floor saved
## before BD it opens by nearness, as before.

const BIOMES: Array[StringName] = [
	&"ruins",
	&"night_rocks",
	&"red_canyon",
	&"frozen_shore",
	&"starfall",
	&"wispwood",
	&"belfry",
	&"hanging_market"
]
const WIDTH := 3.0


func after_each() -> void:
	BossDoorModels.dir = BossDoorModels.DIR
	BossDoorModels.clear_cache()


func _door(biome: StringName, width: float = WIDTH) -> BossDoorView:
	var d := BossDoorView.new()
	add_child_autofree(d)
	d.setup(Vector2.ZERO, 0, width, 0.4, Color(0.5, 0.5, 0.5), biome)
	return d


func test_each_biome_draws_its_own_door() -> void:
	var meshes := {}
	for b in BIOMES:
		var d := _door(b)
		assert_true(d.from_model, "%s: the regional door" % b)
		# The procedural fallback also has four named parts. Check the actual source.
		for part: MeshInstance3D in [d.jamb_n, d.jamb_p, d.lintel, d.slab]:
			assert_true(part.mesh.resource_path.begins_with(BossDoorModels.path_of(b)), b)
			var material := part.get_active_material(0) as BaseMaterial3D
			assert_not_null(material.albedo_texture, "%s: textured model" % b)
		assert_not_null(d.jamb_n, b)
		assert_not_null(d.lintel, b)
		assert_eq(d.jamb_n.position.z, -WIDTH * 0.5, "%s: a jamb at each side of the gap" % b)
		assert_eq(d.jamb_p.position.z, WIDTH * 0.5, b)
		assert_eq(d.jamb_n.scale, Vector3.ONE, "%s: the jambs unscaled" % b)
		var spec: Dictionary = BossDoorModels.get_model(b)["spec"]
		assert_almost_eq(
			d.slab.scale.z * float(spec["width"]), WIDTH, 0.001, "%s: the slab is the gap" % b
		)
		var box := d.slab.mesh.get_aabb()
		assert_almost_eq(box.size.y, 2.6, 0.05, "%s: an 18 %% bigger slab (2.6 m)" % b)
		assert_almost_eq(box.size.z * d.slab.scale.z, WIDTH, 0.06, "%s: its width" % b)
		meshes[d.slab.mesh] = true
	assert_eq(meshes.size(), BIOMES.size(), "eight different doors")


func test_no_model_is_the_code_made_door() -> void:
	var d := _door(&"")
	assert_false(d.from_model, "no biome: the code-made door")
	assert_true(d.slab.mesh is BoxMesh)
	BossDoorModels.dir = "res://tests/fixtures/no_such_dir/"
	BossDoorModels.clear_cache()
	var e := _door(&"ruins")
	assert_false(e.from_model, "the file missing: the code-made door (L15)")
	assert_true(e.slab.mesh is BoxMesh)
	for id: StringName in InteractionLooks.REGIONS:
		var fallback := _door(id)
		assert_true(fallback.slab.mesh is ArrayMesh, "%s: procedural backup" % id)
		assert_true(fallback.slab.mesh.resource_path.is_empty())


func test_regional_seals_follow_the_carvings_and_clear_the_passage() -> void:
	for id: StringName in InteractionLooks.REGIONS:
		var door := _door(id, 3.6)
		var rim := door.slab.get_child(0) as MeshInstance3D
		assert_true(rim.mesh is TorusMesh, "%s: emblem is visible" % id)
		assert_same(rim.material_override, door.seal_material)
		assert_lt(rim.position.x, door.slab.mesh.get_aabb().get_center().x)
		door.open_amount = 1.0
		door._apply()
		assert_false(rim.is_visible_in_tree())
		assert_true(door.lintel.is_visible_in_tree())


## v0.8.0 BW (owner, 2026-10-18: "doors are too thin"): a thick wall gets a frame on each face, the slab in the
## middle and a lining along the passage's sides; a thin one keeps the one frame.
func test_a_thick_wall_is_a_tunnel_with_a_frame_on_each_face() -> void:
	const HALF := 2.5
	for b in BIOMES:
		var d := BossDoorView.new()
		add_child_autofree(d)
		d.setup(Vector2.ZERO, 0, WIDTH, HALF, Color(0.5, 0.5, 0.5), b)
		assert_eq(d.frames.size(), 2, "%s: a frame on each face" % b)
		assert_eq(d.has_node("Passage"), b in InteractionLooks.REGIONS)
		var front := _x_span(d.frames[0])
		var back := _x_span(d.frames[1])
		var out := HALF + BossDoorView.FRAME_PROUD
		assert_almost_eq(front.x, -out, 0.01, "%s: the front frame proud of the front face" % b)
		assert_almost_eq(back.y, out, 0.01, "%s: the back frame proud of the back face" % b)
		assert_eq(d.slab.position.x, 0.0, "%s: the slab in the middle" % b)
		assert_eq(d.lining.size(), 2, "%s: a lining on each side" % b)
		for l in d.lining:
			var size: Vector3 = (l.mesh as BoxMesh).size
			assert_gt(l.position.x + size.x * 0.5, back.x, "%s: tucked under the back frame" % b)
			assert_lt(l.position.x - size.x * 0.5, front.y, "%s: tucked under the front frame" % b)
			var inner := absf(l.position.z) - size.z * 0.5
			assert_lt(inner, WIDTH * 0.5, "%s: over the wall's cut end" % b)
		assert_eq(_door(b).frames.size(), 1, "%s: a thin wall keeps the one frame" % b)
		assert_eq(_door(b).lining.size(), 0, b)


## The X span (min, max) of a frame's parts in the door's frame.
func _x_span(frame: Node3D) -> Vector2:
	var lo := INF
	var hi := -INF
	for c in frame.get_children():
		var m := c as MeshInstance3D
		var box := (frame.transform * m.transform) * m.mesh.get_aabb()
		lo = minf(lo, box.position.x)
		hi = maxf(hi, box.end.x)
	return Vector2(lo, hi)


func _world() -> World:
	return RunLab.new(SharedContent.repo(), 8311, &"blade").floor_world()


func _press(w: World) -> void:
	w.step(InputFrame.new())
	w.actors.set_pos(0, w.floor_layout.boss_door_outside(0.8))
	w.vel = Vector2.ZERO
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	w.step(f)


func test_a_hero_hidden_behind_the_gate_gets_the_hall_silhouette_only_nearby() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var d := _door(&"hanging_market")
	var actors := ActorViews.new()
	add_child_autofree(actors)
	actors.prepare_hero(r)
	var hero := actors.actor_node(r.actor_id(0)).get_meta(&"avatar") as PlayerAvatar
	assert_null(hero.cloak.material_overlay)
	w.actors.set_pos(0, w.floor_layout.boss_door_outside(0.8))
	d.sync(r, actors)
	var trace := hero.cloak.material_overlay
	assert_not_null(trace)
	assert_same(trace, hero.hood.get_child(0).material_overlay)
	w.actors.set_pos(0, r.boss_door_center() + Vector2(10.0, 0.0))
	d.sync(r, actors)
	assert_null(hero.cloak.material_overlay)
	assert_null(hero.hood.get_child(0).material_overlay)
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(1.0))
	d.sync(r, actors)
	assert_same(trace, hero.cloak.material_overlay)


func test_the_slab_follows_the_sims_opening_and_lands() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var d := _door(&"ruins", r.boss_door_width())
	d.sync(r)
	d.settle()
	assert_eq(d.open_amount, 0.0, "shut while you stand by it")
	_press(w)
	for k in BossFlow.DOOR_OPEN_TICKS / 2:
		w.step(InputFrame.new())
	d.sync(r)
	assert_almost_eq(d.open_amount, 0.5, 0.02, "half way down with the sim")
	assert_almost_eq(d.slab.position.y, -0.5 * (2.6 + 0.05), 0.06, "the slab slid half its height")
	assert_true(d.slab.visible)
	var landed := false
	for k in BossFlow.DOOR_OPEN_TICKS / 2 + 2:
		w.step(InputFrame.new())
		d.sync(r)
		landed = landed or d.landed
	assert_true(landed, "it lands once (the shake)")
	assert_eq(d.open_amount, 1.0)
	assert_false(d.slab.visible, "down in the floor")


func test_the_void_clasps_unpin_and_follow_the_slab_without_changing_the_passage() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var d := _door(&"void", r.boss_door_width())
	d.sync(r)
	assert_true(d.from_model)
	for part: MeshInstance3D in [d.jamb_n, d.jamb_p, d.lintel, d.slab]:
		assert_true(part.mesh is ArrayMesh)
		assert_gt(part.mesh.surface_get_array_len(0), 100)
	var locks := d._clasps
	assert_not_null(locks)
	if locks == null:
		return
	assert_same(locks.get_parent(), d.slab)
	assert_eq(locks.multimesh.visible_instance_count, 1)
	assert_almost_eq(locks.multimesh.get_instance_custom_data(0).r, 0.0, 0.001)
	assert_almost_eq(d.slab.mesh.get_aabb().size.z * d.slab.scale.z, r.boss_door_width(), 0.01)
	_press(w)
	CombatLab.idle(w, BossFlow.DOOR_OPEN_TICKS / 3)
	d.sync(r)
	assert_gt(d.open_amount, 0.12)
	assert_lt(d.open_amount, 0.51)
	assert_almost_eq(locks.global_position.y, -d.open_amount * 2.65, 0.001)
	# The headless dummy renderer always returns transparent black for instance data.
	# The Vulkan door capture also checks the stored drive on every rendered frame.
	if DisplayServer.get_name() != "headless":
		assert_almost_eq(locks.multimesh.get_instance_custom_data(0).r, d.open_amount, 0.001)
	assert_true(locks.is_visible_in_tree())
	CombatLab.idle(w, BossFlow.DOOR_OPEN_TICKS)
	d.sync(r)
	assert_eq(d.open_amount, 1.0)
	assert_false(locks.is_visible_in_tree())
	assert_true(d.lintel.visible)


func test_a_single_touchdown_puffs_dust_only_while_the_boom_lands() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var d := _door(&"belfry")
	var layer := VfxLayer.new()
	add_child_autofree(layer)
	layer.drawers.append(d.draw_landing_dust)
	var motion := ViewPrefs.reduced_motion
	var density := ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"
	d.sync(r)
	_press(w)
	layer.begin(r.tick())
	layer.finish()
	assert_eq(layer.used(&"smoke"), 0)
	for k in BossFlow.DOOR_OPEN_TICKS:
		w.step(InputFrame.new())
		d.sync(r)
	layer.begin(r.tick() + 1.0)
	layer.finish()
	assert_eq(layer.used(&"smoke"), 4)
	assert_eq(layer.used(&"debris"), 4)
	ViewPrefs.effects_density = "low"
	layer.begin(r.tick() + 2.0)
	layer.finish()
	assert_eq(layer.used(&"debris"), 0)
	ViewPrefs.reduced_motion = true
	layer.begin(r.tick() + 3.0)
	layer.finish()
	assert_eq(layer.used(&"smoke"), 0)
	ViewPrefs.reduced_motion = false
	d.sync(r)
	layer.begin(r.tick() + BossDoorView.DUST_TICKS)
	layer.finish()
	assert_eq(layer.used(&"smoke"), 0)
	ViewPrefs.reduced_motion = motion
	ViewPrefs.effects_density = density


func test_the_seal_goes_dark_after_the_boss_as_before() -> void:
	var d := _door(&"starfall")
	assert_almost_eq(d.seal_material.emission_energy_multiplier, BossDoorView.SEAL_ENERGY, 0.001)
	var discs := d.slab.find_children("*", "MeshInstance3D", false, false)
	assert_eq(discs.size(), 10, "a disc and four studs on each face")
	var w := _world()
	var r := WorldReader.new(w)
	w.actors.invuln[0] = 1 << 24
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	for k in 4:
		w.step(InputFrame.new())
	d.sync(r)
	d.settle()
	assert_true(d.is_sealed(), "sealed behind you")
	assert_eq(d.open_amount, 0.0, "the slab up")
	for i in range(1, w.actors.size()):
		if w.actors.dead[i] == 0 and w.actors.teams[i] == ActorStore.TEAM_ENEMY:
			w.actors.invuln[i] = 0
			Damage.hit(w, i, 9999999, 0, 0, 1, 0, w.actors.pos(i), w.actors.pos(i))
	w.step(InputFrame.new())
	d.sync(r)
	assert_true(r.portal_active(), "the boss is dead")
	assert_almost_eq(
		d.seal_material.emission_energy_multiplier, BossDoorView.SEAL_ENERGY_SPENT, 0.001, "dark"
	)
