extends GutTest
## The Siege Engine's ammo cart as a reward (BossDoom, BossSiegeRage), in SiegeLab's walled 24 m room: it starts slowly
## and ramps up to its full speed without a jump; breaking it never hurts the hero, even standing on it, and costs the
## Engine 30 % of its max HP through the damage path (its phase gate stops it, its last HP is a kill of the hero's); a
## cart that arrives enrages it for 10 s: its wind-ups and cooldowns 30 % faster, its light attacks with no cooldown,
## its movement and a beat's own Shockwave as ever, the big beats still one at a time; the rage is hashed and ends
## with the fight.

const S := EnemyAi.State


func _i(w: World, aid: int) -> int:
	return w.actors.index_of(aid)


func _fx(w: World, effect: StringName, seq: int = 0) -> Array[SimEvent]:
	return JudgeLab.effects(w, effect, seq)


func _idle(w: World, n: int) -> int:
	var lost := 0
	for k in n:
		w.step(InputFrame.new())
		lost += SiegeLab.take_lost(w)
	return lost


func _until(w: World, effect: StringName, limit: int) -> SimEvent:
	for k in limit:
		var found := _fx(w, effect)
		if not found.is_empty():
			return found[0]
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
	var last := _fx(w, effect)
	return last[0] if not last.is_empty() else null


## A hushed Engine in phase index 1 whose cart has just arrived: it rages from now. Returns [world, its id].
func _raging() -> Array:
	var s := SiegeLab.only(Vector2(-8, 8), Vector2(6, 0), 1, ["doom"])
	var w: World = s[0]
	assert_not_null(_until(w, BossDoom.ARRIVED, 900 + 700), "the cart arrives")
	return s


## Ticks attack `id` of boss i stays in its wind-up, started now.
func _windup(w: World, i: int, id: StringName) -> int:
	BossLab.start(w, i, id)
	var n := 0
	while w.actors.state[i] == S.WINDUP and n < 600:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		n += 1
	return n


# --- the slow start ---------------------------------------------------------------------------------------------


func test_the_cart_starts_slowly_then_ramps_up_to_its_full_speed_without_a_jump() -> void:
	var s := SiegeLab.only(Vector2(-6, 6), Vector2(6, 0), 1, ["doom"])
	var w: World = s[0]
	var st := SiegeLab.siege(w, s[1])
	assert_not_null(_until(w, BossDoom.SENT, 900))
	_idle(w, 1)
	var ci := SiegeLab.cart(w)
	var steps: Array[float] = []
	var last := w.actors.pos(ci)
	for k in st.cart_arrive_ticks() - 5:
		_idle(w, 1)
		var p := w.actors.pos(ci)
		steps.append(p.distance_to(last))
		last = p
	var full := steps[steps.size() - 1]
	assert_gt(full, 0.0, "it rolls")
	assert_almost_eq(steps[30] / full, 0.35, 0.01, "its first 2 s at 35 % of its full speed")
	assert_almost_eq(
		steps[st.cart_slow_ticks + st.cart_ease_ticks + 10] / full, 1.0, 0.01, "then full"
	)
	for k in range(1, steps.size()):
		assert_gte(steps[k], steps[k - 1] - 0.0001, "it never slows down")
		assert_lte(steps[k] - steps[k - 1], full * 0.03, "and speeds up smoothly (tick %d)" % k)
	var whole := 0.0
	for d in steps:
		whole += d
	var slow := 0.0
	for k in st.cart_slow_ticks - 1:
		slow += steps[k]
	assert_lt(slow / whole, 0.08, "its first 2 s cover under 8 % of its way")


# --- the break: a reward ----------------------------------------------------------------------------------------


func test_breaking_the_cart_on_top_of_it_never_hurts_the_hero_and_costs_the_engine_30_percent(
) -> void:
	var s := SiegeLab.only(Vector2(-8, 3), Vector2(6, 0), 1, ["doom"])
	var w: World = s[0]
	var i := _i(w, s[1])
	_until(w, BossDoom.SENT, 900)
	_idle(w, 60)
	w.actors.set_pos(0, w.actors.pos(SiegeLab.cart(w)))  # The hero stands on the cart
	var hp := w.actors.hp[i]
	SiegeLab.break_cart(w)
	var seq: int = w.events_since(0).back().seq
	var lost := 0
	for k in 3:
		w.step(InputFrame.new())
		lost += SiegeLab.take_lost(w)
	var blast := _fx(w, BossDoom.DESTROYED)
	assert_eq(blast.size(), 1, "it blew")
	assert_eq(lost, 0, "the hero on top of it took nothing")
	var cost := w.actors.max_hp[i] * 300 / 1000
	assert_eq(blast[0].amount, cost, "30 % of the Engine's max HP")
	assert_eq(w.actors.hp[i], hp - cost, "off its HP")
	var dmg: SimEvent = null
	for e in w.events_since(seq):
		if e.kind == SimEvent.Kind.DAMAGE and e.effect_id == BossDoom.BLAST_EFFECT:
			assert_eq(e.target_id, s[1], "the blast's only damage is the Engine's")
			dmg = e
		if e.kind == SimEvent.Kind.HIT and e.effect_id == BossDoom.BLAST_EFFECT:
			assert_true(false, "no HIT, so nothing procs from it")
	assert_not_null(dmg, "one DAMAGE, as the hero's: the bar and the numbers read it")
	assert_eq(dmg.owner_id, w.actors.ids[0])
	assert_eq(dmg.amount_applied, cost)
	assert_eq(WorldReader.new(w).boss_siege()["rage"], 0, "a broken cart brings no rage")


