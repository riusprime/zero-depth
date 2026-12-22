extends GutTest
## The audio director (v0.3.0 AU, L27): sim events and read-state edges map to the right cues, voices are limited,
## captions follow their setting, an override file replaces a cue, the ambience crossfades and telegraphs duck.
## Headless runs on the Dummy audio driver: these tests assert the cue ids the director chose, never what is heard.

const OVERRIDE_DIR := "user://audio_override"

var _nodes_added := 0


func _director() -> AudioDirector:
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.captions_forced = 0
	return d


func _cue(id: StringName, voices: int, cooldown: float) -> AudioCueDefinition:
	var c := AudioCueDefinition.new()
	c.id = id
	c.max_voices = voices
	c.cooldown_s = cooldown
	return c


func test_every_cue_loads_its_shipped_stream() -> void:
	var d := _director()
	assert_gt(d.cues.size(), 40, "the cue table loads from data/audio/cues")
	for id: StringName in d.cues:
		assert_not_null(d.stream_for(id), "%s has a stream" % id)


func test_the_mixer_limits_voices_and_drops_quick_repeats() -> void:
	var m := SfxMixer.new()
	var c := _cue(&"x", 2, 0.05)
	assert_true(m.allows(c, 0.0))
	m.note_play(c, 0.0, 1.0)
	assert_false(m.allows(c, 0.02), "inside the cooldown")
	assert_true(m.allows(c, 0.1))
	m.note_play(c, 0.1, 1.0)
	assert_false(m.allows(c, 0.2), "two voices already sound")
	assert_eq(m.active(&"x", 0.5), 2)
	assert_true(m.allows(c, 1.05), "the first voice ended")
	assert_eq(m.active(&"x", 1.05), 1)
	_check_combat_dynamics()


func _check_combat_dynamics() -> void:
	var m := SfxMixer.new()
	var shot := _cue(&"enemy_fire", 3, 0.1)
	shot.takes = 3
	var first := m.combat_gain(shot, 0.0, 1.0)
	assert_lt(m.combat_gain(shot, 0.0, 16.0), first - 12.0)
	m.note_play(shot, 0.0, 0.2)
	assert_lt(m.combat_gain(shot, 0.11, 1.0), first - 2.0)
	assert_eq(m.combat_gain(shot, 0.6, 1.0), first)
	var orb := _cue(&"bolt_fire", 3, 0.05)
	orb.takes = 3
	assert_eq(m.combat_gain(orb, 0.0, 1.0), first)
	m.note_play(orb, 0.0, 0.15)
	assert_lt(m.combat_gain(orb, 0.09, 1.0), m.combat_gain(shot, 0.09, 1.0) - 2.0)
	assert_eq(m.combat_gain(orb, 0.6, 1.0), first)
	assert_eq(m.combat_gain(_cue(&"boss_telegraph", 1, 0.1), 0.0, 30.0), 0.0)


func test_blade_swings_share_two_voices_and_accent_the_finisher() -> void:
	var d := _director()
	var swings: Array[StringName] = [
		&"blade_slash_1", &"blade_slash_2", &"blade_slash_3", &"blade_thrust", &"blade_spin"
	]
	assert_gt(d.cues[&"blade_slash_3"].volume_db, d.cues[&"blade_slash_1"].volume_db)
	assert_lt(d.cues[&"enemy_hit"].volume_db, d.cues[&"hit_taken"].volume_db)
	for id in swings:
		var cue: AudioCueDefinition = d.cues[id]
		assert_eq(cue.voice_group, &"blade_swing", "%s is in the swing group" % id)
		assert_eq(cue.max_voices, 2, "%s: two swing voices at most" % id)
		assert_lt(d.stream_for(id).get_length(), 0.45, "%s has a short tail" % id)
	var allowed := 0
	for k in 6:
		if d.play(swings[k % 3]):
			allowed += 1
		d.advance(0.031)
	assert_eq(allowed, 2, "alternating swing cues still stop at two voices")
	d.advance(0.5)
	assert_true(d.play(&"blade_slash_1"), "once they end, a swing plays again")


func test_the_director_drops_a_play_over_the_voice_limit() -> void:
	var d := _director()
	var limit: int = d.cues[&"enemy_hit"].max_voices
	var allowed := 0
	for k in limit + 2:
		if d.play(&"enemy_hit"):
			allowed += 1
		d.advance(0.031)  # past the cooldown, well inside the sound
	assert_eq(allowed, limit)
	assert_false(d.play(&"no_such_cue"))
	_check_horde_budgets()


