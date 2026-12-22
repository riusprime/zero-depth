extends GutTest
## End-to-end presentation checks from the same actor rows the live game uses.
## Variants retain the original rigs and their own fittings. A double strike
## must sound on its first impact even when the sim stays in WINDUP.
const Foes := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const RegionalShot := preload("res://src/presentation/world_view/biome_foes/regional_shot.gd")
const Cues := preload("res://src/presentation/audio/combat_cues.gd")
const POSES := {
	WorldReader.KIND_ROOTBINDER: &"left",
	WorldReader.KIND_THORNBACK: &"spine4",
	WorldReader.KIND_BELL_KEEPER: &"right",
	WorldReader.KIND_CHAIN_WRAITH: &"right",
	WorldReader.KIND_CARPET_RIDER: &"carpet",
	WorldReader.KIND_GLASSBLOWER: &"glass",
}
const VARIANTS := {
	WorldReader.KIND_BRIAR_CHARGER: "BriarHorns",
	WorldReader.KIND_ECHO_WARDEN: "EchoClapper",
	WorldReader.KIND_SLING_NEEDLE: "StripedSling",
}
const MARKS := {
	WorldReader.KIND_ROOTBINDER: &"lanes",
	WorldReader.KIND_CHAIN_WRAITH: &"lane",
	WorldReader.KIND_BELL_KEEPER: &"arc",
	WorldReader.KIND_ECHO_WARDEN: &"disc",
	WorldReader.KIND_CARPET_RIDER: &"lane",
}

var _calm := false
var _vat := false


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	_vat = ViewPrefs.enemy_vat
	ViewPrefs.enemy_vat = true


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.enemy_vat = _vat


func _foe(w: World, kind: int) -> int:
	var id := w.add_enemy(kind, Vector2(3.0, 3.0))
	var i := w.actors.index_of(id)
	w.actors.state[i] = WorldReader.STATE_MOVE
	w.actors.lock_x[i] = 3.0
	w.actors.lock_y[i] = 3.0
	w.actors.lock_len[i] = 3.0
	w.actors.windup[i] = 50
	return i


func test_cut_assets_keep_their_albedo_tell_and_mobile_parts() -> void:
	var ornaments := {
		&"acorn_beetle": [&"leg_l1", &"leaf"],
		&"brass_tick": [&"leg_l1", &"key_r", &"key_l"],
		&"clay_scarab": [&"leg_l1", &"wing_l", &"wing_r"],
	}
	for kind: int in POSES:
		ornaments[Foes.MODELS[kind][1]] = [POSES[kind]]
	for id: StringName in ornaments:
		var model := EnemyModels.get_model(id)
		assert_false(model.is_empty(), "%s was imported" % id)
		if model.is_empty():
			continue
		assert_not_null(model.texture)
		assert_has(model.parts, &"body")
		for joint: StringName in ornaments[id]:
			assert_has(model.parts, joint)
		var lit := false
		for part: Dictionary in model.parts.values():
			lit = lit or part.surfaces.has(&"glow")
		assert_true(lit, "%s has a tell surface" % id)


func test_every_foe_wears_its_own_rig_and_raises_its_weapon_even_in_reduced_motion() -> void:
	ViewPrefs.enemy_vat = false
	ViewPrefs.reduced_motion = true
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var views: ActorViews = add_child_autofree(ActorViews.new())
	views.batching = true
	for k: int in POSES:
		_foe(w, k)
	views.sync(reader)
	for i in range(1, POSES.size() + 1):
		var id := reader.actor_id(i)
		var k := reader.actor_kind(i)
		var root := views.actor_node(id)
		var avatar := root.get_meta(&"enemy_avatar") as Foes
		assert_not_null(avatar, "kind %d uses a distinct model" % k)
		if avatar == null:
			continue
		assert_eq(avatar.kind, k)
		assert_true(avatar.has_model)
		assert_eq(avatar.get_parent(), root.get_meta(&"facing"))
		assert_eq(avatar.body_materials[0].albedo_color, Color.WHITE, "baked colours stay intact")
		var joint: Node3D = avatar.joints[POSES[k]]
		var rest := joint.transform
		var energy := avatar.accent.emission_energy_multiplier
		w.actors.state[i] = WorldReader.STATE_WINDUP
		w.actors.state_t[i] = 44
		views.sync(reader)
		avatar.advance(0.02)
		var tell := joint.transform
		assert_ne(tell, rest, "kind %d raises its weapon" % k)
		assert_gt(avatar.accent.emission_energy_multiplier, energy * 2.0)
		avatar.advance(0.02)
		assert_almost_eq(avatar.accent.emission_energy_multiplier, energy * 5.0, 0.001)
		w.actors.state[i] = WorldReader.STATE_ACTIVE
		views.sync(reader)
		avatar.advance(0.05)
		avatar.advance(0.05)
		assert_ne(joint.transform, tell, "kind %d releases its attack" % k)
		views.flash(id)
		assert_true(views.is_flashing(id))
		assert_almost_eq(avatar.body_materials[0].emission_energy_multiplier, 1.6, 0.001)


