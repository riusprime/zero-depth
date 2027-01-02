extends GutTest
## The shared rhythm (BossBeats) on the bosses whose beats come from their data: the Gatekeeper (its quake, then Shock
## Lanes), the Warlord (its great javelin, its banner, its duel), the Brood Mother (Egg Storm, Leap Chain, Burrow,
## Brood), the Hive Lens (its Lattice, its Gaze), the Clockwork Judge (the echo, the Time Wave, the Bell), the Twin
## Wardens (the Mirror Ward, Shadow Swords and Crossfire; the whole ward, its breaking charge and Through the Rift) and
## the Foundry (the plate; Overpressure and Molten Flood). In their real fights, over seeds, from the kneel into a
## phase: no two big mechanics at once, nothing but a light attack started while the rhythm holds (on either body of a
## pair), and the rules each boss's beats bring. And The Fallen: a mimic window never comes during a remembered
## mechanic.

const S := EnemyAi.State
const M := BossAttackTable.Move
## Ticks of fight per seed after the kneel into the phase.
const TICKS := 60 * 14
## Ticks of The Fallen's fight per seed.
const FALLEN_TICKS := 60 * 30
const REMEMBERED := preload("res://src/sim/ai/boss_remembered.gd")


## Boss `id` at (5, 0) with its real attacks, the hero at (-6, 4), too tough to die, its HP just under the threshold
## of phase index `phase` so its kneels (gates) lead into it.
func _fight(id: StringName, phase: int, seed_value: int) -> Array:
	var w := JudgeLab.world(seed_value)
	var i := BossLab.ready_boss(w, id, Vector2(5, 0))
	w.actors.set_pos(0, Vector2(-6, 4))
	w.actors.hp[0] = JudgeLab.LONG
	w.actors.max_hp[0] = JudgeLab.LONG
	var t := BossAi.table_of(w, i)
	for j in BossBeatKinds.bodies(w, i):  # A pair shares one HP
		w.actors.hp[j] = maxi(1, t.phase_threshold[phase] * w.actors.max_hp[j] / 1000 - 1)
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


## The big mechanics running now for boss i in `phase`, as the boss's own modules tell them (not the rhythm's record).
func _running(w: World, i: int, id: StringName, phase: int) -> Array[String]:
	var out: Array[String] = []
	var atk := BossAi.attack_of(w, i)
	var s := w.actors.state[i]
	var striking := atk != null and (s == S.WINDUP or s == S.ACTIVE)
	var fs := w.boss_fight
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
		&"hive_lens":
			if BossLattice.busy(w):
				out.append("lattice")
			if BossLens.gazing(w, i):
				out.append(String(atk.id))
		&"clockwork_judge":
			if fs.time_bell_at >= 0:
				out.append("bell")  # Includes the outward attack, pause and reversal.
			if striking:
				match atk.move:
					M.ECHO:
						out.append("echo")
					M.TIME_WAVE:
						out.append("time_wave")
					M.VERDICT:
						out.append("verdict")
					M.SLAM_RING:
						out.append("gavel_slam")
		&"twin_wardens":
			out = _twins_running(w, i)
		&"foundry":
			if fs.fg_over_from >= 0:
				out.append("overpressure")
			if fs.fg_cast_from >= 0 and phase == 1:
				out.append("plate")  # A beat in phase 2 only (the plate keeps its clock after)
			if striking:
				match atk.move:
					M.ROW_FLOOD:
						out.append("molten_flood")
					M.FLOOD:
						out.append("firestorm")
					M.SLAM_RING:
						out.append("vent_blast")
					M.MELT:
						out.append("meltdown")
					M.PATTERN:
						if String(atk.id).begins_with("slag_fountain"):
							out.append("slag_fountain")
	return out


## The Wardens' beats that are kept apart, both bodies: phase 2's Mirror Ward, Shadow Swords and Crossfire (their
## casts and strikes; Crossfire may cross the burning rift pools), phase 3's whole ward, its breaking charge and Through
## the Rift. Phase 3's Shadow Swords and Crossfire are normal attacks, free to run beside them.
func _twins_running(w: World, i: int) -> Array[String]:
	var out: Array[String] = []
	var late := w.bosses.phase[BossAi.entry_of(w, i)] >= 2  # A fight may cross into the next phase
	for body in BossBeatKinds.bodies(w, i):
		var atk := BossAi.attack_of(w, body)
		var s := w.actors.state[body]
		if atk == null or (s != S.WINDUP and s != S.ACTIVE):
			continue
		if atk.id == &"whole_ward":
			out.append("ward")
		elif atk.id == &"warden_charge_long":
			out.append("ward_charge")
		elif late:
			continue
		elif atk.move == M.SHADOW_SWORDS:
			out.append("shadow_swords")
		elif atk.move == M.MIRROR_WARD:
			out.append("mirror_ward")
		elif atk.move == M.CROSSFIRE:
			out.append("crossfire")
	if w.boss_fight.wd_rift_stage != BossRift.NONE:
		out.append("rift")
	return out


