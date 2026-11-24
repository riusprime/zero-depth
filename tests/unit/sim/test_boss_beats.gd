extends GutTest
## The shared rhythm (BossBeats) on the bosses whose beats come from their data: the Gatekeeper (its quake, then Shock
## Lanes), the Warlord (its great javelin, its banner, its duel) and the Brood Mother (Egg Storm, Leap Chain, Burrow,
## Brood). In their real fights, over seeds, from the kneel into a phase: no two big mechanics at once, nothing but a
## light attack started while the rhythm holds, and the rules each boss's beats bring.

const S := EnemyAi.State
const M := BossAttackTable.Move
## Ticks of fight per seed after the kneel into the phase.
const TICKS := 60 * 14


## Boss `id` at (5, 0) with its real attacks, the hero at (-6, 4), too tough to die, its HP just under the threshold
## of phase index `phase` so its kneels (gates) lead into it.
func _fight(id: StringName, phase: int, seed_value: int) -> Array:
	var w := JudgeLab.world(seed_value)
	var i := BossLab.ready_boss(w, id, Vector2(5, 0))
	w.actors.set_pos(0, Vector2(-6, 4))
	w.actors.hp[0] = JudgeLab.LONG
	w.actors.max_hp[0] = JudgeLab.LONG
	var t := BossAi.table_of(w, i)
	w.actors.hp[i] = maxi(1, t.phase_threshold[phase] * w.actors.max_hp[i] / 1000 - 1)
	return [w, w.actors.ids[i]]


## The hero walks a slow circle and shoots the boss.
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


## The big mechanics running now for boss i, as the boss's own modules tell them (not the rhythm's record).
func _running(w: World, i: int, id: StringName) -> Array[String]:
	var out: Array[String] = []
	var atk := BossAi.attack_of(w, i)
	var s := w.actors.state[i]
	var striking := atk != null and (s == S.WINDUP or s == S.ACTIVE)
	match id:
		&"gatekeeper":
			if BossQuake.beat_left(w, i) >= 0:
				out.append("quake")
			if striking and atk.move == M.ROW_LANES:
				out.append("shock_lanes")
		&"warlord":
			if BossGreatJavelin.is_out(w, w.actors.ids[i]):
				out.append("javelin")
			if w.boss_fight.wl_bn_stage != 0:
				out.append("banner")
			if w.boss_fight.wl_du_stage != 0:
				out.append("duel")
		&"brood_mother":
			if striking and (atk.move == M.BURROW or atk.move == M.BROOD or atk.chain > 1):
				out.append(String(atk.id))
			elif striking and atk.move == M.MARKS:
				out.append(String(atk.id))
	return out


## Runs boss `id` over the seeds in `phases` (one a seed, in turn). Returns the counts.
func _run(id: StringName, phases: Array) -> Dictionary:
	var n := {"overlaps": 0, "heavy_in_hold": 0, "broken": 0, "beats": {}}
	var seeds := Seeds.count(1000)
	for sv in seeds:
		var phase: int = phases[sv % phases.size()]
		var s := _fight(id, phase, sv + 1)
		var w: World = s[0]
		var aid: int = s[1]
		var held := false
		var steps := 0
		while steps < TICKS:
			var i := w.actors.index_of(aid)
			if i < 0:
				break
			var b := BossAi.entry_of(w, i)
			var before := w.actors.state[i]
			var was_held := held
			w.step(_frame(w, i, steps))
			w.actors.hp[0] = JudgeLab.LONG
			i = w.actors.index_of(aid)
			if i < 0:
				break
			if w.bosses.phase[b] < phase or w.actors.state[i] == BossAi.GATE:
				held = BossBeats.holding(w, i)
				continue  # Still kneeling into the phase
			steps += 1
			var t := BossAi.table_of(w, i)
			var on := _running(w, i, id)
			if on.size() > 1:
				n["overlaps"] += 1
				assert_true(false, "%s seed %d tick %d: %s at once" % [id, sv, w.tick, on])
			for name in on:
				n["beats"][name] = int(n["beats"].get(name, 0)) + 1  # Ticks it ran
			var atk := BossAi.attack_of(w, i)
			if before != S.WINDUP and w.actors.state[i] == S.WINDUP and atk != null:
				var k := t.attacks.find(atk)
				var beat := BossBeatKinds.attack_in(t, phase, w.boss_fight.beat_run) == k
				var chained := w.bosses.chained[b] == 1
				var entry := k == t.phase_entry[phase]
				var light := BossBeatKinds.is_light(t, phase, atk)
				if was_held and not (beat or chained or entry or light):
					n["heavy_in_hold"] += 1
					assert_true(
						false, "%s seed %d tick %d: %s in a hold" % [id, sv, w.tick, atk.id]
					)
				if not _fair_start(w, i, id, atk):
					n["broken"] += 1
					assert_true(
						false, "%s seed %d tick %d: %s broke its rule" % [id, sv, w.tick, atk.id]
					)
			held = BossBeats.holding(w, i)
	gut.p("%s beats: %d seeds x %d ticks, phases %s: %s" % [id, seeds, TICKS, phases, n])
	return n


