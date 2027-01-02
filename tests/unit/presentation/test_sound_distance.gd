extends GutTest

const HEAL := &"mender_heal"


func _listen(w: World) -> AudioDirector:
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.attach(WorldReader.new(w), &"")
	d.advance(2.0)
	d.played_log.clear()
	return d


func test_a_playing_voice_follows_distance_in_both_directions_without_drift() -> void:
	var w := CombatLab.world()
	w.actors.set_pos(0, Vector2.ZERO)
	var d := _listen(w)
	assert_true(d.play(&"rock_rumble", Vector2.ZERO))
	var voice := d._pool._panned[0]
	var dry := voice.volume_db
	var checkpoints := [1.0, 0.75, 0.5, 0.25, 0.0]
	for step in [0, 1, 2, 3, 4, 3, 2, 1, 0]:
		w.actors.set_pos(0, Vector2(10 + step * 5, 0))
		d.sync()
		var gain := db_to_linear(voice.volume_db - dry)
		assert_almost_eq(gain, checkpoints[step], 0.0001)
	assert_eq(d.played_log.count(&"rock_rumble"), 1)
	assert_true(voice.playing)
	d.detach()
	assert_false(voice.playing)


func test_out_of_range_never_uses_a_voice_cooldown_or_caption() -> void:
	var w := CombatLab.world()
	var d := _listen(w)
	d.captions_forced = 1
	var before := d.voices_busy()
	for meters in [30, 40, 100]:
		assert_false(d.play(&"spell_windup", w.player_pos() + Vector2(meters, 0)))
	assert_eq(d.voices_busy(), before)
	assert_eq(d.played_log.size(), 0)
	assert_eq(d.caption_text, "")
	assert_true(d.play(&"spell_windup", w.player_pos()))
	assert_true(d.play(&"ui_confirm", Vector2(200, 300)))


func _rooms() -> World:
	var w := CombatLab.world()
	w.floor_layout = FloorLayout.new()
	w.floor_layout.rooms.append(Rect2(-30, -10, 30, 20))
	w.floor_layout.rooms.append(Rect2(1, -10, 35, 20))
	w.actors.set_pos(0, Vector2(-1, 0))
	return w


