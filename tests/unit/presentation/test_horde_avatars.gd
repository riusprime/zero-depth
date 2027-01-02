extends GutTest
## The horde kinds' models and visuals (v0.4.0 EN): code-built low-poly in the enemy style, flashable without a shader
## change, each with a windup pose; ActorViews builds them; the telegraph view draws the new styles; HordeVisuals
## draws mines, heal beams and sniper tracers.

const DT := 1.0 / 60.0
const STATE := EnemyAi.State
const KINDS := [
	WorldReader.KIND_SWARMER,
	WorldReader.KIND_SPLITTER,
	WorldReader.KIND_SPLITLING,
	WorldReader.KIND_SHIELD_BEARER,
	WorldReader.KIND_MENDER,
	WorldReader.KIND_MINE_LAYER,
]


func _avatar(kind: int) -> HordeAvatar:
	var a := HordeAvatar.new()
	a.setup(kind)
	add_child_autofree(a)
	a.set_process(false)
	return a


## v0.8.0 P1: a windup's progress rises over 48 ticks (the sim's telegraph progress drives the strike pose).
func _run(a: HordeAvatar, t0: int, state: int, ticks: int, healing := false) -> void:
	for k in ticks:
		var p := clampf(float(k + 1) / 48.0, 0.0, 1.0) if state == STATE.WINDUP else 0.0
		a.apply_state({"tick": t0 + k, "state": state, "healing": healing, "windup": p})
		a.advance(DT)


## v0.8.0 HR: the body plates are EnemyLooks' shared materials: dark at rest (no role glow outside ActorViews), the
## flash an instance uniform; no outline pass (v0.9.5 PF4) and no twin nodes.
func test_every_kind_is_built_flashable_and_outlined() -> void:
	for kind: int in KINDS:
		var a := HordeAvatar.new()
		a.setup(kind)
		# v0.8.0 MI: an owner's model has two body materials (its frame, its role plates); a code body more.
		var looks := a.body_looks()
		if kind == WorldReader.KIND_MENDER:
			assert_eq(looks.size(), 1)
			assert_eq(a.hit_pieces(), [a._rig.mesh])
		else:
			assert_gt(looks.size(), 1 if a.has_model() else 2, "kind %d has a model" % kind)
			assert_gt(a.hit_pieces().size(), 1, "kind %d: pieces that flash" % kind)
		assert_gt(a.height, 0.3, "kind %d: a height for its bar" % kind)
		assert_eq(a.hit_look(), EnemyLooks.HIT_OFF, "kind %d: dark until flashed" % kind)
		for m: ShaderMaterial in looks:
			assert_eq(m.get_shader_parameter("emission_energy"), 0.0, "kind %d: no glow" % kind)
			assert_null(m.next_pass, "kind %d: no outline pass" % kind)
		assert_eq(
			a.find_children("XrayTwin", "MeshInstance3D", true, false).size(), 0, "no twin nodes"
		)
		a.free()


## v0.8.0 HR (O89): a crowd of one kind shares its materials and meshes (drawn instanced), and a flash on one enemy
## reaches only its own pieces.
func test_a_crowd_shares_its_looks_and_a_flash_stays_on_its_enemy() -> void:
	for kind: int in KINDS:
		var a := _avatar(kind)
		var b := _avatar(kind)
		assert_eq(a.body_looks(), b.body_looks(), "kind %d: the same materials" % kind)
		for k in a.hit_pieces().size():
			var pa := a.hit_pieces()[k] as MeshInstance3D
			var pb := b.hit_pieces()[k] as MeshInstance3D
			assert_eq(pa.mesh, pb.mesh, "kind %d: the same meshes" % kind)
		a.show_hit(true, Color.WHITE, 1.6)
		assert_eq(a.hit_look().w, 1.0, "kind %d: flashing" % kind)
		assert_gt(a.hit_look().x, 1.0, "kind %d: white at 1.6" % kind)
		for p: GeometryInstance3D in a.hit_pieces():
			assert_eq(p.get_instance_shader_parameter(EnemyLooks.HIT), a.hit_look())
		assert_eq(b.hit_look(), EnemyLooks.HIT_OFF, "kind %d: the other one is not" % kind)
		a.show_hit(false)
		assert_eq(a.hit_look(), EnemyLooks.HIT_OFF, "kind %d: back to rest" % kind)


func test_each_kind_winds_up_visibly() -> void:
	for kind: int in KINDS:
		if kind == WorldReader.KIND_MENDER:
			continue  # no attack
		var a := _avatar(kind)
		_run(a, 0, STATE.MOVE, 30)
		var rest := a.glow_energy()
		_run(a, 30, STATE.WINDUP, 24)
		assert_gt(a.windup_pose(), 0.5, "kind %d leans into its windup" % kind)
		assert_gt(a.glow_energy(), rest + 1.0, "kind %d: its accent glows up" % kind)


