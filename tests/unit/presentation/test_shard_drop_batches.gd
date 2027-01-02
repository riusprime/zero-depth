extends GutTest
## Shard drops on the floor are instances of shapes built before the fight: a drop that lands builds no node and
## no shape, its instance sits at its sim place with its turn, and a taken one is pulled into the hero and gone.
## A headless run keeps no multimesh instance data, so the transforms are read from drawn_transform() (what the
## view writes) and the batches' drawn counts show the instances are there.


func _view() -> ShardViews:
	var s := ShardViews.new()
	add_child_autofree(s)
	s.prepare()
	return s


static func _nodes(n: Node) -> int:
	var count := 1
	for c in n.get_children(true):
		count += _nodes(c)
	return count


## Whether drop `seq`'s crystal, outline and glow instances are among the ones its batches draw.
static func _drawn(s: ShardViews, seq: int) -> bool:
	var at := s.drop_instance(seq)
	if at.is_empty():
		return false
	var slot: int = at[1]
	var g: int = at[4]
	return (
		(at[0] as MultiMesh).visible_instance_count > slot
		and (at[2] as MultiMesh).visible_instance_count > slot
		and (at[3] as MultiMesh).visible_instance_count > g
	)


func test_forty_drops_landing_in_one_frame_add_no_node_and_build_no_shape() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var s := _view()
	s.sync(r)
	var nodes := _nodes(s)
	var built := ShardViews.shapes_built()
	assert_eq(built, ShardViews.DROP_SIZES * ShardViews.DROP_SHAPES, "every shape built before")
	for k in 40:
		ShardDrops.drop(w, Vector2(-9 + (k % 8) * 2.5, -6 + (k / 8) * 2.5), 1 + (k % 3) * 4)
	s.sync(r)
	assert_eq(s.drop_count(), 40, "the floor's drops lie there")
	assert_eq(_nodes(s), nodes, "no node added")
	assert_eq(ShardViews.shapes_built(), built, "no shape built")
	for seq: int in r.shard_drop_seqs():
		assert_true(_drawn(s, seq), "drop %d drawn" % seq)
	for k in 60:
		s._process(1.0 / 60.0)
	assert_eq(ShardViews.shapes_built(), built, "nor while they turn")
	assert_eq(_nodes(s), nodes)


func test_a_drop_instance_sits_at_its_sim_place_with_its_turn() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var s := _view()
	s.sync(r)
	ShardDrops.drop(w, Vector2(5, -3), 8)
	s.sync(r)
	var seq: int = r.shard_drop_seqs()[0]
	var at := SimPlane.to_3d(r.shard_drops()[0])
	var inst := s.drop_instance(seq)
	assert_true(_drawn(s, seq))
	var xf := s.drawn_transform(inst[4])
	assert_eq(xf.origin, at, "at its place in the sim")
	assert_eq(xf.basis, Basis.from_euler(Vector3(0, float(seq % 7), 0)), "turned by its number")
	assert_eq(
		(inst[0] as MultiMesh).mesh, ShardViews.drop_meshes(4, seq)[0], "a four-gem shape's crystal"
	)
	assert_eq((inst[2] as MultiMesh).mesh, ShardViews.drop_meshes(4, seq)[1], "and its outline")
	for k in 30:
		s._process(1.0 / 60.0)
	var turned := s.drawn_transform(inst[4])
	assert_eq(turned.origin, at, "it stays")
	var turn := float(seq % 7)
	for k in 30:
		turn = _f32(turn + 1.0 / 60.0 * ShardViews.DROP_SPIN)
	assert_eq(turned.basis, Basis.from_euler(Vector3(0, turn, 0)), "and turns slowly")


func test_overflow_grows_the_same_crystal_without_hiding_the_floor() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var s := _view()
	var pos := Vector2(5, -3)
	ShardDrops.drop(w, pos, 8)
	s.sync(r)
	var seq: int = r.shard_drop_seqs()[0]
	var slot: int = s.drop_instance(seq)[4]
	var original := s.drawn_transform(slot)
	ShardDrops.drop(w, pos, 20)
	s.sync(r)
	var larger := s.drawn_transform(slot)
	assert_gt(larger.basis.get_scale().x, original.basis.get_scale().x)
	ShardDrops.drop(w, pos, 4096)
	s.sync(r)
	assert_eq(s.drop_instance(seq)[4], slot)
	assert_eq(s.drawn_transform(slot).origin, original.origin)
	assert_almost_eq(s.drawn_transform(slot).basis.get_scale().x, 1.6, 0.0001)


