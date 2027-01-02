extends GutTest
## The presentation reads the existing Workshop devices. Their contacts and
## flight are simulation data even when the editor or HUD redraws repeatedly.
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
const RigView := preload("res://src/app/character_trial/machines.gd")
const Rig := preload("res://src/app/character_trial/machine_rig.gd")
const Trial := preload("res://src/app/character_trial/world.gd")
const Gear := preload("res://src/app/character_trial/workshop.gd")
const P := Gear.Part
var _calm: bool
var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm


func _mount(form: int, parts := []) -> RigView:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var w: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	w.prepare(Trial.Kit.WORKSHOP, false)
	w.fights = false
	w.machine.configure(parts, form)
	var hero := Heroes.Engineer.new()
	hero.sets_energy = false
	add_child_autofree(hero)
	hero.setup()
	hero.set_process(false)
	var view := RigView.new()
	add_child_autofree(view)
	view.build(w, hero, false)
	return view


func test_pulse_outline_stops_at_the_hit_radius_and_calm_mode_removes_the_sweep() -> void:
	var rig := Rig.new()
	add_child_autofree(rig)
	rig.build(Gear.Form.PRESS)
	assert_true(rig.has_node("PulseSigil"))
	var u := Rig.Device.new(Vector2(5, -3))
	var pulse: MeshInstance3D = rig.axle
	var extent := 0.0
	for v: Vector3 in pulse.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		extent = maxf(extent, Vector2(v.x, v.z).length())
	u.fired = 20
	u.driven = 23
	for radius: float in [1.71, 2.45, 3.8]:
		for quiet in [false, true]:
			ViewPrefs.reduced_motion = quiet
			rig.pose(u, 19, radius)
			assert_false(pulse.visible)
			var last := 0.0
			for i in range(20, 31):
				rig.pose(u, i, radius)
				assert_true(pulse.visible)
				var edge := extent * pulse.global_basis.x.length()
				assert_gte(edge, last - 0.0001)
				assert_lte(edge, radius + 0.001)
				if quiet or i == 30:
					assert_almost_eq(edge, radius, 0.008)
				last = edge
			rig.pose(u, 31, radius)
			assert_false(pulse.visible)


func test_astral_orb_and_its_split_echo_use_simulated_track_positions_and_share_one_mesh() -> void:
	var view := _mount(Gear.Form.SAW, [P.SPLITTER, P.JUNCTION])
	var w := view.world
	var u := Rig.Device.new(w.player_pos() + Vector2.ONE)
	u.end = u.pos + Vector2.RIGHT * 4.0
	u.finish = u.pos + Vector2.RIGHT * 2.7
	u.preview = {"at": u.finish, "to": u.finish + Vector2.UP}
	u.split = {"pos": u.pos + Vector2.RIGHT * 1.3}
	w.machine.devices.append(u)
	view.sync()
	var rig := view._devices[0]
	var orb := rig.carrier as MeshInstance3D
	var echo := view._orb_echoes[0]
	assert_true(rig.has_node("OrbAnchor"))
	assert_eq(orb.name, &"AstralOrb")
	assert_eq(echo.mesh, orb.mesh)
	assert_eq(echo.material_override, orb.material_override)
	for i in 20:
		u.direction = 1 if i < 9 else -1
		w.tick += 1
		u.finish.x += u.direction * 0.08
		u.split.pos.x -= u.direction * 0.06
		ViewPrefs.reduced_motion = i > 14
		view.sync()
		var basis := orb.global_basis
		view.sync()
		assert_eq(basis, orb.global_basis)
		assert_lt(orb.global_position.distance_to(SimPlane.to_3d(u.finish, 0.432)), 0.0001)
		assert_lt(echo.global_position.distance_to(SimPlane.to_3d(u.split.pos, 0.38)), 0.0001)
		assert_almost_eq(echo.scale.x / float(orb.global_basis.x.length()), 0.63, 0.0001)
		assert_true(echo.visible)
		if ViewPrefs.reduced_motion:
			assert_almost_eq(orb.rotation.y, 0.0, 0.0001)
	u.split.clear()
	view.sync()
	assert_false(echo.visible)
	w.machine.devices.clear()
	view.sync()
	assert_true(view._devices.is_empty())


func test_every_form_matches_its_simulation_anchor_and_redrawing_cannot_advance_combat() -> void:
	for form in 7:
		var view := _mount(form)
		var w := view.world
		w.add_dummy(w.player_pos() + Vector2.RIGHT * 1.8, 0.26, 20000)
		for f in 76:
			w.step(InputFrame.make(Vector2i.ZERO, 0, 290, 0, InputFrame.PRIMARY if f == 0 else 0))
			if f % 5:
				continue
			var stamp := w.state_hash()
			view.sync()
			view.sync()
			assert_eq(w.state_hash(), stamp)
			assert_eq(view._devices.size(), w.machine.devices.size())
			if not view._devices.is_empty():
				var device := view._devices[0]
				assert_eq(device.form, form)
				assert_true(device.tracks(w.machine.devices[0]))
				assert_true(device.is_physics_interpolated())
				assert_lt(
					device.position.distance_to(SimPlane.to_3d(w.machine.devices[0].pos)), 0.0001
				)
				assert_true(device.carrier.global_transform.is_finite())
		assert_false(view._devices.is_empty(), "No view for form " + str(form))


func test_all_three_flying_glyphs_follow_their_own_ids_and_only_blast_carries_an_ember() -> void:
	var view := _mount(Gear.BASE, [P.GUN_DRONE, P.MEDIC, P.BOMBER])
	var w := view.world
	w.step(InputFrame.new())
	view.sync()
	var pool := view._display._drones._pool
	assert_eq(pool.size(), 3)
	assert_true(view._battery.is_physics_interpolated())
	assert_false(view.is_physics_interpolated())
	for d in w.machine.drones:
		var body: Dictionary = pool[d.id]
		var rig := body.hull as Skeleton3D
		var count := 4 if d.kind == P.MEDIC else 3
		assert_eq(rig.get_bone_count(), count)
		assert_eq((rig.get_node("Focus") as MeshInstance3D).skin.get_bind_count(), count)
		assert_true(body.hull.has_node("Focus"))
		assert_true(body.hull.is_physics_interpolated())
		if body.pod:
			assert_true(body.pod.is_physics_interpolated())
		assert_eq(body.pod != null, d.kind == P.BOMBER)
		assert_almost_eq(body.hull.position.x, d.pos.x, 0.0001)
	ViewPrefs.reduced_motion = true
	view.sync()
	for body: Dictionary in pool.values():
		if body.hull is Skeleton3D:
			for i in body.hull.get_bone_count():
				assert_true(
					(body.hull as Skeleton3D).get_bone_pose(i).is_equal_approx(Transform3D.IDENTITY)
				)


func test_every_mason_card_and_action_has_a_separate_imported_icon() -> void:
	var suffixes := ["", "_barrier", "_bomb", "_tether"]
	for i in 20:
		suffixes.append("_%02d" % i)
	var found := {}
	for suffix: String in suffixes:
		var path := "res://assets/ui/card_icons/icon_engineer" + suffix + ".png"
		var icon := load(path) as Texture2D
		assert_not_null(icon, path)
		if icon:
			assert_eq(icon.get_size(), Vector2(256, 256), path)
			assert_false(found.has(icon.resource_path), path)
			found[icon.resource_path] = true
	assert_eq(found.size(), 24)
