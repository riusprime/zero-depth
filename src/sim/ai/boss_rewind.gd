class_name BossRewind
extends RefCounted
## The Clockwork Judge's signature, the Rewind, and its own return (BossTimeTable; BossFightStore.time_*).
## - The trails: while the Judge lives, where the hero stood and where the Judge stood are kept, a point every
##   step_ticks (on ticks that are a multiple of it), the last `points` of them. A dead hero leaves no point.
## - The pale copy (copy_of): from rewind_phase on, where the hero stood trail_ticks ago (late_trail_ticks from
##   late_phase): the trail's point that many steps before its newest, its oldest while the trail is still short.
## - The Bell: bell_first_ticks into rewind_phase, then every bell_every_ticks from one cast's start to the next,
##   the Judge's bell is cast beside whatever it is doing (not an attack: its attacks go on); bell_cast_ticks later
##   it tolls and the hero is thrown to where the copy stands then. From late_phase it tolls late_tolls times,
##   toll_gap_ticks apart. A cast never begins during a phase gate or with the hero dead or outside the arena. A
##   Judge whose rhythm plays the Bell as a beat (BossBeatKinds.JUDGE_BELL) casts it only as that beat: then only its
##   light attacks run beside it, so the throw lands you where nothing else is marked.
## - The landing is fixed as the wait for a toll begins (fix_landing), so the hero is shown where it will land for the
##   whole wait: where the copy will stand at the toll (the trail is longer than any wait, so that point is already
##   kept), or, when a hostile shot alive then would pass within the hero's radius + LAND_MARGIN_M of it in the
##   LAND_CLEAR_TICKS after the toll, the first spot of free_spot's rings round it that no shot crosses. Never into a
##   wall, a gear or the Judge's body: with no spot free of shots the first free spot is kept, and with no free spot
##   at all the hero stays where it is.
## - The throw (the toll): a dash does not prevent it and it deals no damage. The hero lands on the fixed spot (on the
##   nearest free spot to it if a gear or the Judge took it meanwhile), and every hostile shot, alive or queued, that
##   would pass within that reach of it in the next LAND_CLEAR_TICKS goes: shots fired during the wait could not be
##   foreseen when the spot was fixed, and the hero must land where it was shown, so the shots give way, not the spot.
## - The Bell's Verdict: each toll brings a Verdict of its own (the size and damage of the Judge's `verdict` attack,
##   read from it; none when it has no such attack). Its square stands on the landing while the toll is awaited,
##   locks where the hero lands, and drops bell_verdict_ticks after it: the hero is thrown onto the square and has
##   that long to leave it. It hits once, as a Verdict does (the same damage, tags and death cause), whatever the
##   Judge is doing then. The Judge's ordinary Verdict follows the hero, not the copy.
## - The Judge's return: once, in return_phase, with return_hp_permille of that phase's bar left and between two of
##   its attacks, it goes back to where it stood return_ticks ago (when that spot is free) and recovers
##   return_heal_permille of the bar, unless the hero is within return_near_m of its edge.
## Each tells the event log with a STATUS_APPLY (BELL, SNAP, BELL_VERDICT, RETURN): for the views and the tests,
## never read back.
## Pure: no stream is drawn; everything follows from the clock and the positions.

## STATUS_APPLY effects. BELL: a cast or a later toll's wait begins (source and target the Judge; amount = the ticks
## to the toll). SNAP: the hero was thrown (target the hero, pos = where it landed, amount = how far, mm).
## BELL_VERDICT: a Bell's Verdict dropped (target the hero, pos = its square's centre, amount = the HP it cost, 0 when
## it missed). RETURN: the Judge went back (pos = where it stands now, amount = the HP it recovered).
const BELL := &"judge_bell"
const SNAP := &"judge_rewind"
const BELL_VERDICT := &"judge_bell_verdict"
const RETURN := &"judge_return"
## A thrown hero keeps this much clear of walls and bodies.
const FREE_SLACK_M := 0.05
## free_spot looks on RINGS rings, RING_M apart, DIRS spots on each.
const RING_M := 0.5
const RINGS := 12
const DIRS := 16
## The landing is kept clear of hostile shots for this many ticks after the toll (0.5 s), this far past the hero's
## radius.
const LAND_CLEAR_TICKS := 30
const LAND_MARGIN_M := 0.25


