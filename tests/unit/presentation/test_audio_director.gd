extends GutTest
## The audio director (v0.3.0 AU, L27): voices are limited,
## captions follow their setting, an override file replaces a cue, the ambience crossfades and telegraphs duck.
## Headless runs on the Dummy audio driver: these tests assert the cue ids the director chose, never what is heard.

const OVERRIDE_DIR := "user://audio_override"
const Hero := preload("res://src/app/character_trial/hero_world.gd")
const Fixtures := preload("res://src/app/character_trial/machines.gd")

var _nodes_added := 0


func _director() -> AudioDirector:
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.captions_forced = 0
	return d


func test_boss_captions_remain_above_heat_and_vent() -> void:
	var d := _director()
	d.captions_forced = 1
	var panel := d._caption_layer.get_node("CaptionPanel") as PanelContainer
	var heat := HeatMeter.new()
	add_child_autofree(heat)
	d.show_caption(&"CAPTION_LOW_HP")
	await wait_process_frames(2)
	assert_true(panel.is_visible_in_tree())
	assert_lt(panel.get_global_rect().end.y, heat.get_global_rect().position.y)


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


func test_sentry_shot_is_short_and_repeated_turrets_share_a_quieter_voice() -> void:
	var d := _director()
	var w := Hero.new(5, PlayerTable.new())
	var fixtures := Fixtures.new()
	add_child_autofree(fixtures)
	fixtures.world = w
	fixtures.audio = d
	fixtures._first_unseen = w.tick
	var at := Vector2(1.0, 0.0)
	var sentry := WorkshopDevice.new(at)
	sentry.manual = true
	w.machine.aim = at + Vector2.UP * 5.0
	var stream := d.stream_for(&"sentry_fire")
	assert_not_null(stream)
	if stream == null:
		return
	assert_almost_eq(stream.get_length(), 0.096, 0.008)
	w.machine._sentry(w, sentry)
	w.tick += 1
	fixtures._one_shots()
	fixtures._one_shots()
	assert_eq(d.played_log.count(&"sentry_fire"), 1, "one real shot sounds once")
	var first := d._pool._panned[0]
	assert_same(first.stream, stream)
	assert_eq(first.position, SimPlane.to_3d(at, 0.5))
	var opening_db := first.volume_db

	d.advance(8.0 / SimTick.TICKS_PER_SECOND)
	w.tick += 7
	for i in 4:
		sentry.pos = at + Vector2(0, i)
		w.machine._sentry(w, sentry)
	w.tick += 1
	fixtures._one_shots()
	assert_eq(d.played_log.count(&"sentry_fire"), 2, "four simultaneous shots share one cue")
	assert_eq(d.mixer.active(&"sentry_fire", d._now), 1)
	var repeat := d._pool._panned[1]
	assert_same(repeat.stream, stream)
	assert_lt(repeat.volume_db, opening_db - 4.0, "fast repeats step back in the mix")
	assert_almost_eq(SfxMixer.world_gain(16.0), 0.7, 0.001)

	d.advance(1.0)
	w.flash(at, 0.08, &"rivet", at + Vector2.RIGHT)
	w.tick += 1
	fixtures._one_shots()
	assert_eq(d.played_log.count(&"sentry_fire"), 2, "the bomb's rivet flash keeps its own audio")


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
	var first := m.combat_gain(shot, 0.0)
	assert_eq(SfxMixer.world_gain(30.0), 0.0)
	m.note_play(shot, 0.0, 0.2)
	assert_lt(m.combat_gain(shot, 0.11), first - 2.0)
	assert_eq(m.combat_gain(shot, 0.6), first)
	var orb := _cue(&"bolt_fire", 3, 0.05)
	orb.takes = 3
	assert_eq(m.combat_gain(orb, 0.0), first)
	m.note_play(orb, 0.0, 0.15)
	assert_lt(m.combat_gain(orb, 0.09), m.combat_gain(shot, 0.09) - 2.0)
	assert_eq(m.combat_gain(orb, 0.6), first)
	assert_eq(m.combat_gain(_cue(&"boss_telegraph", 1, 0.1), 0.0), 0.0)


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
	for k in 13:
		d.advance(1.0 / 60.0)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), 0.0, 0.01, "clear before impact")


func test_each_additional_body_recedes_even_if_species_differ() -> void:
	var m := SfxMixer.new()
	var d := _director()
	var first: AudioCueDefinition = d.cues[&"enemy_death_needle"]
	var second: AudioCueDefinition = d.cues[&"enemy_death_dim_needle"]
	var level := m.combat_gain(first, 0.0)
	m.note_play(first, 0.0, 0.5)
	assert_lt(m.combat_gain(second, 0.0), level - 3.0)
	assert_eq(m.combat_gain(second, 0.5), level)
	var reader := WorldReader.new(CombatLab.world())
	d.attach(reader, &"")
	for id: StringName in [&"enemy_rush", &"drone_blast", &"enemy_crush", &"ice_crush"]:
		d.advance(2.0)
		assert_true(d.play(id, reader.player_pos() + Vector2(18, 0)))
		var db := d._pool._panned[0].volume_db - d._pool._dry_db[0]
		assert_almost_eq(db_to_linear(db), 0.6, 0.001)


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


func test_the_void_loop_recedes_during_fights_and_restores_at_the_exit() -> void:
	var d := _director()
	var w := FightLab.floor_world(51, 1)
	var reader := WorldReader.new(w)
	w.tick = 100
	d.attach(reader, &"void")
	d.sync()
	d.advance(2.0)
	var bed := d.ambience_player()
	assert_not_null(bed.stream)
	assert_ne((bed.stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED)
	var volume := bed.volume_db
	w.boss_flow.state = BossFlow.State.FIGHT
	d.sync()
	d.advance(2.0)
	assert_lt(bed.volume_db, volume - 4.0)
	PurpleRunes.earn(w)
	w.boss_flow.state = BossFlow.State.OPEN
	w.boss_flow.opened_tick = 0
	for choice: int in [WorldReader.ROUTE_NORMAL, WorldReader.ROUTE_DEEP]:
		var pos := reader.portal_pos() if choice == 0 else reader.deep_portal_pos()
		w.actors.set_pos(0, pos + Vector2.UP * 1.53)
		d.sync()
		d.advance(2.0)
		var loop := ProximityLoops.CAT_GATE if choice == 0 else ProximityLoops.CAT_ABYSS
		assert_gt(d.proximity.gain_of(loop, 0), 0.4)
		assert_eq(reader.route_taken(), -1)
	assert_almost_eq(bed.volume_db, volume, 0.001)
	d.detach()
	assert_eq(d.proximity.audible(ProximityLoops.CAT_GATE), 0)
	assert_eq(d.proximity.audible(ProximityLoops.CAT_ABYSS), 0)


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
		var first_repeat := m.combat_gain(cue, 0.15)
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
		assert_almost_eq(m.combat_gain(cue, held), first_repeat - 3.0, 0.001)
		assert_false(m.is_repeat(cue, 2.0))
		assert_has(opening, d._bank.next_take(id, cue, m.is_repeat(cue, 2.0)))
		m.note_play(cue, 2.0, 0.194)
		assert_almost_eq(m.combat_gain(cue, 2.15), first_repeat, 0.001)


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
		assert_lte(d.voices_busy(), 10, "held, local and positional cues share the ten voices")
		if k % 10 == 9:
			d.advance(0.04)
	get_tree().node_added.disconnect(_count_node)
	assert_gt(played, 20, "voices turn over as tails expire")
	assert_lt(played, 200, "the limiter rejects excess sounds")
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
