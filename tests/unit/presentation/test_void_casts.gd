extends GutTest
## Match the simulation's actual two landing spots. The cast only borrows
## the disembodied fists during the attack and leaves the center lane clear.
const Casts := preload("res://src/presentation/world_view/biome_foes/fold_casts.gd")
const Relief := preload("res://src/presentation/world_view/biome_foes/void_relief.gd")
const Ink := preload("res://src/presentation/world_view/biome_foes/cast_ink.gd")
const Shot := preload("res://src/presentation/world_view/biome_foes/regional_shot.gd")


## Headless RenderingServer does not retain instance transforms. Capture
## the actual arguments before forwarding them to the production batch.
class RecordedBatch:
	extends Casts.Batch
	var points := PackedVector3Array()
	var axes: Array[Basis] = []

	func place(at: Vector3, basis: Basis, heat: float) -> void:
		if points.size() <= used:
			points.resize(used + 1)
		points[used] = at
		if axes.size() <= used:
			axes.resize(used + 1)
		axes[used] = basis
		super.place(at, basis, heat)


func test_the_detached_fists_share_the_rigs_model_and_land_on_the_actual_marks() -> void:
	var v := TelegraphViews.new()
	add_child_autofree(v)
	var cast: Casts = v._regional.fold
	var hands := RecordedBatch.new()
	var chips := RecordedBatch.new()
	cast.hands = hands
	cast.chips = chips
	v.prepare(true)
	var ink: Ink = v._regional.ink
	var spots := PackedVector2Array([Vector2(3.0, 0), Vector2(3.0, 3.95)])
	var tg := {"centers": spots, "radius": 1.22}
	assert_eq(cast.idle_pieces().size(), 3)
	assert_eq(cast.hands.meshes.mesh, Relief.fist())
	cast.draw(ink, Casts.KNIGHT, tg, Vector2.ZERO, 0.21, -1.0, false)
	assert_eq(cast.hands.used, 0)
	cast.clear()
	cast.draw(ink, Casts.KNIGHT, tg, Vector2.ZERO, 0.83, -1.0, false)
	cast.finish(v)
	assert_eq(cast.hands.used, 2)
	assert_eq(cast.idle_pieces().size(), 1)
	for i in spots.size():
		var at: Vector3 = hands.points[i]
		assert_lt(SimPlane.to_sim(at).distance_to(spots[i]), 0.01)
		assert_gt(at.y, 0.85)
	cast.clear()
	cast.draw(ink, Casts.KNIGHT, tg, Vector2.ZERO, 1.0, 0.0, false)
	for i in spots.size():
		var at: Vector3 = hands.points[i]
		assert_lt(SimPlane.to_sim(at).distance_to(spots[i]), 0.01)
		assert_lt(at.y, 0.45)
	for i in cast.chips.used:
		var at: Vector2 = SimPlane.to_sim(chips.points[i])
		assert_lt(minf(at.distance_to(spots[0]), at.distance_to(spots[1])), tg.radius)
	cast.clear()
	cast.finish(v)
	assert_eq(cast.idle_pieces().size(), 3)


func test_only_a_fist_across_the_player_uses_clearance_from_either_side() -> void:
	var v := TelegraphViews.new()
	add_child_autofree(v)
	var cast: Casts = v._regional.fold
	var hands := RecordedBatch.new()
	var veil := RecordedBatch.new()
	cast.hands = hands
	cast.veil = veil
	v.prepare(true)
	var ink: Ink = v._regional.ink
	var first := Vector2(3.0, 0)
	var second := first + Vector2.UP * 3.95
	var tg := {"centers": PackedVector2Array([first, second]), "radius": 1.22}
	for i in 4:
		cast.camera_shift = Vector2(1, -1).rotated(i * PI * 0.5)
		for hero: Vector2 in [first, second, first.lerp(second, 0.5)]:
			cast.clear()
			ink.count = 0
			cast.hero = hero
			cast.draw(ink, Casts.KNIGHT, tg, Vector2.ZERO, 1.0, 0.0, false)
			cast.finish(v)
			assert_eq(veil.used + hands.used, 2)
			if hero == first or hero == second:
				assert_eq(veil.used, 1)
				assert_eq(SimPlane.to_sim(veil.points[0]), hero)
				assert_eq(SimPlane.to_sim(hands.points[0]), second if hero == first else first)
				assert_eq(cast._glass.get_shader_parameter(&"hero"), SimPlane.to_3d(hero, 0.52))
			else:
				assert_eq(veil.used, 0)
				assert_null(veil.node.get_parent())