func test_a_taken_drop_is_pulled_into_the_hero_and_its_instance_goes() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var s := _view()
	s.sync(r)
	ShardDrops.drop(w, Vector2(4, 0), 4)
	s.sync(r)
	var seq: int = r.shard_drop_seqs()[0]
	var g: int = s.drop_instance(seq)[4]
	var from := s.drawn_transform(g).origin
	w.actors.set_pos(0, Vector2(4.5, 0.5))
	w.step(InputFrame.new())
	s.sync(r)
	assert_eq(s.drop_count(), 0)
	assert_eq(s.pulled_count(), 1, "taken: pulled into the hero")
	var target := SimPlane.to_3d(r.player_pos()) + Vector3(0, ShardViews.HEIGHT, 0)
	for k in 5:
		s._process(1.0 / 60.0)
	var mid := s.drawn_transform(g)
	var t := 5.0 / 60.0 / ShardViews.PULL_S
	assert_almost_eq(mid.origin, from.lerp(target, t * t), Vector3.ONE * 1e-4, "on its way in")
	assert_almost_eq(mid.basis.get_scale().x, 1.0 - 0.6 * t, 1e-4, "shrinking")
	var shown := 0
	for b in s.drop_batches():
		shown += int(b.visible)
	assert_eq(shown, 3, "still drawn: its crystals, outline and glow")
	for k in 5:
		s._process(1.0 / 60.0)
	assert_eq(s.pulled_count(), 0, "gone after PULL_S")
	for b in s.drop_batches():
		assert_eq(b.multimesh.visible_instance_count, 0, "nothing drawn")
		assert_false(b.visible)


static func _f32(x: float) -> float:
	var a := PackedFloat32Array([x])
	return a[0]


func test_staged_crystals_keep_the_original_cluster_and_outline() -> void:
	var material := ShardViews.gem_material()
	for n in range(2, ShardViews.DROP_GEMS_MAX + 1):
		var expected := ShardMesh.baked(
			ShardMesh.cluster(material, n, ShardViews.DROP_HEIGHT, ShardViews.DROP_SPREAD, 1)
		)
		var pair := ShardViews.drop_meshes(n, 0)
		assert_eq(expected.get_child_count(), 2)
		for piece: MeshInstance3D in expected.get_children():
			var index := 0 if piece.material_override == material else 1
			var before := piece.mesh.surface_get_arrays(0)
			var after := pair[index].surface_get_arrays(0)
			assert_eq(pair[index].get_surface_count(), 1)
			assert_true(before[Mesh.ARRAY_VERTEX] == after[Mesh.ARRAY_VERTEX], "same placed facets")
			assert_eq(before[Mesh.ARRAY_COLOR].size(), after[Mesh.ARRAY_COLOR].size())
			var errors := 0
			for i in before[Mesh.ARRAY_VERTEX].size():
				var normal: Vector3 = before[Mesh.ARRAY_NORMAL][i]
				var color: Color = before[Mesh.ARRAY_COLOR][i]
				# The original path packed and unpacked each normal an extra time.
				if normal.distance_to(after[Mesh.ARRAY_NORMAL][i]) > 0.0004:
					errors += 1
				if absf(color.r - after[Mesh.ARRAY_COLOR][i].r) > 1.001 / 255.0:
					errors += 1
			assert_eq(errors, 0, "matching painted facets and surface orientation")
		expected.free()


func test_dense_floor_grows_batches_and_redraws_distant_stacks_on_approach() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var s := _view()
	var home := w.player_pos()
	var start := w.shards
	for i in 160:
		ShardDrops.drop(w, home + Vector2(i % 16, i / 16), 1)
	ShardDrops.drop(w, home + Vector2(70, 0), 5)
	s.sync(reader)
	assert_eq(s.drop_count(), 160)
	assert_true(_drawn(s, 160))
	assert_eq(w.shard_drops.total(), 165)
	w.actors.set_pos(0, home + Vector2(70, 0))
	s.sync(reader)
	assert_eq(s.drop_count(), 1)
	assert_true(_drawn(s, 161))
	ShardDrops.advance(w)
	assert_eq(w.shards, start + 5)
	s.sync(reader)
	assert_eq(s.pulled_count(), 1)
	w.actors.set_pos(0, home)
	s.sync(reader)
	assert_eq(s.drop_count(), 160)
	assert_true(_drawn(s, 1))
