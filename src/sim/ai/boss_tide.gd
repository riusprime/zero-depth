class_name BossTide
extends RefCounted
## The
## Tidecaller's signature, The Pull, and its Undertow.
## - During the bell, breakwaters rise beside the hero and the boss. Staying in their calm
##   patches cancels the drift. The pull pauses for a fresh warning as the safe side reverses,
##   then the surge hits once and pushes outward. The streams wait until recovery.
## - Fair: the drift is never faster than MAX_MPS; it never presses the player deeper toward a wall than WALL_MARGIN_M
##   (the step is tried whole, then along each axis, and left out when every way presses closer), so it never drives
##   the player into a corner or pins them on a wall; the pull stops BODY_GAP_M short of the boss's body; a dashing
##   or dead player isn't moved.
## - Cadence: a boss whose table has sig_every_ticks performs its phase's first `tide` attack every sig_every_ticks
##   (start to start; a phase may also open with it), not by the weighted pick; the next due tick is BossStore's sig
##   list (one entry per such boss, created the first time it may attack). A boss with a dance has its rhythm
##   instead (BossTideBeats): its Pull is one beat of its phase's order and is never picked by weight either.
## - The Undertow: a `marks` attack with drag_m drags a player within drag_reach_m of each struck circle drag_m
##   toward its centre (never past it, by the same wall rule).
## - A boss with a dance (BossTable.dance) pulls by a share of the hero's own run speed now (run_speed), so walking
##   straight out barely gains ground whatever the build, and its push is a throw: push_m over the push's ticks.
##   Neither is held to MAX_MPS; the wall rule and the body gap stay. Where the throw sets the hero down (its last
##   tick) every hostile shot within push_clear_m of the hero pops (no damage; PUSH_POP), so a push never lands the
##   hero in a ring. Its Pull comes on its rhythm, not on sig_every_ticks (BossTideBeats.pull_due).
## Pure: no stream is drawn here; everything follows from the attack's clock and positions.

## The fastest the room may ever move the player (BOSSES_4_5.md: 1.5 m/s; 2.2). Each tide attack sets its
## own cap in data (max_mps, at most this): cap_of.
const MAX_MPS := BossSchemas.TIDE_MAX_MPS
## The drift never brings the player closer than this to a wall (beyond where they already are).
const WALL_MARGIN_M := 0.6
## The pull stops this short of the boss's body.
const BODY_GAP_M := 0.3
## What WorldReader.boss_tide's "phase" says: no tide, pulling in, pushing out.
const NONE := 0
const PULL := 1
const PUSH := 2
## due() while the signature is due but the boss's cooldown still runs.
const HOLD := -2
## STATUS_APPLY effect (source the boss, pos the hero): the push set the hero down and `amount` hostile shots near it
## popped (sent only when one did).
const PUSH_POP := &"tide_push_pop"

const M := BossAttackTable.Move


## The most tide attack `atk` moves the player a tick (its data's max_mps, else MAX_MPS).
static func cap_of(atk: BossAttackTable) -> float:
	return atk.tide_max if atk.tide_max > 0.0 else MAX_MPS / SimTick.TICKS_PER_SECOND


## True for an attack a cadence starts (so the weighted pick leaves it out): the signature's (a dance's rhythm is a
## cadence too), and the Clockwork Judge's Time Wave on its own clock (BossTime.wave_due).
static func on_cadence(t: BossTable, atk: BossAttackTable) -> bool:
	return (
		((t.sig_every_ticks > 0 or t.dance != null) and is_cadence(atk)) or atk.move == M.TIME_WAVE
	)


## The moves a cadence starts: the Tidecaller's Pull and the Clockwork Judge's echo (BossJudge).
static func is_cadence_move(move: int) -> bool:
	return move == M.TIDE or move == M.ECHO


## The attacks a cadence starts: those moves, and the Lantern Shade's Lights Out (a pattern with
## dark_ticks: BossShade).
static func is_cadence(atk: BossAttackTable) -> bool:
	return atk != null and (is_cadence_move(atk.move) or atk.dark_ticks > 0)


