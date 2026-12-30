extends GutTest

const S := AbyssState.Mode
const M := AbyssState.Move

var _w: World
var _i := -1
var _z: AbyssState
var _reader: WorldReader
var _events: AudioEvents


func before_each() -> void:
	_w = BossLab.world()
	_i = BossLab.ready_boss(_w, &"heart_of_the_abyss", Vector2(6, 0))
	_z = _w.boss_fight.abyss
	_z.shift(S.IDLE, 48)
	_reader = WorldReader.new(_w)
	_events = AudioEvents.new()
	_events.prime(_reader)


func _one(id: StringName, amount := 0) -> Array:
	_z.cue(_w, id, _z.center, amount)
	return _events.collect(_reader)


func test_the_five_tells_have_independent_launches_and_no_generic_sting() -> void:
	for key in 5:
		var step := _one(&"abyss_charge", key)
		assert_eq(step.size(), 1)
		assert_eq(step[0][0], AbyssCues.DRAW[key])
		assert_eq(_events.collect(_reader).size(), 0, "holding a tick is silent")
		var launch := _one(&"abyss_fire", key)
		if key == M.WELLS:
			assert_eq(launch.size(), 0, "wells open individually")
			var point := _one(&"abyss_well")
			assert_eq(point[0], [&"abyss_well", _z.center, 1.0])
		else:
			assert_eq(launch[0][0], AbyssCues.FIRE[key])
	_w.bosses.phase[BossAi.entry_of(_w, _i)] = 2
	assert_eq(_one(&"abyss_rupture", 2), [[&"abyss_rupture", null, 0.92]])
	_w.emit_event(SimEvent.Kind.BOSS_DEFEATED, _z.actor_id, _z.actor_id, _z.actor_id, _z.center)
	assert_eq(_events.collect(_reader), [], "no second generic death")


func test_pitch_follows_progress_instead_of_compass_order_after_continue() -> void:
	AbyssAnchors.begin(_w, _i, _z)
	assert_eq(_events.collect(_reader), [[&"abyss_consume", null, 1.0]])
	assert_eq(_one(&"abyss_anchor", 3)[0][2], 1.0)
	_z.broken = 8
	_events.prime(_reader)
	assert_eq(_events.collect(_reader), [])
	assert_eq(_one(&"abyss_core", 3)[0][2], 1.0)
	assert_eq(_one(&"abyss_anchor", 0)[0][2], AbyssCues.NOTES[1])
	_z.broken = 9
	_z.consumed = 8
	_events.prime(_reader)
	assert_eq(_one(&"abyss_core", 0)[0][2], AbyssCues.NOTES[1])
	var tick := 0.0
	for remaining in [3, 2, 1]:
		var rate: float = _one(&"abyss_countdown", remaining)[0][2]
		assert_gt(rate, tick)
		tick = rate


func test_victory_has_a_quiet_gap_and_a_shorter_repeat() -> void:
	for first in [true, false]:
		_z.first_clear = first
		var one := _one(&"abyss_victory", int(first))
		var id := &"abyss_collapse" if first else &"abyss_fold"
		assert_eq(one[0][0], id)
		var clip := load("res://assets/audio/sfx/%s.wav" % id) as AudioStream
		assert_lt(clip.get_length(), _z.burst_tick() / 60.0 - 0.21)
		assert_eq(_one(&"abyss_burst"), [[&"abyss_burst", null, 1.0]])
		assert_eq(_one(&"abyss_gift", int(first)).size(), int(first))


