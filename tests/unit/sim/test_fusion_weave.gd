extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe


func _forge(recipe: int) -> World:
	var pair := [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)]
	var w := F.world(&"gun" if FusionRecipes.gun(recipe) else &"blade", pair)
	F.fuse(w, recipe)
	assert_eq(w.forge.result, recipe)
	return w


func _wait(w: World, kind: StringName, frames: int) -> Dictionary:
	for k in frames:
		var list := F.marks(w, kind)
		if not list.is_empty():
			return list[0]
		W.run(w, 1)
	fail_test("Missing " + String(kind))
	return {}


func test_caught_wheel_hits_once_in_its_orbit_and_never_teleports_through_a_wall() -> void:
	var w := _forge(R.SUNWHEEL)
	var target := w.add_dummy(Vector2(0, 1.65), 0.32, 5000)
	w.add_wall_now(Obb.make(Vector2(0, -0.75), Vector2(3.0, 0.09), 0))
	w.add_dummy(Vector2(0, -1.65), 0.32, 5000)
	W.run(w, 1, 0, W.S)
	var wheel := _wait(w, &"sunwheel", 100)
	if wheel.is_empty():
		return
	W.run(w, wheel.span + 1)
	assert_eq(W.targets(W.damage(w, &"fusion_sunwheel")), [target])
	assert_eq(W.damage(w, &"fusion_sunwheel").size(), 1)
	assert_true(w.forge.marks.is_empty())


func test_briar_buds_wait_then_cover_the_width_without_growing_through_new_walls() -> void:
	var w := _forge(R.BRIAR_TIDE)
	W.run(w, 1, 0, W.S)
	var bud := _wait(w, &"briar_bud", 36)
	if bud.is_empty():
		return
	var root: Vector2 = bud.points[0]
	var target := w.add_dummy(root + Vector2.UP * 1.27, 0.23, 5000)
	w.add_wall_now(Obb.make(root + Vector2.DOWN * 0.65, Vector2(2.0, 0.09), 0))
	w.add_dummy(root + Vector2.DOWN * 1.32, 0.23, 5000)
	W.run(w, int(bud.left) - 1)
	assert_true(W.damage(w, &"fusion_briar_tide").is_empty())
	W.run(w, 1)
	assert_eq(W.targets(W.damage(w, &"fusion_briar_tide")), [target])
	assert_eq(bud.kind, &"briar_bloom")


func test_spins_charge_one_cloud_and_a_retreat_triggers_the_strike_early() -> void:
	var w := _forge(R.THUNDERHEAD)
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	var cloud := _wait(w, &"thunderhead", 1)
	if cloud.is_empty():
		return
	var first := int(cloud.dmg)
	W.run(w, 10)
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	assert_eq(F.marks(w, &"thunderhead").size(), 1)
	assert_eq(cloud.dmg, first * 2)
	assert_eq(cloud.left, cloud.span - 10)
	var target := w.add_dummy(Vector2(-2, 0), 0.32, 5000)
	w.actors.set_pos(0, Vector2(1.7, 0))
	W.run(w, 1)
	assert_eq(cloud.kind, &"thunderbolt")
	assert_eq(W.targets(W.damage(w, &"fusion_thunderhead")), [target])
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	W.run(w, FusionWeave.STORM_TIME)
	assert_eq(F.marks(w, &"thunderbolt").size(), 1, "stationary discharge")


func test_lance_fan_excludes_its_first_victim_and_reaches_the_back_row() -> void:
	var w := _forge(R.GLASS_LANCE)
	var front := w.add_dummy(Vector2(4, 0), 0.29, 5000)
	var back := w.add_dummy(Vector2(6.1, 1.0), 0.33, 5000)
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	_wait(w, &"splinter", 24)
	assert_eq(F.marks(w, &"splinter").size(), 5)
	W.run(w, 32)
	var victims := []
	for e in W.damage(w, &"fusion_glass_lance"):
		victims.append(e.target_id)
	assert_eq(victims.count(front), 1)
	assert_eq(victims.count(back), 1)


func test_upgraded_fusions_continue_with_identical_hashes_through_all_delayed_hits() -> void:
	var kinds := [&"sunwheel", &"briar_bud", &"thunderhead", &"glass_lance"]
	for k in kinds.size():
		var recipe := R.SUNWHEEL + k
		var w := _forge(recipe)
		assert_true(BuildSlots.take(w, W.item(w, FusionRecipes.primary(recipe))))
		assert_eq(w.fusions[Fusions.UPGRADES], 1)
		if FusionRecipes.gun(recipe):
			W.run(w, 1, 0, W.S)
		else:
			PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
		if _wait(w, kinds[k], 120).is_empty():
			continue
		w.add_dummy(Vector2(1.1, 0.3), 0.3, 5000)
		var copy := _forge(recipe)
		assert_eq(WorldSnapshot.apply(copy, WorldSnapshot.take(w)), "")
		for frame in 100:
			W.run(w, 1)
			W.run(copy, 1)
			assert_eq(w.state_hash(), copy.state_hash(), "%s at %d" % [kinds[k], frame])
