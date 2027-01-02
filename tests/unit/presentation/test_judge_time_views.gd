extends GutTest
## The Clockwork Judge's time mechanics as the player sees them, each view built from WorldReader only:
## JudgeTimeViews (the cast, the wave's ring, the hour orbs and their clocks, the stopped gears on their walls'
## footprints, the slow fields), JudgeRewindViews (the Bell and all three patterns), AttackSlowHud
## (the loss and the pips won back), orb hints, sounds and cast clip. Nothing stays once the Judge is gone.

const DT := 1.0 / 60.0


func after_each() -> void:
	ViewPrefs.reduced_motion = false


func _i(w: World, aid: int) -> int:
	return w.actors.index_of(aid)


## A hushed fight in `phase` (the Judge at (6, 0), standing still). Returns [world, the Judge's id, a reader].
func _fight(phase: int, hero_at := Vector2(-6, 0), boss_at := Vector2(6, 0)) -> Array:
	var s := JudgeLab.fight(hero_at, boss_at)
	var w: World = s[0]
	JudgeLab.hush(w, s[1])
	JudgeLab.set_phase(w, s[1], phase)
	BossAi.table_of(w, _i(w, s[1])).speed = 0.0
	w.step(InputFrame.new())
	return [w, s[1], WorldReader.new(w)]


## The Time Wave cast and landed; the Bell and the fields kept out of the way.
func _wave(w: World, aid: int) -> void:
	w.boss_fight.time_bell_due = 1 << 29
	w.boss_fight.time_field_due = 1 << 29
	BossLab.start(w, _i(w, aid), &"time_wave")
	assert_not_null(JudgeLab.until_effect(w, &"time_wave", 95), "the wave lands")


func _time_view() -> JudgeTimeViews:
	var v := JudgeTimeViews.new()
	add_child_autofree(v)
	v.set_process(false)
	return v


func _rewind_view() -> JudgeRewindViews:
	var v := JudgeRewindViews.new()
	add_child_autofree(v)
	v.set_process(false)
	return v


func _kill(w: World, aid: int) -> void:
	var me := w.actors.ids[0]
	for k in 1200:  # through its gates: a hit never takes it past one
		var i := _i(w, aid)
		if i < 0:
			break
		Damage.hit(w, i, 1 << 24, me, me, w.take_root(), 0, w.player_pos(), w.actors.pos(i))
		w.step(InputFrame.new())
	assert_lt(_i(w, aid), 0, "the Judge is gone")


func test_the_cast_shows_then_the_ring_runs_out_and_the_orbs_lie() -> void:
	var s := _fight(0)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var view := _time_view()
	view.sync(r)
	view.advance(DT)
	assert_false(view.cast_shown(), "no cast yet")
	assert_eq(view.orbs_shown(), 0)
	w.boss_fight.time_bell_due = 1 << 29
	w.boss_fight.time_field_due = 1 << 29
	BossLab.start(w, _i(w, s[1]), &"time_wave")
	CombatLab.idle(w, 45)
	view.sync(r)
	view.advance(DT)
	assert_true(view.cast_shown(), "the dial and the closing ring through the cast")
	assert_false(view.wave_live(), "no ring before it lands")
	assert_not_null(JudgeLab.until_effect(w, &"time_wave", 60), "it lands")
	view.sync(r)
	view.advance(DT)
	assert_false(view.cast_shown(), "the cast is over")
	assert_true(view.wave_live(), "the ring leaves the Judge")
	var r0 := view.wave_radius()
	for k in 20:
		view.advance(DT)
	assert_gt(view.wave_radius(), r0 + 8.0, "running out across the room")
	for k in 60:
		view.advance(DT)
	assert_false(view.wave_live(), "and gone")
	var rows := r.boss_pickups()
	assert_eq(rows.size(), 3)
	assert_eq(view.orbs_shown(), 3, "an orb view per orb")
	for k in rows.size():
		assert_eq(view.orb_position(k), SimPlane.to_3d(rows[k]["centre"]), "orb %d on its spot" % k)
		assert_almost_eq(
			view.orb_dial_radius(k), float(rows[k]["radius"]), 0.001, "its dial the disc to touch"
		)