func test_mender_is_the_source_even_when_the_ally_is_on_our_side_of_a_wall() -> void:
	var w := _rooms()
	var id := w.add_enemy(WorldReader.KIND_MENDER, Vector2(2, 0))
	var ally := w.add_enemy(WorldReader.KIND_CHARGER, Vector2(-2, 0))
	var d := _listen(w)
	w.emit_event(SimEvent.Kind.HEAL, id, id, ally, Vector2(-2, 0))
	d.sync()
	assert_false(d.played_log.has(HEAL), "close but in the adjacent room")
	assert_eq(d.voices_busy(), 0)
	d.advance(0.1)
	w.actors.set_pos(0, Vector2(3, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1, "enter while the beam is active")
	var p := d._pool._panned[0]
	assert_eq(SimPlane.to_sim(p.position), Vector2(2, 0))
	var dry := p.volume_db
	w.actors.set_pos(w.actors.index_of(id), Vector2(23, 0))
	d.sync()
	assert_eq(SimPlane.to_sim(p.position), Vector2(23, 0))
	assert_almost_eq(db_to_linear(p.volume_db - dry), 0.5, 0.0001)
	w.actors.set_pos(0, Vector2(-1, 0))
	d.sync()
	assert_lt(p.volume_db, -90.0, "leave mid-heal")
	w.actors.set_pos(0, Vector2(22, 0))
	d.sync()
	assert_almost_eq(p.volume_db, dry, 0.001)
	assert_eq(d.played_log.count(HEAL), 1, "never restarted")
	w.actors.dead[w.actors.index_of(id)] = 1
	d.sync()
	assert_false(p.playing, "the owner is gone")


func test_a_distant_healer_cannot_mute_a_nearby_one_or_replay_an_expired_heal() -> void:
	var w := _rooms()
	var away := w.add_enemy(WorldReader.KIND_MENDER, Vector2(2, 0))
	var near := w.add_enemy(WorldReader.KIND_MENDER, Vector2(-3, 0))
	var target := w.add_enemy(WorldReader.KIND_CHARGER, Vector2(1, 0))
	var d := _listen(w)
	for id in [away, near]:
		w.emit_event(SimEvent.Kind.HEAL, id, id, target, Vector2(1, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1)
	assert_eq(SimPlane.to_sim(d._pool._panned[0].position), Vector2(-3, 0))
	d.advance(1.0)
	w.actors.set_pos(0, Vector2(3, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1, "previous beam ended before entry")


func test_new_heal_wins_over_the_last_milliseconds_of_a_beam_on_room_entry() -> void:
	var w := _rooms()
	var old := w.add_enemy(WorldReader.KIND_MENDER, Vector2(2, 0))
	var fresh := w.add_enemy(WorldReader.KIND_MENDER, Vector2(6, 0))
	var ally := w.add_enemy(WorldReader.KIND_CHARGER, Vector2(4, 0))
	var d := _listen(w)
	w.emit_event(SimEvent.Kind.HEAL, old, old, ally, Vector2(4, 0))
	d.sync()
	d.advance(d.stream_for(HEAL).get_length() - 0.008)
	w.actors.set_pos(0, Vector2(3, 0))
	w.emit_event(SimEvent.Kind.HEAL, fresh, fresh, ally, Vector2(4, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1)
	assert_eq(SimPlane.to_sim(d._pool._panned[0].position), Vector2(6, 0))
	d.advance(0.1)
	assert_eq(d.mixer.active(HEAL, d._now), 1, "the fresh heal is still playing")
	assert_false(d.mixer.allows(d.cues[HEAL], d._now), "its full cooldown still applies")


func test_resuming_a_heal_preserves_its_remaining_cooldown_and_live_voice() -> void:
	var w := _rooms()
	var old := w.add_enemy(WorldReader.KIND_MENDER, Vector2(2, 0))
	var fresh := w.add_enemy(WorldReader.KIND_MENDER, Vector2(6, 0))
	var d := _listen(w)
	var cue: AudioCueDefinition = d.cues[HEAL]
	assert_false(d.play(HEAL, Vector2(2, 0), 1.0, 0.0, &"", old))
	d.advance(cue.cooldown_s - 0.05)
	w.actors.set_pos(0, Vector2(3, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1)
	assert_false(d.play(HEAL, Vector2(6, 0), 1.0, 0.0, &"", fresh))
	d.advance(0.06)
	assert_true(d.play(HEAL, Vector2(6, 0), 1.0, 0.0, &"", fresh))
	assert_eq(d.mixer.active(HEAL, d._now), 2, "both beams still sound")
	d.advance(0.25)
	assert_eq(d.mixer.active(HEAL, d._now), 1, "the original tail ended first")


func test_overlapping_late_heals_leave_a_voice_for_the_next_live_beam() -> void:
	var w := _rooms()
	var d := _listen(w)
	for x in [2, 4]:
		var at := Vector2(x, 0)
		var healer := w.add_enemy(WorldReader.KIND_MENDER, at)
		assert_false(d.play(HEAL, at, 1.0, 0.0, &"", healer))
		d.advance(0.06)
	d.advance(0.28)
	w.actors.set_pos(0, Vector2(3, 0))
	d.sync()
	assert_eq(d.played_log.count(HEAL), 1, "one tail on room entry")
	assert_eq(SimPlane.to_sim(d._pool._panned[0].position), Vector2(4, 0))
	var fresh := w.add_enemy(WorldReader.KIND_MENDER, Vector2(6, 0))
	assert_true(d.play(HEAL, Vector2(6, 0), 1.0, 0.0, &"", fresh))
	d.advance(0.35)
	d.sync()
	assert_eq(d.played_log.count(HEAL), 2, "no delayed replay")


func test_ordinary_and_boss_sources_can_share_a_recording_far_from_the_listener() -> void:
	var w := BossLab.world()
	var at := w.player_pos() + Vector2(40, 0)
	var i := BossLab.ready_boss(w, &"gatekeeper", at)
	var d := _listen(w)
	assert_false(d.play(&"boss_judge_echo", at))
	assert_true(d.play(&"boss_judge_echo", at, 1.0, 0.0, &"", SfxMixer.BOSS))
	var p := d._pool._panned[0]
	var db := p.volume_db
	BossLab.start(w, i, &"fist_slam")
	d.sync()
	assert_has(d.played_log, &"boss_telegraph_gatekeeper")
	assert_almost_eq(p.volume_db, db, 0.001, "arena voice keeps its authored level")
	assert_false(d.play(&"enemy_fire", at), "ordinary mobs still fade")


func test_secret_door_shares_an_impact_with_the_tower_but_obeys_distance() -> void:
	var w := CombatLab.world()
	var d := _listen(w)
	for cue: StringName in [&"boss_door_opening", &"timer_beep"]:
		assert_false(d.play(cue, w.player_pos() + Vector2(30, 0)))
		assert_true(d.play(cue, w.player_pos() + Vector2(8, 0)))
		assert_eq(d.played_log.count(cue), 1)
	assert_false(d._door_mixer._last.has(&"boss_door_opening"))