## The phase's signature: its first `tide` attack (an index into the table's attacks), or -1.
static func signature_of(t: BossTable, phase: int) -> int:
	if phase < 0 or phase >= t.phase_attacks.size():
		return -1
	for k in t.phase_attacks[phase]:
		if is_cadence(t.attacks[k]):
			return k
	return -1


## Tick phase 3, boss i pursuing: its signature's index when the cadence says it is due now and its cooldown `cd` is
## over, else -1. The first call starts the clock (the first one sig_first_ticks on). HOLD when it is
## due but the cooldown still runs: the punish and the gap-closer wait for it (a far player can't starve the cadence).
## With no signature due, the Clockwork Judge's Time Wave by the same rule on its own clock (BossTime.wave_due), then
## the Hive Lens's split sent again (BossLens.due).
static func due(w: World, i: int, b: int, t: BossTable, cd: int = 0) -> int:
	var sig := _signature_due(w, i, b, t, cd)
	if sig == -1:
		sig = BossTime.wave_due(w, i, b, t, cd)
	if sig == -1:
		sig = BossWarlord.due(w, i)  # The Warlord holds for its banner's and duel's casts
	return sig if sig != -1 else BossLens.due(w, i, b, t, cd)


static func _signature_due(w: World, i: int, b: int, t: BossTable, cd: int) -> int:
	if t.dance != null:
		return BossTideBeats.pull_due(w, i, b, t, cd)
	if t.sig_every_ticks <= 0 or w.player_dead():
		return -1
	var bs := w.bosses
	var sig := signature_of(t, bs.phase[b])
	if sig >= 0 and BossBeatPieces.plays(t, BossBeatKinds.ATTACK + sig):
		return -1  # Its rhythm starts it as a beat (the Clockwork Judge's echo): no cadence
	var id := w.actors.ids[i]
	var k := bs.sig_of(id)
	if k < 0:
		bs.sig_boss.append(id)
		bs.sig_due.append(w.tick + t.sig_first_ticks)
		k = bs.sig_boss.size() - 1
	if w.tick < bs.sig_due[k]:
		return -1
	return HOLD if sig >= 0 and cd > 0 else sig


## BossAi.start_attack: a `tide` attack starting (by the cadence or as a phase's entry) sets the next one's due tick
## (an `echo` too).
static func on_start(w: World, i: int, atk: BossAttackTable) -> void:
	BossShade.on_start(w, i, atk)  # A Lights Out sets when the dark falls
	if not is_cadence(atk):
		return
	var t := BossAi.table_of(w, i)
	if atk.move == M.TIDE and t.dance != null:
		TideShelter.begin(w, i, BossAi.entry_of(w, i), atk)
	var k := w.bosses.sig_of(w.actors.ids[i])
	if t.sig_every_ticks > 0 and k >= 0:
		w.bosses.sig_due[k] = w.tick + t.sig_every_ticks


## World._remove_dead (through BossSignatures.on_boss_gone): its cadence goes with it.
static func on_boss_gone(w: World, boss_id: int) -> void:
	var k := w.bosses.sig_of(boss_id)
	if k >= 0:
		w.bosses.remove_sig(k)


## Boss i's tide now: NONE, PULL or PUSH (its `tide` attack's active time: the pull, then the push).
static func phase_of(w: World, i: int) -> int:
	if w.actors.state[i] != EnemyAi.State.ACTIVE:
		return NONE
	var atk := BossAi.attack_of(w, i)
	if atk == null or atk.move != M.TIDE:
		return NONE
	var st := w.actors.state_t[i]
	if st < atk.tide_pull_ticks:
		return PULL
	return PUSH if st < atk.tide_pull_ticks + atk.tide_push_ticks else NONE