## True while boss i's Rewind is on: its copy follows the hero and its Bell tolls.
static func active(w: World, i: int) -> bool:
	var tt := BossAi.table_of(w, i).time
	if tt == null or w.boss_fight.time_boss != w.actors.ids[i]:
		return false
	return w.bosses.phase[BossAi.entry_of(w, i)] >= tt.rewind_phase


## How far behind the hero the copy trails in `phase`, in ticks.
static func trail_of(tt: BossTimeTable, phase: int) -> int:
	return tt.late_trail_ticks if phase >= tt.late_phase else tt.trail_ticks


## Where the pale copy stands in `phase` (the hero itself before any point was kept).
static func copy_of(w: World, tt: BossTimeTable, phase: int) -> Vector2:
	return _back(
		w.boss_fight.time_px,
		w.boss_fight.time_py,
		trail_of(tt, phase) / tt.step_ticks,
		w.player_pos()
	)


## The attack a Bell's Verdict takes its square and damage from: the table's first `verdict` (an index into its
## attacks), or -1.
static func verdict_attack(t: BossTable) -> int:
	for k in t.attacks.size():
		if t.attacks[k].move == BossAttackTable.Move.VERDICT:
			return k
	return -1


## The point `steps` before the newest of a trail (its oldest when it is shorter; `none` when it is empty).
static func _back(
	xs: PackedFloat32Array, ys: PackedFloat32Array, steps: int, none: Vector2
) -> Vector2:
	if xs.is_empty():
		return none
	var k := maxi(0, xs.size() - 1 - steps)
	return Vector2(xs[k], ys[k])


## Tick phase 3 (BossTime.think), boss i in `phase`: the trails gain their point, and the Bell's cast begins when due.
static func think(w: World, i: int, tt: BossTimeTable, phase: int) -> void:
	var bs := w.boss_fight
	if w.tick % tt.step_ticks == 0:
		if not w.player_dead():
			_keep(bs.time_px, bs.time_py, w.player_pos(), tt.points)
		_keep(bs.time_bx, bs.time_by, w.actors.pos(i), tt.points)
	if phase < tt.rewind_phase:
		return
	if bs.time_bell_due < 0:
		bs.time_bell_due = w.tick + tt.bell_first_ticks
	if w.tick < bs.time_bell_due or bs.time_bell_at >= 0:
		return
	if BossBeatPieces.plays(BossAi.table_of(w, i), BossBeatKinds.JUDGE_BELL):
		return  # Its rhythm casts it (begin_bell)
	begin_bell(w, i, phase)


## The Bell's cast begins now for boss i in `phase` (its own clock, or its rhythm's Bell beat). False when it cannot: no
## Rewind yet, a toll already awaited, a phase gate, or the hero dead or outside the arena.
static func begin_bell(w: World, i: int, phase: int) -> bool:
	var bs := w.boss_fight
	var tt := BossAi.table_of(w, i).time
	if tt == null or bs.time_boss != w.actors.ids[i] or phase < tt.rewind_phase:
		return false
	if bs.time_bell_at >= 0 or w.actors.state[i] == BossAi.GATE or BossSlow.fight_over(w):
		return false
	bs.time_bell_due = w.tick + tt.bell_every_ticks
	bs.time_tolls = (tt.late_tolls if phase >= tt.late_phase else 1) - 1
	_wait(w, i, tt.bell_cast_ticks)
	return true


static func _keep(xs: PackedFloat32Array, ys: PackedFloat32Array, p: Vector2, most: int) -> void:
	xs.append(p.x)
	ys.append(p.y)
	while xs.size() > most:
		xs.remove_at(0)
		ys.remove_at(0)


## The Bell tolls `ticks` from now.
static func _wait(w: World, i: int, ticks: int) -> void:
	var bs := w.boss_fight
	var id := w.actors.ids[i]
	bs.time_bell_from = w.tick
	bs.time_bell_at = w.tick + ticks
	fix_landing(w, i, ticks)
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, id, w.actors.pos(i))
	e.effect_id = BELL
	e.amount = ticks
	e.amount_applied = bs.time_tolls


