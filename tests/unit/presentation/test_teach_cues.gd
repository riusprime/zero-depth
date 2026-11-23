extends GutTest
## The wordless vent and dash cues: the vent cue starts the first time heat reads Hot in a floor (once per floor;
## the profile limits the floors; never with hints off) and ends on a vent or a cool-down; the dash cue starts when a
## hit lands on a dashing hero (the i-frames saved it) and leaves ghosts when the dash ends; reduced motion gives a
## steady glow, not pulses.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func after_each() -> void:
	ViewPrefs.reduced_motion = false


func _world() -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	var w := World.new(5, t)
	w.dummy_speed = 0.0
	Heat.enable(w, ContentCompiler.compile_heat(_repo.get_def(&"heat", &"overclock")))
	return w


func _set_heat(w: World, heat: int) -> void:
	w.heat.milli = heat * HeatTable.MILLI
	w.heat.idle = 0
	Heat.advance(w)


func _cues(store: HintStore) -> TeachCues:
	var c := TeachCues.new()
	add_child_autofree(c)
	var fx := TeachWorldFx.new()
	add_child_autofree(fx)
	c.setup(store, null, fx)
	return c


func _store() -> HintStore:
	return HintStore.new(ProfileStore.new(""))


func test_the_vent_cue_starts_at_the_first_hot_and_not_again_in_the_floor() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var s := _store()
	var c := _cues(s)
	c.observe(r)
	assert_false(c.vent_cue_live(), "cold: nothing")
	_set_heat(w, 50)
	c.observe(r)
	assert_true(c.vent_cue_live(), "Hot: the cue plays")
	assert_true(c.world_fx.ring_live())
	assert_almost_eq(
		c.world_fx.ring_radius(), r.vent_radius(), 1e-5, "the ring is at the blast's radius"
	)
	assert_gt(r.vent_radius(), 0.0)
	assert_eq(s.teach_plays(&"vent"), 1)
	_set_heat(w, 10)
	c.observe(r)
	assert_false(c.vent_cue_live(), "cooled: the cue ends")
	assert_false(c.world_fx.ring_live())
	_set_heat(w, 60)
	c.observe(r)
	assert_false(c.vent_cue_live(), "once a floor")
	assert_eq(s.teach_plays(&"vent"), 1)


func test_the_vent_cue_stops_after_the_profile_limit_and_with_hints_off() -> void:
	var s := _store()
	for k in HintStore.TEACH_LIMITS[&"vent"]:
		var w := _world()
		var c := _cues(s)
		_set_heat(w, 50)
		c.observe(WorldReader.new(w))
		assert_true(c.vent_cue_live(), "floor %d plays it" % k)
	var w2 := _world()
	var c2 := _cues(s)
	_set_heat(w2, 50)
	c2.observe(WorldReader.new(w2))
	assert_false(c2.vent_cue_live(), "never again after the limit")
	var off := _store()
	GameSettings.set_value(off._profile, HintStore.SETTING, "off")
	var w3 := _world()
	var c3 := _cues(off)
	_set_heat(w3, 50)
	c3.observe(WorldReader.new(w3))
	assert_false(c3.vent_cue_live(), "Show hints Off: no cue")
	s.reset()
	assert_eq(s.teach_plays(&"vent"), 0, "Reset hints forgets the plays")


func test_a_vent_ends_the_cue() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var c := _cues(_store())
	_set_heat(w, 50)
	c.observe(r)
	assert_true(c.vent_cue_live())
	w.heat.vent_tick = w.tick + 1  # the vent happened
	w.heat.milli = 0
	c.observe(r)
	assert_false(c.vent_cue_live())


func test_the_glint_travels_for_two_trips_and_rests_with_reduced_motion() -> void:
	var a := Vector2(0, 0)
	var b := Vector2(100, 0)
	var g := TeachCues.glint(TeachCues.ARROW_S * 0.5, a, b, false)
	assert_almost_eq((g["pos"] as Vector2).x, 50.0, 1e-3, "halfway at half a trip")
	assert_eq(g["dir"], Vector2.RIGHT)
	assert_true(
		TeachCues.glint(TeachCues.ARROW_S * TeachCues.ARROW_LAPS + 0.01, a, b, false).is_empty()
	)
	var steady := TeachCues.glint(TeachCues.VENT_S * 0.5, a, b, true)
	assert_false(steady.has("pos"), "reduced motion: no travelling glint")
	assert_gt(float(steady["alpha"]), 0.9, "a steady glow")
	assert_almost_eq(TeachWorldFx.ring_alpha(0.0, false), 0.0, 1e-4, "a pulse starts dark")
	assert_gt(
		TeachWorldFx.ring_alpha(TeachWorldFx.PULSE_S * 0.5, false), TeachWorldFx.RING_ALPHA * 0.99
	)
	assert_lt(TeachWorldFx.ring_alpha(1.0, true), TeachWorldFx.STEADY_ALPHA + 1e-4)
	assert_almost_eq(
		TeachWorldFx.ring_alpha(0.9, true),
		TeachWorldFx.ring_alpha(0.9, true),
		1e-6,
		"reduced motion: one smooth glow"
	)


func _dash_hit(w: World) -> void:
	var e := w.emit_event(SimEvent.Kind.HIT, 99, 99, w.actors.ids[0], w.player_pos())
	e.amount = 5


func test_a_dodged_hit_leaves_ghosts_and_stops_after_the_limit() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var s := _store()
	var c := _cues(s)
	c.observe(r)
	w.dash_ticks_left = w.player.dash_ticks
	c.observe(r)
	assert_true(r.is_dashing())
	_dash_hit(w)
	c.observe(r)
	assert_true(c.world_fx.ripple_live(), "the hero shimmers")
	assert_eq(s.teach_plays(&"dash"), 1)
	for k in 3:  # the dash moves
		w.dash_ticks_left -= 1
		w.actors.set_pos(0, w.player_pos() + Vector2(1, 0))
		c.observe(r)
	w.dash_ticks_left = 0
	c.observe(r)
	assert_gt(c.world_fx.ghost_count(), 1, "a ghost trail along the dash")
	assert_lte(c.world_fx.ghost_count(), TeachWorldFx.GHOSTS)


func test_a_hit_outside_a_dash_teaches_nothing_and_the_dash_cue_has_a_limit() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var s := _store()
	var c := _cues(s)
	c.observe(r)
	_dash_hit(w)
	c.observe(r)
	assert_eq(s.teach_plays(&"dash"), 0, "a plain hit is no lesson")
	for k in HintStore.TEACH_LIMITS[&"dash"]:
		w.dash_ticks_left = w.player.dash_ticks
		c.observe(r)
		_dash_hit(w)
		c.observe(r)
		w.dash_ticks_left = 0
		c.observe(r)
	assert_eq(s.teach_plays(&"dash"), HintStore.TEACH_LIMITS[&"dash"])
	w.dash_ticks_left = w.player.dash_ticks
	c.observe(r)
	_dash_hit(w)
	c.observe(r)
	assert_eq(s.teach_plays(&"dash"), HintStore.TEACH_LIMITS[&"dash"], "no more after the limit")
