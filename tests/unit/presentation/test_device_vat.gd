extends GutTest

const Figures := preload("res://src/presentation/world_view/attack_forms/power_figures.gd")
const PropRig := preload("res://src/presentation/world_view/prop_vat.gd")
const Masonry := preload("res://src/presentation/world_view/crack_relief.gd")
const Relic := preload("res://src/presentation/world_view/abyss/relic.gd")
const Rim := preload("res://src/presentation/world_view/abyss/rim.gd")
const Vault := preload("res://src/presentation/world_view/abyss/vault.gd")
const Paver := preload("res://src/presentation/world_view/abyss/paver.gd")
const Causeway := preload("res://src/presentation/world_view/abyss/causeway.gd")
const Obelisk := preload("res://src/presentation/world_view/abyss/obelisk.gd")
const Gate := preload("res://src/presentation/world_view/fold_gate.gd")
const Rig := preload("res://src/presentation/world_view/forge_relief.gd")
const ForgeView := preload("res://src/presentation/world_view/forge_view.gd")


func _verify_poses(
	key: String, build: Callable, bounds: AABB, tolerance := 0.003, look := ""
) -> void:
	var model := PropRig.make_reference(key, build) as PropRig
	var table := PropRig.prepare(key, build, look)
	var mesh: ArrayMesh = table.mesh
	assert_eq(mesh.get_surface_count(), 1)
	assert_not_null(table.pose.texture)
	assert_lte(table.pose.drives, 4)
	var worst := 0.0
	var envelope := AABB()
	var rng := RandomNumberGenerator.new()
	rng.seed = 190675
	for n in 31:
		var d := Vector4(rng.randf(), rng.randf(), rng.randf(), n / 30.0)
		if n == 0 or n == 30:
			d = Vector4.ONE * (n / 30.0)
		model.pose(d)
		var live := VatVerify.live_vertices(model)
		var drawn := VatVerify.eval_vertices(table.pose, mesh, d, 0)
		assert_eq(live.size(), drawn.size())
		for j in live.size():
			worst = maxf(worst, live[j].distance_to(drawn[j]))
			envelope = envelope.expand(live[j])
	assert_lt(worst, tolerance, key)
	assert_true(bounds.encloses(envelope), "%s %s" % [key, envelope])
	print(
		"Device VAT ",
		key + ("/" + look if not look.is_empty() else ""),
		" vertices ",
		mesh.surface_get_array_len(0),
		" worst displacement ",
		worst
	)
	model.free()


func test_six_power_tracks_follow_their_articulated_references() -> void:
	for rig in Figures.RIGS:
		_verify_poses(rig.KEY, rig.build, rig.BOUNDS)


func test_fortune_lands_on_the_actual_roll_and_opposed_faces_total_seven() -> void:
	for roll in range(1, 7):
		var face: Vector3 = Figures.Die.FACES[roll - 1]
		assert_eq(Figures.Die.PIPS[roll - 1].size(), roll)
		assert_eq(face, -Figures.Die.FACES[6 - roll])
		assert_true((Figures.Die.face_up(roll) * face).is_equal_approx(Vector3.UP))


func test_broken_shell_and_consumption_anchors_match_the_animated_reference() -> void:
	for rig in [Vault, Obelisk, Rim, Relic, Paver, Causeway]:
		_verify_poses(rig.KEY, rig.build, rig.BOUNDS)
	var table := PropRig.prepare(Obelisk.KEY, Obelisk.build)
	var rest := _envelope(table, Vector4(1, 0, 0, 0))
	var open := _envelope(table, Vector4(1, 1, 0, 0))
	var spent := _envelope(table, Vector4(1, 1, 1, 0))
	assert_gt(rest.end.y, 2.6)
	assert_gt(open.end.y, 1.95)
	assert_lt(open.end.x, 1.15)
	assert_lt(spent.end.y, 0.82)
	assert_ne(Obelisk.KEY, Vault.KEY)


