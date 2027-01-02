extends GutTest
## v0.9.0 FA (owner C §3: "Purple replaces blue … Activation mechanisms must provide obvious visual feedback"; Q18;
## Q17): the final approach's view (FinalApproachView) posed from the sim alone. The altar is SA's AltarStage in purple;
## each pylon locks in when the sim switches it on (lit rune and crystal, a light) and lights its share of the altar's
## runes; the buildup spins them with the vibration climbing; when the sim's walls rise they are drawn, the camera
## thuds and the pylons sink; reduced motion keeps the lighting without the motion. The arena stage draws the stair
## causeway with no pillar or brazier in its gap. Presentation only (EI-07).

const SEED := 20261022
const Inlay := preload("res://src/presentation/world_view/crown_inlay.gd")

var _reduced := false


func before_each() -> void:
	_reduced = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.reduced_motion = _reduced


func _press() -> InputFrame:
	return InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT)


func _view(w: World) -> Array:
	var rig := IsoRig.new()
	add_child_autofree(rig)
	var v := FinalApproachView.new()
	add_child_autofree(v)
	v.setup(WorldReader.new(w), rig)
	return [v, rig]


## Puts the hero by pylon k (a test: the walk is the sim's own test) and presses.
func _switch(w: World, k: int) -> void:
	w.actors.set_pos(0, w.floor_layout.pylons[k])
	w.step(_press())


func test_the_pylons_lock_in_and_light_the_purple_altar() -> void:
	var w := FinalLab.approach(FinalLab.run_state(SEED))
	CombatLab.idle(w, 60)  # past the arrival
	var reader := WorldReader.new(w)
	var got := _view(w)
	var v: FinalApproachView = got[0]
	assert_eq(v.altar.look.color, AltarStage.VIOLET, "purple")
	assert_eq(
		v.altar.position, SimPlane.to_3d(reader.approach_altar_pos()), "at the plateau's centre"
	)
	assert_eq(v.pylons.size(), 2)
	for k in 2:
		assert_false(v.locked[k], "dark at first")
	for i in v.altar.runes.size():
		assert_eq(v.altar.rune_glow_now(i), 0.0, "the altar idle")
	_switch(w, 0)
	v.sync(reader)
	assert_true(v.locked[0], "pylon A locked in")
	assert_false(v.locked[1])
	var lit := 0
	for i in v.altar.runes.size():
		lit += 1 if v.altar.rune_glow_now(i) > 0.5 else 0
	assert_eq(lit, v.altar.runes.size() / 2, "its share of the runes")
	assert_eq(v.altar.angle, 0.0, "not spinning yet")
	_switch(w, 1)
	var rig: IsoRig = got[1]
	var vib := 0.0
	for k in FinalApproach.BUILDUP_TICKS - 5:
		w.step(InputFrame.new())
		v.sync(reader)
		vib = maxf(vib, rig.vibration_level())
	assert_gt(v.altar.angle, 0.0, "the second sets them spinning")
	assert_gt(v.altar.energy, 0.5, "the buildup")
	assert_gt(vib, FinalApproachView.BUILD_LOW, "the vibration climbs")
	assert_false(v.walls_up)
	for w8 in v.walls:
		assert_false(w8.visible, "no walls yet")
	CombatLab.idle(w, 10)
	v.sync(reader)
	assert_true(v.walls_up, "the walls rose")
	for w8 in v.walls:
		assert_true(w8.visible)
		assert_true(w8.name.begins_with("Portcullis"))
		assert_gt(w8.get_child_count(), 0, "the sealed room's ironwork")
		assert_gt(w8.position.y, 0.0, "falling into its sockets")
	assert_eq(v.walls.size(), reader.approach_light_wall_count())
	assert_gt(rig.vibration_level(), vib * 0.9, "a thud as they rise")


func test_reduced_motion_lights_without_motion() -> void:
	ViewPrefs.reduced_motion = true
	var w := FinalLab.approach(FinalLab.run_state(SEED))
	CombatLab.idle(w, 60)
	var reader := WorldReader.new(w)
	var got := _view(w)
	var v: FinalApproachView = got[0]
	var rig: IsoRig = got[1]
	_switch(w, 0)
	_switch(w, 1)
	for k in FinalApproach.BUILDUP_TICKS + 5:
		w.step(InputFrame.new())
		v.sync(reader)
		assert_eq(rig.vibration_level(), 0.0, "no vibration")
		assert_eq(v.altar.angle, 0.0, "no spin")
	assert_true(v.locked[0] and v.locked[1], "both lit")
	assert_true(v.walls_up)
	for w8 in v.walls:
		assert_eq(w8.scale.y, 1.0, "no rise: they stand")
		assert_eq(w8.position.y, 0.0, "closed at once")


