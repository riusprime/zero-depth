extends GutTest

const Foes := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const Rig := preload("res://src/presentation/world_view/biome_foes/fold_motion.gd")
const Relief := preload("res://src/presentation/world_view/biome_foes/void_relief.gd")
const NEW := [Rig.STALKER, Rig.SENTRY, Rig.KNIGHT, Rig.RAY, Rig.BLOOM, Rig.WEAVER]
var _saved := false
var _calm := false


func before_each() -> void:
	_saved = ViewPrefs.enemy_vat
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.enemy_vat = true
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.enemy_vat = _saved
	ViewPrefs.reduced_motion = _calm


func test_articulated_joints_match_the_texture_even_in_flight() -> void:
	for kind: int in NEW:
		assert_true(SoloVat.is_solo(kind))
		assert_true(VatCrowd.supports(kind))
		var mesh := VatBake.mesh_for(kind, Color.TRANSPARENT, 0.0, Color.BLACK)
		var pose := VatBake.pose_for(kind)
		var live := VatBake.reference_of(kind, Color.TRANSPARENT, 0.0) as Foes
		var vat := VatBake.vat_avatar_of(kind) as Foes
		assert_eq(mesh.get_surface_count(), 1)
		assert_eq(vat.get_child_count(), 0)
		assert_not_null(pose.texture)
		assert_eq(pose.key, String(Foes.MODELS[kind][1]))
		live._fold.landing = Vector2(3.21, 0.48)
		vat._fold.landing = live._fold.landing
		var result := VatVerify.pose_error(live, vat, pose, mesh, 48, 2801)
		assert_eq(result.vertices, mesh.surface_get_array_len(0))
		assert_lt(result.max_m, 0.002, "%d %s" % [kind, result])
		print(
			"Void VAT ",
			pose.key,
			" vertices ",
			result.vertices,
			" worst displacement ",
			result.max_m
		)
		live.free()
		vat.free()


func test_every_new_actor_is_batched_flashes_and_holds_its_pose() -> void:
	var w := CombatLab.world()
	var views: ActorViews = add_child_autofree(ActorViews.new())
	for kind: int in NEW + [WorldReader.KIND_VOID_MOTE]:
		var id := w.add_enemy(kind, Vector2(1 + w.actors.size(), 0))
		var i := w.actors.index_of(id)
		w.actors.state[i] = WorldReader.STATE_MOVE
	var reader := WorldReader.new(w)
	views.sync(reader)
	views.vat_crowd._process(0.0)
	assert_eq(views.vat_crowd.count(), NEW.size())
	assert_eq(views.critters.count(), 1)
	var mote := reader.actor_id(NEW.size() + 1)
	assert_true(views.critters.has(mote))
	views.flash(mote)
	views.critters.advance(1.0 / 60)
	var instance := views.critters.instance_of(mote)
	assert_false(instance.is_empty())
	assert_lt(instance.color.a, 0.0, "The mote's VAT instance flashes without an avatar node.")
	for i in range(1, NEW.size() + 1):
		var id := reader.actor_id(i)
		var a: AvatarBase = views.actor_node(id).get_meta(&"enemy_avatar")
		assert_true(a.get(&"vat"))
		assert_true(a is Foes, "keep authored visuals when an AI pattern is shared")
		assert_eq(a.get(&"kind"), reader.actor_kind(i))
		assert_eq(WorldReader.body_kind(reader.actor_kind(i)), reader.actor_kind(i))
		var shown := views.vat_crowd.instance_of(a)
		assert_false(shown.is_empty())
		views.flash(id)
		assert_gt(a.hit_look().w, 0.0)
		if a is Foes:
			var before: PackedFloat32Array = a.vat_drives()
			a._hold = 0.15
			a._process(0.05)
			assert_eq(a.vat_drives(), before)


func test_crystal_separates_fists_vanish_and_stalker_leaves_ground() -> void:
	for motion in [false, true]:
		ViewPrefs.reduced_motion = motion
		for kind: int in NEW:
			var a := VatBake.vat_avatar_of(kind) as Foes
			a._state = WorldReader.STATE_WINDUP
			a._wind = 0.82
			a._fold.landing = Vector2(3.2, 0)
			a.advance(1.0 / 60)
			match kind:
				Rig.RAY:
					assert_gt(a._drives[Rig.LEG], 0.52, "wings fold for the dive")
					assert_gt(a._drives[Rig.RAISE], 0.72)
				Rig.BLOOM:
					assert_gt(a._drives[Rig.LEG], 0.3, "the outer five open")
					assert_gt(a._drives[Rig.RAISE], 0.55, "the crown opens")
				Rig.WEAVER:
					assert_gt(a._drives[Rig.OPEN], 0.39, "bows extend to match the cast")
				Rig.KNIGHT:
					assert_lt(a._drives[Rig.FIST], 0.002)
					a._state = WorldReader.STATE_ACTIVE
					a._wind = 0.0
					a.advance(1.0 / 60)
					assert_lt(a._drives[Rig.FIST], 0.002)
					a._state = WorldReader.STATE_RECOVER
					for i in 30:
						a.advance(1.0 / 60)
					assert_almost_eq(a._drives[Rig.FIST], 1.0, 0.001)
				Rig.SENTRY:
					assert_gt(a._drives[Rig.OPEN], 0.3)
					assert_gt(a.vat_lift(), 0.5)
				Rig.STALKER:
					assert_gt(a._drives[Rig.X], 1.0)
					assert_lt(a._drives[Rig.X], 2.4)
					assert_gt(a.vat_lift(), 0.1)
			a.free()


func test_falling_stones_are_the_same_geometry_as_the_knights_hands() -> void:
	var shape := Relief.fist()
	var box := shape.get_aabb()
	assert_almost_eq(box.size, Vector3.ONE * 0.43, Vector3.ONE * 0.001)
	assert_almost_eq(box.get_center(), Vector3.ZERO, Vector3.ONE * 0.001)
	assert_same(shape, Relief.fist())