func test_an_orb_goes_when_taken_and_a_late_one_runs_down() -> void:
	var s := _fight(2)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var view := _time_view()
	_wave(w, s[1])
	view.sync(r)
	view.advance(DT)
	assert_eq(view.orbs_shown(), 3)
	assert_almost_eq(view.orb_hand_turn(0), 0.0, 0.05, "a fresh orb's hand at twelve")
	CombatLab.idle(w, 300)
	view.sync(r)
	view.advance(DT)
	assert_almost_eq(view.orb_hand_turn(0), PI, 0.1, "half its 10 s gone: the hand half-way round")
	var piece := BossPieceModels.get_piece(&"hour_clock", ["clock", "minute_hand"])
	assert_false(piece.is_empty(), "the owner's hour clock")
	var hand := view.orb_hand(0)
	assert_eq(hand.get_child_count(), 1, "its minute hand is a part of its own")
	var minute := hand.get_child(0) as MeshInstance3D
	assert_eq(minute.mesh, piece["parts"]["minute_hand"]["mesh"], "the owner's minute hand")
	assert_eq(hand.position, Vector3.ZERO, "turning about the dial's centre")
	var tip := hand.transform * minute.transform * minute.get_aabb().get_center()
	assert_lt(tip.y, 0.0, "half-way round, it points down")
	w.actors.set_pos(0, r.boss_pickups()[0]["centre"])
	w.step(InputFrame.new())
	view.sync(r)
	view.advance(DT)
	assert_eq(view.orbs_shown(), 2, "the one taken is gone")
	w.actors.set_pos(0, Vector2(-11, 11))
	CombatLab.idle(w, 320)
	view.sync(r)
	view.advance(DT)
	assert_eq(r.boss_pickups().size(), 0, "the others ran out")
	assert_eq(view.orbs_shown(), 0)


func test_each_gear_stands_on_its_walls_footprint_rises_and_sinks() -> void:
	var s := _fight(1)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var view := _time_view()
	_wave(w, s[1])
	view.sync(r)
	view.advance(DT)
	var gears: Array = r.boss_time()["gears"]
	assert_between(gears.size(), 3, 4, "the walls stand")
	assert_eq(view.gears_shown(), gears.size(), "a cog per wall")
	for k in gears.size():
		var g: Dictionary = gears[k]
		var fp := view.gear_footprint(k)
		var half: Vector2 = g["half"]
		assert_almost_eq(fp["centre"], g["centre"], Vector2(0.001, 0.001), "gear %d centred" % k)
		assert_almost_eq(fp["half"], half, Vector2(0.001, 0.001), "its strip the wall's size")
		assert_almost_eq(float(fp["yaw"]), SimPlane.yaw_of(int(g["angle"])), 0.001, "along it")
		assert_lt(float(fp["raised"]), half.x * 0.3, "just placed: still rising")
	CombatLab.idle(w, 60)
	view.sync(r)
	view.advance(DT)
	var hx: float = gears[0]["half"].x
	var top := hx * 0.6 / sqrt(0.84)
	assert_almost_eq(
		float(view.gear_footprint(0)["raised"]), top, 0.001, "risen: lower than the hero"
	)
	assert_lt(top, 1.7)
	for k in gears.size():
		var half: Vector2 = gears[k]["half"]
		assert_almost_eq(
			view.gear_footprint(k)["wheel"],
			half,
			Vector2(0.001, 0.001),
			"the cog as long and as thick"
		)
	CombatLab.idle(w, int(r.boss_time()["gears"][0]["left"]) - 9)
	view.sync(r)
	view.advance(DT)
	assert_eq(int(r.boss_time()["gears"][0]["left"]), 9)
	assert_lt(float(view.gear_footprint(0)["raised"]), hx * 0.5, "sinking in its last moments")
	CombatLab.idle(w, 10)
	view.sync(r)
	view.advance(DT)
	assert_eq(view.gears_shown(), 0, "gone with the wall")


