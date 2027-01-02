extends GutTest
## Broken Crown. Exercise normal selection and the same attack through the combat loop.

const ID := &"fallen_recall"
const SEED := 725


func _arena(held: bool = false) -> World:
	var w := NemesisLab.world(SEED, &"gun", [], held, false)
	w.actors.set_pos(FinalLab.body(w), Vector2.ZERO)
	w.actors.set_pos(0, Vector2(6.0, 0.0))
	return w


func test_broken_crown_uses_the_third_slot_and_reserves_the_whole_move() -> void:
	var w := _arena(true)
	var i := FinalLab.body(w)
	var began := -1
	for k in 5400:
		w.step(InputFrame.new())
		if w.final_fight.shadow_casts == 3:
			began = w.tick
			break
	assert_gt(began, -1, "the rotation reaches Broken Crown in live play")
	if began < 0:
		return
	var atk := BossAi.attack_of(w, i)
	assert_eq(atk.id, ID)
	assert_eq(
		[atk.windup_ticks, atk.active_ticks, atk.gap_ticks, atk.recover_ticks], [72, 168, 48, 72]
	)
	var origin := w.actors.pos(i)
	FallenLab.due(w, BossRemembered.QUAKE)
	for k in 312:
		assert_eq(FinalPace.window(w), FinalPace.Mimic.OFF)
		assert_eq(w.boss_fight.fl_stage, BossRemembered.STAGE_NONE)
		assert_eq(w.actors.pos(i), origin)
		assert_eq(BossAi.attack_of(w, i), atk)
		w.step(InputFrame.new())
	assert_eq(w.boss_fight.fl_stage, BossRemembered.STAGE_CAST, "the waiting quake can begin")


func test_the_marked_lane_hits_once_each_way_and_never_while_paused() -> void:
	var w := _arena()
	var i := FinalLab.body(w)
	var atk := NemesisLab.start(w, ID)
	var hp := w.actors.hp[0]
	var cost := NemesisBuild.damage_of(w, atk)
	var mark := WorldReader.new(w).telegraph(i)
	var lanes: PackedVector2Array = mark.lanes
	assert_eq(lanes.size(), 26)
	assert_true(mark.locked)
	assert_gt(lanes[1].x, 6.0)
	CombatLab.idle(w, atk.windup_ticks - 1)
	assert_eq(w.actors.hp[0], hp, "the whole warning is harmless")
	NemesisLab.to_active(w, 60)
	assert_eq(w.actors.hp[0], hp - cost)
	var turn := WorldReader.new(w).telegraph(i)
	assert_true(turn.pause)
	assert_true(turn.returning)
	assert_eq(turn.lanes, lanes)
	w.actors.set_pos(0, lanes[1] - Vector2(0.18, 0.0))
	CombatLab.idle(w, 47)
	assert_eq(w.actors.hp[0], hp - cost, "the hovering teeth do not hurt")
	w.actors.set_pos(0, Vector2(6.0, 0.0))
	NemesisLab.to_active(w, 167)
	assert_eq(w.actors.hp[0], hp - cost * 2)
	w.step(InputFrame.new())
	assert_eq(w.actors.state[i], EnemyAi.State.RECOVER)
	assert_eq(WorldReader.new(w).telegraph(i), {})


func test_the_open_quarter_can_be_walked_into_and_changes_side() -> void:
	for count in [2, 5]:
		var w := _arena()
		var i := FinalLab.body(w)
		var hp := w.actors.hp[0]
		w.final_fight.shadow_casts = count
		var atk := NemesisLab.start(w, ID)
		var goal := Kin.dir(3584 if count == 2 else 512) * 5.0
		var locked := WorldReader.new(w).telegraph(i)
		for k in atk.windup_ticks:
			w.step(FinalLab.walk(w, goal))
		assert_eq(WorldReader.new(w).telegraph(i).lanes, locked.lanes)
		CombatLab.idle(w, atk.active_ticks)
		assert_eq(w.actors.hp[0], hp, "both passes miss the open quarter")


func test_continue_keeps_the_locked_spokes_and_the_pass_already_hit() -> void:
	var w := _arena()
	NemesisLab.start(w, ID)
	NemesisLab.to_active(w, 27)
	var copy := FinalLab.arena(FinalLab.run_state(SEED, &"gun"), false)
	assert_eq(WorldSnapshot.apply(copy, w.to_snapshot()), "")
	var i := FinalLab.body(w)
	assert_eq(WorldReader.new(copy).telegraph(i), WorldReader.new(w).telegraph(i))
	for k in 160:
		w.step(InputFrame.new())
		copy.step(InputFrame.new())
	assert_eq(w.state_hash(), copy.state_hash())
