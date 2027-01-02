extends GutTest
## v0.11.0 O13a (ENEMIES.md V1-V5): the variants' looks, read through WorldReader (EI-07): each is its base's body
## (shared rig, distinct colours), the Rubble Warden wears its crust until it falls and its rocks follow the sim,
## the trails are drawn while they last, a Dim Needle's shot draws dark beyond 4 m and lit within.

const K := ActorStore.Kind


func _world() -> World:
	var w := CombatLab.world()
	w.actors.invuln[0] = 1 << 24
	return w


func test_variants_share_the_base_rig_but_keep_their_own_baked_colours() -> void:
	var pairs := {
		WorldReader.KIND_RUBBLE_WARDEN: WorldReader.KIND_WARDEN,
		WorldReader.KIND_DIM_NEEDLE: WorldReader.KIND_NEEDLE,
		WorldReader.KIND_EMBER_CHARGER: WorldReader.KIND_CHARGER,
		WorldReader.KIND_FROST_CHARGER: WorldReader.KIND_CHARGER,
		WorldReader.KIND_SPLIT_SNIPER: WorldReader.KIND_SNIPER,
	}
	for v: int in pairs:
		assert_eq(WorldReader.body_kind(v), pairs[v])
		assert_true(VatCrowd.supports(v))
		assert_true(EnemyBatch.takes(v))
		var tint := VariantLooks.cast(v, Color.TRANSPARENT)
		var mesh := VatBake.mesh_for(v, tint, 0.0, Color.BLACK)
		var base := VatBake.mesh_for(pairs[v], Color.TRANSPARENT, 0.0, Color.BLACK)
		var vs := mesh.surface_get_arrays(0)
		var bs := base.surface_get_arrays(0)
		var fittings := 0
		if v == WorldReader.KIND_RUBBLE_WARDEN:
			# Its rigid vault fittings are baked with the body. The removable crust is separate.
			var reference := VatBake.reference_of(v, tint, 0.0)
			for part: MeshInstance3D in reference.find_children(
				"Fitting_*", "MeshInstance3D", true, false
			):
				for surface in part.mesh.get_surface_count():
					fittings += part.mesh.surface_get_array_len(surface)
			reference.free()
			assert_gt(fittings, 0, "Rubble Warden fittings are present")
		assert_eq(
			vs[Mesh.ARRAY_VERTEX].size(), bs[Mesh.ARRAY_VERTEX].size() + fittings, "rig %d" % v
		)
		assert_true(vs[Mesh.ARRAY_CUSTOM0] != bs[Mesh.ARRAY_CUSTOM0], "unique palette %d" % v)
		assert_true(VariantLooks.is_variant(v))
		assert_ne(VariantLooks.cast(v, Color(0, 0, 0, 0)).a, 0.0, "kind %d: its biome's cast" % v)
	assert_eq(
		VariantLooks.cast(WorldReader.KIND_CHARGER, Color.RED), Color.RED, "others: the floor's"
	)


func test_variant_registration_and_node_fallback() -> void:
	var w := _world()
	for v in VatCrowd.VARIANT_KINDS:
		w.add_enemy(v, Vector2(3, w.actors.size()))
	var old := ViewPrefs.enemy_vat
	var views := ActorViews.new()
	views.batching = true
	add_child_autofree(views)
	for enabled in [true, false]:
		ViewPrefs.enemy_vat = enabled
		views.sync(WorldReader.new(w))
		for i in range(1, w.actors.size()):
			var root := views.actor_node(w.actors.ids[i])
			var av: AvatarBase = root.get_meta(&"enemy_avatar")
			assert_eq(av.look_kind, w.actors.kinds[i])
			assert_eq(root.has_meta(&"batched"), enabled)
			assert_eq(BatchAvatars.class_of(av) > 0, enabled)
			if enabled:
				var kind := w.actors.kinds[i]
				var tint := VariantLooks.cast(kind, views.enemy_tint)
				assert_eq(av.enemy_tint, tint, "per-variant colour on a shared rig")
				var expected := VatBake.mesh_for(kind, tint, av.role_glow, views.outline_color)
				var meshes := views.vat_crowd.instances()
				assert_true(
					meshes.any(
						func(m: MultiMeshInstance3D) -> bool: return m.multimesh.mesh == expected
					),
					"the live crowd draws the baked variant %d" % kind
				)
	ViewPrefs.enemy_vat = old


