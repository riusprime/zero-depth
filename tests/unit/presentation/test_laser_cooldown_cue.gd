extends GutTest
## Owner P27 ("we need a way to let the player know its cooldown"): the Laser's cooldown, wordless. The HUD's attack
## square wears the Laser's card icon and fills over the 3 s between lances (the cooling cover, then the ready flash);
## the hero's hand flashes the tick it is ready again when SHOOT is not held. The Orbs' attack square never cools.
## And the drawn lance is as wide as the hit (WorldReader.beams' r).

const W := preload("res://tests/support/mx4_world.gd")


func after_each() -> void:
	ViewPrefs.reduced_motion = false


func _squares() -> AbilitySquares:
	var s := AbilitySquares.new()
	add_child_autofree(s)
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = Vector2(1920, 1080)
	return s


func _laser(at: Array = [[Vector2(4.0, 0.0), 100000]]) -> World:
	return W.world(&"gun", [&"gun_laser"], at)


func test_the_attack_square_fills_over_the_lasers_cooldown_and_flashes_when_ready() -> void:
	var w := _laser()
	var r := WorldReader.new(w)
	var s := _squares()
	s.sync(r)
	assert_eq(s.slot_of(&"attack")["icon"], &"gun_laser", "the Laser's card icon")
	assert_false(s.slot_of(&"attack")["cooling"], "ready before the first lance")
	W.run(w, 1, 0, W.S)  # the first lance leaves at once
	s.sync(r)
	var lz := r.laser_cooldown()
	assert_eq(lz[1], 180, "3 s")
	assert_true(s.slot_of(&"attack")["cooling"])
	var full := s.cover_height(&"attack")
	assert_gt(full, 60.0, "the whole square covered just after the shot")
	W.run(w, 90, 0, 0)  # let go of SHOOT: the cooldown runs on
	s.sync(r)
	assert_almost_eq(s.cover_height(&"attack"), full * 0.5, 1.5, "half covered at 1.5 s")
	W.run(w, 90, 0, 0)
	s.sync(r)
	assert_false(s.slot_of(&"attack")["cooling"], "ready after 3 s")
	assert_true(s.flashing(&"attack"), "the square flashes the tick it is ready")


func test_the_orbs_attack_square_never_cools() -> void:
	var w := W.world(&"gun", [], [[Vector2(4.0, 0.0), 100000]])
	var r := WorldReader.new(w)
	assert_true(r.laser_cooldown().is_empty(), "no Laser: no cooldown")
	var s := _squares()
	for k in 30:
		W.run(w, 1, 0, W.S)
		s.sync(r)
		assert_false(s.slot_of(&"attack")["cooling"], "tick %d" % k)
	assert_eq(s.slot_of(&"attack")["icon"], &"pulse_gun")


func test_the_hand_flashes_once_when_the_laser_is_ready_and_shoot_is_let_go() -> void:
	var w := _laser()
	var r := WorldReader.new(w)
	var fx := HeroCastFx.new()
	add_child_autofree(fx)
	W.run(w, 1, 0, W.S)
	fx.sync(r)
	assert_eq(fx.ready_flashes, 0, "cooling")
	for k in 200:
		W.run(w, 1, 0, 0)
		fx.sync(r)
	assert_eq(fx.ready_flashes, 1, "one flash, the tick it is ready")
	assert_true(fx.spark_visible(0) or fx.live_count() > 0, "the spark shows at the hand")
	var held := _laser()
	var hr := WorldReader.new(held)
	var hfx := HeroCastFx.new()
	add_child_autofree(hfx)
	for k in 400:
		W.run(held, 1, 0, W.S)
		hfx.sync(hr)
	assert_eq(hfx.ready_flashes, 0, "held: the lance that leaves is the cue")


func test_the_drawn_lance_is_as_wide_as_its_hit() -> void:
	var w := _laser()
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	var b: Dictionary = r.beams()[0]
	assert_almost_eq(float(b["r"]), Modifiers.bolt(w).radius_m, 0.0001, "the hit's half-width")
	assert_almost_eq(float(b["r"]), 0.18, 0.0001)
	assert_almost_eq(LaserView.hit_half_width(b), 0.18, 0.0001)
	var view: LaserView = add_child_autofree(LaserView.new())
	view.sync(r)
	assert_eq(view.shown, 1)
