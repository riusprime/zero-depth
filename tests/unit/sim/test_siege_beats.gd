extends GutTest
## The Siege Engine's rhythm (BossSiegeBeats) in its real fight: one big beat at a time (the Target Lock, the Shockwave
## under the cover rule, the cart and its Doom Shell), no mortar or barrage started while one runs, a Shockwave that
## strikes only while a boulder stands, and the schedule of each phase from its start.

const S := EnemyAi.State
const M := BossAttackTable.Move
## Ticks of fight per seed: one round of each phase's order (phase 2 opens with its cart, so its Lock comes late).
const TICKS := 60 * 40


## The Engine at (6, 0) in phase index `phase` with its real attacks, the hero at (-6, 6), too tough to die.
func _fight(phase: int, seed_value: int) -> Array:
	var s := SiegeLab.fight(Vector2(-6, 6), Vector2(6, 0), seed_value)
	JudgeLab.set_phase(s[0], s[1], phase)
	return s


## The hero walks a slow circle and shoots the Engine; refilled each tick.
func _frame(w: World, i: int, k: int) -> InputFrame:
	var dir := Kin.dir((k * 12) & 4095)
	var at := w.actors.pos(i) - w.player_pos()
	return InputFrame.make(
		Vector2i(roundi(dir.x * 70.0), roundi(dir.y * 70.0)),
		Kin.angle_of(at),
		int(Kin.length(at) * 100.0),
		InputFrame.SHOOT,
		0
	)


## The big beats running now in `w` (boss i): LOCK, SHOCK, CART.
func _running(w: World, i: int) -> Array[int]:
	var out: Array[int] = []
	if w.boss_fight.sg_lock_from >= 0:
		out.append(BossSiegeBeats.LOCK)
	if BossSiegeBeats.shocking(w, i) and BossSiege.covers(w, i, BossAi.attack_of(w, i)):
		out.append(BossSiegeBeats.SHOCK)
	if BossDoom.busy(w):
		out.append(BossSiegeBeats.CART)
	return out


func test_no_two_big_beats_overlap_and_a_shockwave_needs_a_standing_boulder() -> void:
	var seeds := Seeds.count(200)
	var n := {"locks": 0, "carts": 0, "shocks": 0, "heavy_in_calm": 0, "overlaps": 0, "bare": 0}
	for sv in seeds:
		var s := _fight(1 + sv % 2, sv + 1)
		var w: World = s[0]
		var aid: int = s[1]
		var seq := 0
		var stood := 0
		for k in TICKS:
			var i := w.actors.index_of(aid)
			if i < 0:
				break
			var before := w.actors.state[i]
			w.step(_frame(w, i, k))
			w.actors.hp[0] = SiegeLab.LONG
			i = w.actors.index_of(aid)
			if i < 0:
				break
			var on := _running(w, i)
			if on.size() > 1:
				n["overlaps"] += 1
				assert_true(false, "seed %d tick %d: beats %s at once" % [sv, w.tick, on])
			var atk := BossAi.attack_of(w, i)
			var started := before != S.WINDUP and w.actors.state[i] == S.WINDUP and atk != null
			if started and (atk.move == M.GRID or atk.move == M.MARKS):
				if w.boss_fight.beat_run != BossSiegeBeats.NONE:
					n["heavy_in_calm"] += 1
					assert_true(
						false, "seed %d tick %d: a mortar or barrage in a beat" % [sv, w.tick]
					)
			for e in w.events_since(seq):
				seq = e.seq
				if e.kind != SimEvent.Kind.STATUS_APPLY:
					continue
				if e.effect_id == BossSiege.LOCK:
					n["locks"] += 1
				elif e.effect_id == BossDoom.SENT:
					n["carts"] += 1
				elif e.effect_id == BossSiege.SHOCKWAVE:
					n["shocks"] += 1
					if stood == 0:
						n["bare"] += 1
						assert_true(
							false, "seed %d tick %d: a Shockwave with no boulder" % [sv, w.tick]
						)
			stood = w.boss_fight.sg_b_x.size()
	gut.p("beats: %d seeds x %d ticks: %s" % [seeds, TICKS, n])
	assert_eq([n["overlaps"], n["heavy_in_calm"], n["bare"]], [0, 0, 0])
	assert_gt(n["locks"], seeds, "every fight locks at least once")
	assert_gt(n["carts"], seeds / 2, "and sends carts")
	assert_gt(n["shocks"], 0, "and the last phase's Shockwaves strike")