## The drift the room gives the player this tick (metres): toward boss i in the pull, away in the push, capped at
## MAX_MPS, the pull stopping BODY_GAP_M short of its body. Zero when there is no tide, or for a dashing or dead player.
static func drift_of(w: World, i: int) -> Vector2:
	var ph := phase_of(w, i)
	if ph == NONE or w.player_dead() or w.is_dashing():
		return Vector2.ZERO
	var atk := BossAi.attack_of(w, i)
	if BossAi.table_of(w, i).dance != null:
		if ph == PULL and w.actors.state_t[i] >= atk.tide_pull_ticks - TideShelter.WARN:
			return Vector2.ZERO
		if TideShelter.sheltered(w, BossAi.entry_of(w, i)):
			return Vector2.ZERO
	var to := w.actors.pos(i) - w.player_pos()
	var d := Kin.length(to)
	if d <= 0.0001:
		return Vector2.ZERO
	if ph == PULL:
		var gap := d - w.actors.radius[i] - w.player.radius_m - BODY_GAP_M
		return to * (clampf(rate_of(w, i, atk, ph), 0.0, maxf(gap, 0.0)) / d)
	return -to * (rate_of(w, i, atk, ph) / d)


## The hero's own run speed now (metres a tick): what World's walk gives a full push of the stick (the build's
## speed, the overheat stall, a curse, the beam, a hazard's drag).
static func run_speed(w: World) -> float:
	var speed := ItemProcs.move_speed(w) * Heat.move_factor(w) * Curses.move_factor(w)
	speed *= Laser.move_factor(w) * BossHazard.move_factor(w)
	return speed


## How fast boss i's tide attack moves the hero in part `ph` (metres a tick, before the body gap and the wall rule):
## the attack's own speed under its cap; for a boss with a dance, its share of the hero's run speed (the pull) and
## its throw (the push).
static func rate_of(w: World, i: int, atk: BossAttackTable, ph: int) -> float:
	var dance := BossAi.table_of(w, i).dance
	if ph == PULL:
		var share := dance.pull_share(w.bosses.phase[BossAi.entry_of(w, i)]) if dance != null else 0
		return run_speed(w) * share / 1000.0 if share > 0 else minf(atk.tide_pull, cap_of(atk))
	if dance != null and dance.push_m > 0.0:
		return dance.push_m / maxi(1, atk.tide_push_ticks)
	return minf(atk.tide_push, cap_of(atk))


## Tick phase 5, boss i's `tide` attack active: the room moves the player (the wall rule: shift()), in the pull the
## boss's shots bend toward it, and where a dance's throw sets the hero down the shots near it pop.
static func move(w: World, i: int, atk: BossAttackTable) -> void:
	var dance := BossAi.table_of(w, i).dance
	if dance != null and w.actors.state_t[i] == atk.tide_pull_ticks - TideShelter.WARN:
		TideShelter.reverse(w, i, BossAi.entry_of(w, i))
	shift(w, drift_of(w, i))
	if phase_of(w, i) == PULL and atk.tide_bend > 0:
		bend(w, i, atk.tide_bend)
	if dance != null and w.actors.state_t[i] == atk.tide_pull_ticks + atk.tide_push_ticks - 1:
		pop_near(w, i, dance.push_clear_m)


## Every hostile shot within `reach` metres of the hero (its edge) is removed, without damage. Returns how many.
static func pop_near(w: World, i: int, reach: float) -> int:
	if reach <= 0.0 or w.player_dead():
		return 0
	var ps := w.projectiles
	var p := w.player_pos()
	var gone := PackedInt32Array()
	for k in ps.size():
		if ps.team[k] == ActorStore.TEAM_PLAYER:
			continue
		var r := reach + ps.radius[k]
		var dx := ps.pos_x[k] - p.x
		var dy := ps.pos_y[k] - p.y
		if dx * dx + dy * dy <= r * r:
			gone.append(k)
	if gone.is_empty():
		return 0
	ps.remove_sorted(gone)
	var id := w.actors.ids[i]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, w.actors.ids[0], p)
	e.effect_id = PUSH_POP
	e.amount = gone.size()
	return gone.size()


## Tick phase 6: the Tide Rings fire (the attack's pattern) only while the pull is on; none spawn in the push.
static func resolve(w: World, i: int, b: int, atk: BossAttackTable, st: int) -> void:
	if st < atk.tide_pull_ticks:
		BossDodge.resolve_pattern(w, i, b, atk, st)
	elif st == atk.tide_pull_ticks and BossAi.table_of(w, i).dance != null:
		TideShelter.strike(w, i, b)