func test_beam_lock_stream_cancel_retries_pause_and_detach() -> void:
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	director.captions_forced = 1
	_z.attack = M.RAY
	_z.shift(S.CHARGE, 90)
	director.attach(_reader, &"void")
	assert_true(director.holding(AbyssCues.FOCUS))
	assert_true(director.holding(AbyssCues.HEART))
	var focus: AudioStreamPlayer = director.get_node("Held_abyss_focus")
	var low := focus.pitch_scale
	_z.shift(S.TARGET, 48)
	_z.age = 33
	director.sync()
	assert_gt(focus.pitch_scale, low)
	_z.shift(S.LOCK, 30)
	_z.cue(_w, &"abyss_lock", _z.center, M.RAY)
	director.sync()
	assert_eq(director.caption_text, tr("CAPTION_ABYSS_LOCK"))
	assert_false(director.holding(AbyssCues.STREAM))
	_z.shift(S.FIRE, 120)
	director.sync()
	assert_false(director.holding(AbyssCues.FOCUS))
	assert_true(director.holding(AbyssCues.STREAM))
	AbyssAnchors.begin(_w, _i, _z)
	director.sync()
	assert_false(director.holding(AbyssCues.STREAM))
	assert_true(director.holding(AbyssCues.PULL))
	var pull: AudioStreamPlayer = director.get_node("Held_abyss_pull")
	var full := pull.volume_db
	_z.consumed = 8
	director.sync()
	assert_lt(pull.volume_db, full)
	director.paused_source = func() -> bool: return true
	director.advance(0.06)
	assert_true(pull.stream_paused)
	director.paused_source = Callable()
	director.advance(0.06)
	assert_false(pull.stream_paused)
	director.detach()
	director.advance(1.0)
	for bed in AbyssCues.BEDS:
		assert_false(director.holding(bed), str(bed))


func test_music_swaps_arrangements_on_rupture_and_leaves_silence_for_collapse() -> void:
	_z.cycle = 0  # Legacy openings keep the heartbeat and music at their original volume.
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	director.attach(_reader, &"void")
	director.finish_warm()
	var music := director.music
	for n in 3:
		_z.phase = n
		_z.shift(S.IDLE if n == 0 else S.RUPTURE, 240)
		music.advance(3.0, _reader, false, 0.0)
		assert_eq(music.current, music.HEART[n])
		var deck: AudioStreamPlayer = music._players[music._active]
		assert_true(deck.playing)
		assert_eq(deck.bus, &"Music")
		assert_true((deck.stream as AudioStreamOggVorbis).loop)
		assert_almost_eq(deck.stream.get_length(), 72.0, 0.02)
		if n < 2:
			var loud := deck.volume_db
			AbyssAnchors.begin(_w, _i, _z)
			music.advance(0.5, _reader, false, 0.0)
			assert_almost_eq(deck.volume_db, loud - 6.0, 0.05)
			assert_eq(music.current, music.HEART[n])
	_z.shift(S.VICTORY, 180)
	music.advance(0.25, _reader, false, 0.0)
	assert_eq(music.current, &"")
	for p in music._players:
		assert_false(p.playing)
	_z.shift(S.CLEARED, 0)
	_w.actors.dead[_i] = 1
	music.advance(3.0, _reader, false, 0.0)
	assert_eq(music.current, &"starfall")
	director.detach()


func test_core_alarm_silent_window_and_accelerating_final_pull() -> void:
	assert_eq(_one(&"abyss_rift")[0][0], &"abyss_well")
	assert_eq(_one(&"abyss_crack")[0][0], &"abyss_core")
	assert_eq(_one(&"abyss_threat")[0][0], &"abyss_countdown")
	_z.shift(S.RUPTURE, 540)
	for key in AbyssCues.BEDS:
		assert_eq(AbyssCues.bed(_reader.abyss_sound(), key), Vector2.ZERO)
	_z.shift(S.IDLE, AbyssSiege.FOLD)
	_z.trial = AbyssState.Trial.COLLAPSE
	var early := AbyssCues.bed(_reader.abyss_sound(), AbyssCues.PULL)
	_z.age = 120
	var late := AbyssCues.bed(_reader.abyss_sound(), AbyssCues.PULL)
	assert_gt(late.x, early.x)
	assert_gt(late.y, early.y)
	_z.age = AbyssSiege.SWALLOW
	assert_eq(AbyssCues.bed(_reader.abyss_sound(), AbyssCues.PULL), Vector2.ZERO)