func test_damage_kill_and_guard_events_pick_their_cues() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	var charger := w.actors.index_of(w.add_enemy(WorldReader.KIND_CHARGER, Vector2(6, 0)))
	w.actors.invuln[charger] = 0
	var me := w.actors.ids[0]
	ev.prime(r)
	Damage.hit(w, charger, 1, me, me, 0, SimEvent.TAG_PROJECTILE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"bolt_hit")
	Damage.hit(w, charger, 1, me, me, 0, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"enemy_hit")
	Damage.hit(w, charger, 999, me, me, 0, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"enemy_death_charger")
	Damage.hit(w, 0, 5, 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	assert_has(_ids(ev.collect(r)), &"hit_taken")


func test_a_swing_plays_its_slash_once() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var heard: Array = []
	w.step(InputFrame.make(Vector2i.ZERO, 0, 300, 0, InputFrame.PRIMARY))
	heard.append_array(_ids(ev.collect(r)))
	for k in 5:
		w.step(InputFrame.new())
		heard.append_array(_ids(ev.collect(r)))
	assert_eq(heard.count(&"blade_slash_1"), 1, "the first slash, once: %s" % [heard])


func test_swing_and_attack_cue_tables() -> void:
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_RIGHT_TO_LEFT, 0), &"blade_slash_1")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_LEFT_TO_RIGHT, 1), &"blade_slash_2")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_RIGHT_TO_LEFT, 2), &"blade_slash_3")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_THRUST, 2), &"blade_thrust")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SPIN, 3), &"blade_spin")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_SLAM_RING), &"boss_slam")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_RAIL), &"boss_laser")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_BARRAGE), &"boss_mortar")
	for k: int in AudioEvents.BOSS_FLAVOUR:
		assert_true(
			ResourceLoader.exists("res://data/audio/cues/%s.tres" % AudioEvents.BOSS_FLAVOUR[k])
		)
	for k: int in AudioEvents.DEATHS:
		assert_true(ResourceLoader.exists("res://data/audio/cues/%s.tres" % AudioEvents.DEATHS[k]))


func test_a_boss_windup_plays_the_warning_and_its_flavour() -> void:
	var w := BossLab.world()
	var r := WorldReader.new(w)
	var i := BossLab.ready_boss(w, &"gatekeeper", Vector2(6, 0))
	var ev := AudioEvents.new()
	ev.prime(r)
	BossLab.start(w, i, &"fist_slam")
	var heard: Array = []
	for k in 240:
		w.step(InputFrame.new())
		heard.append_array(_ids(ev.collect(r)))
		if heard.has(&"gate_slam"):
			break
	assert_has(heard, &"boss_telegraph")
	assert_has(heard, &"boss_telegraph_gatekeeper")
	assert_has(heard, &"gate_slam", "the slam lands with its sound")


func test_low_hp_beats_a_heartbeat() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	w.actors.hp[0] = r.player_max_hp() * 2 / 10
	var beats := 0
	for k in AudioEvents.HEARTBEAT_TICKS * 2:
		beats += _ids(ev.collect(r)).count(&"low_hp_heartbeat")
	assert_eq(beats, 2)
	w.actors.hp[0] = r.player_max_hp()
	assert_does_not_have(_ids(ev.collect(r)), &"low_hp_heartbeat")


func test_captions_follow_their_setting() -> void:
	var d := _director()
	var p := ProfileStore.new("")
	d.setup(p)
	d.captions_forced = -1
	assert_eq(GameSettings.get_value(p, "captions"), "off", "captions are off by default")
	d.play(&"portal_open")
	assert_eq(d.caption_text, "", "no caption while off")
	GameSettings.set_value(p, "captions", "on")
	d.advance(2.0)
	d.play(&"low_hp_heartbeat")
	assert_eq(d.caption_text, tr(&"CAPTION_LOW_HP"))
	assert_ne(d.caption_text, "CAPTION_LOW_HP", "the key is translated")
	d.advance(AudioDirector.CAPTION_S + 0.1)
	assert_eq(d.caption_text, "", "it times out")
	d.play(&"ui_move")
	assert_eq(d.caption_text, "", "a menu tick has no caption")


