class_name BossRewind
extends RefCounted
## The Judge rewinds its own attacks. A Bell locks its anchor once. Contact and the view
## sample the same tick and geometry, including the inactive pause before the return.
## The Judge may still return to its own past once at low health between casts.

const BELL := &"judge_bell"
const REVERSE := &"judge_reverse"
const BELL_VERDICT := &"judge_bell_verdict"
const RETURN := &"judge_return"
const SNAP := &"judge_rewind"  # Legacy event ID. A Bell must never emit it.
const HAND := 0
const FAN := 1
const FACES := 2
const PATTERNS := [&"second_verdict", &"borrowed_seconds", &"striking_hour"]
const FREE_SLACK_M := 0.05
const RING_M := 0.5
const RINGS := 12
const DIRS := 16

const SWEEP_HALF := 768  # 135 degrees total
const SWEEP_TICKS := 102
const SWEEP_INNER := 2.45
const HAND_HALF_M := 0.28
const GAP_FROM_M := 3.65
const GAP_TO_M := 6.85
const BOLT_TICKS := 90
const BOLT_FROM_M := 2.8
const BOLT_RADIUS_M := 0.34
## The middle lane stays open. Each restored quarter of attack speed also cancels
## one of the first three lanes in this list on the return.
const FAN_ANGLES := [-224, 224, -448, 448, -668, 668, -884, 884]
const FREEZE_TICKS := 72
const FACE_RADIUS_M := 1.65
const FACE_STEP_M := 4.0
const FACE_TICKS := 54
const FACE_ORDER := [0, 1, 2, 2, 1, 0]


## Use the ordinary Verdict's damage and cause of death for all three variants.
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


## The personal trail is used only for the Judge's low-health return.
static func think(w: World, i: int, tt: BossTimeTable, phase: int) -> void:
	var fs := w.boss_fight
	if w.tick % tt.step_ticks == 0:
		_keep(fs.time_bx, fs.time_by, w.actors.pos(i), tt.points)
	if phase < tt.rewind_phase:
		return
	if fs.time_bell_due < 0:
		fs.time_bell_due = w.tick + tt.bell_first_ticks
	if w.tick < fs.time_bell_due or fs.time_bell_at >= 0:
		return
	if not BossBeatPieces.plays(BossAi.table_of(w, i), BossBeatKinds.JUDGE_BELL):
		begin_bell(w, i, phase)


static func _keep(xs: PackedFloat32Array, ys: PackedFloat32Array, p: Vector2, most: int) -> void:
	xs.append(p.x)
	ys.append(p.y)
	while xs.size() > most:
		xs.remove_at(0)
		ys.remove_at(0)


## The beat index advances after begin_bell. In both later phases the Bell after a
## Time Wave is the fan. Phase two teaches the hand. Phase three follows the fan with dials.
static func pattern_of(w: World, i: int, phase: int) -> int:
	var order := BossBeats.order(w, i, phase)
	var slot := 0 if order.is_empty() else w.boss_fight.beat_k % order.size()
	var t := BossAi.table_of(w, i)
	if slot > 0:
		var previous := BossBeatKinds.attack_of(order[slot - 1])
		if previous >= 0 and t.attacks[previous].move == BossAttackTable.Move.TIME_WAVE:
			return FAN
	return FACES if phase >= t.time.late_phase and slot == 2 else HAND


static func begin_bell(w: World, i: int, phase: int) -> bool:
	var fs := w.boss_fight
	var tt := BossAi.table_of(w, i).time
	if tt == null or fs.time_boss != w.actors.ids[i] or phase < tt.rewind_phase:
		return false
	if fs.time_bell_at >= 0 or w.actors.state[i] == BossAi.GATE or BossSlow.fight_over(w):
		return false
	var kind := pattern_of(w, i, phase)
	var at := w.actors.pos(i)
	var to := w.player_pos() - at
	fs.time_bell_due = w.tick + tt.bell_every_ticks
	fs.time_bell_from = w.tick
	fs.time_bell_at = w.tick + tt.bell_cast_ticks + duration(kind)
	fs.time_bell_pattern = kind
	fs.time_bell_hits = 0
	fs.time_bell_angle = Kin.angle_of(to)
	fs.time_bell_reach = clampf(Kin.length(to) + 2.8, 9.0, 14.0)
	if kind == FACES:
		# Keep all three centres inside the walls, even with a corner target.
		var bounds := BossTime.room_of(w, i).grow(-(FACE_STEP_M + FACE_RADIUS_M))
		at = w.player_pos()
		if bounds.has_area():
			at = at.clamp(bounds.position, bounds.end)
	fs.time_bell_x = at.x
	fs.time_bell_y = at.y
	_cue(w, i, BELL, at, tt.bell_cast_ticks)
	return true


static func duration(kind: int) -> int:
	if kind == FACES:
		return FACE_TICKS * 4 + FREEZE_TICKS + 1
	return 2 * travel_ticks(kind) + FREEZE_TICKS


