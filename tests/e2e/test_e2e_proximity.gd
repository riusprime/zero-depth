extends GutTest
## Things near the hero can be heard (ProximityLoops), through the real game: main.tscn, the left stick only. The
## hero starts where the floor lands her; the nearest chest or altar is silent while it is farther than the loop's
## max distance, and its hum rises as the stick walks up to it. Headless runs on the Dummy audio driver, so this
## reads the loops' gains (what the director chose), never what is heard.

const SETTLE_FRAMES := 40


func after_each() -> void:
	E2e.center_sticks()


func _nearest_reward(w: World) -> int:
	var best := -1
	for i in w.rewards.size():
		if (
			best < 0
			or (
				w.rewards.pos(i).distance_to(w.player_pos())
				< w.rewards.pos(best).distance_to(w.player_pos())
			)
		):
			best = i
	return best


func test_a_chest_hums_louder_as_the_hero_walks_up_to_it() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var prox := main.audio.proximity
	var w := e.world()
	var i := _nearest_reward(w)
	assert_gte(i, 0, "the floor has a chest or altar")
	var target := w.rewards.pos(i)
	var max_d := SfxMixer.RANGE_METRES
	var far_d := target.distance_to(w.player_pos())
	gut.p("chest %.1f m away at the landing" % far_d)
	await e.frames(SETTLE_FRAMES)
	if far_d > max_d:
		assert_eq(prox.audible(ProximityLoops.CAT_CHEST), 0, "silent %.1f m away" % far_d)
	var d0 := w.player_pos().distance_to(target)
	var g0 := prox.gain_of(ProximityLoops.CAT_CHEST, 0)
	assert_almost_eq(
		g0,
		SfxMixer.world_gain(d0, max_d) if d0 < max_d else 0.0,
		0.2,
		"the hum follows the curve at the start (%.1f m)" % d0
	)
	var walked := await e.walk_to(target, 3.0)
	assert_true(walked, "the stick walked up to it")
	await e.frames(SETTLE_FRAMES)
	assert_gte(prox.audible(ProximityLoops.CAT_CHEST), 1, "a hum is audible near it")
	var d1 := w.player_pos().distance_to(target)
	var g1 := prox.gain_of(ProximityLoops.CAT_CHEST, 0)
	assert_gt(g1, SfxMixer.world_gain(d1, max_d) * 0.5, "close to the curve's loudness")
	assert_gt(g1, 0.2, "loud up close (%.1f m)" % d1)
	if d0 > SfxMixer.FULL_METRES:
		assert_gt(g1, g0, "louder than from where she landed")
	else:
		assert_almost_eq(g1, g0, 0.001, "full volume within 10 metres")
	assert_true(main.audio.proximity.audible(ProximityLoops.CAT_ITEM) <= 2)
