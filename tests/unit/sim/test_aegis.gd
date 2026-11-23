extends GutTest
## Aegis, the bubble, with the shipped data: a press raises a shield all round the hero that absorbs 30 damage
## (+10 per level) for 1.5 s, on a 10 s cooldown, without slowing the hero or stopping their attacks; it ends (time
## out or broken) in a pulse of 20 damage over 2.5 m that pushes enemies back. Aim angle 0 = +x.

const U := InputFrame.UTILITY
const P := InputFrame.PRIMARY

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


## A Blade world owning Aegis at `level`, with still dummies of `hp` at `enemies`.
func _world(level := 1, enemies: Array = [], hp: int = 5000) -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", &"blade"))
	t.crit_chance_permille = 0
	var w := World.new(11, t)
	w.dummy_speed = 0.0
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	for at: Vector2 in enemies:
		w.add_dummy(at, 0.35, hp)
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	var idx := -1
	for k in w.ability_tables.size():
		if w.ability_tables[k].kind == AbilityTable.Kind.AEGIS:
			idx = k
	for n in level:
		assert_true(Abilities.grant(w, idx), "Aegis taken (level %d)" % (n + 1))
	return w


func _f(pressed: int = 0, move := Vector2i.ZERO, held: int = 0) -> InputFrame:
	return InputFrame.make(move, 0, 300, held, pressed)


func _run(w: World, n: int) -> void:
	for i in n:
		w.step(_f())


## An enemy's hit of `amount` on the hero (from dummy 1 when there is one), with its iframes cleared first.
func _hit(w: World, amount: int) -> int:
	var a := w.actors
	a.invuln[0] = 0
	var src := a.ids[1] if a.size() > 1 else 9
	return Damage.hit(w, 0, amount, src, src, 77, 0, Vector2(3, 0), a.pos(0))


func _pulses(w: World, after: int = 0) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e in w.events_since(after):
		if e.kind == SimEvent.Kind.DAMAGE and e.effect_id == Aegis.EFFECT_PULSE:
			out.append(e)
	return out


func test_the_data_gives_aegis_its_starting_values() -> void:
	var w := _world()
	assert_eq(Abilities.utility(w), PlayerTable.Utility.BUBBLE)
	assert_eq(Aegis.duration(w), 90, "1.5 s")
	assert_eq(Aegis.cooldown(w), 600, "10 s")
	assert_eq(Aegis.pulse_damage(w), 20)
	assert_almost_eq(Aegis.pulse_radius(w), 2.5, 0.001)


func test_it_absorbs_30_plus_10_per_level() -> void:
	for level in [1, 2, 3, 4, 5]:
		var w := _world(level)
		w.step(_f(U))
		assert_true(Aegis.up(w))
		assert_eq(w.ab.bubble_hp, 20 + 10 * level, "level %d" % level)


func test_hits_spend_the_bubble_and_the_overflow_gets_through() -> void:
	var w := _world(1, [Vector2(6, 0)])
	var hp := w.actors.hp[0]
	w.step(_f(U))
	assert_eq(_hit(w, 12), 0, "absorbed")
	assert_eq(w.ab.bubble_hp, 21, "it absorbs what the hit would deal: 12 x the Blade's 75 % = 9")
	assert_eq(w.actors.hp[0], hp, "no damage taken")
	var got := _hit(w, 30)
	assert_eq(got, 2, "30 x 75 % = 23; the 2 past the 21 left gets through")
	assert_eq(w.actors.hp[0], hp - got)
	assert_false(Aegis.up(w), "broken")


func test_it_lasts_1_5_s_then_ends_in_its_pulse_and_cools_down_10_s() -> void:
	var w := _world()
	w.step(_f(U))
	var raised := w.tick
	_run(w, 88)
	assert_true(Aegis.up(w), "still up just before 1.5 s")
	_run(w, 3)
	assert_false(Aegis.up(w), "gone after 1.5 s")
	assert_between(w.ab.bubble_pulse_tick - raised, 89, 91, "the pulse as it ends")
	w.step(_f(U))
	assert_false(Aegis.up(w), "on cooldown")
	while w.tick - raised < 598:
		w.step(_f())
	w.step(_f(U))
	assert_false(Aegis.up(w), "still cooling just before 10 s")
	_run(w, 4)
	w.step(_f(U))
	assert_true(Aegis.up(w), "ready again after 10 s")


func test_no_slowdown_and_the_hero_attacks_while_it_is_up() -> void:
	var w := _world()
	var free := _world()
	var right := Vector2i(SimTick.MOVE_MAX, 0)
	w.step(_f(U, right))
	free.step(_f(0, right))
	var swung := false
	for i in 30:
		w.step(_f(P if i == 3 else 0, right))
		free.step(_f(P if i == 3 else 0, right))  # (the same swing, so only the bubble differs)
		swung = swung or (w.swing_t > 0 and Aegis.up(w))
	assert_true(Aegis.up(w))
	assert_almost_eq(w.player_pos().x, free.player_pos().x, 0.05, "the same speed")
	assert_true(PlayerKit.armed(w))
	assert_true(swung, "a swing ran while the bubble was up")


func test_the_pulse_hurts_and_pushes_back_enemies_within_2_5_m() -> void:
	var w := _world(1, [Vector2(2.0, 0), Vector2(-1.2, 0), Vector2(0, 4.0)])
	var a := w.actors
	var before := w.last_event_seq()
	w.step(_f(U))
	_run(w, 92)
	var hits := _pulses(w, before)
	var ids := hits.map(func(e: SimEvent) -> int: return e.target_id)
	assert_eq(hits.size(), 2, "the two within 2.5 m")
	assert_has(ids, a.ids[1])
	assert_has(ids, a.ids[2])
	assert_does_not_have(ids, a.ids[3], "4 m away: out of reach")
	for e in hits:
		assert_eq(e.amount, 20, "20 damage")
	_run(w, 20)  # the push slides over a few ticks
	assert_gt(a.pos(1).x, 2.0 + 1.2, "pushed away from the hero")
	assert_lt(a.pos(2).x, -1.2 - 1.2)
	assert_almost_eq(a.pos(3).y, 4.0, 0.001, "out of reach: not pushed")


func test_breaking_it_ends_it_at_once_in_its_pulse() -> void:
	var w := _world(1, [Vector2(1.5, 0)])
	w.step(_f(U))
	_run(w, 10)
	var before := w.last_event_seq()
	_hit(w, 40)
	assert_false(Aegis.up(w))
	_run(w, 2)
	assert_eq(_pulses(w, before).size(), 1, "the pulse comes with the break, not at 1.5 s")


func test_it_is_deterministic_and_hashed() -> void:
	var hashes := []
	for run in 2:
		var w := _world(2, [Vector2(1.5, 0), Vector2(-2.0, 1.0)])
		var plain := _world(2, [Vector2(1.5, 0), Vector2(-2.0, 1.0)])
		w.step(_f(U))
		plain.step(_f())
		assert_ne(w.state_hash(), plain.state_hash(), "the bubble is part of the state")
		for i in 200:
			if i % 25 == 0:
				_hit(w, 9)
			w.step(_f(U if i == 120 else 0))
		hashes.append(w.state_hash())
	assert_eq(hashes[0], hashes[1])