## The rules a boss's beats bring, checked as an attack starts: the Warlord's Spear Wall never inside its banner; the
## Brood Mother calls no swarm onto a full floor and spins no web while an egg lies.
func _fair_start(w: World, i: int, id: StringName, atk: BossAttackTable) -> bool:
	match id:
		&"warlord":
			return not (atk.id == &"spear_wall" and w.boss_fight.wl_bn_stage != 0)
		&"brood_mother":
			if atk.move == M.PATTERN:
				for j in range(1, w.actors.size()):
					if w.actors.dead[j] == 0 and BossSignatures.is_egg(w, j):
						return false
			if atk.enemy_kind >= 0 and (atk.move == M.BROOD or atk.move == M.MARKS):
				var cap := BossAi.table_of(w, i).beats.swarm_cap
				# The new ones are queued this tick: those already there must have been under the cap.
				var queued := w.pending_enemies_of(atk.enemy_kind)
				return BossAi.alive_of(w, atk.enemy_kind) - queued < cap
	return true


func test_the_gatekeepers_quake_and_shock_lanes_take_turns() -> void:
	var n := _run(&"gatekeeper", [1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	assert_gt(int(n["beats"].get("quake", 0)), 0, "the quake beat comes")
	assert_gt(int(n["beats"].get("shock_lanes", 0)), 0, "and Shock Lanes")


func test_the_warlords_javelin_banner_and_duel_take_turns() -> void:
	var n := _run(&"warlord", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	for name: String in ["javelin", "banner", "duel"]:
		assert_gt(int(n["beats"].get(name, 0)), 0, "the %s comes" % name)


func test_the_brood_mothers_swarm_comes_one_wave_at_a_time() -> void:
	var n := _run(&"brood_mother", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])


## A quake pillar pulses only inside its beat, quake_pulses times, and the beat ends the tick after the last.
func test_a_quake_pillar_pulses_only_inside_its_beat() -> void:
	var s := _fight(&"gatekeeper", 1, 3)
	var w: World = s[0]
	var aid: int = s[1]
	var pulses_out := 0
	var pulses_in := 0
	for k in 60 * 20:
		w.step(InputFrame.new())
		w.actors.hp[0] = JudgeLab.LONG
		var bs := w.bosses
		for p in bs.pillar_x.size():
			var q := BossAi.table_of(w, w.actors.index_of(aid)).quake
			if BossQuake.is_quake(bs, p) and BossQuake.pulses_now(w, q, p):
				if w.boss_fight.beat_run == BossBeatKinds.QUAKE:
					pulses_in += 1
				else:
					pulses_out += 1
	assert_eq(pulses_out, 0, "no pulse outside the quake beat")
	assert_gt(pulses_in, 0, "its pulses come inside it")


## The kneel ends the beat running: a quake beat running as phase 3's kneel comes ends there.
func test_a_kneel_ends_the_beat_running() -> void:
	var s := _fight(&"gatekeeper", 1, 5)
	var w: World = s[0]
	var aid: int = s[1]
	var i := w.actors.index_of(aid)
	for k in 60 * 30:
		w.step(InputFrame.new())
		w.actors.hp[0] = JudgeLab.LONG
		if w.boss_fight.beat_run == BossBeatKinds.QUAKE and w.actors.state[i] != BossAi.GATE:
			break
	assert_eq(w.boss_fight.beat_run, BossBeatKinds.QUAKE, "a quake beat runs")
	var t := BossAi.table_of(w, i)
	w.actors.hp[i] = maxi(1, t.phase_threshold[2] * w.actors.max_hp[i] / 1000 - 1)
	for k in 3:
		w.step(InputFrame.new())
	assert_eq(w.actors.state[i], BossAi.GATE, "it kneels")
	assert_eq(w.boss_fight.beat_run, BossBeatKinds.NONE, "and the quake beat ended with the kneel")