func test_the_break_stops_at_the_phase_gate_and_the_last_hp_is_a_kill() -> void:
	var s := SiegeLab.only(Vector2(-8, 3), Vector2(6, 0), 1, ["doom"])
	var w: World = s[0]
	var i := _i(w, s[1])
	var t := SiegeLab.table(w, s[1])
	var gate := t.phase_threshold[2] * w.actors.max_hp[i] / 1000
	_until(w, BossDoom.SENT, 900)
	_idle(w, 60)
	w.actors.hp[i] = gate + 50
	SiegeLab.break_cart(w)
	_idle(w, 2)
	assert_eq(_fx(w, BossDoom.DESTROYED)[0].amount, 50, "it stops at the next gate")
	assert_eq(w.actors.hp[i], gate)
	_idle(w, 3)
	assert_eq(w.actors.state[i], BossAi.GATE, "and the gate opens, as from any hit")
	# In the last phase the break can finish the Engine.
	var s2 := SiegeLab.only(Vector2(-8, 3), Vector2(6, 0), 2, ["doom"])
	var w2: World = s2[0]
	var i2 := _i(w2, s2[1])
	_until(w2, BossDoom.SENT, 900)
	_idle(w2, 60)
	w2.actors.hp[i2] = 40
	SiegeLab.break_cart(w2)
	_idle(w2, 2)
	var killed := false
	for e in w2.events_since(0):
		if e.kind == SimEvent.Kind.KILL and e.target_id == s2[1]:
			killed = e.owner_id == w2.actors.ids[0]
	assert_true(killed, "the Engine falls to the hero's break")


# --- the rage ---------------------------------------------------------------------------------------------------


func test_a_cart_that_arrives_enrages_the_engine_for_exactly_10_s() -> void:
	var s := _raging()
	var w: World = s[0]
	var st := SiegeLab.siege(w, s[1])
	var rage := _fx(w, BossSiegeRage.RAGE)
	assert_eq(rage.size(), 1, "one rage")
	assert_eq(rage[0].amount, 600)
	assert_eq(rage[0].tick, _fx(w, BossDoom.ARRIVED)[0].tick, "the tick it arrives")
	var r := WorldReader.new(w)
	assert_eq(int(r.boss_siege()["rage"]), st.rage_ticks - (w.tick - rage[0].tick))
	_idle(w, int(r.boss_siege()["rage"]) - 1)
	assert_eq(int(r.boss_siege()["rage"]), 1, "its last tick")
	_idle(w, 1)
	assert_eq(int(r.boss_siege()["rage"]), 0, "over after 600 ticks")


func test_rage_hastes_the_windups_and_cooldowns_by_30_percent_and_light_attacks_have_no_gap(
) -> void:
	var s := _raging()
	var w: World = s[0]
	var i := _i(w, s[1])
	var t := SiegeLab.table(w, s[1])
	var cross := t.attacks[t.attack_index(&"turret_cross_fast")]
	var hasted := _windup(w, i, &"turret_cross_fast")
	var whole := cross.windup_ticks
	assert_almost_eq(float(hasted), whole * 1000.0 / 1300.0, 1.5, "its wind-up 30 % faster")
	while w.actors.state[i] != S.MOVE:
		_idle(w, 1)
	_idle(w, 1)
	assert_eq(w.actors.cd[i], 0, "after a light attack: no cooldown, the next one at once")
	_windup(w, i, &"mortar_grid")
	while w.actors.state[i] != S.MOVE:
		_idle(w, 1)
	var cd := w.actors.cd[i]
	var n := 0
	while w.actors.cd[i] > 0 and n < 600:
		_idle(w, 1)
		n += 1
	assert_gt(cd, 10, "a mortar leaves a cooldown")
	assert_almost_eq(float(n), cd * 1000.0 / 1300.0, 1.5, "which runs 30 % faster")
	# Once the rage is over, the same wind-up is whole again.
	_idle(w, BossSiegeRage.left(w) + 1)
	assert_eq(_windup(w, i, &"turret_cross_fast"), whole, "its wind-up as ever")