func test_the_splitling_is_a_smaller_splitter() -> void:
	var big := _avatar(WorldReader.KIND_SPLITTER)
	var small := _avatar(WorldReader.KIND_SPLITLING)
	assert_almost_eq(small.height, big.height * HordeAvatar.SPLITLING_SCALE, 0.001)
	assert_almost_eq(small.body.scale.x, HordeAvatar.SPLITLING_SCALE, 0.001)


func test_the_shield_draws_back_then_slams_forward() -> void:
	var a := _avatar(WorldReader.KIND_SHIELD_BEARER)
	var shield: Node3D = a.parts["shield"]
	_run(a, 0, STATE.MOVE, 20)
	var rest := shield.position.x
	_run(a, 20, STATE.WINDUP, 30)
	assert_lt(shield.position.x, rest - 0.1, "drawn back")
	_run(a, 50, STATE.ACTIVE, 2)
	_run(a, 52, STATE.RECOVER, 3)  # v0.8.0 P1: the bash snaps out over STRIKE_SNAP_S (about 4 frames) from the hit
	assert_gt(shield.position.x, rest, "bashed forward")


func test_mender_uses_glide_distance_stop_and_patient_pulse() -> void:
	var a := _avatar(WorldReader.KIND_MENDER)
	_run(a, 0, STATE.MOVE, 1)
	var rig := a._rig
	assert_eq(rig.clip, &"idle")
	for t in range(1, 16):
		a.position.x += 2.8 * DT
		_run(a, t, STATE.MOVE, 1)
	assert_eq(rig.clip, &"walk")
	assert_almost_eq(rig.at, 15.0, 0.001)
	_run(a, 16, STATE.MOVE, 6)
	assert_eq(rig.clip, &"stop")
	_run(a, 22, STATE.MOVE, 48)
	assert_eq(rig.clip, &"idle")
	_run(a, 70, STATE.MOVE, 10, true)
	assert_eq(rig.clip, &"heal")
	a.position.x += 2.8 * DT
	_run(a, 80, STATE.MOVE, 1, true)
	assert_eq(rig.clip, &"heal_walk")
	assert_almost_eq(rig.at, 10.0, 0.001)
	_run(a, 81, STATE.MOVE, 20, true)
	assert_eq(rig.clip, &"heal")
	assert_almost_eq(rig.at, 0.0, 0.001)


func test_mender_robe_is_weighted_and_turns_independently_of_the_crystal() -> void:
	var a := _avatar(WorldReader.KIND_MENDER)
	var rig := a._rig
	var hem := rig.skeleton.find_bone(&"RobeC3")
	var fold := rig.skeleton.find_bone(&"RobeC2")
	assert_eq(rig.skeleton.get_bone_parent(hem), fold)
	var arrays := rig.mesh.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var weighted := 0
	for k in weights.size():
		if weights[k] <= .01 or weights[k] >= .99:
			continue
		var bind := joints[k]
		var skin := rig.mesh.skin
		if skin.get_bind_name(bind) == &"RobeC3" or skin.get_bind_bone(bind) == hem:
			weighted += 1
	assert_gt(weighted, 0, "the robe hem has blended vertex weights")
	var calm := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	rig.sample(&"idle", 10.0, DT)
	var rest := rig.skeleton.get_bone_pose_rotation(hem)
	var crystal := rig.socket(&"HealTip")
	rig.sample(&"idle", 10.0, DT, 1.0)
	assert_gt(rest.angle_to(rig.skeleton.get_bone_pose_rotation(hem)), .01)
	assert_almost_eq(crystal, rig.socket(&"HealTip"), Vector3.ONE * .001)
	ViewPrefs.reduced_motion = calm


func test_actor_views_build_every_horde_model() -> void:
	var w := CombatLab.world()
	for k in KINDS.size():
		w.add_enemy(KINDS[k], Vector2(3 + k, 2))
	var views := ActorViews.new()
	# This assertion reads the individual pivot. Other suites may leave
	# the campaign's batched rendering enabled. Test that path below.
	views.batching = false
	add_child_autofree(views)
	views.sync(WorldReader.new(w))
	for k in KINDS.size():
		var node := views.actor_node(w.actors.ids[k + 1])
		var avatar: HordeAvatar = node.get_meta(&"enemy_avatar")
		assert_eq(avatar.kind, KINDS[k])
		var bar: Node3D = node.get_meta(&"bar")
		assert_gt(
			bar.get_parent().position.y, avatar.height, "kind %d: its bar above it" % KINDS[k]
		)


