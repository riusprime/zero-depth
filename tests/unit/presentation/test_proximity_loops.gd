extends GutTest
## The proximity loops (ProximityLoops): loudness is (1 - d / max)^2 and silent past max; at most 5 loops sound
## together and 2 of a kind; the nearest are kept, ties broken by id, whatever order the sim lists them in; the
## four cues exist and validate as loops.

const MAXES := {&"item": 12.0, &"chest": 12.0, &"crack": 12.0, &"enemy": 12.0}


func _e(cat: StringName, id: int, x: float) -> Array:
	return [cat, id, Vector2(x, 0.0)]


func test_the_curve_is_one_at_the_source_and_zero_at_the_edge() -> void:
	assert_almost_eq(ProximityLoops.gain_at(0.0, 12.0), 1.0, 0.0001)
	assert_almost_eq(ProximityLoops.gain_at(6.0, 12.0), 0.25, 0.0001)
	assert_almost_eq(ProximityLoops.gain_at(11.0, 12.0), pow(1.0 / 12.0, 2.0), 0.0001)
	assert_eq(ProximityLoops.gain_at(12.0, 12.0), 0.0)
	assert_eq(ProximityLoops.gain_at(40.0, 12.0), 0.0)
	var prev := 2.0
	for k in 25:
		var g := ProximityLoops.gain_at(float(k) * 0.5, 12.0)
		assert_lte(g, prev, "never louder farther away")
		prev = g


func test_nothing_past_the_max_distance_sounds() -> void:
	var out := ProximityLoops.plan(
		Vector2.ZERO, [_e(&"item", 1, 12.5), _e(&"enemy", 2, 30.0)], MAXES
	)
	assert_eq(out.size(), 0)
	out = ProximityLoops.plan(Vector2.ZERO, [_e(&"item", 1, 3.0)], MAXES)
	assert_eq(out.size(), 1)
	assert_almost_eq(float(out[0][4]), ProximityLoops.gain_at(3.0, 12.0), 0.0001)


func test_two_per_category_and_five_in_all() -> void:
	var em: Array = []
	for cat: StringName in [&"item", &"chest", &"crack", &"enemy"]:
		for k in 4:
			em.append(_e(cat, k, 1.0 + float(k)))
	var out := ProximityLoops.plan(Vector2.ZERO, em, MAXES)
	assert_eq(out.size(), ProximityLoops.MAX_TOTAL)
	var per := {}
	for c: Array in out:
		per[c[0]] = int(per.get(c[0], 0)) + 1
	for n: int in per.values():
		assert_lte(n, ProximityLoops.MAX_PER_CATEGORY)
	for k in range(1, out.size()):  # nearest first
		assert_lte(out[k - 1][3].x, out[k][3].x)


func test_the_nearest_of_a_category_are_kept_in_slots() -> void:
	var em: Array = [_e(&"enemy", 7, 9.0), _e(&"enemy", 3, 2.0), _e(&"enemy", 5, 4.0)]
	var out := ProximityLoops.plan(Vector2.ZERO, em, MAXES)
	assert_eq(out.size(), 2)
	assert_eq([out[0][2], out[0][1]], [3, 0], "the nearest takes slot 0")
	assert_eq([out[1][2], out[1][1]], [5, 1])


func test_the_choice_does_not_depend_on_the_order_the_sim_lists_things() -> void:
	var em: Array = []
	for k in 8:
		em.append(_e(&"enemy", 10 + k, 5.0))  # all at the same distance: ids decide
	em.append(_e(&"item", 4, 5.0))
	var a := ProximityLoops.plan(Vector2.ZERO, em, MAXES)
	var rev := em.duplicate()
	rev.reverse()
	var b := ProximityLoops.plan(Vector2.ZERO, rev, MAXES)
	assert_eq(a, b, "the same loops either way round")
	var ids: Array = (
		a
		. filter(func(c: Array) -> bool: return c[0] == &"enemy")
		. map(func(c: Array) -> int: return c[2])
	)
	assert_eq(ids, [10, 11], "the lowest ids of equal distance")


func test_the_proximity_cues_are_loops_that_validate() -> void:
	var repo := ContentRepository.load_all()
	for cat in ProximityLoops.CATEGORIES:
		var cue: AudioCueDefinition = repo.get_def(&"audio_cues", ProximityLoops.CUE_OF[cat])
		assert_not_null(cue, "%s has its cue" % cat)
		if cue == null:
			continue
		assert_true(cue.loop, "%s loops" % cat)
		assert_gt(cue.max_dist, 0.0)
		assert_lt(cue.volume_db, -10.0, "%s is quiet" % cat)
		assert_eq(cue.bus, &"sfx")
		assert_eq(cue.validate().size(), 0, "%s validates" % cat)


func test_a_loop_with_no_distance_is_refused() -> void:
	var c := AudioCueDefinition.new()
	c.id = &"prox_x"
	c.loop = true
	c.max_dist = 0.0
	var codes: Array = c.validate().map(func(i: ValidationIssue) -> StringName: return i.code)
	assert_has(codes, &"not_positive")


func test_the_loops_fade_to_silent_while_the_game_is_paused() -> void:
	var d := AudioDirector.new()
	add_child_autofree(d)
	var s: Dictionary = d.proximity._slots[ProximityLoops._key(&"item", 0)]
	s["target"] = 1.0
	d.advance(1.0)
	assert_gt(d.proximity.gain_of(&"item", 0), 0.5, "a target the sim set is followed")
	var paused := [true]
	d.paused_source = func() -> bool: return paused[0]
	d.advance(1.0)
	assert_eq(
		d.proximity.gain_of(&"item", 0), 0.0, "paused: silent although the target still stands"
	)
	paused[0] = false
	d.advance(1.0)
	assert_gt(d.proximity.gain_of(&"item", 0), 0.5, "unpaused: the loop comes back")