func test_a_slow_field_is_its_radius_and_fades_with_its_life() -> void:
	var s := _fight(1)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var view := _time_view()
	w.boss_fight.time_bell_due = 1 << 29
	w.boss_fight.time_field_due = 1 << 29
	BossShotFields.place(w, s[1], BossAi.table_of(w, _i(w, s[1])).time.field, Vector2(0, 0))
	view.sync(r)
	view.advance(DT)
	assert_eq(view.fields_shown(), 1)
	assert_almost_eq(view.field_radius(0), 1.75, 0.001, "drawn at the radius that slows")
	assert_lt(view.field_alpha(0), 0.1, "fading in")
	CombatLab.idle(w, 30)
	view.sync(r)
	view.advance(DT)
	var full := view.field_alpha(0)
	assert_gt(full, 0.6, "there")
	CombatLab.idle(w, int(r.boss_shot_fields()[0]["left"]) - 20)
	view.sync(r)
	view.advance(DT)
	assert_lt(view.field_alpha(0), full * 0.5, "fading out over its last second")
	CombatLab.idle(w, 21)
	view.sync(r)
	view.advance(DT)
	assert_eq(view.fields_shown(), 0)


func test_reduced_motion_stills_the_gears_roll() -> void:
	var s := _fight(1)
	var w: World = s[0]
	var view := _time_view()
	_wave(w, s[1])
	ViewPrefs.reduced_motion = true
	view.sync(s[2])
	view.advance(DT)
	assert_gt(view.gears_shown(), 0)
	assert_eq(view._gear_wheels[0].rotation.z, 0.0, "it rises without turning")


func test_nothing_of_the_wave_stays_after_the_judge() -> void:
	var s := _fight(1)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var view := _time_view()
	_wave(w, s[1])
	BossShotFields.place(w, s[1], BossAi.table_of(w, _i(w, s[1])).time.field, Vector2(0, 0))
	view.sync(r)
	view.advance(DT)
	assert_gt(view.orbs_shown() + view.gears_shown() + view.fields_shown(), 6)
	_kill(w, s[1])
	view.sync(r)
	for k in 70:
		view.advance(DT)
	assert_eq(
		[view.orbs_shown(), view.gears_shown(), view.fields_shown(), view.cast_shown()],
		[0, 0, 0, false],
		"the orbs, the gears, the fields and the cast"
	)
	assert_false(view.wave_live())
	assert_eq(view.hold.count(), 0, "no pack effect held")
	assert_true(view.quiet, "and the view rests")


func test_the_judges_return_flashes_at_both_ends() -> void:
	var s := _fight(0)
	var w: World = s[0]
	var aid: int = s[1]
	var view := _rewind_view()
	view.sync(s[2])
	view.advance(DT)
	assert_eq(view.flashes_shown(), 0)
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, aid, aid, aid, Vector2(-6, 0))
	e.effect_id = &"judge_return"
	ViewPrefs.reduced_motion = true
	view.sync(s[2])
	view.advance(DT)
	assert_eq(view.flashes_shown(), 2, "where it stood and where it stands")
	assert_false(view.streak_shown(), "no streak with reduced motion")


func test_the_hud_shows_the_loss_and_a_pip_per_orb_won_back() -> void:
	var s := _fight(0)
	var w: World = s[0]
	var r: WorldReader = s[2]
	var hud := AttackSlowHud.new()
	add_child_autofree(hud)
	hud.sync(r)
	assert_false(hud.visible, "nothing taken: nothing shown")
	_wave(w, s[1])
	hud.sync(r)
	assert_true(hud.visible)
	assert_eq([hud.percent(), hud.pips(), hud.pips_won()], [75, 3, 0], "75 % lost, three hours")
	assert_true(hud.visible, "a clock and its pips, no words")
	for n in 3:
		w.actors.set_pos(0, r.boss_pickups()[0]["centre"])
		w.step(InputFrame.new())
		hud.sync(r)
		if n < 2:
			assert_eq([hud.percent(), hud.pips_won()], [75 - 25 * (n + 1), n + 1], "an orb back")
	assert_eq(r.boss_attack_slow(), 0)
	assert_false(hud.visible, "whole again: it hides")
	assert_eq(hud.pips(), 0)