func test_a_wounded_horde_has_a_bar_above_every_model_in_the_crowd() -> void:
	var old := ViewPrefs.enemy_vat
	var interpolation := get_tree().physics_interpolation
	ViewPrefs.enemy_vat = true
	get_tree().physics_interpolation = false
	var w := CombatLab.world()
	var ids: Array[int] = []
	for k in KINDS.size():
		ids.append(w.add_enemy(KINDS[k], Vector2(-6.0 + k * 2.35, 4.0)))
	var views: ActorViews = add_child_autofree(ActorViews.new())
	views.batching = true
	views.set_process(false)
	var reader := WorldReader.new(w)
	views.sync(reader)
	for t in w.tuning.spawn_in_ticks + 1:
		w.step(InputFrame.new())
	for id in ids:
		var i := w.actors.index_of(id)
		w.actors.hp[i] = maxi(1, w.actors.max_hp[i] / 3)
	views.sync(reader)
	views.bar_chunks.advance(DT)
	assert_eq(views.batched_count(), KINDS.size() - 1)
	if views.batch != null:
		views.batch.write_furniture()
		for id in ids:
			var body := views.actor_node(id)
			var avatar: HordeAvatar = body.get_meta(&"enemy_avatar")
			if avatar.kind == WorldReader.KIND_MENDER:
				assert_false(avatar.vat)
				assert_false(VatCrowd.supports(avatar.kind))
				assert_true(avatar._rig.skeleton.is_inside_tree())
				var bar := body.get_meta(&"bar") as Node3D
				assert_true(bar.visible)
				assert_gt(bar.get_parent().position.y, avatar.height)
				continue
			var bars := views.batch.parts_of(id, EnemyBatch.Part.BAR)
			assert_eq(bars.size(), 1, "one rendered bar for kind %d" % avatar.kind)
			if bars.size() == 1:
				assert_gt(bars[0].origin.y, avatar.height, "the bar clears the model")
				assert_almost_eq(bars[0].origin.y, float(body.get_meta(&"bar_y")), 0.0001)
	get_tree().physics_interpolation = interpolation
	ViewPrefs.enemy_vat = old


func test_the_telegraph_view_draws_the_new_styles() -> void:
	var w := CombatLab.world()
	w.actors.hp[0] = 100000
	w.add_enemy(WorldReader.KIND_SNIPER, Vector2(12, 0))
	w.add_enemy(WorldReader.KIND_SHIELD_BEARER, Vector2(-1.6, 0))
	var layer := w.add_enemy(WorldReader.KIND_MINE_LAYER, Vector2(0, 6))
	var view := TelegraphViews.new()
	add_child_autofree(view)
	var reader := WorldReader.new(w)
	var styles := {}
	for k in 900:
		if w.mines.size() > 0:
			w.actors.set_pos(0, w.mines.pos(0))  # step on the mine
		w.step(InputFrame.new())
		w.actors.hp[0] = 100000
		view.sync(reader)
		for i in reader.actor_count():
			var tg := reader.telegraph(i)
			if tg.has("style"):
				styles[tg["style"]] = true
	assert_true(styles.has(&"snipe"), "the sniper's line: %s" % [styles])
	assert_true(styles.has(&"bash"), "the shield bash")
	assert_true(styles.has(&"mine"), "an armed mine")
	assert_gte(w.actors.index_of(layer), 0)


func test_horde_visuals_draw_mines_beams_and_tracers() -> void:
	var w := CombatLab.world()
	w.actors.hp[0] = 100000
	w.add_enemy(WorldReader.KIND_MINE_LAYER, Vector2(6, 0))
	var mender := w.add_enemy(WorldReader.KIND_MENDER, Vector2(0, 7))
	var ally := w.add_enemy(WorldReader.KIND_SHIELD_BEARER, Vector2(0, 9))
	w.add_enemy(WorldReader.KIND_SNIPER, Vector2(-12, 0))
	var fx := HordeVisuals.new()
	add_child_autofree(fx)
	var reader := WorldReader.new(w)
	var seen := {"mine": false, "beam": false, "tracer": false}
	for k in 600:
		w.step(InputFrame.new())
		w.actors.hp[0] = 100000
		var j := w.actors.index_of(ally)
		if j >= 0:
			w.actors.hp[j] = 10  # keep it hurt, so the Mender keeps healing it
		fx.sync(reader)
		seen["mine"] = seen["mine"] or fx.mine_count() > 0
		seen["beam"] = seen["beam"] or fx.beam_count() > 0
		seen["tracer"] = seen["tracer"] or fx.tracer_count() > 0
	assert_eq(seen, {"mine": true, "beam": true, "tracer": true})
	assert_gte(w.actors.index_of(mender), 0)