func test_displaced_bridge_and_stairs_use_their_own_mesh_and_existing_pose_table() -> void:
	for rig in [Causeway, Paver]:
		var variant := "foot" if rig == Causeway else "arcade"
		var plain := PropRig.prepare(rig.KEY, rig.build)
		var dressed := PropRig.prepare(rig.KEY, rig.build.bind(true), variant)
		assert_ne(plain.mesh, dressed.mesh)
		assert_same(plain.pose.texture, dressed.pose.texture)
		_verify_poses(rig.KEY, rig.build.bind(true), rig.BOUNDS, 0.003, variant)


func _envelope(table: Dictionary, drives: Vector4) -> AABB:
	var area := AABB()
	for point: Vector3 in VatVerify.eval_vertices(table.pose, table.mesh, drives, 0):
		area = area.expand(point)
	return area


func test_void_clasps_fit_the_sliding_stone_and_match_the_reference() -> void:
	_verify_poses(Gate.KEY, Gate.build, Gate.BOUNDS)


func test_masonry_collapses_into_the_room_and_palettes_share_one_table() -> void:
	_verify_poses(Masonry.KEY, Masonry.build, Masonry.BOUNDS, 0.004)
	var a := PropRig.prepare(Masonry.KEY, Masonry.build)
	var b := PropRig.prepare(Masonry.KEY, Masonry.build.bind(Color.BISQUE), "bisque")
	assert_ne(a.mesh, b.mesh)
	assert_same(a.pose.texture, b.pose.texture)
	var resting := VatVerify.eval_vertices(a.pose, a.mesh, Vector4(1, 0, 0, 0), 0)
	var area := AABB()
	for p: Vector3 in resting:
		area = area.expand(p)
	assert_lt(area.end.y, 0.6)
	assert_gt(area.end.x, 1.35)


func test_altar_mesh_covers_its_full_range_and_matches_both_tablets() -> void:
	_verify_poses(Rig.KEY, Rig.build, Rig.BOUNDS)
	var a := PropRig.prepare(Rig.KEY, Rig.build)
	var b := PropRig.prepare(Rig.KEY, Rig.build)
	assert_same(a.mesh, b.mesh)
	assert_same(a.pose.texture, b.pose.texture)


func test_shrine_merges_once_and_reopening_the_floor_keeps_the_stone_asleep() -> void:
	var w := FusionLab.world(&"gun", [&"gun_laser", &"storm_core"])
	var reader := WorldReader.new(w)
	var view: ShrinesView = add_child_autofree(ShrinesView.new())
	view.setup(reader)
	view.sync(reader)
	assert_not_null(view.forge)
	var altar: ForgeView = view.forge
	assert_eq(altar.sculpture.multimesh.visible_instance_count, 1)
	assert_true(altar.stream.visible)
	assert_true(altar._hot)
	assert_false(altar._rest)
	for j in 35:
		altar._process(1.0 / 60)
	assert_gt(altar._reach, 0.95)
	FusionLab.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	view.sync(reader)
	for j in 43:
		altar._process(1.0 / 60)
	assert_gt(altar._clip, 0.45)
	assert_lt(altar._clip, 0.55)
	assert_gt(altar.light.light_energy, 1.0)
	for j in 58:
		altar._process(1.0 / 60)
	assert_true(altar._rest)
	assert_false(altar.stream.visible)
	assert_false(altar.light.visible)
	assert_false(altar.is_processing())
	var saved := w.to_snapshot()
	var other := FusionLab.world(&"gun", [&"gun_laser", &"storm_core"])
	assert_eq(WorldSnapshot.apply(other, saved), "")
	var fresh: ShrinesView = add_child_autofree(ShrinesView.new())
	fresh.setup(WorldReader.new(other))
	assert_true(fresh.forge._rest)
	assert_false(fresh.forge.stream.visible)
	assert_false(fresh.forge.light.visible)
	assert_same(fresh.forge.sculpture.multimesh.mesh, altar.sculpture.multimesh.mesh)
