extends GutTest
## Hit feel (PLAN v0.1.0 Step 6): shake off means none at all; damage flashes the actor; hit-stop per event.


func test_shake_off_means_none() -> void:
	var rig := IsoRig.new()
	add_child_autofree(rig)
	rig.shake_enabled = false
	rig.shake(1.0)
	assert_eq(rig.shake_level(), 0.0)
	rig.shake_enabled = true
	rig.shake(0.5)
	assert_gt(rig.shake_level(), 0.0)


func test_a_landed_swing_freezes_three_ticks_and_a_hit_on_you_four() -> void:
	var w := World.new(3, PlayerTable.starting_values())
	w.add_dummy(Vector2(1.2, 0), 0.35, 500)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 300, 0, InputFrame.PRIMARY))
	var seen := 0
	for i in 6:
		w.step(InputFrame.new())
		seen = maxi(seen, w.freeze_ticks)
	assert_eq(seen, w.player.step(0).hitstop_ticks)
	var v := World.new(3, PlayerTable.starting_values())
	Damage.hit(v, 0, 5, 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	assert_eq(v.freeze_ticks, v.player.hurt_freeze_ticks)


func test_damage_flashes_the_actor_view() -> void:
	var w := World.new(3, PlayerTable.starting_values())
	var id := w.add_dummy(Vector2(1.2, 0), 0.35, 500)
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	var rig := IsoRig.new()
	add_child_autofree(rig)
	var feel := HitFeel.new(views, rig)
	add_child_autofree(feel)
	views.sync(reader)
	Damage.hit(w, 1, 5, 1, 1, 1, 0, Vector2.ZERO, Vector2(1.2, 0))
	feel.sync(reader)
	assert_true(views.is_flashing(id))


func _hurt_setup() -> Array:
	var w := World.new(3, PlayerTable.starting_values())
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	var rig := IsoRig.new()
	add_child_autofree(rig)
	var feel := HitFeel.new(views, rig)
	add_child_autofree(feel)
	views.sync(reader)
	return [w, reader, feel]


func test_a_hit_on_you_blinks_the_hero_through_its_iframes() -> void:
	var s := _hurt_setup()
	var w: World = s[0]
	var reader: WorldReader = s[1]
	var feel: HitFeel = s[2]
	Damage.hit(w, 0, 5, 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	feel.sync(reader)
	assert_true(feel.hurt_blink.active, "the hit starts the blink")
	var seen := {}
	var guard := 0
	while feel.hurt_blink.active and guard < 200:
		guard += 1
		w.step(InputFrame.new())
		feel.sync(reader)
		seen[feel.hurt_blink.lit] = true
	assert_true(seen.has(true) and seen.has(false), "on and off: a blink")
	assert_false(feel.hurt_blink.active, "it ends with the i-frames")
	assert_false(reader.actor_invulnerable(0))
	assert_lt(guard, HurtBlink.MAX_TICKS, "about the i-frames' length")


func test_reduced_motion_holds_a_steady_glow_instead_of_blinking() -> void:
	ViewPrefs.reduced_motion = true
	var s := _hurt_setup()
	var w: World = s[0]
	var reader: WorldReader = s[1]
	var feel: HitFeel = s[2]
	Damage.hit(w, 0, 5, 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	feel.sync(reader)
	var all_lit := true
	var guard := 0
	while feel.hurt_blink.active and guard < 200:
		guard += 1
		all_lit = all_lit and feel.hurt_blink.lit
		w.step(InputFrame.new())
		feel.sync(reader)
	ViewPrefs.reduced_motion = false
	assert_gt(guard, 4)
	assert_true(all_lit, "steady: no strobing")


func test_a_damage_over_time_tick_does_not_blink() -> void:
	var s := _hurt_setup()
	var w: World = s[0]
	var reader: WorldReader = s[1]
	var feel: HitFeel = s[2]
	Damage.hit(w, 0, 1, 9, 9, 9, SimEvent.TAG_DOT, Vector2(3, 0), Vector2.ZERO)
	feel.sync(reader)
	assert_false(feel.hurt_blink.active)