## Tick phase 6 (BossTime.advance), boss i alive and the fight on: a Bell's Verdict due drops; a toll due throws the
## hero onto its landing (cleared of shots) and locks its Verdict's square there; the Judge's return.
static func advance(w: World, i: int, t: BossTable) -> void:
	var bs := w.bosses
	var fs := w.boss_fight
	var tt := t.time
	var phase := bs.phase[BossAi.entry_of(w, i)]
	if fs.time_bv_at >= 0 and w.tick >= fs.time_bv_at:
		_drop(w, i, t)
	if fs.time_bell_at >= 0 and w.tick >= fs.time_bell_at:
		var at := _landing(w, i)
		if not w.player_dead():
			clear_landing(w, at)
		_throw(w, i, at)
		if verdict_attack(t) >= 0:
			fs.time_bv_x = at.x
			fs.time_bv_y = at.y
			fs.time_bv_at = w.tick + tt.bell_verdict_ticks
		if fs.time_tolls > 0:
			fs.time_tolls -= 1
			_wait(w, i, tt.toll_gap_ticks)
		else:
			_no_toll(w)
	_return(w, i, t, phase)


## The locked Bell's Verdict of boss i drops: the hero touching its square takes the `verdict` attack's damage, once.
static func _drop(w: World, i: int, t: BossTable) -> void:
	var bs := w.boss_fight
	var c := Vector2(bs.time_bv_x, bs.time_bv_y)
	bs.time_bv_at = -1
	var k := verdict_attack(t)
	if k < 0:
		return
	var atk := t.attacks[k]
	var id := w.actors.ids[i]
	var hp := w.actors.hp[0]
	var p := w.player_pos()
	var square := BossJudge.square_of(c, atk.square_half_m)
	if Collide.circle_vs_obb(p, w.player.radius_m, square) != Vector2.ZERO:
		var dmg := BossAi.powered(w, i, atk.damage)
		Damage.hit(w, 0, dmg, id, id, w.take_root(), SimEvent.TAG_AREA, c, p)
		if w.player_dead() and w.killer_attack < 0:
			w.killer_attack = k
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, w.actors.ids[0], c)
	e.effect_id = BELL_VERDICT
	e.amount = maxi(0, hp - w.actors.hp[0])


## No toll is awaited (the next cast keeps its own clock).
static func _no_toll(w: World) -> void:
	w.boss_fight.time_bell_at = -1
	w.boss_fight.time_bell_from = -1
	w.boss_fight.time_tolls = 0
	w.boss_fight.time_land = -1


## The fight ended: no toll is awaited and no Bell's Verdict hangs.
static func cancel(w: World) -> void:
	_no_toll(w)
	w.boss_fight.time_bv_at = -1


## The Bell's Verdict squares of boss i, the locked one first: each {"center", "half", "locked" (false while it
## stands on the landing before the toll), "left" (ticks until it drops)}.
static func squares(w: World, i: int, tt: BossTimeTable) -> Array[Dictionary]:
	var bs := w.boss_fight
	var out: Array[Dictionary] = []
	var t := BossAi.table_of(w, i)
	var k := verdict_attack(t)
	if k < 0:
		return out
	var half := t.attacks[k].square_half_m
	if bs.time_bv_at >= 0:
		var c := Vector2(bs.time_bv_x, bs.time_bv_y)
		var left := maxi(0, bs.time_bv_at - w.tick)
		out.append({"center": c, "half": half, "locked": true, "left": left})
	if bs.time_bell_at >= 0:
		var wait := maxi(0, bs.time_bell_at - w.tick) + tt.bell_verdict_ticks
		out.append({"center": landing_shown(w), "half": half, "locked": false, "left": wait})
	return out


## Where the copy will stand `ticks` from now in `phase`: the trail's point as many steps fewer back as points will be
## kept before then (the newest when the wait is longer than the trail).
static func copy_at(w: World, tt: BossTimeTable, phase: int, ticks: int) -> Vector2:
	var kept := (w.tick + ticks) / tt.step_ticks - w.tick / tt.step_ticks
	var steps := maxi(0, trail_of(tt, phase) / tt.step_ticks - kept)
	return _back(w.boss_fight.time_px, w.boss_fight.time_py, steps, w.player_pos())


## Fixes where the toll `ticks` from now throws the hero (the class comment's rule): the first of the copy's spot
## then and free_spot's rings round it that is free and that no hostile shot alive now crosses in the
## LAND_CLEAR_TICKS after the toll; else the first free one; else none (time_land 0: the hero stays).
static func fix_landing(w: World, i: int, ticks: int) -> void:
	var fs := w.boss_fight
	var tt := BossAi.table_of(w, i).time
	var to := copy_at(w, tt, w.bosses.phase[BossAi.entry_of(w, i)], ticks)
	var shots := _shot_paths(w, ticks, ticks + LAND_CLEAR_TICKS)
	var reach := w.player.radius_m + LAND_MARGIN_M
	fs.time_land = 0
	for n in 1 + RINGS * DIRS:
		var p := ring_spot(to, n)
		if not is_free(w, i, p):
			continue
		var clear := not _meets(shots, p, reach)
		if clear or fs.time_land == 0:
			fs.time_land = 1
			fs.time_land_x = p.x
			fs.time_land_y = p.y
		if clear:
			return