static func travel_ticks(kind: int) -> int:
	return SWEEP_TICKS if kind == HAND else BOLT_TICKS


static func _cue(w: World, i: int, effect: StringName, p: Vector2, amount: int) -> void:
	var id := w.actors.ids[i]
	var target := w.actors.ids[0] if effect == BELL_VERDICT else id
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, target, p)
	e.effect_id = effect
	e.amount = amount
	e.amount_applied = w.boss_fight.time_bell_pattern


static func cancel(w: World) -> void:
	var fs := w.boss_fight
	fs.time_bell_at = -1
	fs.time_bell_from = -1
	fs.time_bell_pattern = -1
	fs.time_bell_hits = 0
	fs.time_bell_angle = 0
	fs.time_bell_x = 0.0
	fs.time_bell_y = 0.0
	fs.time_bell_reach = 0.0


static func _anchor(fs: BossFightStore) -> Vector2:
	return Vector2(fs.time_bell_x, fs.time_bell_y)


static func _travel(age: int, ticks: int) -> int:
	if age < ticks:
		return maxi(0, age)
	return clampi(2 * ticks + FREEZE_TICKS - 1 - age, 0, ticks - 1)


static func _angle(fs: BossFightStore, age: int) -> int:
	var step := _travel(age, SWEEP_TICKS)
	return (fs.time_bell_angle - SWEEP_HALF + step * SWEEP_HALF * 2 / (SWEEP_TICKS - 1)) & 4095


static func _bolt_range(fs: BossFightStore, age: int) -> float:
	var u := float(_travel(age, BOLT_TICKS)) / (BOLT_TICKS - 1)
	return lerpf(BOLT_FROM_M, fs.time_bell_reach, u)


static func _cleared(w: World, tt: BossTimeTable) -> int:
	return clampi((tt.wave_cut - BossSlow.cut(w)) / maxi(1, tt.orb.amount), 0, 3)


static func _face_at(n: int) -> int:
	return n * FACE_TICKS if n < 3 else (n - 1) * FACE_TICKS + FREEZE_TICKS


static func _face(fs: BossFightStore, k: int) -> Vector2:
	return _anchor(fs) + Kin.dir(fs.time_bell_angle + 1024) * ((k - 1) * FACE_STEP_M)


## Capsule contact on the actual brass segments, with a walkable opening on return.
static func _hand_hit(w: World, age: int, returning: bool) -> bool:
	var fs := w.boss_fight
	var p := w.player_pos() - _anchor(fs)
	var dir := Kin.dir(_angle(fs, age))
	var limit := HAND_HALF_M + w.player.radius_m
	var end := GAP_FROM_M if returning else fs.time_bell_reach
	if _near_segment(p, dir * SWEEP_INNER, dir * end, limit):
		return true
	return returning and _near_segment(p, dir * GAP_TO_M, dir * fs.time_bell_reach, limit)


static func _fan_hit(w: World, tt: BossTimeTable, age: int, returning: bool) -> bool:
	var fs := w.boss_fight
	var p := w.player_pos() - _anchor(fs)
	var d := _bolt_range(fs, age)
	var start := _cleared(w, tt) if returning else 0
	for k in range(start, FAN_ANGLES.size()):
		var dir := Kin.dir(fs.time_bell_angle + FAN_ANGLES[k])
		if AttackShapes.disc_touches(dir * d, BOLT_RADIUS_M, p, w.player.radius_m):
			return true
	return false


static func _strike(w: World, i: int, t: BossTable, at: Vector2, touches: bool) -> void:
	var k := verdict_attack(t)
	if k < 0:
		return
	var id := w.actors.ids[i]
	var hp := w.actors.hp[0]
	if touches:
		var dmg := BossAi.powered(w, i, t.attacks[k].damage)
		Damage.hit(w, 0, dmg, id, id, w.take_root(), SimEvent.TAG_AREA, at, w.player_pos())
		if w.player_dead() and w.killer_attack < 0:
			w.killer_attack = k
	_cue(w, i, BELL_VERDICT, at, maxi(0, hp - w.actors.hp[0]))


static func _faces(w: World, i: int, t: BossTable, age: int) -> void:
	var fs := w.boss_fight
	if age == 2 * FACE_TICKS + 1:
		_cue(w, i, REVERSE, _face(fs, 2), FREEZE_TICKS)
	for n in FACE_ORDER.size():
		if age == _face_at(n):
			var p := _face(fs, FACE_ORDER[n])
			var hit := AttackShapes.disc_touches(
				p, FACE_RADIUS_M, w.player_pos(), w.player.radius_m
			)
			_strike(w, i, t, p, hit)
			return


