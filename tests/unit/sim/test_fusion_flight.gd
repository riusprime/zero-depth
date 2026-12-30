extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const GLAIVE := [&"gun_glaive", &"gun_mine"]
const LANCE := [&"gun_lance", &"gun_echo"]
const MOON := &"fusion_harvest_moon"
const RETURN := &"fusion_return_stroke"


func test_harvest_outward_scatter_then_inward_chain_in_order() -> void:
	var w := F.world(&"gun", GLAIVE)
	F.fuse(w, R.HARVEST_MOON)
	W.run(w, 1, 0, W.S)
	W.run(w, 28)
	var planted := F.marks(w, &"moon")
	assert_eq(planted.size(), 2)
	if planted.size() < 2:
		return
	assert_lt(planted[0].a.x, planted[1].a.x)
	assert_lt(planted[0].a.y * planted[1].a.y, 0.0)
	var first := w.add_dummy(planted[1].a + Vector2.UP * 0.92, 0.3, 5000)
	var second := w.add_dummy(planted[0].a + Vector2.DOWN * 0.92, 0.3, 5000)
	var clone := F.world(&"gun", GLAIVE)
	assert_eq(WorldSnapshot.apply(clone, WorldSnapshot.take(w)), "")
	for k in 50:
		W.run(w, 1)
		W.run(clone, 1)
		assert_eq(w.state_hash(), clone.state_hash(), "flight frame " + str(k))
	var hits := W.damage(w, MOON)
	assert_eq(hits.size(), 2)
	if hits.size() == 2:
		assert_eq(hits[0].target_id, first)
		assert_eq(hits[1].target_id, second)
		assert_gt(hits[1].tick, hits[0].tick)
	assert_true(w.forge.marks.is_empty())


func test_return_can_miss_and_a_later_footstep_trips_the_mines() -> void:
	var w := F.world(&"gun", GLAIVE)
	F.fuse(w, R.HARVEST_MOON)
	W.run(w, 1, 0, W.S)
	W.run(w, 30)
	w.actors.set_pos(0, Vector2(6.6, 6))
	W.run(w, 56)
	var planted := F.marks(w, &"moon")
	assert_eq(planted.size(), 2)
	if planted.is_empty():
		return
	w.add_dummy(planted[0].a, 0.35, 5000)
	W.run(w, 32)
	assert_true(F.marks(w, &"moon").is_empty())
	assert_eq(W.damage(w, MOON).size(), 1)


func test_harvest_upgrade_and_freed_trait_in_a_full_wand() -> void:
	var w := (
		F
		. world(
			&"gun",
			[
				&"gun_glaive",
				&"gun_mine",
				&"gun_homing",
				&"gun_twin",
				&"storm_core",
				&"frost_core",
			]
		)
	)
	var trait_code := W.item(w, &"gun_big_shot")
	assert_true(BuildSlots.needs_swap(w, trait_code))
	F.fuse(w, R.HARVEST_MOON)
	assert_false(BuildSlots.needs_swap(w, trait_code))
	assert_true(BuildSlots.take(w, trait_code))
	assert_true(BuildSlots.take(w, W.item(w, &"gun_glaive")))
	assert_true(BuildSlots.full(w))
	W.run(w, 1, 0, W.S)
	W.run(w, 30)
	assert_eq(F.marks(w, &"moon").size(), 6, "Twin leaves three mines per disc")


func test_return_stroke_uses_the_moved_hero_and_only_hits_once_per_body() -> void:
	var w := F.world(&"gun", LANCE)
	F.fuse(w, R.RETURN_STROKE)
	W.run(w, 72, 0, W.S)
	W.run(w, 1)
	for k in 100:
		if not F.marks(w, &"spike").is_empty():
			break
		W.run(w, 1)
	var spikes := F.marks(w, &"spike")
	assert_eq(spikes.size(), 1)
	if spikes.is_empty():
		return
	var tip: Vector2 = spikes[0].a
	var side := Vector2(0, 5)
	w.actors.set_pos(0, side)
	var test_id := w.add_dummy(tip.lerp(side, 0.5), 0.35, 5000)
	w.add_dummy(tip * 0.5, 0.35, 5000)
	W.run(w, FusionFlight.RECALL_DELAY - 1)
	assert_true(W.damage(w, RETURN).is_empty())
	W.run(w, 90)
	var hits := W.damage(w, RETURN)
	assert_eq(hits.size(), 1)
	if not hits.is_empty():
		assert_eq(hits[0].target_id, test_id)
	assert_true(w.forge.marks.is_empty())


func test_only_a_charged_lance_plants_and_a_wall_clips_both_passes() -> void:
	var tap := F.world(&"gun", LANCE)
	F.fuse(tap, R.RETURN_STROKE)
	W.run(tap, 18, 0, W.S)
	W.run(tap, 1)
	assert_true(tap.forge.marks.is_empty())
	var w := F.world(&"gun", LANCE, [[Vector2(3, 0), 5000], [Vector2(7, 0), 5000]])
	F.fuse(w, R.RETURN_STROKE)
	assert_true(BuildSlots.take(w, W.item(w, &"gun_lance")))
	w.add_wall_now(Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0))
	W.run(w, 72, 0, W.S)
	W.run(w, 23)
	var spikes := F.marks(w, &"spike")
	assert_eq(spikes.size(), 1)
	if not spikes.is_empty():
		assert_lt(spikes[0].a.x, 5.0)
		assert_gt(spikes[0].radius, 0.6)
	W.run(w, 65)
	assert_eq(W.damage(w, RETURN).size(), 1)
	assert_eq(w.actors.hp[2], 5000)