## Moves the player by `d` unless that presses them deeper toward a wall (within WALL_MARGIN_M of one) than they are:
## the whole step, else its x part, else its y part, else nothing. Returns the step taken.
static func shift(w: World, d: Vector2) -> Vector2:
	if d == Vector2.ZERO:
		return d
	var p := w.player_pos()
	var now := press(w, p)
	for step: Vector2 in [d, Vector2(d.x, 0.0), Vector2(0.0, d.y)]:
		if step == Vector2.ZERO:
			continue
		var deep := press(w, p + step)
		if deep <= 0.0 or deep <= now:
			w.actors.set_pos(0, p + step)
			return step
	return Vector2.ZERO


## How far a circle of the player's radius plus WALL_MARGIN_M at p reaches into the deepest wall it touches (0 = clear
## of every wall by the margin).
static func press(w: World, p: Vector2) -> float:
	var r := w.player.radius_m + WALL_MARGIN_M
	var deepest := 0.0
	for k in w.walls_near(Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0)):
		deepest = maxf(deepest, Kin.length(Collide.circle_vs_obb(p, r, w.walls[k])))
	return deepest


## Turns every live shot of boss i toward it by up to `step` (1/4096 turns), keeping its speed (the rings bend with
## the pull).
static func bend(w: World, i: int, step: int) -> void:
	var ps := w.projectiles
	var id := w.actors.ids[i]
	var at := w.actors.pos(i)
	var vx := ps.vel_x
	var vy := ps.vel_y
	var turned := false
	for k in ps.size():
		if ps.owner[k] != id:
			continue
		var v := Vector2(vx[k], vy[k])
		var speed := Kin.length(v)
		if speed <= 0.0:
			continue
		var heading := Kin.angle_of(v)
		var nxt := Kin.turn_toward(
			heading, Kin.angle_of(at - Vector2(ps.pos_x[k], ps.pos_y[k])), step
		)
		if nxt == heading:
			continue
		var nv := Kin.dir(nxt) * speed
		vx[k] = nv.x
		vy[k] = nv.y
		turned = true
	if turned:
		ps.vel_x = vx
		ps.vel_y = vy


## Tick phase 6, an Undertow circle at c struck: a player within drag_reach_m of its centre is dragged drag_m toward
## it (never past it; the wall rule), unless dashing.
static func undertow(w: World, atk: BossAttackTable, c: Vector2) -> void:
	if atk.drag_m <= 0.0 or w.player_dead() or w.is_dashing():
		return
	var to := c - w.player_pos()
	var d := Kin.length(to)
	if d <= 0.0001 or d > atk.drag_reach_m:
		return
	shift(w, to * (minf(atk.drag_m, d) / d))


## The view's read (WorldReader.boss_tide): {} with no tide; else "phase" (PULL or PUSH), "progress" (0..1000 of that
## part), "speed" (m/s now), "centre" (the boss) and "windup" (true while the bell rings, before the pull).
static func state(w: World, i: int) -> Dictionary:
	var atk := BossAi.attack_of(w, i)
	if atk == null or atk.move != M.TIDE:
		return {}
	var a := w.actors
	if a.state[i] == EnemyAi.State.WINDUP:
		var bell := {
			"phase": NONE,
			"windup": true,
			"progress": clampi(a.state_t[i] * 1000 / maxi(1, atk.windup_ticks), 0, 1000),
			"speed": 0.0,
			"centre": a.pos(i),
		}
		return TideShelter.read(w, i, atk, bell) if BossAi.table_of(w, i).dance != null else bell
	var ph := phase_of(w, i)
	if ph == NONE:
		return {}
	var st := a.state_t[i]
	var from := 0 if ph == PULL else atk.tide_pull_ticks
	var span := atk.tide_pull_ticks if ph == PULL else atk.tide_push_ticks
	var speed := rate_of(w, i, atk, ph)
	var tide := {
		"phase": ph,
		"windup": false,
		"progress": clampi((st - from) * 1000 / maxi(1, span), 0, 1000),
		"speed": speed * SimTick.TICKS_PER_SECOND,
		"centre": a.pos(i),
	}
	return TideShelter.read(w, i, atk, tide) if BossAi.table_of(w, i).dance != null else tide