## v0.8.0 MI: the owner's models (EnemyModels) replace the Splitter's, Shield Bearer's and Mender's code bodies.
func test_a_dropped_mine_keeps_the_hopper_shell_and_fixed_radius() -> void:
	var kit := HordeVisuals.MineParts.new()
	var a := kit.make(1.72, 82)
	var b := kit.make(2.45, 93)
	add_child_autofree(a)
	add_child_autofree(b)
	assert_same(
		a.get_node("Drop/Shell").mesh, EnemyModels.get_model(&"mine_layer").parts[&"mine"].mesh
	)
	assert_same(a.get_node("Drop/Shell").mesh, b.get_node("Drop/Shell").mesh)
	assert_same(a.get_node("Foot").mesh, b.get_node("Foot").mesh)
	assert_same(
		a.get_node("Drop/Lens").material_override, b.get_node("Drop/Lens").material_override
	)
	var stamp := a.get_node("Foot") as MeshInstance3D
	var drop := a.get_node("Drop") as Node3D
	var old := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	HordeVisuals.MineParts.pose(a, 88, 7, -1)
	assert_gt(drop.position.y, 0.06, "slight landing bounce")
	assert_eq(stamp.position, Vector3(0, 0.032, 0), "the trigger stays on the floor")
	assert_eq(stamp.scale, Vector3(1.72, 1.0, 1.72))
	HordeVisuals.MineParts.pose(a, 105, 7, 740)
	assert_eq(drop.position.y, 0.0)
	assert_eq(stamp.scale, Vector3(1.72, 1.0, 1.72))
	ViewPrefs.reduced_motion = true
	HordeVisuals.MineParts.pose(b, 99, 10, -1)
	assert_eq(b.get_node("Drop").position.y, 0.0)
	assert_eq(b.get_node("Foot").scale, Vector3(2.45, 1.0, 2.45))
	ViewPrefs.reduced_motion = old


func test_the_owners_models_replace_three_code_bodies() -> void:
	for kind: int in KINDS:
		var a := _avatar(kind)
		var want := HordeAvatar.model_id(kind) != &""
		assert_eq(a.has_model(), want, "kind %d: the owner's model when one is delivered" % kind)
		if kind == WorldReader.KIND_MENDER:
			var skin := a._rig.mesh
			assert_not_null(skin.skin)
			assert_gt(skin.skin.get_bind_count(), 20)
			assert_not_null(a.body_looks()[0].get_shader_parameter("texture_albedo"))
		elif want:
			var role_found := false
			for m: ShaderMaterial in a.body_looks():
				assert_not_null(m.get_shader_parameter("texture_albedo"), "kind %d: his map" % kind)
				var c: Color = m.get_shader_parameter("albedo")
				role_found = role_found or c.is_equal_approx(EnemyPalettes.color(kind, &"body"))
			assert_true(role_found, "kind %d: the plates in the role colour" % kind)


## v0.8.0 MI: a missing model file keeps the code-made body (L15).
func test_a_missing_model_keeps_the_code_body() -> void:
	EnemyModels.dir = "res://tests/fixtures/no_such_dir/"
	EnemyModels.clear_cache()
	var a := _avatar(WorldReader.KIND_SPLITTER)
	assert_false(a.has_model())
	assert_true(a.parts.has("claws"), "the code-made claws")
	EnemyModels.dir = EnemyModels.DIR
	EnemyModels.clear_cache()


func test_the_stowaways_raise_their_knives_then_part_on_death() -> void:
	var a := _avatar(WorldReader.KIND_SPLITTER)
	if not a.has_model():
		pass_test("no model installed")
		return
	var arm: Node3D = a.parts["blade"]
	var upper: Node3D = a.parts["high_blade"]
	var rider: Node3D = a.parts["rider"]
	assert_eq(upper.get_parent(), rider)
	assert_eq(rider.get_parent(), a.parts["carrier"])
	_run(a, 0, STATE.MOVE, 20)
	var rest := arm.rotation.z
	_run(a, 20, STATE.WINDUP, 30)
	assert_gt(arm.rotation.z, rest + 0.5, "raised")
	assert_gt(upper.rotation.z, 0.6, "rider threatens from above")
	var held := arm.rotation.z
	for k in range(30, 46):  # the same windup going on to its end
		a.apply_state({"tick": 20 + k, "state": STATE.WINDUP, "windup": float(k + 1) / 48.0})
		a.advance(DT)
	assert_almost_eq(arm.rotation.z, held, 0.01, "and held")
	_run(a, 68, STATE.ACTIVE, 3)
	_run(a, 71, STATE.RECOVER, 3)
	assert_lt(arm.rotation.z, rest, "chopped down")
	var gap := rider.position.z
	assert_true(a.die())
	_run(a, 80, STATE.MOVE, 20)
	assert_gt(rider.position.z, gap + 0.3, "the rider separates from the carrier")


