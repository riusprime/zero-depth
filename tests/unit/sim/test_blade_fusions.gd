extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe


func _forge(recipe: int) -> World:
	var pair := [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)]
	var w := F.world(&"blade", pair)
	F.fuse(w, recipe)
	assert_eq(w.forge.result, recipe)
	return w


func _swing(w: World, angle := 0) -> void:
	PlayerKit.swing_arc(w, angle, 100, w.take_root(), &"", 0)


func test_two_physical_fusions_per_blade_form_hit_and_replay_through_expiry() -> void:
	var families := {}
	for recipe in range(R.IRON_WAKE, R.BLADE_STITCH + 1):
		var w := _forge(recipe)
		var id := FusionRecipes.id(recipe)
		var first := FusionRecipes.primary(recipe)
		var b := FusionRecipes.code(w, FusionRecipes.secondary(recipe))
		assert_ne(AttackSlots.category(w, b), AttackSlots.ELEMENT)
		families[first] = int(families.get(first, 0)) + 1
		assert_true(BuildSlots.take(w, FusionRecipes.code(w, first)))
		assert_eq(w.fusions[Fusions.UPGRADES], 1)
		_swing(w)
		assert_false(w.forge.marks.is_empty(), String(id))
		for p: Vector2 in [Vector2(2.15, 0), Vector2(-1.6, 0), Vector2(0, 1.94), Vector2(3.55, 0)]:
			w.add_dummy(p, 0.32, 5000)
		W.run(w, 2)
		var restored := _forge(recipe)
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		for duration: int in [5, 10, 28, 80]:
			W.run(w, duration)
			W.run(restored, duration)
			assert_eq(w.state_hash(), restored.state_hash(), String(id))
		assert_false(W.damage(w, id).is_empty(), String(id))
		assert_true(w.forge.marks.is_empty(), String(id))
	assert_eq(families.size(), 6)
	for key: StringName in families:
		assert_eq(families[key], 2, String(key))


func test_ring_of_blades_can_hit_each_body_only_once_per_pass() -> void:
	var w := _forge(R.BLADE_HALO)
	_swing(w)
	var target := w.add_dummy(Vector2(1.94, 0), 0.31, 5000)
	W.run(w, 50)
	var hits := W.damage(w, &"fusion_blade_halo")
	assert_eq(W.targets(hits), [target])
	assert_eq(hits.size(), 2)


func test_harpoon_reels_the_first_visible_target_only() -> void:
	var w := _forge(R.HARPOON)
	_swing(w)
	w.add_dummy(Vector2(4.6, 0), 0.3, 5000)
	var first := w.add_dummy(Vector2(3.6, 0), 0.3, 5000)
	W.run(w, 22)
	assert_eq(W.targets(W.damage(w, &"fusion_harpoon")), [first])
	assert_lt(w.actors.pos(w.actors.index_of(first)).x, 1.4)
	assert_almost_eq(w.actors.pos(1).x, 4.6, 0.001)


func test_outer_edge_and_backswing_reward_opposite_positioning() -> void:
	var rim := _forge(R.OUTER_EDGE)
	_swing(rim)
	rim.add_dummy(Vector2(0.9, 0.0), 0.16, 5000)
	var far := rim.add_dummy(Vector2(2.8, 0.0), 0.16, 5000)
	W.run(rim, 20)
	assert_eq(W.targets(W.damage(rim, &"fusion_outer_edge")), [far])
	assert_eq(W.damage(rim, &"fusion_outer_edge").size(), 1)
	var back := _forge(R.BACKSWING)
	_swing(back)
	back.add_dummy(Vector2(1.8, 0.0), 0.3, 5000)
	var rear := back.add_dummy(Vector2(-1.8, 0.0), 0.3, 5000)
	W.run(back, 16)
	assert_eq(W.targets(W.damage(back, &"fusion_backswing")), [rear])


func test_crosscut_and_piston_strike_twice_only_in_the_overlap() -> void:
	for recipe in [R.CROSSCUT, R.PISTON]:
		var w := _forge(recipe)
		_swing(w)
		w.add_dummy(Vector2(2.0, 0), 0.2, 5000)
		W.run(w, 4)
		assert_true(W.damage(w, FusionRecipes.id(recipe)).is_empty())
		W.run(w, 22)
		assert_eq(W.damage(w, FusionRecipes.id(recipe)).size(), 2)


func test_a_wall_blocks_all_forward_secondary_hits() -> void:
	for recipe in range(R.IRON_WAKE, R.BLADE_STITCH + 1):
		var w := _forge(recipe)
		w.add_wall_now(Obb.make(Vector2(1.35, 0.0), Vector2(0.12, 8.0), 0))
		_swing(w)
		w.add_dummy(Vector2(1.95, 0), 0.29, 5000)
		W.run(w, 48)
		assert_true(
			W.damage(w, FusionRecipes.id(recipe)).is_empty(), String(FusionRecipes.id(recipe))
		)


func test_stitch_closes_the_gap_once_on_the_next_swing() -> void:
	var w := _forge(R.BLADE_STITCH)
	_swing(w)
	w.add_dummy(Vector2(1.22, 1.22), 0.18, 5000)
	W.run(w, 22)
	assert_true(W.damage(w, &"fusion_blade_stitch").is_empty())
	_swing(w, 1024)
	assert_eq(W.damage(w, &"fusion_blade_stitch").size(), 1)
	W.run(w, 20)
	assert_eq(F.marks(w, &"blade_stitch").size(), 1)