func test_rage_never_changes_the_engines_movement() -> void:
	var a := _raging()
	var b := SiegeLab.only(Vector2(-8, 8), Vector2(6, 0), 1, ["doom"])
	var wa: World = a[0]
	var wb: World = b[0]
	_until(wb, BossDoom.ARRIVED, 900 + 700)
	BossSiegeRage.cancel(wb)  # The same fight without the rage
	for s: Array in [a, b]:
		var w: World = s[0]
		var t := SiegeLab.table(w, s[1])
		t.speed = 0.024
		for k in t.phase_speed_permille.size():
			t.phase_speed_permille[k] = 1000
		w.actors.set_pos(0, Vector2(-10, -8))
	assert_gt(BossSiegeRage.left(wa), 0)
	for k in 90:
		_idle(wa, 1)
		_idle(wb, 1)
		var ia := _i(wa, a[1])
		var ib := _i(wb, b[1])
		assert_almost_eq(
			wa.actors.pos(ia), wb.actors.pos(ib), Vector2(0.0001, 0.0001), "tick %d" % k
		)
	assert_ne(wa.actors.pos(_i(wa, a[1])), Vector2(6, 0), "it walked")


func test_a_raging_engines_shockwave_beat_keeps_its_whole_windup() -> void:
	var s := _raging()
	var w: World = s[0]
	var i := _i(w, s[1])
	JudgeLab.set_phase(w, s[1], 2)  # Under the cover rule the Shockwave is a beat
	SiegeLab.boulder(w, s[1], Vector2(-2, 6))
	var t := SiegeLab.table(w, s[1])
	assert_gt(BossSiegeRage.left(w), 200)
	assert_eq(
		_windup(w, i, &"shockwave"),
		t.attacks[t.attack_index(&"shockwave")].windup_ticks,
		"2 s as ever"
	)


func test_the_big_beats_stay_one_at_a_time_through_a_rage() -> void:
	var s := SiegeLab.fight(Vector2(-9, 9), Vector2(6, 0))
	var w: World = s[0]
	var i := _i(w, s[1])
	JudgeLab.set_phase(w, s[1], 2)
	SiegeLab.boulder(w, s[1], Vector2(-2, 6))
	assert_not_null(_until(w, BossDoom.ARRIVED, 3000), "a cart arrives")
	assert_gt(BossSiegeRage.left(w), 0)
	var kinds := [BossSiegeBeats.LOCK, BossSiegeBeats.SHOCK, BossSiegeBeats.CART]
	for k in 900:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		if w.boss_fight.sg_b_x.is_empty():
			SiegeLab.boulder(w, s[1], Vector2(-2, 6))
		i = _i(w, s[1])
		if i < 0:
			break
		var running := 0
		for kind: int in kinds:
			running += 1 if BossSiegeBeats.running(w, i, kind) else 0
		assert_lte(running, 1, "one big beat at a time (tick %d)" % k)
		if running > 1:
			break
	assert_gt(_fx(w, BossSiege.LOCK).size(), 0, "the beats went on through the rage")


# --- the hash and the end ---------------------------------------------------------------------------------------


func test_the_rage_is_hashed_and_ends_with_the_fight() -> void:
	var a := _raging()
	var b := _raging()
	var wa: World = a[0]
	var wb: World = b[0]
	assert_eq(wa.state_hash(), wb.state_hash(), "two runs agree")
	BossSiegeRage.cancel(wb)
	assert_ne(wa.state_hash(), wb.state_hash(), "the rage is in the hash")
	wa.actors.dead[0] = 1
	wa.actors.hp[0] = 0
	wa.step(InputFrame.new())
	assert_eq(BossSiegeRage.left(wa), 0, "the hero's death ends it")


func test_a_cart_that_arrives_fires_no_doom_shell_and_hurts_no_one() -> void:
	var s := SiegeLab.only(Vector2(-8, 8), Vector2(6, 0), 1, ["doom"])
	var w: World = s[0]
	var hurt := 0
	var n := 0
	while _fx(w, BossDoom.ARRIVED).is_empty() and n < 900 + 700:
		w.step(InputFrame.new())
		hurt += SiegeLab.take_lost(w)
		n += 1
	assert_false(_fx(w, BossDoom.ARRIVED).is_empty(), "the cart arrives")
	assert_eq(_fx(w, BossSiegeRage.RAGE).size(), 1, "the rage starts")
	for k in 180:
		w.step(InputFrame.new())
		hurt += SiegeLab.take_lost(w)
	assert_eq(hurt, 0, "the hero took nothing on the way, at the arrival or in the 3 s after")
	assert_eq(_fx(w, BossSiege.SHELL).size(), 0)
	assert_false(WorldReader.new(w).boss_siege().has("doom"), "no Doom Shell is due")