func test_ground_warnings_use_the_sim_shapes_and_clear_between_attacks() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var marks: TelegraphViews = add_child_autofree(TelegraphViews.new())
	for k: int in POSES.keys() + VARIANTS.keys():
		var i := _foe(w, k)
		w.actors.state[i] = WorldReader.STATE_WINDUP
		w.actors.state_t[i] = 35
		marks.sync(reader)
		assert_eq(marks.count(), 1 if MARKS.has(k) else 0, "kind %d" % k)
		if MARKS.has(k):
			assert_eq(reader.telegraph_cue(i)["shape"], MARKS[k])
		if k == WorldReader.KIND_ECHO_WARDEN:
			w.actors.pick[i] = 1
			marks.sync(reader)
			assert_eq(marks.count(), 1, "the ring replaces the disc")
			assert_eq(reader.telegraph_cue(i)["shape"], &"ring")
		w.actors.state[i] = WorldReader.STATE_RECOVER
		marks.sync(reader)
		assert_eq(marks.count(), 0)


func test_normal_combat_voices_each_attack_once_including_both_belfry_beats() -> void:
	for k: int in POSES.keys() + VARIANTS.keys():
		var w := CombatLab.world()
		var reader := WorldReader.new(w)
		var i := w.actors.index_of(w.add_enemy(k, w.player_pos() + Vector2(3.0, 0.0)))
		var audio := AudioEvents.new()
		audio.prime(reader)
		audio.collect(reader)
		var events := []
		for tick in 240:
			w.step(InputFrame.new())
			for req: Array in audio.collect(reader):
				events.append([req[0], req[2]])
			if reader.actor_state(i) == WorldReader.STATE_RECOVER:
				break
		assert_true(Cues.DEATHS.has(k))
		assert_eq(events.count([Cues.WINDUP[k], 1.0]), 1, "kind %d warns" % k)
		if Cues.FIRST_BEAT.has(k):
			assert_eq(events.count(Cues.FIRST_BEAT[k]), 1, "kind %d first beat" % k)
		assert_eq(events.count(Cues.STRIKES[k]), 1, "kind %d strikes" % k)
		assert_does_not_have(events, [&"enemy_fire", 1.0], "no duplicate generic release")


func test_regional_cues_share_one_batch_and_expire_after_contact() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var marks: TelegraphViews = add_child_autofree(TelegraphViews.new())
	marks.prepare()
	var layer := marks._regional
	var buffer := layer.ink.batch
	var batch_view := layer.ink.batch_view
	assert_has(marks.idle_pieces(), batch_view, "prewarmed outside the tree")
	for k: int in POSES.keys() + VARIANTS.keys():
		var i := _foe(w, k)
		w.actors.state[i] = WorldReader.STATE_WINDUP
		w.actors.state_t[i] = 45
		marks.sync(reader)
		assert_gt(buffer.visible_instance_count, 0, "kind %d gathers before striking" % k)
		assert_same(batch_view.get_parent(), marks)
		assert_lt(buffer.visible_instance_count, buffer.instance_count)
		var two := k in [WorldReader.KIND_ECHO_WARDEN, WorldReader.KIND_BELL_KEEPER]
		if two:
			w.actors.pick[i] = 1
			w.actors.state_t[i] = 1
			marks.sync(reader)
			assert_eq(layer._impacts.size(), 1, "impact even between consecutive windups")
		w.actors.state[i] = WorldReader.STATE_ACTIVE
		marks.sync(reader)
		assert_eq(layer._impacts.size(), 2 if two else 1)
		assert_gt(buffer.visible_instance_count, 0)
		w.actors.state[i] = WorldReader.STATE_RECOVER
		w.tick += 16
		marks.sync(reader)
		assert_eq(buffer.visible_instance_count, 0, "no lingering cue or impact")
		assert_null(batch_view.get_parent())
		assert_false(layer.live())
		assert_same(layer.ink.batch, buffer, "same draw even between different spells")


func test_a_crowd_keeps_every_warning_and_restores_detail_after_the_burst() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var marks: TelegraphViews = add_child_autofree(TelegraphViews.new())
	marks.prepare()
	var layer := marks._regional
	for j in 48:
		var i := _foe(w, WorldReader.KIND_ECHO_WARDEN)
		w.actors.state[i] = WorldReader.STATE_WINDUP
		w.actors.state_t[i] = 45
	marks.sync(reader)
	assert_true(layer._crowded)
	assert_eq(marks.threats, 48)
	assert_eq(layer._pending.size(), 48)
	assert_eq(layer.ink.count, 48 * 20, "every ring gets a complete moving stroke")
	assert_lt(layer.ink.count, layer.ink.batch.instance_count)
	for i in range(2, 49):
		w.actors.state[i] = WorldReader.STATE_MOVE
	w.tick += 1
	marks.sync(reader)
	assert_true(layer._crowded, "avoid changing detail between beats")
	w.tick += 16
	marks.sync(reader)
	assert_false(layer._crowded)
	assert_eq(marks.threats, 1)
	assert_gt(layer.ink.count, 20)