func test_the_stage_draws_the_causeway_with_its_gap_clear() -> void:
	var w := FinalLab.approach(FinalLab.run_state(SEED))
	var reader := WorldReader.new(w)
	var repo := ContentRepository.load_all()
	var def: FinalArenaDefinition = repo.get_def(&"final_arena", &"hollow_arena")
	var stage := FinalArenaStage.new()
	add_child_autofree(stage)
	stage.build(reader, def.palette, reader.final_arena_radius(), reader.seed_value())
	assert_eq(stage.flights.size(), 3, "three flights with their landings")
	assert_eq(stage.treads.size(), 0, "no extra box treads under the flights")
	assert_false(stage.models_used.has(&"approach_stairs"), "the old model no longer overlaps")
	var sky := stage.get_node("Backdrop") as BiomeBackdrop
	assert_eq(sky.layers.size(), 2)
	assert_eq(sky.biome, &"starfall")
	var bed := stage.get_node("Causeway/Landing") as MeshInstance3D
	assert_not_null((bed.material_override as StandardMaterial3D).albedo_texture)
	assert_gt(
		bed.mesh.get_aabb().size.x,
		reader.approach_causeway_top().distance_to(reader.approach_causeway_foot())
	)
	var head := SimPlane.to_3d(reader.approach_causeway_top())
	var axis := (SimPlane.to_3d(reader.approach_causeway_foot()) - head).normalized()
	var covered := 0.0
	var half := reader.approach_causeway_half_width()
	var apron := stage.get_node("Causeway/CarvedApron") as MeshInstance3D
	assert_eq(apron.mesh.get_surface_count(), 1)
	assert_lt(apron.mesh.surface_get_array_index_len(0) / 3, 2500)
	assert_gt(apron.basis.x.dot(axis), 0.99)
	assert_lte(apron.mesh.get_aabb().end.y, 0.0, "stonework stays below the player")
	assert_lt(apron.mesh.get_aabb().position.y, -2.2, "covers the exposed beams")
	assert_gt(apron.mesh.get_aabb().size.z, half * 2.0)
	for f in stage.flights:
		assert_lt(f.basis.x.dot(axis), -0.99, "%s climbs toward the ring" % f.name)
		assert_lt(f.position.y, 0.0, "%s sits low (the sim is flat)" % f.name)
		var flight := f as MeshInstance3D
		assert_eq(flight.mesh.get_surface_count(), 1, "all stonework in one surface")
		var material := flight.material_override as ShaderMaterial
		assert_eq(material.get_shader_parameter("stone"), FinalArenaStage.ASHLAR)
		var box := flight.mesh.get_aabb()
		var station := (f.position - head).dot(axis)
		if covered == 0.0:
			assert_lt(station - box.end.x, 0.78, "the sill overlaps the disc even at its edges")
		else:
			assert_almost_eq(station - box.end.x, covered, 0.001, "no gap between flights")
		covered = station - box.position.x
		assert_gte(box.size.z, half * 2.0, "the stones reach both walls")
		var high := -INF
		var left := -INF
		var right := -INF
		for v: Vector3 in flight.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(v.z) < half - 0.50:
				high = maxf(high, v.y + f.position.y)
			elif v.z < 0:
				left = maxf(left, v.y + f.position.y)
			else:
				right = maxf(right, v.y + f.position.y)
		assert_between(high, -0.02, 0.10, "the walkable area stays near the simulation plane")
		assert_between(left, 0.16, 0.23, "low stone curb along the left wall")
		assert_between(right, 0.16, 0.23, "low stone curb along the right wall")
	assert_gte(covered, head.distance_to(SimPlane.to_3d(reader.approach_causeway_foot())) + 2.5)
	var top := SimPlane.to_3d(reader.approach_causeway_top())
	var gap := atan2(top.z, top.x)
	var gate := stage.gate.position.normalized()
	var crown := stage.gate.get_node("CrownGate") as MeshInstance3D
	assert_not_null(crown)
	assert_lt(crown.mesh.surface_get_array_index_len(0) / 3, 10000)
	for n in stage.get_children():
		if n.name.begins_with("Pillar") or n.name.begins_with("Brazier"):
			var p := (n as Node3D).position
			assert_lt(p.normalized().dot(gate), 0.98, "%s clear of the seal" % n.name)
			var a := atan2(p.z, p.x)
			assert_gt(
				absf(wrapf(a - gap, -PI, PI)),
				FinalArenaStage.GAP_CLEAR,
				"%s clear of the gap" % n.name
			)
	var bare := FinalLab.arena(FinalLab.run_state(SEED))
	var ring := FinalArenaStage.new()
	add_child_autofree(ring)
	var rb := WorldReader.new(bare)
	ring.build(rb, def.palette, rb.final_arena_radius(), rb.seed_value())
	assert_eq(ring.treads.size(), 0, "the ring arena (direct path) has no causeway")
	assert_eq(ring.flights.size(), 0)