func test_slab_faces_project_outside_the_escape_lane_from_all_four_sides() -> void:
	var v := TelegraphViews.new()
	add_child_autofree(v)
	var cast: Casts = v._regional.fold
	var hands := RecordedBatch.new()
	cast.hands = hands
	v.prepare(true)
	var ink: Ink = v._regional.ink
	for angle: int in [0, 237, 512, 699, 1024, 1793, 2240, 3349]:
		var side := Kin.dir((angle + 1024) & 4095)
		var half := Vector2(2.64, 0.76)
		var lanes := [Obb.make(side * -1.92, half, angle), Obb.make(side * 1.92, half, angle)]
		for k in 4:
			cast.camera_shift = Vector2(1, -1).rotated(k * PI * 0.5)
			for progress: float in [0.76, 0.85, 0.96, 1.0]:
				cast.clear()
				ink.count = 0
				cast.draw(ink, Casts.REGENT, {"obbs": lanes}, Vector2(-4, 0), progress, -1.0, false)
				assert_eq(hands.used, 10)
				var closest := INF
				var corners := 0
				for i in hands.used:
					for j in 8:
						var offset := Relief.fist().get_aabb().get_endpoint(j)
						var point := hands.points[i] + hands.axes[i] * offset
						var projection := SimPlane.to_sim(point) - cast.camera_shift * point.y
						closest = minf(closest, absf(side.dot(projection)))
						if progress == 1.0:
							var lane: Obb = lanes[i / 5]
							var delta := SimPlane.to_sim(point) - lane.center
							if (
								absf(lane.axis_u.dot(delta)) < half.x
								and absf(side.dot(delta)) < half.y
							):
								corners += 1
				assert_gt(closest, 0.8, "%s %.2f" % [angle, progress])
				if progress == 1.0:
					assert_eq(corners, 80, "both solid stones land inside their marked strips")


func test_the_sentry_bolts_carry_their_own_cut_silhouette_and_return_to_the_pool() -> void:
	var projectiles := Shot.new()
	var bolt := projectiles.make(Casts.SENTRY)
	assert_not_null(bolt)
	if bolt == null:
		return
	assert_true(projectiles.recycle(bolt))
	var again := projectiles.make(Casts.SENTRY)
	assert_same(bolt, again)
	again.free()


func test_more_native_casts_have_depth_and_respect_the_telegraph() -> void:
	var v := TelegraphViews.new()
	add_child_autofree(v)
	var cast: Casts = v._regional.fold
	var chips := RecordedBatch.new()
	cast.chips = chips
	v.prepare(true)
	var ink: Ink = v._regional.ink
	for kind: int in [Casts.RAY, Casts.BLOOM, Casts.WEAVER]:
		var w := CombatLab.world()
		var x := 2.5 if kind == Casts.BLOOM else 5.0
		w.add_enemy(kind, Vector2(x, 0))
		CombatLab.until(
			w,
			func(world: World) -> bool: return world.actors.state[1] == WorldReader.STATE_WINDUP,
			210
		)
		var tell := WorldReader.new(w).telegraph(1)
		assert_true(tell.get("ground", false))
		for few in [false, true]:
			cast.clear()
			cast.draw(ink, kind, tell, w.actors.pos(1), 0.88, -1.0, few)
			assert_gte(chips.used, 2)
			for j in chips.used:
				var point := chips.points[j]
				assert_gt(point.y, 0.05)
				assert_gt(absf(chips.axes[j].determinant()), 0.00001)
				if kind == Casts.BLOOM:
					var r := SimPlane.to_sim(point).distance_to(tell.center)
					assert_between(r, float(tell.inner), float(tell.outer))
				elif kind == Casts.RAY:
					var box: Obb = tell.obb
					var delta := SimPlane.to_sim(point) - box.center
					assert_lt(absf(delta.dot(box.axis_v)), box.half.y)
					assert_lt(absf(delta.dot(box.axis_u)), box.half.x)
			cast.clear()
			cast.draw(ink, kind, tell, w.actors.pos(1), 1.0, 1.0, few)
			assert_eq(chips.used, 0)


func test_weaver_bolts_cannot_reuse_a_sentry_silhouette() -> void:
	var shots := Shot.new()
	var fork := shots.make(Casts.WEAVER) as MeshInstance3D
	var crystal := shots.make(Casts.SENTRY) as MeshInstance3D
	assert_not_null(fork)
	assert_not_same(fork.mesh, crystal.mesh)
	assert_true(shots.recycle(fork))
	assert_same(fork, shots.make(Casts.WEAVER))
	fork.free()
	crystal.free()