func test_the_stowaways_walk_on_planted_boot_soles_and_children_are_single_imps() -> void:
	for kind in [WorldReader.KIND_SPLITTER, WorldReader.KIND_SPLITLING]:
		var a := _avatar(kind)
		assert_eq(a.parts.has("rider"), kind == WorldReader.KIND_SPLITTER)
		assert_eq(a.parts.has("high_blade"), kind == WorldReader.KIND_SPLITTER)
		for i in 48:
			var phase := i / 48.0
			a._pose_parts(Vector4(0.0, 0.0, 1.0, phase))
			var low := INF
			var high := 0.0
			for key: String in ["boot_l", "boot_r"]:
				var boot := a.parts[key] as Node3D
				var shoe := boot.get_child(0) as MeshInstance3D
				var sole := (boot.transform * shoe.get_aabb()).position.y
				low = minf(low, sole)
				high = maxf(high, sole)
			assert_almost_eq(low, 0.0, .003, "one sole planted on frame %d" % i)
			if i in [12, 36]:
				assert_gt(high, .065, "other foot lifted during swing")


## v0.8.0 MI: the Shield Bearer's legs swing while it walks (its pace read from how fast its node moves).
func test_the_shield_bearer_model_walks_on_its_legs() -> void:
	var a := HordeAvatar.new()
	a.setup(WorldReader.KIND_SHIELD_BEARER)
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.add_child(a)
	a.set_process(false)
	if not a.has_model():
		pass_test("no model installed")
		return
	var leg: Node3D = a.parts["leg_l"]
	var swing := 0.0
	for k in 60:
		holder.position.x += 2.0 / 60.0  # 2 m/s
		a.apply_state({"tick": k, "state": STATE.MOVE, "windup": 0.0})
		a.advance(DT)
		swing = maxf(swing, absf(leg.rotation.z))
	assert_gt(swing, 0.2, "the legs swing while it walks")


func test_the_beam_follows_the_moving_mender_socket_after_sync() -> void:
	var w := CombatLab.world()
	var id := w.add_enemy(WorldReader.KIND_MENDER, Vector2(3, 5))
	var target := Vector2(4, 6)
	var ally := w.add_enemy(WorldReader.KIND_SHIELD_BEARER, target)
	var i := w.actors.index_of(id)
	w.actors.pick[i] = ally
	w.actors.state[i] = STATE.MOVE
	var views: ActorViews = add_child_autofree(ActorViews.new())
	var fx: HordeVisuals = add_child_autofree(HordeVisuals.new())
	fx.actors = views
	var reader := WorldReader.new(w)
	views.sync(reader)
	var root := views.actor_node(id)
	var a := root.get_meta(&"enemy_avatar") as HordeAvatar
	var facing := root.get_meta(&"facing") as Node3D
	facing.rotation.y = PI / 2.0
	fx.sync(reader)
	var beam := fx._beams[id] as Node3D
	var end := SimPlane.to_3d(target, 0.6)
	var first := beam.position
	_run(a, 1, STATE.MOVE, 15, true)
	fx._process(DT)
	assert_ne(first, beam.position)
	var joint := a._rig.skeleton.find_bone(&"HealTip")
	var tip := a._rig.skeleton.to_global(a._rig.skeleton.get_bone_global_pose(joint).origin)
	assert_almost_eq(beam.position * 2.0 - end, tip, Vector3.ONE * .001)


## v0.8.0 MI: the Lens Drone is the owner's model: its ring of feet spins and its eye flares through a windup.
func test_the_lens_drone_model() -> void:
	var a := LensDroneAvatar.new()
	a.setup()
	add_child_autofree(a)
	a.set_process(false)
	if not a.has_model:
		pass_test("no model installed")
		return
	a.apply_state({"tick": 0, "state": STATE.MOVE})
	a.advance(DT)
	var turn := a.ring.rotation.y
	for k in 20:
		a.apply_state({"tick": k, "state": STATE.WINDUP})
		a.advance(DT)
	assert_ne(a.ring.rotation.y, turn, "the ring spins")
	assert_gt(a.body_materials.size(), 1)
