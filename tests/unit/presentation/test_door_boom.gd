extends GutTest
## v0.9.0 DS (owner C35: "the large impact or boom … is slightly late … move it a bit earlier"; Q19: "0.3 s earlier"):
## `boss_door_impact` starts AudioEvents.DOOR_IMPACT_LEAD_TICKS before the slab touches down, so the file's peak
## (about 0.3 s in) lands on the touchdown. It plays once, and nothing in the sim moves.


func _world() -> World:
	return RunLab.new(SharedContent.repo(), 8311, &"blade").floor_world()


func _press(w: World) -> void:
	w.step(InputFrame.new())
	w.actors.set_pos(0, w.floor_layout.boss_door_outside(0.8))
	w.vel = Vector2.ZERO
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	w.step(f)


func _impacts(cues: Array) -> int:
	var n := 0
	for c in cues:
		if c[0] == &"boss_door_impact":
			n += 1
	return n


func test_the_boom_starts_eighteen_ticks_before_the_slab_lands() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var a := AudioEvents.new()
	a.prime(r)
	_press(w)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPENING, "the press started the opening")
	var at := -1.0
	var total := 0
	for k in BossFlow.DOOR_OPEN_TICKS + 10:
		w.step(InputFrame.new())
		var n := _impacts(a.collect(r))
		if n > 0 and at < 0.0:
			at = r.boss_door_progress() * BossFlow.DOOR_OPEN_TICKS
		total += n
	assert_eq(total, 1, "the impact plays once")
	assert_almost_eq(
		at,
		float(BossFlow.DOOR_OPEN_TICKS - AudioEvents.DOOR_IMPACT_LEAD_TICKS),
		0.01,
		"it starts 18 ticks (0.3 s) before the slab is down"
	)


func test_a_door_never_pressed_stays_silent() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var a := AudioEvents.new()
	a.prime(r)
	var total := 0
	for k in 60:
		w.step(InputFrame.new())
		total += _impacts(a.collect(r))
	assert_eq(total, 0)


func test_boss_door_takes_over_the_mix_until_entry() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.attach(r, &"ruins")
	d.finish_warm()
	d.advance(3.0)
	var biome := d.ambience_player().volume_db
	assert_eq(d.music.current, &"ruins")
	var tracks := d.find_children("Music*", "AudioStreamPlayer", false, false)
	var deck := (
		tracks.filter(func(p: AudioStreamPlayer) -> bool: return p.playing)[0] as AudioStreamPlayer
	)
	var full := deck.volume_db
	_press(w)
	d.sync()
	d.advance(0.08)
	assert_true(deck.playing)
	assert_lt(deck.volume_db, full)
	d.advance(0.12)
	assert_false(deck.playing, "the score fades out within 200 ms")
	assert_eq(d.played_log.count(&"boss_door_opening"), 1)
	for k in BossFlow.DOOR_OPEN_TICKS + 2:
		w.step(InputFrame.new())
		d.sync()
		d.advance(1.0 / 60.0)
	assert_eq(d.played_log.count(&"boss_door_impact"), 1)
	var voices := d.find_children("Voice*", "AudioStreamPlayer", false, false)
	var door := voices.filter(func(p: AudioStreamPlayer) -> bool: return p.bus == &"BossDoor")
	assert_eq(door.size(), 2)
	for p: AudioStreamPlayer in door:
		assert_gt(p.volume_db, 6.0, "both cues have the boss-only boost")
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index("BossDoor")), &"Effects")
	d.advance(20.0)
	assert_eq(d.music.current, &"", "no timer restarts music while the doorway is open")
	assert_lt(d.ambience_player().volume_db, biome)
	for p: AudioStreamPlayer in tracks:
		assert_false(p.playing)
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	w.step(InputFrame.new())
	d.sync()
	d.advance(0.05)
	assert_eq(d.music.current, &"iron")
	d.advance(1.0)
	assert_almost_eq(d.ambience_player().volume_db, biome, 0.01)
