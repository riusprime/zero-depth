extends GutTest
## The danger tier's rise: every enemy wears a red rim for a moment (TierRiseFlash, through ActorViews' glow channel),
## the hero never does, and a status glow (burning, frozen) comes back after it. Only emission colour and energy
## change, never a shader.


func test_it_starts_on_a_rise_not_on_the_first_reading_and_ends_after_its_time() -> void:
	var f := TierRiseFlash.new()
	assert_false(f.note(3), "the first reading only sets the baseline")
	assert_false(f.active())
	assert_false(f.note(3), "the same tier: nothing")
	assert_true(f.note(4), "a rise starts it")
	assert_true(f.active())
	assert_eq(f.tint(false)[0], TierRiseFlash.COLOR)
	assert_false(f.advance(TierRiseFlash.SECONDS * 0.5))
	assert_true(f.advance(TierRiseFlash.SECONDS), "it reports the frame it ends")
	assert_false(f.active())
	assert_eq(f.tint(false), [])
	assert_false(f.note(3), "a fall does nothing")


func test_reduced_motion_keeps_it_dimmer() -> void:
	var f := TierRiseFlash.new()
	f.note(1)
	f.note(2)
	assert_lt(f.tint(true)[1], f.tint(false)[1])


func test_enemies_glow_red_through_a_rise_and_the_hero_does_not() -> void:
	var w := World.new(3, PlayerTable.starting_values())
	var enemy := w.add_dummy(Vector2(1.2, 0), 0.35, 500)
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	views.set_process(false)
	views.sync(reader)
	var hero := views.actor_node(w.actors.ids[0])
	var foe := views.actor_node(enemy)
	var keys := DamageFlashKeys.of(foe)
	var rest: float = (foe.get_meta(&"mats") as Array)[0].emission_energy_multiplier
	views._rise.note(1)
	views._rise.note(2)
	views._refresh_rise()
	for m: StandardMaterial3D in foe.get_meta(&"mats"):
		assert_almost_eq(
			m.emission_energy_multiplier, TierRiseFlash.ENERGY, 0.01, "the enemy glows"
		)
		assert_eq(m.emission, TierRiseFlash.COLOR)
	for m: StandardMaterial3D in hero.get_meta(&"mats"):
		assert_ne(m.emission, TierRiseFlash.COLOR, "the hero does not")
	assert_eq(DamageFlashKeys.of(foe), keys, "no shader changed")
	assert_true(views._rise.advance(1.0))
	views._refresh_rise()
	for m: StandardMaterial3D in foe.get_meta(&"mats"):
		assert_almost_eq(m.emission_energy_multiplier, rest, 0.01, "back to its rest glow")