## Where the awaited toll will throw the hero, as fixed (the hero's own place when no spot was free).
static func landing_shown(w: World) -> Vector2:
	var fs := w.boss_fight
	return Vector2(fs.time_land_x, fs.time_land_y) if fs.time_land == 1 else w.player_pos()


## Where the toll throws the hero now: the fixed spot, or the nearest free spot to it when a gear or the Judge took it
## during the wait (the hero's own place when none was fixed).
static func _landing(w: World, i: int) -> Vector2:
	var at := landing_shown(w)
	if w.boss_fight.time_land != 1 or is_free(w, i, at):
		return at
	return free_spot(w, i, at)


## Every hostile shot, alive or queued, that would pass within the hero's radius + LAND_MARGIN_M of `at` in its next
## LAND_CLEAR_TICKS moves goes.
static func clear_landing(w: World, at: Vector2) -> void:
	var p := w.projectiles
	var reach := w.player.radius_m + LAND_MARGIN_M
	var gone := PackedInt32Array()
	for k in p.size():
		if p.team[k] == ActorStore.TEAM_PLAYER:
			continue
		var from := Vector2(p.pos_x[k], p.pos_y[k])
		var v := Vector2(p.vel_x[k], p.vel_y[k])
		if crosses(from, v, p.radius[k], p.life[k], at, reach, 0, LAND_CLEAR_TICKS):
			gone.append(k)
	if not gone.is_empty():
		p.remove_sorted(gone)
	w.drop_pending_hostile_crossing(at, reach, LAND_CLEAR_TICKS)


## True when a shot at `p` moving `v` a tick, `r` wide, with `life` moves left, passes within `reach` + r of `spot`
## between its move `a` and move `b` from now (a straight line: the walls it might meet first are not looked at, so it
## errs on the side of the hero).
static func crosses(
	p: Vector2, v: Vector2, r: float, life: int, spot: Vector2, reach: float, a: int, b: int
) -> bool:
	var last := mini(b, life)
	if last <= a:
		return false
	return _near_segment(spot, p + v * a, p + v * last, reach + r)


## The hostile shots alive now as the segments they sweep between their move `a` and move `b` from now: [from, to,
## reach past the hero's] for each, flat.
static func _shot_paths(w: World, a: int, b: int) -> Array:
	var p := w.projectiles
	var out := []
	for k in p.size():
		var last := mini(b, p.life[k])
		if p.team[k] == ActorStore.TEAM_PLAYER or last <= a:
			continue
		var from := Vector2(p.pos_x[k], p.pos_y[k])
		var v := Vector2(p.vel_x[k], p.vel_y[k])
		out.append_array([from + v * a, from + v * last, p.radius[k]])
	return out


static func _meets(shots: Array, spot: Vector2, reach: float) -> bool:
	for k in range(0, shots.size(), 3):
		if _near_segment(spot, shots[k], shots[k + 1], reach + float(shots[k + 2])):
			return true
	return false


## True when `c` is within `d` of the segment from `a` to `b`.
static func _near_segment(c: Vector2, a: Vector2, b: Vector2, d: float) -> bool:
	var ab := b - a
	var len2 := ab.dot(ab)
	var u := 0.0 if len2 <= 0.0 else clampf((c - a).dot(ab) / len2, 0.0, 1.0)
	var off := c - (a + ab * u)
	return off.dot(off) <= d * d


## Throws the hero to `to` (or the nearest free spot to it) for boss i. Returns where it stands afterwards.
static func snap(w: World, i: int, to: Vector2) -> Vector2:
	return _throw(w, i, free_spot(w, i, to))


## Throws the hero to `at` for boss i (the SNAP event). Returns where it stands afterwards.
static func _throw(w: World, i: int, at: Vector2) -> Vector2:
	if w.player_dead():
		return w.player_pos()
	var from := w.player_pos()
	w.actors.set_pos(0, at)
	var id := w.actors.ids[i]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, w.actors.ids[0], at)
	e.effect_id = SNAP
	e.amount = int(Kin.length(at - from) * 1000.0)
	return at


