extends GutTest


## Exercise the same loadout and events used during play. A release and a
## dummy impact must both identify the form, even with no element equipped.
func test_each_equipped_form_has_its_own_release_and_contact() -> void:
	var shots := {
		&"orbs": [&"bolt_fire", &"bolt_hit"],
		&"laser": [&"laser_fire", &"laser_hit"],
		&"void": [&"void_hum", &"void_hit"],
		&"lance": [&"lance_release", &"lance_hit"],
		&"rune_explosion": [&"rune_eclipse", &"rune_hit"],
		&"glaive": [&"glaive_throw", &"glaive_hit"],
		&"seekers": [&"seekers_fire", &"seekers_hit"],
		&"wave": [&"wave_fire", &"wave_hit"],
		&"wisps": [&"wisp_cast", &"wisp_hit"],
	}
	for form: StringName in shots:
		var w := Mx4World.world(&"gun", [], [[Vector2(2.1, 0), 100000]])
		w.wand_table = WandCompiler.from_repo(Mx4World.repo())
		w.slot_table = WandCompiler.slots(Mx4World.repo(), w.item_tables)
		w.floor_index = 5
		w.run_floor = 5
		if form != &"orbs":
			assert_true(BuildSlots.take(w, Mx4World.item(w, StringName("gun_" + form))))
		var r := WorldReader.new(w)
		var events := AudioEvents.new()
		events.prime(r)
		var heard := []
		for tick in 60:
			w.step(Mx4World.frame(0, Mx4World.S if tick < 30 else 0))
			for req: Array in events.collect(r):
				heard.append(req[0])
		for cue: StringName in shots[form]:
			assert_has(heard, cue, "expected %s for %s" % [cue, form])
		if form == &"laser":
			assert_eq(heard.count(&"laser_fire"), 1, "holding through cooldown stays quiet")
		if form == &"wisps":
			assert_has(heard, &"wisp_fire")
		assert_eq(AudioEvents.CombatCues.impact(WorldReader.KIND_WARDEN, true, form), &"armor_hit")


func test_lance_field_tracks_charge_and_stops_on_release() -> void:
	var d: AudioDirector = add_child_autofree(AudioDirector.new())
	var w := Mx4World.world(&"gun", [&"gun_lance"])
	var r := WorldReader.new(w)
	d.attach(r, &"")
	Mx4World.run(w, 2, 0, Mx4World.S)
	d.sync(r)
	assert_false(d.holding(&"lance_draw"))
	Mx4World.run(w, 16, 0, Mx4World.S)
	d.sync(r)
	assert_true(d.holding(&"lance_draw"))
	var field: AudioStreamPlayer = d._held[&"lance_draw"]
	var gain := field.volume_db
	var pitch := field.pitch_scale
	Mx4World.run(w, 54, 0, Mx4World.S)
	d.sync(r)
	assert_gt(field.volume_db, gain)
	assert_gt(field.pitch_scale, pitch)
	Mx4World.run(w, 1)
	d.sync(r)
	assert_false(d.holding(&"lance_draw"))
	assert_has(d.played_log, &"lance_release")