func test_the_orbs_carry_hint_arrows_without_a_line() -> void:
	var s := _fight(0)
	var w: World = s[0]
	var r: WorldReader = s[2]
	_wave(w, s[1])
	var hints := ObjectiveHints.new()
	add_child_autofree(hints)
	var centre := hints.get_viewport().get_visible_rect().size * 0.5
	hints.project = func(sim: Vector2) -> Vector2: return centre + sim * 10.0
	hints.gate = func(_reason: StringName) -> bool: return true
	hints.sync(r)
	var orb := MechanicHints.JUDGE_ORB
	assert_eq(hints.shown().size(), 3, "one per orb")
	assert_true(hints.showing(orb, ObjectiveHints.PING), "on screen")
	hints.project = func(sim: Vector2) -> Vector2: return centre + sim * 1000.0
	hints.sync(r)
	assert_true(hints.showing(orb, ObjectiveHints.ARROW), "off screen: an arrow at the edge")
	assert_false(orb in MechanicHints.ALWAYS, "shown the first runs that meet it")


func test_the_sounds_borrow_cues_that_exist() -> void:
	var ids := [JudgeTimeCues.ORB_TAKEN]
	for effect: StringName in JudgeTimeCues.CUES:
		var e := SimEvent.new()
		e.effect_id = effect
		e.pos = Vector2(3, 4)
		var out := []
		assert_true(JudgeTimeCues.add(e, out), "%s has a cue" % effect)
		assert_eq(out.size(), 1)
		ids.append(out[0][0])
	for id: StringName in ids:
		assert_true(ResourceLoader.exists("res://data/audio/cues/%s.tres" % id), "cue %s" % id)
	var other := SimEvent.new()
	other.effect_id = &"time_field"
	assert_false(JudgeTimeCues.add(other, []), "a slow field has no sound")


func test_the_cast_plays_the_files_spread() -> void:
	var a := ClockworkJudgeAvatar.new()
	a.setup()
	add_child_autofree(a)
	a.set_process(false)
	assert_true(ClockworkJudgeClips.library().has(&"time_wave"), "a clip for the move")
	assert_eq(
		BossAnimator.clip_name_for(WorldReader.MOVE_TIME_WAVE, false, a.animator.clips),
		&"time_wave"
	)
	assert_true(a.animator.owner_has(&"time_wave"), "it plays the file's animation")


func test_the_pack_rows_name_the_owners_effect() -> void:
	var def := PackFx.shared_def()
	var k := def.row(JudgeTimeViews.ORB_ID)
	assert_gte(k, 0)
	assert_string_ends_with(def.scenes[k], "basic_area/basic_area_vfx_04.tscn", "Basic Area 04")
	for id: StringName in [
		JudgeTimeViews.FIELD_ID, JudgeTimeViews.CAST_ID, JudgeTimeViews.PULSE_ID
	]:
		assert_gte(def.row(id), 0, "%s is in the table" % id)


func _bell(kind: int) -> World:
	var s := JudgeLab.fight(Vector2(5, 0), Vector2.ZERO)
	var w: World = s[0]
	var i := _i(w, s[1])
	var phase := 2 if kind == BossRewind.FACES else 1
	JudgeLab.set_phase(w, s[1], phase)
	w.step(InputFrame.new())
	w.boss_fight.beat_k = 0 if kind == BossRewind.HAND else 2
	assert_true(BossRewind.begin_bell(w, i, phase))
	assert_eq(w.boss_fight.time_bell_pattern, kind)
	return w


func _show(w: World, view: JudgeRewindViews, age: int) -> Dictionary:
	var fs := w.boss_fight
	w.tick = fs.time_bell_from + _time_cast(w) + age
	var reader := WorldReader.new(w)
	view.sync(reader)
	view.advance(DT)
	return reader.boss_time()