## What a boss's rules need from before the tick: the Foundry's plate drone alive.
func _pre(w: World, i: int, id: StringName) -> Dictionary:
	if id == &"foundry":
		return {"plate_drone": BossForge.plate_drone_lives(w, i)}
	return {}


## True when attack k is one the boss starts for its beat's own need, not by choice: the Hive Lens's split (the
## Lattice wants drones).
func _own_need(w: World, i: int, id: StringName, k: int) -> bool:
	return id == &"hive_lens" and k == BossAi.table_of(w, i).lens.split_attack


## Runs boss `id` over the seeds in `phases` (one a seed, in turn), `ticks` of fight each. Returns the counts: "beats"
## (ticks each mechanic ran), "first" (each mechanic's first tick into the phase, one a seed it came in), "seen" (per
## phase, in how many seeds each mechanic came) and "seeds" (per phase, how many ran).
func _run(id: StringName, phases: Array, ticks: int = TICKS) -> Dictionary:
	var n := {
		"overlaps": 0,
		"heavy_in_hold": 0,
		"broken": 0,
		"beats": {},
		"first": {},
		"seen": {},
		"seeds": {}
	}
	var seeds := Seeds.count(1000)
	for sv in seeds:
		var phase: int = phases[sv % phases.size()]
		var s := _fight(id, phase, sv + 1)
		var w: World = s[0]
		var aid: int = s[1]
		var held := false
		var steps := 0
		var seen := {}
		while steps < ticks:
			var i := w.actors.index_of(aid)
			if i < 0:
				break
			var b := BossAi.entry_of(w, i)
			var before := {}
			for j in BossBeatKinds.bodies(w, i):
				before[w.actors.ids[j]] = w.actors.state[j]
			var was_held := held
			var pre := _pre(w, i, id)
			w.step(_frame(w, i, steps))
			w.actors.hp[0] = JudgeLab.LONG
			i = w.actors.index_of(aid)
			if i < 0:
				break
			if w.bosses.phase[b] < phase or w.actors.state[i] == BossAi.GATE:
				held = BossBeats.holding(w, i)
				continue  # Still kneeling into the phase
			steps += 1
			var on := _running(w, i, id, phase)
			if on.size() > 1:
				n["overlaps"] += 1
				assert_true(false, "%s seed %d tick %d: %s at once" % [id, sv, w.tick, on])
			for name in on:
				n["beats"][name] = int(n["beats"].get(name, 0)) + 1  # Ticks it ran
				if not seen.has(name):
					seen[name] = steps
					var firsts: Array = n["first"].get(name, [])
					firsts.append(steps)
					n["first"][name] = firsts
			for j in BossBeatKinds.bodies(w, i):
				var atk := BossAi.attack_of(w, j)
				var was: int = before.get(w.actors.ids[j], -1)
				if was == S.WINDUP or w.actors.state[j] != S.WINDUP or atk == null:
					continue
				var now := w.bosses.phase[b]  # A fight may cross into the next phase
				if was_held and not _may_start(w, i, j, id, now, atk):
					n["heavy_in_hold"] += 1
					assert_true(
						false, "%s seed %d tick %d: %s in a hold" % [id, sv, w.tick, atk.id]
					)
				if not _fair_start(w, i, id, atk, pre):
					n["broken"] += 1
					assert_true(
						false, "%s seed %d tick %d: %s broke its rule" % [id, sv, w.tick, atk.id]
					)
			if not _fair_tick(w, id):
				n["broken"] += 1
				assert_true(false, "%s seed %d tick %d: a rule broken" % [id, sv, w.tick])
			held = BossBeats.holding(w, i)
		var key := str(phase)
		n["seeds"][key] = int(n["seeds"].get(key, 0)) + 1
		var per: Dictionary = n["seen"].get(key, {})
		for name: String in seen:
			per[name] = int(per.get(name, 0)) + 1
		n["seen"][key] = per
	var shown := n.duplicate()
	shown["first"] = _spread(n["first"])
	gut.p("%s beats: %d seeds x %d ticks, phases %s: %s" % [id, seeds, ticks, phases, shown])
	return n