## The spot nearest `to` where the hero fits (is_free): `to` itself, else the first free spot on rings round it, RING_M
## apart, the nearer ring first and each from the same heading round; the hero's own place when none is free.
static func free_spot(w: World, i: int, to: Vector2) -> Vector2:
	for n in 1 + RINGS * DIRS:
		var p := ring_spot(to, n)
		if is_free(w, i, p):
			return p
	return w.player_pos()


## The n-th spot free_spot looks at round `to`: `to` itself, then ring by ring, each from the same heading round.
static func ring_spot(to: Vector2, n: int) -> Vector2:
	if n == 0:
		return to
	var ring := (n - 1) / DIRS + 1
	var d := (n - 1) % DIRS
	return to + Kin.dir(d * 4096 / DIRS) * (ring * RING_M)


## True when the hero fits at p: clear of every wall (the gears are walls) and of boss i's body by FREE_SLACK_M, and
## inside the boss room when the fight has one.
static func is_free(w: World, i: int, p: Vector2) -> bool:
	var pr := w.player.radius_m + FREE_SLACK_M
	var room := w.bosses.arena
	if room.has_area() and not room.has_point(p):
		return false
	if Kin.length(p - w.actors.pos(i)) < w.actors.radius[i] + pr:
		return false
	return EnemyAi.clear_of_walls(w, p, pr)


## The Judge's own return (the class comment's rule), once.
static func _return(w: World, i: int, t: BossTable, phase: int) -> void:
	var bs := w.boss_fight
	var tt := t.time
	var a := w.actors
	if bs.time_back == 1 or phase != tt.return_phase or tt.return_hp_permille <= 0:
		return
	if a.state[i] != EnemyAi.State.MOVE:
		return
	var floor_pm := t.phase_threshold[phase + 1] if phase + 1 < t.phase_threshold.size() else 0
	var bar := t.phase_threshold[phase] - floor_pm  # The phase's bar, per mille of max HP
	var left := a.hp[i] * 1000 - floor_pm * a.max_hp[i]  # What is left of it, in thousandths of an HP
	if left * 1000 > bar * tt.return_hp_permille * a.max_hp[i]:
		return
	bs.time_back = 1
	var near := Kin.length(w.player_pos() - a.pos(i)) - a.radius[i] <= tt.return_near_m
	var to := _back(bs.time_bx, bs.time_by, tt.return_ticks / tt.step_ticks, a.pos(i))
	var clear := Kin.length(to - w.player_pos()) >= a.radius[i] + w.player.radius_m + FREE_SLACK_M
	if clear and EnemyAi.clear_of_walls(w, to, a.radius[i]):
		a.set_pos(i, to)
	var heal := 0
	if not near and not w.player_dead():
		heal = mini(a.max_hp[i] - a.hp[i], bar * tt.return_heal_permille * a.max_hp[i] / 1000000)
		a.hp[i] += heal
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, a.ids[i], a.ids[i], a.ids[i], a.pos(i))
	e.effect_id = RETURN
	e.amount = heal


## The view's read (BossTime.state adds it): "rewind" (true while it is on), and then "copy" (where the pale copy
## stands), "trail" (how far behind it follows, ticks), "bell" (0..1000 toward the toll pending, -1 none), "bell_left"
## (ticks to it, -1 none), "tolls" (the tolls after it), "bell_in" (ticks until the next cast begins) and
## "bell_squares" (the Bell's Verdict squares: `squares`); while a toll is awaited, "land" (where it throws the
## hero: fix_landing, shown for the whole wait).
static func state(w: World, i: int) -> Dictionary:
	var bs := w.bosses
	var fs := w.boss_fight
	if not active(w, i):
		return {"rewind": false}
	var tt := BossAi.table_of(w, i).time
	var phase := bs.phase[BossAi.entry_of(w, i)]
	var out := {
		"rewind": true,
		"copy": copy_of(w, tt, phase),
		"trail": trail_of(tt, phase),
		"bell": -1,
		"bell_left": -1,
		"tolls": fs.time_tolls,
		"bell_in": maxi(0, fs.time_bell_due - w.tick),
		"bell_squares": squares(w, i, tt),
	}
	if fs.time_bell_at >= 0:
		var span := maxi(1, fs.time_bell_at - fs.time_bell_from)
		out["bell"] = clampi((w.tick - fs.time_bell_from) * 1000 / span, 0, 1000)
		out["bell_left"] = maxi(0, fs.time_bell_at - w.tick)
		out["land"] = landing_shown(w)
	return out