## Steps `w` until the boss's attack `k` winds up, the hero idle and refilled. Returns the tick it started (the
## step before the one it is seen after), or -1.
func _until_attack(w: World, aid: int, k: int, limit: int) -> int:
	var b := BossAi.entry_of(w, w.actors.index_of(aid))
	for n in limit:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		if w.bosses.attack[b] == k and w.actors.state[w.actors.index_of(aid)] == S.WINDUP:
			return w.tick - 1
	return -1


func test_the_last_phase_plays_lock_shockwave_cart_tick_exact() -> void:
	var s := SiegeLab.only(Vector2(-6, 0), Vector2(6, 0), 2, ["lock", "doom"])
	var w: World = s[0]
	var aid: int = s[1]
	var st := SiegeLab.siege(w, aid)
	var t := SiegeLab.table(w, aid)
	var k := t.attack_index(&"shockwave")
	t.phase_attacks[2] = PackedInt32Array([k])
	var t0 := w.tick
	var shock := _until_attack(w, aid, k, 1200)
	var lock := JudgeLab.effects(w, BossSiege.LOCK)
	var shell := JudgeLab.effects(w, BossSiege.SHELL)
	assert_eq(lock.size(), 1)
	assert_eq(lock[0].tick, t0 + st.beat_first_ticks, "the Lock 3 s in")
	assert_eq(JudgeLab.effects(w, BossSiege.BOULDER_UP).size(), 1, "it left a boulder")
	assert_eq(
		shock,
		shell[0].tick + st.beat_calm_ticks,
		"the Shockwave after the calm (the phase's first round has no gap)"
	)
	var sent := SiegeLab.ticks_of(w, BossDoom.SENT)
	assert_eq(sent, [], "no cart yet")
	var blast := 0
	for n in st.beat_calm_ticks + st.gap_ticks(2) + 200:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		if blast == 0 and not JudgeLab.effects(w, BossSiege.SHOCKWAVE).is_empty():
			blast = w.tick
	assert_gt(blast, 0, "it struck")
	var ended := w.boss_fight.beat_end
	assert_between(ended, blast - 1, blast + 10, "its beat ended with its blast")
	assert_eq(
		SiegeLab.ticks_of(w, BossDoom.SENT),
		[ended + st.beat_calm_ticks],
		"then the cart, after the calm only"
	)


func test_the_second_phase_opens_with_the_cart_and_leaves_a_gap_for_the_engines_own_attacks(
) -> void:
	var s := SiegeLab.only(Vector2(-6, 6), Vector2(6, 0), 1, ["lock", "doom"])
	var w: World = s[0]
	var st := SiegeLab.siege(w, s[1])
	var t0 := w.tick
	for n in 3200:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
	var lock := SiegeLab.ticks_of(w, BossSiege.LOCK)
	var shell := SiegeLab.ticks_of(w, BossSiege.SHELL)
	var sent := SiegeLab.ticks_of(w, BossDoom.SENT)
	var doom := SiegeLab.ticks_of(w, BossDoom.DOOM)
	assert_eq(sent, [t0 + st.beat_first_ticks], "the cart first, 3 s in")
	var gap := st.beat_calm_ticks + st.gap_ticks(1)
	assert_eq(doom, [sent[0] + st.cart_arrive_ticks() + st.doom_ticks], "its Doom Shell")
	assert_eq(
		lock[0], doom[0] + st.beat_calm_ticks, "the Lock after the calm only (the first round)"
	)
	assert_eq(
		lock[1], shell[0] + gap * 2, "the spent cart passed (a calm and a gap each), the Lock again"
	)