## Each mechanic's first ticks as [the seeds it came in, the earliest, the median, the latest].
func _spread(first: Dictionary) -> Dictionary:
	var out := {}
	for name: String in first:
		var v: Array = first[name].duplicate()
		v.sort()
		out[name] = [v.size(), v[0], v[v.size() / 2], v[v.size() - 1]]
	return out


## True when body j of boss i may start attack atk while the rhythm holds, in `phase`: the beat's own (an attack beat's
## attack, or what a set piece's beat starts as it begins; the rift's exit charge), one its beat needs, a follow-up, the
## phase's entry or a light one.
func _may_start(w: World, i: int, j: int, id: StringName, phase: int, atk: BossAttackTable) -> bool:
	var t := BossAi.table_of(w, i)
	var fs := w.boss_fight
	var k := t.attacks.find(atk)
	if BossBeatKinds.attack_in(t, phase, fs.beat_run) == k or _own_need(w, i, id, k):
		return true
	if fs.beat_run != BossBeatKinds.NONE and fs.beat_from >= w.tick - 1:
		return true  # The set piece's own attack, started as its beat began
	if fs.beat_run == BossBeatKinds.TWIN_RIFT and atk.id == &"rift_charge":
		return true
	var chained := w.bosses.chained[BossAi.entry_of(w, j)] == 1
	return chained or k == t.phase_entry[phase] or BossBeatKinds.is_light(t, phase, atk)


## The rules a boss's beats bring, checked as an attack starts: the Warlord's Spear Wall never inside its banner; the
## Brood Mother spins no web while an egg lies; the Foundry launches no Bomb
## Launch while its plate's drone lives.
func _fair_start(w: World, i: int, id: StringName, atk: BossAttackTable, pre: Dictionary) -> bool:
	match id:
		&"warlord":
			return not (atk.id == &"spear_wall" and w.boss_fight.wl_bn_stage != 0)
		&"brood_mother":
			if atk.move == M.PATTERN:
				for j in range(1, w.actors.size()):
					if w.actors.dead[j] == 0 and BossSignatures.is_egg(w, j):
						return false
		&"hive_lens":
			var f := BossAi.table_of(w, i).lens
			var k := BossAi.table_of(w, i).attacks.find(atk)
			if f.beams.has(k) and w.bosses.phase[BossAi.entry_of(w, i)] >= f.strip_phase:
				var due := BossLattice.due_in(w)  # Read a tick after the boss chose
				return due < 0 or due + 1 >= atk.windup_ticks + atk.active_ticks + f.strip_ticks
		&"foundry":
			if atk.move == M.BROOD and pre.get("plate_drone", false):
				var queued := w.pending_enemies_of(atk.enemy_kind)
				return BossAi.alive_of(w, atk.enemy_kind) - queued <= 0
	return true


## The rules checked every tick: the Hive Lens's web never rises over burnt glass; no step of the Foundry's meltdown
## comes during its Overpressure.
func _fair_tick(w: World, id: StringName) -> bool:
	match id:
		&"hive_lens":
			var fs := w.boss_fight
			return not (fs.hl_run_from == w.tick - 1 and not fs.hl_s_x.is_empty())
		&"foundry":
			return w.boss_fight.fg_over_from < 0 or not _melt_steps(w)
	return true


## True when a step of a meltdown came this tick (its radius shrank).
func _melt_steps(w: World) -> bool:
	var bs := w.bosses
	for k in bs.melt_boss.size():
		var atk := BossLava.melt_attack(w, k)
		var t := w.tick - bs.melt_from[k]
		if atk == null or t <= 0 or t % maxi(1, atk.melt_step_ticks) != 0:
			continue
		if (
			BossLava.melt_radius(atk, bs.melt_r0[k], t)
			< BossLava.melt_radius(atk, bs.melt_r0[k], t - 1)
		):
			return true
	return false


## True when every beat in `names` came in some seed (the order of each phase is seen in a short fight).
func _all_seen(n: Dictionary, names: Array) -> void:
	for name: String in names:
		assert_gt(int(n["beats"].get(name, 0)), 0, "the %s comes" % name)