static func advance(w: World, i: int, t: BossTable) -> void:
	var fs := w.boss_fight
	var phase := w.bosses.phase[BossAi.entry_of(w, i)]
	if fs.time_bell_at < 0:
		_return(w, i, t, phase)
		return
	if w.tick >= fs.time_bell_at or w.actors.state[i] == BossAi.GATE or fs.time_bell_pattern < 0:
		cancel(w)
		return
	var age := w.tick - fs.time_bell_from - t.time.bell_cast_ticks
	if age < 0:
		return
	var kind := fs.time_bell_pattern
	if kind == FACES:
		_faces(w, i, t, age)
		return
	var ticks := travel_ticks(kind)
	if age == ticks:
		_cue(w, i, REVERSE, _anchor(fs), FREEZE_TICKS)
	if age >= ticks and age < ticks + FREEZE_TICKS:
		return
	var returning := age >= ticks + FREEZE_TICKS
	if kind == HAND and age == ticks + FREEZE_TICKS:
		w.bosses.exposed_t[BossAi.entry_of(w, i)] = ticks + t.weak_ticks
	var bit := 2 if returning else 1
	if fs.time_bell_hits & bit:
		return
	var hit := _hand_hit(w, age, returning) if kind == HAND else _fan_hit(w, t.time, age, returning)
	if hit:
		fs.time_bell_hits |= bit
		_strike(w, i, t, w.player_pos(), true)


## The view consumes absolute positions and the simulation's tick. A restored
## mid-pattern snapshot shows the same geometry immediately.
static func state(w: World, i: int) -> Dictionary:
	var fs := w.boss_fight
	var kind := fs.time_bell_pattern
	if fs.time_bell_at < 0 or kind < 0:
		return {"rewind": false, "bell": -1}
	var tt := BossAi.table_of(w, i).time
	var age := w.tick - fs.time_bell_from - tt.bell_cast_ticks
	var out := {
		"rewind": true,
		"pattern": PATTERNS[kind],
		"bell": clampi(1000 + age * 1000 / tt.bell_cast_ticks, 0, 1000),
		"bell_left": maxi(0, -age),
		"pivot": _anchor(fs),
		"aim": fs.time_bell_angle,
		"reach": fs.time_bell_reach,
		"age": age,
	}
	if kind == FACES:
		out["faces"] = _face_views(fs, age, tt.bell_cast_ticks)
		out["reverse"] = age > 2 * FACE_TICKS
		return out
	var ticks := travel_ticks(kind)
	out["reverse"] = age >= ticks
	out["frozen"] = age >= ticks and age < ticks + FREEZE_TICKS
	out["turn"] = clampi((age - ticks) * 1000 / FREEZE_TICKS, 0, 1000)
	if kind == HAND:
		out["angle"] = _angle(fs, age)
		out["half_arc"] = SWEEP_HALF
		out["inner"] = SWEEP_INNER
		out["half_width"] = HAND_HALF_M
		out["gap_from"] = GAP_FROM_M
		out["gap_to"] = GAP_TO_M
	else:
		var lanes := []
		var cleared := _cleared(w, tt)
		for k in FAN_ANGLES.size():
			var dir := Kin.dir(fs.time_bell_angle + FAN_ANGLES[k])
			(
				lanes
				. append(
					{
						"from": _anchor(fs) + dir * BOLT_FROM_M,
						"to": _anchor(fs) + dir * fs.time_bell_reach,
						"bolt": _anchor(fs) + dir * _bolt_range(fs, age),
						"cleared": k < cleared,
					}
				)
			)
		out["lanes"] = lanes
		out["radius"] = BOLT_RADIUS_M
	return out


static func _face_views(fs: BossFightStore, age: int, cast: int) -> Array:
	var faces := []
	for k in 3:
		var first := _face_at(k)
		var last := _face_at(5 - k)
		var due := first if age <= first else last
		var span := cast if due == 0 else FACE_TICKS
		if k == 2 and due == last:
			span = FREEZE_TICKS
		var elapsed := age - (first if age < last else last)
		(
			faces
			. append(
				{
					"centre": _face(fs, k),
					"radius": FACE_RADIUS_M,
					"progress": clampi(1000 - (due - age) * 1000 / span, 0, 1000),
					"flash": elapsed if elapsed >= 0 and elapsed < 12 else -1,
					"finished": age > last,
				}
			)
		)
	return faces


## Geometry shared with pending hostile-shot checks and the Siege Engine.
static func crosses(
	p: Vector2, v: Vector2, r: float, life: int, spot: Vector2, reach: float, a: int, b: int
) -> bool:
	var last := mini(b, life)
	if last <= a:
		return false
	return _near_segment(spot, p + v * a, p + v * last, reach + r)


## True when `c` is within `d` of the segment from `a` to `b`.
static func _near_segment(c: Vector2, a: Vector2, b: Vector2, d: float) -> bool:
	var ab := b - a
	var len2 := ab.dot(ab)
	var u := 0.0 if len2 <= 0.0 else clampf((c - a).dot(ab) / len2, 0.0, 1.0)
	var off := c - (a + ab * u)
	return off.dot(off) <= d * d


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


## The Judge's own return, once. Staying close denies its heal.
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