func test_a_lock_by_the_wall_leaves_its_boulder_nearby_so_the_shockwave_comes() -> void:
	var s := SiegeLab.only(Vector2(-11.4, 0), Vector2(6, 0), 2, ["lock"])
	var w: World = s[0]
	var aid: int = s[1]
	var t := SiegeLab.table(w, aid)
	var k := t.attack_index(&"shockwave")
	t.phase_attacks[2] = PackedInt32Array([k])
	assert_gt(_until_attack(w, aid, k, 2400), 0, "the Shockwave comes")
	var shell := JudgeLab.effects(w, BossSiege.SHELL)
	var up := JudgeLab.effects(w, BossSiege.BOULDER_UP)
	assert_eq(up.size(), 1, "the shell by the wall left its boulder")
	var off := up[0].pos.distance_to(shell[0].pos)
	assert_between(off, 0.01, BossSiege.FIT_REACH_M + 0.01, "at the nearest spot that fits")


func test_a_shockwave_with_no_boulder_waits_a_locks_length_then_is_passed() -> void:
	var s := SiegeLab.only(Vector2(-6, 0), Vector2(6, 0), 2, ["lock"])
	var w: World = s[0]
	var aid: int = s[1]
	var st := SiegeLab.siege(w, aid)
	var t := SiegeLab.table(w, aid)
	var k := t.attack_index(&"shockwave")
	t.phase_attacks[2] = PackedInt32Array([k])
	for n in 1200:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		if not w.boss_fight.sg_b_x.is_empty():
			BossSiege.drop(w, BossSiege.ALL)  # Every boulder gone as it stands
	var shell := SiegeLab.ticks_of(w, BossSiege.SHELL)
	var lock := SiegeLab.ticks_of(w, BossSiege.LOCK)
	assert_true(JudgeLab.effects(w, BossSiege.SHOCKWAVE).is_empty(), "no Shockwave with no cover")
	assert_gte(lock.size(), 2, "the order went on")
	# Due after the shell's calm, it waits one Lock's length, is passed (a calm and a gap), then the Lock again.
	var due := shell[0] + st.beat_calm_ticks
	assert_eq(
		lock[1],
		due + st.lock_ticks + st.beat_calm_ticks + st.gap_ticks(2),
		"passed after a Lock's wait"
	)


func test_while_a_beat_runs_the_engine_starts_only_light_attacks() -> void:
	var s := SiegeLab.only(Vector2(-6, 6), Vector2(6, 0), 1, ["lock"])
	var w: World = s[0]
	var aid: int = s[1]
	var i := w.actors.index_of(aid)
	var t := SiegeLab.table(w, aid)
	var mortar := t.attacks[t.attack_index(&"mortar_grid")]
	var rail := t.attacks[t.attack_index(&"rail")]
	assert_false(BossSiege.holds(w, i, mortar), "before the first beat the mortar may come")
	var lock := _until_lock(w)
	assert_true(lock, "a Lock runs")
	assert_true(BossSiege.holds(w, i, mortar), "while it runs: no mortar")
	assert_false(BossSiege.holds(w, i, rail), "the rail may come")
	var b := BossAi.entry_of(w, i)
	t.gap_ticks = 1
	w.bosses.gap_t[b] = 999
	assert_eq(BossChallenge.gap_close_due(w, b, t), -1, "no barrage to close in")


func _until_lock(w: World) -> bool:
	for n in 400:
		w.step(InputFrame.new())
		SiegeLab.take_lost(w)
		if w.boss_fight.sg_lock_from >= 0:
			return true
	return false