func test_each_landing_keeps_the_runner_and_seal_under_the_player_ring() -> void:
	var w := FinalLab.approach(FinalLab.run_state(SEED))
	var reader := WorldReader.new(w)
	var def: FinalArenaDefinition = ContentRepository.load_all().get_def(
		&"final_arena", &"hollow_arena"
	)
	var stage := FinalArenaStage.new()
	add_child_autofree(stage)
	stage.build(reader, def.palette, reader.final_arena_radius(), reader.seed_value())
	var first := stage.flights[0].get_node("ClaspLeft") as MeshInstance3D
	for flight: MeshInstance3D in stage.flights:
		var trim := flight.get_node("Regalia") as MeshInstance3D
		var material := trim.material_override as ShaderMaterial
		assert_eq(
			material.get_shader_parameter("velvet"),
			preload("res://assets/textures/kit/crown_runner.png")
		)
		assert_eq(
			material.get_shader_parameter("seal"),
			preload("res://assets/textures/kit/crown_landing.png")
		)
		var left := flight.get_node("ClaspLeft") as MeshInstance3D
		var right := flight.get_node("ClaspRight") as MeshInstance3D
		assert_eq(left.mesh, first.mesh)
		assert_eq(right.mesh, first.mesh)
		assert_almost_eq(left.position.z, -right.position.z, 0.001)
		assert_almost_eq(left.position.x, right.position.x, 0.001)
		assert_gt(absf(left.position.z), reader.approach_causeway_half_width() - 0.5)
		for clasp: MeshInstance3D in [left, right]:
			var glow := clasp.get_node("Amber") as OmniLight3D
			assert_false(glow.shadow_enabled, "the six lamps need no extra shadow passes")
			assert_lt(glow.omni_range, reader.approach_causeway_half_width())
			assert_gt(glow.light_color.r, glow.light_color.b)
		_check_runner(flight, trim)
		var total := 0
		for part: MeshInstance3D in [flight, trim, left, right]:
			total += part.mesh.surface_get_array_index_len(0)
		assert_lt(total / 3, 10000, "stone, inlays and clasps together")
		var top := -INF
		for part: MeshInstance3D in [flight, trim]:
			for v: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if absf(v.z) < reader.approach_causeway_half_width() - 0.50:
					top = maxf(top, v.y + part.global_position.y)
		assert_lt(top, 0.016, "clear the contact ring on the walkable paving")


func _check_runner(flight: MeshInstance3D, trim: MeshInstance3D) -> void:
	var arrays := trim.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var material: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var low := INF
	var high := -INF
	var widest := 0.0
	for i in vertices.size():
		if material[i].x == Inlay.VELVET:
			low = minf(low, vertices[i].x)
			high = maxf(high, vertices[i].x)
		elif material[i].x == Inlay.RELIEF:
			widest = maxf(widest, absf(vertices[i].z))
	var box := flight.mesh.get_aabb()
	assert_almost_eq(low, box.position.x, 0.001, "the cloth continues over the landing")
	if flight.name != &"Flight0":
		assert_almost_eq(high, box.end.x, 0.001, "the next flight meets the cloth")
	assert_between(widest, 0.5, 2.5, "the inlays leave exposed stone beside the runner")