func test_the_gatekeepers_quake_and_shock_lanes_take_turns() -> void:
	var n := _run(&"gatekeeper", [1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	assert_gt(int(n["beats"].get("quake", 0)), 0, "the quake beat comes")
	assert_gt(int(n["beats"].get("shock_lanes", 0)), 0, "and Shock Lanes")


func test_gatekeeper_second_phase_braces_once_then_releases_stone_spikes() -> void:
	var fight := _fight(&"gatekeeper", 1, 3)
	var w: World = fight[0]
	var aid: int = fight[1]
	var read := WorldReader.new(w)
	w.actors.invuln[0] = JudgeLab.LONG  # Avoid hit-stop while measuring the warning.
	w.actors.set_pos(0, Vector2(-2, 0))
	w.step(InputFrame.new())
	BossLab.through_gate(w, aid)
	var shield_ticks := 0
	var locked_at := Vector2.ZERO
	var lanes := 0
	var rings := 0
	for tick in 60 * 60:
		var i := w.actors.index_of(aid)
		if read.boss_shielded(i):
			shield_ticks += 1
		if tick < 420:
			assert_eq(w.actors.state[i], S.WINDUP)
			assert_eq(w.actors.state_t[i], tick, "The warning never starts over")
			assert_true(read.boss_invulnerable(i))
			var tg := BossAi.telegraph(w, i)
			assert_eq(tg["locked"], tick >= 387, "0.55 s to dodge a fixed line")
			if tick == 387:
				locked_at = BossDodge.mark_of(w, i, 0)
				w.actors.set_pos(0, Vector2(-2, 3))  # Sidestep once the lock flashes.
			elif tick > 387:
				assert_eq(BossDodge.mark_of(w, i, 0), locked_at)
		elif tick == 420:
			assert_eq(w.actors.state[i], S.ACTIVE)
			assert_false(read.boss_invulnerable(i), "The shield falls on release")
			var atk := BossAi.attack_of(w, i)
			assert_eq(atk.move, M.ROW_LANES)
			assert_eq(BossDodge.mark_state(atk, 0, tick), 2, "Stone spikes strike at 7 s")
			assert_eq(BossDodge.mark_of(w, i, 0), locked_at)
			assert_eq(BossHard.strike_at(atk, 1), 24, "The echo is still 0.4 s later")
		if w.actors.state[i] == S.WINDUP and w.actors.state_t[i] == 0:
			if read.boss_attack_id(i) == &"shock_lanes_follow":
				lanes += 1
			if read.boss_attack_id(i) == &"rock_rings_open":
				rings += 1
		w.step(InputFrame.new())
	assert_eq(shield_ticks, 7 * SimTick.TICKS_PER_SECOND)
	assert_gt(rings, 0, "Ranged pressure stays, without another shield")
	assert_gte(lanes, 2, "Shock Lanes still follows successive quake cycles")


func test_the_warlords_javelin_banner_and_duel_take_turns() -> void:
	var n := _run(&"warlord", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	for name: String in ["javelin", "banner", "duel"]:
		assert_gt(int(n["beats"].get(name, 0)), 0, "the %s comes" % name)


## Brood comes second in every phase's order, so a short fight sees it; it goes through however many eggs and
## hatchlings are on the floor.
func test_the_brood_mothers_swarm_comes_one_wave_at_a_time() -> void:
	var n := _run(&"brood_mother", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	_all_seen(n, ["egg_storm", "egg_storm_5", "brood", "brood_4"])


## The Hive Lens's phases 2 and 3: the Lattice and the Gaze take turns, Lens Flare alone beside them, and no burnt glass
## under the web. Each seed runs 30 s, the time a whole round of the order needs (Lattice 12 s, Gaze 13 s, the calm).
func test_the_hive_lenss_lattice_and_gaze_take_turns() -> void:
	var n := _run(&"hive_lens", [1, 2], 60 * 30)
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	for name: String in ["lattice", "gaze", "gaze_fast"]:
		assert_gt(int(n["beats"].get(name, 0)), 0, "the %s comes" % name)


## The Bell, the echo and the Time Wave take turns; nothing but the Gear Spiral runs beside the Bell.
func test_the_judges_bell_echo_and_time_wave_take_turns() -> void:
	var n := _run(&"clockwork_judge", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	_all_seen(n, ["echo", "time_wave", "bell"])


## The Wardens' beats take turns on both bodies (the whole ward and Through the Rift never at once); the normal attacks
## of either body run beside them.
func test_the_wardens_wards_swords_and_charges_take_turns() -> void:
	var n := _run(&"twin_wardens", [0, 1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	_all_seen(n, ["mirror_ward", "shadow_swords", "ward", "ward_charge"])


## The plate, Overpressure and Molten Flood take turns; no Bomb Launch while the plate's drone lives; the meltdown
## holds still under Overpressure.
func test_the_foundrys_plate_and_overpressure_take_turns() -> void:
	var n := _run(&"foundry", [1, 2])
	assert_eq([n["overlaps"], n["heavy_in_hold"], n["broken"]], [0, 0, 0])
	# Phase 3 opens on Overpressure, which waits (the boss fighting on) for a slab: this lab starts the phase with no
	# pool on the floor, so inside its 14 s the Molten Flood after it rarely comes. Its counts are the evidence.
	_all_seen(n, ["plate"])


# --- The Fallen ---------------------------------------------------------------------------------------------------


## The Fallen fought by a bot that holds its weapon's distance and attacks (the Gun, the Blade in turn), its mimic
## windows as shipped, the four remembered mechanics in the pool, from just above its 66 % (or its 33 %) gate. A
## remembered mechanic (its cast or its run) and a window (its warning or the window) never share a tick.
func test_the_fallen_never_copies_you_during_a_remembered_mechanic() -> void:
	var beaten := [&"clockwork_judge", &"tidecaller", &"gatekeeper", &"twin_wardens"]
	var n := {"overlaps": 0, "windows": 0, "mechanics": 0, "gate_casts": 0, "kinds": {}}
	var seeds := Seeds.count(1000)
	for sv in seeds:
		var gun := sv % 2 == 0
		var w := FallenLab.world(sv + 1, &"gun" if gun else &"blade", beaten, false, true)
		var i := FallenLab.body(w)
		var aid := w.actors.ids[i]
		w.actors.hp[i] = w.actors.max_hp[i] * (680 if sv % 4 < 2 else 350) / 1000
		var full := w.actors.max_hp[0]
		var fs := w.boss_fight
		var stage := REMEMBERED.STAGE_NONE
		var win := FinalPace.Mimic.OFF
		var gates := fs.fl_gates
		for k in FALLEN_TICKS:
			i = w.actors.index_of(aid)
			if i < 0 or w.final_fight.won:
				break
			w.step(_fallen_frame(w, i, gun, k))
			w.actors.hp[0] = full
			if w.player_dead():
				break
			var now := FinalPace.window(w)
			if now == FinalPace.Mimic.WARN and win == FinalPace.Mimic.OFF:
				n["windows"] += 1
			if fs.fl_stage == REMEMBERED.STAGE_CAST and stage == REMEMBERED.STAGE_NONE:
				n["mechanics"] += 1
				n["gate_casts"] += 1 if fs.fl_gates != gates else 0
				n["kinds"][fs.fl_kind] = int(n["kinds"].get(fs.fl_kind, 0)) + 1
			gates = fs.fl_gates
			stage = fs.fl_stage
			win = now
			if stage != REMEMBERED.STAGE_NONE and now != FinalPace.Mimic.OFF:
				n["overlaps"] += 1
				assert_true(
					false,
					"seed %d tick %d: mechanic %d in window %d" % [sv, w.tick, fs.fl_kind, now]
				)
	gut.p("fallen beats: %d seeds x %d ticks: %s" % [seeds, FALLEN_TICKS, n])
	assert_eq(n["overlaps"], 0, "a window never during a remembered mechanic")
	assert_gt(n["windows"], 0, "windows come")
	assert_gt(n["gate_casts"], 0, "and the HP gates' casts")
	assert_eq(n["kinds"].size(), 4, "every remembered mechanic comes")


## The bot's input: it holds its weapon's distance from The Fallen and attacks.
func _fallen_frame(w: World, i: int, gun: bool, k: int) -> InputFrame:
	var hero := w.player_pos()
	var to := w.actors.pos(i) - hero
	var dist := Kin.length(to)
	var dir := to / dist if dist > 0.001 else Vector2.RIGHT
	var near := 4.0 if gun else -99.0
	var far := 6.0 if gun else w.actors.radius[i] + 1.2
	var step := Vector2.ZERO
	if dist > far:
		step = dir
	elif dist < near:
		step = -dir
	var mv := Vector2i(roundi(step.x * 127.0), roundi(step.y * 127.0))
	var reach := maxf(far + 0.5, w.actors.radius[i] + 2.1)
	var pressed := InputFrame.PRIMARY if not gun and k % 6 == 0 and dist <= reach else 0
	var held := InputFrame.SHOOT if gun else 0
	return InputFrame.make(mv, Kin.angle_of(to), int(dist * 100.0), held, pressed)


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