func test_a_boss_telegraph_ducks_the_world_sounds() -> void:
	var d := _director()
	var bus := AudioServer.get_bus_index("SFX")
	assert_gte(bus, 0, "the SFX bus exists")
	d.play(&"boss_telegraph")
	d.advance(0.1)
	d.advance(0.1)
	assert_lt(AudioServer.get_bus_volume_db(bus), -1.0, "ducked")
	d.advance(3.0)
	d.advance(0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), 0.0, 0.01, "back up")


func test_ambience_loops_and_crossfades_on_a_floor_change() -> void:
	var d := _director()
	d.set_ambience(&"ruins")
	var first := d.ambience_player()
	assert_true(first.stream is AudioStreamWAV)
	assert_ne((first.stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED, "it loops")
	d.advance(AudioDirector.AMBIENCE_FADE_S + 0.1)
	assert_almost_eq(first.volume_db, d.cues[&"ruins"].volume_db, 0.01, "faded in")
	d.set_ambience(&"night_rocks")
	var second := d.ambience_player()
	assert_ne(second, first, "the next biome fades in on the other player")
	d.advance(AudioDirector.AMBIENCE_FADE_S * 0.5)
	assert_lt(first.volume_db, d.cues[&"ruins"].volume_db, "the old loop is fading out")
	assert_gt(second.volume_db, AudioDirector.SILENT_DB, "the new loop is fading in")
	d.set_ambience(&"night_rocks")
	assert_eq(d.ambience_player(), second, "the same biome keeps playing")
	d.set_ambience(&"")
	assert_eq(d.ambience_id(), &"")


func test_an_override_file_replaces_the_shipped_sound() -> void:
	DirAccess.make_dir_recursive_absolute(OVERRIDE_DIR)
	var path := OVERRIDE_DIR + "/seekers_fire.wav"
	if FileAccess.file_exists(path):
		pending("A local Seekers override already exists")
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(_tiny_wav(4410))
	f.close()
	var d := _director()
	var s := d.stream_for(&"seekers_fire")
	assert_true(s is AudioStreamWAV)
	assert_almost_eq(s.get_length(), 0.1, 0.01, "the override's length, not the shipped file's")
	for k in 4:
		assert_eq(d._bank.next_take(&"seekers_fire", d.cues[&"seekers_fire"]), s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_null(AudioStreamBank.override_stream(&"seekers_fire"), "gone again")


func _ids(reqs: Array) -> Array:
	return reqs.map(func(q: Array) -> StringName: return q[0])


## A silent mono 16-bit 44.1 kHz WAV of n frames.
static func _tiny_wav(n: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_data("RIFF".to_ascii_buffer())
	b.put_32(36 + n * 2)
	b.put_data("WAVEfmt ".to_ascii_buffer())
	b.put_32(16)
	b.put_16(1)
	b.put_16(1)
	b.put_32(44100)
	b.put_32(88200)
	b.put_16(2)
	b.put_16(16)
	b.put_data("data".to_ascii_buffer())
	b.put_32(n * 2)
	var zeros := PackedByteArray()
	zeros.resize(n * 2)
	b.put_data(zeros)
	return b.data_array


func test_heat_edges_ask_for_their_sounds_once() -> void:
	var cool := {"tier_tick": -1, "overheat_tick": -1, "vent_tick": -1, "tier": 0}
	assert_eq(AudioEvents._heat_edges({}), [-1, -1, -1, 0], "no heat: no edges")
	assert_eq(AudioEvents._heat_edges(cool), [-1, -1, -1, 0])
	var hot := {"tier_tick": 120, "overheat_tick": -1, "vent_tick": -1, "tier": 1}
	assert_eq(AudioEvents._heat_edges(hot), [120, -1, -1, 1])


func test_perfect_vent_has_its_own_original_lower_chime() -> void:
	var w := World.new(5, PlayerTable.starting_values())
	Heat.enable(w, HeatTable.new())
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	events.prime(reader)
	Heat.add(w, w.heat.table.perfect_vent_milli)
	assert_true(Heat.vent(w))
	var heard := events.collect(reader)
	assert_has(heard, [&"dash_refund", null, 0.8])
	assert_does_not_have(_ids(heard), &"combo_unlock")
	assert_does_not_have(_ids(events.collect(reader)), &"dash_refund")


## v0.9.5 SS: the Fortune shrine has its own cues: a fail cracks (gamble_fail, no longer Vent's click), a win chimes.
func test_the_gamble_shrine_fail_and_win_have_their_own_cues() -> void:
	var w := World.new(5, PlayerTable.starting_values())
	w.gamble_id = w.take_root()
	w.gamble_pos = Vector2(0.8, 0)
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	w.shards = 100
	w.gamble_table.fail_permille = 1000
	w.input_buffer[3] = 1
	assert_false(Gamble.interact(w), "this use fails")
	var heard := _ids(ev.collect(r))
	assert_has(heard, &"gamble_fail")
	assert_does_not_have(heard, &"vent_cold", "no longer Vent's click")
	w.gamble_table.fail_permille = 0
	w.input_buffer[3] = 1
	w.tick += 1
	assert_true(Gamble.interact(w), "this use wins")
	heard = _ids(ev.collect(r))
	assert_has(heard, &"gamble_win")
	assert_does_not_have(_ids(ev.collect(r)), &"gamble_win", "once")


func _count_node(_n: Node) -> void:
	_nodes_added += 1


func test_every_cue_is_loaded_before_a_floor_starts() -> void:
	var d := _director()
	d.finish_warm()
	for id: StringName in d.cues:
		assert_true(d._bank._streams.has(id), "%s is in the bank before any play" % id)
	assert_true(d._bank.all_loaded())
	var cue: AudioCueDefinition = d.cues[&"seekers_fire"]
	assert_eq(cue.takes, 3)
	var previous: AudioStream
	for cycle in 5:
		var takes := {}
		for k in cue.takes:
			var take := d._bank.next_take(cue.id, cue)
			assert_not_null(take)
			assert_ne(take, previous, "no repeat across shuffle boundaries")
			takes[take] = true
			previous = take
		assert_eq(takes.size(), cue.takes)
		assert_has(takes, d.stream_for(cue.id))
	_check_orb_repeats(d)


func _check_orb_repeats(d: AudioDirector) -> void:
	var m := SfxMixer.new()
	for id: StringName in [&"bolt_fire", &"bolt_hit"]:
		var cue: AudioCueDefinition = d.cues[id]
		assert_gt(cue.repeat_takes, 1)
		assert_false(m.is_repeat(cue, 0.0))
		var opening := {}
		for i in cue.takes - cue.repeat_takes:
			opening[d._bank.next_take(id, cue)] = true
		assert_eq(opening.size(), 3)
		m.note_play(cue, 0.0, 0.194)
		var first_repeat := m.combat_gain(cue, 0.15, 0.0)
		var prev: AudioStream
		for cycle in 2:
			var playing := {}
			for i in cue.repeat_takes:
				var now := (cycle * cue.repeat_takes + i + 1) * 0.15
				assert_true(m.is_repeat(cue, now))
				var clip := d._bank.next_take(id, cue, m.is_repeat(cue, now))
				assert_not_null(clip)
				assert_false(opening.has(clip))
				assert_ne(clip, prev)
				prev = clip
				playing[clip] = true
				m.note_play(cue, now, clip.get_length())
			assert_eq(playing.size(), cue.repeat_takes)
		var held := (2 * cue.repeat_takes + 1) * 0.15
		assert_almost_eq(m.combat_gain(cue, held, 0.0), first_repeat - 3.0, 0.001)
		assert_false(m.is_repeat(cue, 2.0))
		assert_has(opening, d._bank.next_take(id, cue, m.is_repeat(cue, 2.0)))
		m.note_play(cue, 2.0, 0.194)
		assert_almost_eq(m.combat_gain(cue, 2.15, 0.0), first_repeat, 0.001)


func test_200_sounds_play_on_the_pool_and_make_no_nodes() -> void:
	var d := _director()
	d.finish_warm()
	var ids: Array[StringName] = []
	for id: StringName in d.cues:
		if d.cues[id].kind == &"sfx":
			ids.append(id)
	ids.sort()
	var size := d.voice_pool_size()
	assert_gt(size, 0, "the pool is built when the director enters the tree")
	get_tree().node_added.connect(_count_node)
	_nodes_added = 0
	var played := 0
	for k in 200:
		var at: Variant = Vector2(k % 9, -(k % 4)) if k % 3 != 0 else null
		if d.play(ids[k % ids.size()], at):
			played += 1
		d.hold(&"laser_loop", k % 50 < 25)
		if k % 10 == 9:
			d.advance(0.04)
	get_tree().node_added.disconnect(_count_node)
	assert_gt(played, 100, "most of the plays were allowed")
	assert_eq(_nodes_added, 0, "no node is made per sound once the director is up")
	assert_eq(d.voice_pool_size(), size, "the pool keeps its players")
	assert_lte(d.voices_busy(), size)


func test_a_full_pool_takes_the_voice_that_ends_soonest() -> void:
	var pool := AudioVoicePool.new()
	var parent := Node.new()
	add_child_autofree(parent)
	var cues := {&"a": _cue(&"a", 2, 0.0)}
	pool.build(parent, cues)
	assert_eq(pool.size(), 4, "two screen-wide and two panned players for one two-voice cue")
	var s := AudioStreamWAV.new()
	assert_true(pool.start(s, 0.0, 1.0, &"Master", false, Vector3.ZERO, 0.0, 1.0))
	assert_true(pool.start(s, 0.0, 1.0, &"Master", false, Vector3.ZERO, 0.0, 3.0))
	assert_true(pool.start(s, 0.0, 1.0, &"Master", false, Vector3.ZERO, 0.5, 2.0), "a third steals")
	assert_eq(pool.busy(0.5), 2, "still two players: the one ending at 1 s was taken")
	assert_eq(pool.busy(2.6), 1, "the 3 s sound plays on; the stolen slot ends at 2.55 s")


func test_the_heat_hiss_rises_with_the_last_tenth_of_heat_and_stops_when_paused() -> void:
	var d := _director()
	assert_not_null(d.cues.get(&"heat_hiss"), "the cue exists")
	assert_not_null(d.stream_for(&"heat_hiss"), "and its placeholder file")
	d.set_heat_hiss(0.0)
	assert_false(d.holding(&"heat_hiss"), "cool: silent")
	d.set_heat_hiss(0.1)
	assert_true(d.holding(&"heat_hiss"))
	var p: AudioStreamPlayer = d._held[&"heat_hiss"]
	var low_db := p.volume_db
	var low_pitch := p.pitch_scale
	d.set_heat_hiss(1.0)
	assert_gt(p.volume_db, low_db, "louder")
	assert_gt(p.pitch_scale, low_pitch, "and higher")
	assert_lt(p.volume_db, -15.0, "but quiet under the mix")
	d.paused_source = func() -> bool: return true
	d.advance(0.1)
	assert_false(d.holding(&"heat_hiss"), "paused: stopped")
	d.set_heat_hiss(0.0)
	assert_false(d.holding(&"heat_hiss"), "overheated or vented: stopped")


func test_materials_and_biome_deaths_follow_the_enemy_that_was_hit() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	var cases := {
		WorldReader.KIND_RUBBLE_WARDEN: [&"rock_hit", &"enemy_death_rubble_warden"],
		WorldReader.KIND_FROST_SPITTER: [&"ice_hit", &"enemy_death_frost_spitter"],
		WorldReader.KIND_LENS_DRONE: [&"armor_hit", &"enemy_death_lens_drone"]
	}
	for kind: int in cases:
		var i := w.actors.index_of(w.add_enemy(kind, Vector2(4, 0)))
		events.prime(reader)
		var id := w.actors.ids[i]
		var at := w.actors.pos(i)
		var d := w.emit_event(SimEvent.Kind.DAMAGE, 1, 1, id, at)
		d.tags = SimEvent.TAG_PROJECTILE
		w.emit_event(SimEvent.Kind.KILL, 1, 1, id, at)
		var ids := _ids(events.collect(reader))
		assert_has(ids, cases[kind][0])
		assert_has(ids, cases[kind][1])
		assert_false(_ids(events.collect(reader)).has(cases[kind][1]))


func _check_horde_budgets() -> void:
	var director := _director()
	assert_true(director.play(&"rock_hit"))
	assert_true(director.play(&"ice_hit"))
	assert_false(director.play(&"armor_hit"))
	for id: StringName in [
		&"enemy_death_needle",
		&"enemy_death_warden",
		&"enemy_death_swarmer",
		&"enemy_death_scrap_hound"
	]:
		assert_true(director.play(id))
	assert_false(director.play(&"enemy_death_dust_mite"))
	director.advance(0.75)
	assert_true(director.play(&"armor_hit"))
	assert_true(director.play(&"enemy_death_dust_mite"))
