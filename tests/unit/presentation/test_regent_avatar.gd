extends GutTest

const Foes := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const Rig := preload("res://src/presentation/world_view/biome_foes/fold_motion.gd")
const REGENT := WorldReader.KIND_FAULT_REGENT
var _saved := false


func before_each() -> void:
	_saved = ViewPrefs.enemy_vat


func after_each() -> void:
	ViewPrefs.enemy_vat = _saved


func test_porcelain_masks_turn_above_the_heart_on_all_three_rigs() -> void:
	for kind: int in [Rig.STALKER, Rig.KNIGHT, REGENT]:
		var body := VatBake.reference_of(kind, Color.TRANSPARENT, 0.0) as Foes
		var chest: Node3D = body.joints[&"body"]
		var mask: Node3D = body.joints[&"mask"]
		for progress: float in [0.0, 0.35, 0.81, 0.96, 1.0]:
			body._wind = progress
			body._state = WorldReader.STATE_WINDUP
			body._fold.landing = Vector2(3.21, 0.48)
			body._pose()
			var from_chest := chest.transform.affine_inverse() * mask.position
			assert_gt(from_chest.y, 0.1)
			assert_gt(from_chest.x, 0.15)
			assert_lt(from_chest.y, 0.49)
		body.free()


func test_crowned_rig_and_pose_cache_differ_from_its_smaller_relative() -> void:
	var knight := VatBake.pose_for(Rig.KNIGHT)
	var pose := VatBake.pose_for(REGENT)
	var mesh := VatBake.mesh_for(REGENT, Color.TRANSPARENT, 0.0, Color.BLACK)
	assert_eq(pose.key, "fault_regent")
	assert_ne(pose.key, knight.key)
	assert_not_same(pose.texture, knight.texture)
	assert_eq(mesh.get_surface_count(), 1)
	var live := VatBake.reference_of(REGENT, Color.TRANSPARENT, 0.0) as Foes
	var vat := VatBake.vat_avatar_of(REGENT) as Foes
	assert_eq(vat.get_child_count(), 0)
	var result := VatVerify.pose_error(live, vat, pose, mesh, 48, 2801)
	assert_eq(result.vertices, mesh.surface_get_array_len(0))
	assert_lt(result.max_m, 0.002, "%s" % result)
	print("Regent VAT vertices ", result.vertices, " worst displacement ", result.max_m)
	live.free()
	vat.free()


func test_real_elite_bar_and_core_mount_work_with_vat_on_and_off() -> void:
	for enabled: bool in [true, false]:
		ViewPrefs.enemy_vat = enabled
		var w := CombatLab.world()
		var id := Elites.spawn(w, REGENT, Vector2(4, 0), Elites.Source.DEV)
		var i := w.actors.index_of(id)
		w.actors.state[i] = WorldReader.STATE_MOVE
		w.actors.cd[i] = 0
		var reader := WorldReader.new(w)
		var views: ActorViews = add_child_autofree(ActorViews.new())
		views.sync(reader)
		var node := views.actor_node(id)
		var bar := node.get_meta(&"elite_bar") as EliteBar
		var avatar := node.get_meta(&"enemy_avatar") as Foes
		assert_true(node.has_meta(&"elite_feet"))
		assert_true(bar.visible)
		assert_eq(bar.name_text(), tr(reader.elite_name_key(i)))
		assert_eq(avatar.vat, enabled)
		if enabled:
			views.vat_crowd._process(0.0)
			assert_eq(views.vat_crowd.count(), 1)
			assert_false(views.vat_crowd.instance_of(avatar).is_empty())
		CombatLab.idle(w, 70)
		views.sync(reader)
		avatar.advance(1.0 / 60)
		assert_eq(reader.actor_state(i), WorldReader.STATE_WINDUP)
		assert_eq(avatar._drives[Rig.FIST], 1.0)
		assert_gt(avatar._drives[Rig.RAISE], 1.0)
		var high := avatar.vat_lift()
		CombatLab.idle(w, 35)
		views.sync(reader)
		for n in 19:
			avatar.advance(1.0 / 60)
		assert_true(reader.elite_vulnerable(i))
		assert_lt(avatar.vat_lift(), high - 0.2)
		var at := w.actors.pos(i)
		Damage.hit(w, i, 100000, 0, 0, w.take_root(), 0, at, at)
		CombatLab.idle(w, 2)
		views.sync(reader)
		assert_false(views._actors.has(id))