func _time_cast(w: World) -> int:
	return BossAi.table_of(w, _i(w, w.boss_fight.time_boss)).time.bell_cast_ticks


func test_hand_arc_and_return_opening_match_the_sim_under_reduced_motion() -> void:
	var w := _bell(BossRewind.HAND)
	var view := _rewind_view()
	ViewPrefs.reduced_motion = true
	var state := _show(w, view, -60)
	assert_true(view.bell_shown())
	assert_false(view.hand_open())
	assert_true(view._blades[0].visible)
	assert_false(view._blades[1].visible)
	assert_eq(SimPlane.to_sim(view._hand.position), state["pivot"])
	var theta := float(view._hand_mat.get_shader_parameter("angle"))
	state = _show(w, view, BossRewind.SWEEP_TICKS)
	assert_ne(float(view._hand_mat.get_shader_parameter("angle")), theta)
	assert_true(view.hand_open())
	var gap := Vector2(state["gap_from"], state["gap_to"])
	assert_eq(view._hand_mat.get_shader_parameter("opening"), gap)
	var first := view._blades[0]
	var second := view._blades[1]
	var pivot := view._hand.position
	assert_true(second.visible)
	assert_almost_eq(
		Vector2(first.position.x - pivot.x, first.position.z - pivot.z).length() + first.scale.x,
		gap.x,
		0.001
	)
	assert_almost_eq(
		Vector2(second.position.x - pivot.x, second.position.z - pivot.z).length(), gap.y, 0.001
	)
	assert_false(view._wakes[0].visible)
	assert_false(view._wakes[1].visible)
	BossRewind.cancel(w)
	view.sync(WorldReader.new(w))
	view.advance(DT)
	assert_false(view.bell_shown(), "no stale hand after interruption")
	assert_false(first.visible or second.visible)


func test_the_fan_shows_the_bolts_each_returned_quarter_cancels() -> void:
	var w := _bell(BossRewind.FAN)
	var view := _rewind_view()
	BossSlow.apply(w, w.boss_fight.time_boss, 750)
	_show(w, view, -20)
	assert_eq(view.bolts_shown(), 0, "paths only before release")
	var before := _show(w, view, 31)
	assert_eq(view.bolts_shown(), 8)
	for k in 8:
		assert_eq(SimPlane.to_sim(view._bolt_nodes[k].position), before["lanes"][k]["bolt"])
	for k in 3:
		BossSlow.give_back(w, 250)
		_show(w, view, BossRewind.BOLT_TICKS + k)
		assert_eq(view.bolts_shown(), 7 - k, "one fewer bolt returning")
	_show(w, view, BossRewind.BOLT_TICKS + BossRewind.FREEZE_TICKS + 4)
	assert_false(view._lane_nodes[0].visible, "removed paths are visibly clear")
	assert_true(view._lane_nodes[7].visible)


func test_the_three_hour_faces_share_one_impact_order_and_clear_on_cancel() -> void:
	var w := _bell(BossRewind.FACES)
	var view := _rewind_view()
	var state := _show(w, view, -30)
	assert_eq(view.faces_shown(), 3)
	assert_true(view._crowns[0].visible)
	assert_false(view._crowns[1].visible)
	assert_false(view._bursts[0].visible)
	assert_eq(view._squares.extra_nodes().size(), 1, "only next strike winds up")
	for k in 3:
		assert_eq(SimPlane.to_sim(view._face_nodes[k].position), state["faces"][k]["centre"])
		assert_almost_eq(view._face_nodes[k].scale.x, BossRewind.FACE_RADIUS_M, 0.001)
	_show(w, view, 1)
	assert_true(view._bursts[0].visible)
	assert_false(view._bursts[1].visible)
	_show(w, view, 2 * BossRewind.FACE_TICKS + BossRewind.FREEZE_TICKS + 15)
	assert_eq(view.faces_shown(), 2, "one dial is spent")
	BossRewind.cancel(w)
	view.sync(WorldReader.new(w))
	view.advance(DT)
	assert_eq(view.faces_shown(), 0)
	assert_eq(view._squares.extra_nodes().size(), 0)