func test_the_crust_shows_until_it_falls_and_its_rocks_stand() -> void:
	var w := _world()
	w.add_enemy(K.RUBBLE_WARDEN, Vector2(5, 0))
	var i := w.actors.size() - 1
	var reader := WorldReader.new(w)
	var actors := ActorViews.new()
	add_child_autofree(actors)
	var fx := VariantViews.new()
	add_child_autofree(fx)
	actors.sync(reader)
	fx.sync(reader)
	var node := actors.actor_node(w.actors.ids[i])
	assert_true(node.has_meta(&"crust"))
	var crust: VariantLooks.Crust = node.get_meta(&"crust")
	fx.actors = actors
	var sockets := crust.sockets()
	assert_eq(sockets.size(), 7)
	assert_eq(crust.multimesh.instance_count, sockets.size())
	assert_true(crust.visible, "in its crust")
	assert_eq(fx.rock_count(), 0)
	w.actors.hp[i] = 20
	w.step(InputFrame.new())
	actors.sync(reader)
	fx.sync(reader)
	assert_false(crust.visible, "the crust fell")
	assert_eq(fx.rock_count(), 1, "a patch of rubble where it fell")
	var patch: Node3D = fx._patches.values()[0]
	assert_eq(patch.get_child_count(), 2)
	var pieces := patch.get_child(0) as VariantLooks.Crust
	assert_same(pieces.multimesh.mesh, crust.multimesh.mesh)
	if not ViewPrefs.reduced_motion:
		for k in sockets.size():
			assert_almost_eq(pieces.sockets()[k].origin, sockets[k].origin, Vector3.ONE * 0.001)
	var drawn := 0
	for group: MultiMeshInstance3D in patch.get_children():
		drawn += group.multimesh.instance_count
	assert_eq(drawn, VariantViews.PATCH_PIECES)
	var radius: float = reader.variant_trails().r[0]
	for _t in 30:
		w.step(InputFrame.new())
	fx.sync(reader)
	for xf in pieces.sockets():
		var offset := xf.origin - patch.position
		assert_lte(offset.length(), radius)
		assert_between(offset.y, 0.0, 0.2)
	for _t in 370:
		w.step(InputFrame.new())
	fx.sync(reader)
	assert_eq(fx.rock_count(), 0, "gone with the patch")


func test_crust_uses_the_animated_shoulder_and_quiet_scatter_is_immediate() -> void:
	var body := WardenAvatar.new()
	body.look_kind = WorldReader.KIND_RUBBLE_WARDEN
	body.setup()
	add_child_autofree(body)
	var shell := VariantLooks.Crust.new()
	add_child_autofree(shell)
	shell.attach(body)
	var idle := shell.sockets()
	for t in 36:
		body.apply_state(
			{
				"tick": t,
				"pos": Vector2.ZERO,
				"state": WorldReader.STATE_WINDUP,
				"windup": t / 35.0,
				"hp": 150,
				"radius": 2.4
			}
		)
		body.advance(1.0 / 60.0)
	shell._process(0.0)
	var raised := shell.sockets()
	var idle_offset := idle[3].origin - idle[0].origin
	var raised_offset := raised[3].origin - raised[0].origin
	assert_gt(idle_offset.distance_to(raised_offset), 0.05, "shoulder moved relative to back")
	var old := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	var drop := VariantLooks.Crust.new()
	add_child_autofree(drop)
	drop.scatter(Vector3.ZERO, 2.4, 190, raised)
	drop.falling(1.0)
	for xf in drop.sockets():
		assert_between(xf.origin.y, 0.0, 0.2)
	ViewPrefs.reduced_motion = old


func test_the_trails_are_drawn_while_they_last() -> void:
	var w := _world()
	w.variants.add_trail(Variants.TRAIL_FIRE, Vector2(2, 0), 0.6, 0, 120, 24, 5, 30, 9)
	w.variants.add_trail(Variants.TRAIL_SLICK, Vector2(-2, 0), 0.8, 0, 360, 0, 40, 0, 9)
	var reader := WorldReader.new(w)
	var fx := VariantViews.new()
	add_child_autofree(fx)
	fx.sync(reader)
	assert_eq(fx.trail_count(), 2)
	var t := reader.variant_trails()
	assert_eq(t["kind"], PackedInt32Array([WorldReader.TRAIL_FIRE, WorldReader.TRAIL_SLICK]))
	assert_eq(t["lit"], PackedByteArray([0, 0]), "fresh fire is not burning yet")
	for _k in 130:
		w.step(InputFrame.new())
	fx.sync(reader)
	assert_eq(fx.trail_count(), 1, "the fire is gone after 2 s, the slick stays")


func test_a_dim_needles_shot_draws_dark_far_and_lit_near() -> void:
	var w := _world()
	w.queue_projectile(99, ActorStore.TEAM_ENEMY, Vector2(8, 0), Vector2(-0.1, 0), 5, 0.12, 200, 0)
	w.set_pending_look(WorldReader.DIM_LOOK)
	w.step(InputFrame.new())
	var reader := WorldReader.new(w)
	var fb := FireballViews.new()
	add_child_autofree(fb)
	fb.sync(reader)
	assert_eq(fb.ball_count(FireballViews.DIM_DARK_LOOK), 1, "far: dark")
	assert_eq(fb.ball_count(WorldReader.DIM_LOOK), 0)
	w.projectiles.pos_x[0] = 3.0
	fb.sync(reader)
	assert_eq(fb.ball_count(WorldReader.DIM_LOOK), 1, "near: lit")
	assert_eq(fb.ball_count(FireballViews.DIM_DARK_LOOK), 0)
	var dark := FireballViews.look_of(FireballViews.DIM_DARK_LOOK)
	var lit := FireballViews.look_of(WorldReader.DIM_LOOK)
	assert_gt(dark["core"].get_luminance(), 0.3, "dark is a dim green, not black")
	assert_lt(dark["core"].get_luminance(), lit["core"].get_luminance(), "dimmer than lit")
	assert_lt(float(dark["energy"]), float(lit["energy"]))
	assert_gt(float(dark["trail_m"]), 0.0, "a faint trail")
