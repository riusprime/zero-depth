extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe


func _forged(recipe: int) -> World:
	var enemies := []
	for x in [2.4, 4.0, 6.0, 7.7, 9.0, 10.7]:
		enemies.append([Vector2(x, 0), 100000])
		enemies.append([Vector2(x, 1.15), 100000])
	var w := F.world(
		&"gun", [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)], enemies
	)
	F.fuse(w, recipe)
	assert_eq(Fusions.active(w, recipe), 0, String(FusionRecipes.id(recipe)))
	return w


func test_each_ranged_fusion_runs_from_fire_input_and_can_land_its_own_hit() -> void:
	for recipe in range(R.ORRERY, R.FIREFLIES + 1):
		var w := _forged(recipe)
		var id := FusionRecipes.id(recipe)
		w.add_wall_now(Obb.make(Vector2(8.4, 0), Vector2(0.1, 8), 0))
		W.run(w, 78, 0, W.S)
		W.run(w, 160)
		var hits := W.damage(w, id)
		assert_gt(hits.size(), 0, "%s deals its own damage" % id)
		for i in range(9, w.actors.size()):
			assert_false(W.targets(hits).has(w.actors.ids[i]), "%s respects a solid wall" % id)
		assert_lte(w.forge.marks.size(), 12, "%s winds down" % id)
		gut.p("%s: %d hits" % [id, hits.size()])


func test_repeated_forged_shots_have_no_clock_or_rng_drift() -> void:
	for recipe in [R.STARCRUSHER, R.CROWNFALL, R.TWIN_REAP, R.RIPTIDE, R.COMET_NEST]:
		var a := _forged(recipe)
		var b := _forged(recipe)
		W.run(a, 91, 0, W.S)
		W.run(b, 91, 0, W.S)
		assert_eq(a.state_hash(), b.state_hash(), String(FusionRecipes.id(recipe)))


func test_rank_grows_secondary_hits_without_duplicate_launches() -> void:
	var w := _forged(R.CROWNFALL)
	var at := Fusions.active(w, R.CROWNFALL)
	var base := RangedFusions._damage(w, at, 100, 140)
	assert_true(Fusions.upgrade(w, at))
	assert_gt(RangedFusions._damage(w, at, 100, 140), base)
	W.run(w, 1, 0, W.S)
	assert_eq(F.marks(w, &"crownfall").size(), 1)