func test_a_broken_glass_windup_never_suggests_a_volley() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var marks: TelegraphViews = add_child_autofree(TelegraphViews.new())
	var i := _foe(w, WorldReader.KIND_GLASSBLOWER)
	w.actors.state[i] = WorldReader.STATE_WINDUP
	w.actors.state_t[i] = 49
	marks.sync(reader)
	assert_gt(marks._regional.ink.count, 0)
	w.actors.state[i] = WorldReader.STATE_RECOVER
	marks.sync(reader)
	assert_eq(marks._regional.ink.count, 0)
	assert_false(marks._regional.live())


func test_hostile_darts_keep_separate_reusable_shapes() -> void:
	var shots := RegionalShot.new()
	var meshes := []
	for k: int in [
		WorldReader.KIND_THORNBACK, WorldReader.KIND_SLING_NEEDLE, WorldReader.KIND_GLASSBLOWER
	]:
		var dart := shots.make(k) as MeshInstance3D
		add_child_autofree(dart)
		assert_does_not_have(meshes, dart.mesh, "a different silhouette per spell")
		meshes.append(dart.mesh)
		assert_eq(dart.mesh.get_surface_count(), 1)
		assert_true(shots.recycle(dart))
		assert_false(dart.visible)
		assert_same(shots.make(k), dart)
		assert_true(dart.visible)
	assert_null(shots.make(WorldReader.KIND_NEEDLE))


func test_vat_shapes_match_live_pivots_within_two_millimetres() -> void:
	for kind: int in POSES:
		var mesh := VatBake.mesh_for(kind, Color.TRANSPARENT, 0.0, Color.BLACK)
		var pose := VatBake.pose_for(kind)
		var live := VatBake.reference_of(kind, Color.TRANSPARENT, 0.0)
		var vat := VatBake.vat_avatar_of(kind)
		var result := VatVerify.pose_error(live, vat, pose, mesh, 24, 712)
		assert_eq(result["vertices"], mesh.surface_get_array_len(0))
		assert_lt(result["max_m"], 0.002, "kind %d: %s" % [kind, result])
		live.free()
		vat.free()


func test_game_uses_one_vat_instance_per_actor_and_no_live_joint_nodes() -> void:
	var w := CombatLab.world()
	var views: ActorViews = add_child_autofree(ActorViews.new())
	for k: int in POSES:
		_foe(w, k)
	var reader := WorldReader.new(w)
	views.sync(reader)
	assert_eq(views.vat_crowd.count(), POSES.size())
	views.vat_crowd._process(0.0)
	for i in range(1, POSES.size() + 1):
		var id := reader.actor_id(i)
		var avatar := views.actor_node(id).get_meta(&"enemy_avatar") as Foes
		assert_true(avatar.vat)
		assert_eq(avatar.get_child_count(), 0)
		var shown := views.vat_crowd.instance_of(avatar)
		assert_eq(shown["drives"].slice(0, avatar.vat_drives().size()), avatar.vat_drives())
		views.flash(id)
		assert_gt(avatar.hit_look().w, 0.0)


func test_variants_keep_their_base_palette_and_attach_gear_before_the_vat_bake() -> void:
	for kind: int in VARIANTS:
		var base := WorldReader.body_kind(kind)
		var cast := VariantLooks.cast(kind, Color.TRANSPARENT)
		for slot in [&"body", &"eye"]:
			assert_eq(EnemyPalettes.color(kind, slot), EnemyPalettes.color(base, slot))
		var skin := VatBake.reference_of(kind, cast, 0.0)
		var plain := VatBake.reference_of(base, Color.TRANSPARENT, 0.0)
		assert_eq(skin.get_script(), plain.get_script())
		assert_not_null(skin.find_child(VARIANTS[kind], true, false))
		assert_null(plain.find_child(VARIANTS[kind], true, false))
		var mesh := VatBake.mesh_for(kind, cast, 0.0, Color.BLACK)
		var original := VatBake.mesh_for(base, Color.TRANSPARENT, 0.0, Color.BLACK)
		assert_gt(mesh.surface_get_array_len(0), original.surface_get_array_len(0))
		var vat := VatBake.vat_avatar_of(base)
		var result := VatVerify.pose_error(skin, vat, VatBake.pose_for(base), mesh, 12, 861)
		# As in test_enemy_vat.gd, the Charger uses its own coarser stance grid.
		var tolerance := 0.008 if base == WorldReader.KIND_CHARGER else 0.002
		assert_lt(result["max_m"], tolerance, "variant %d matches the original rig" % kind)
		vat.free()
		skin.free()
		plain.free()
