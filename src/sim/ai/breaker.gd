class_name Breaker
extends RefCounted
## The Breaker's shoulder and the broken rings from its hammer. Length, direction
## and origin are the same saved fields as any enemy's locked charge. A negative
## length records a landed charge so it can neither hit twice nor stagger on hit.

const STEP_M := 0.31
const RUN_OUT_M := 1.6
const FIRST_WAVE := 8
const WAVE_GAP := 29
const TRAVEL_TICKS := 47
const INNER_M := 4.3
const HALF_M := 0.28
const SECTORS := 8
const PITCH := 4096 / SECTORS
const ARC := 116  # Half-angle in Kin units. The other 280 units leave a gap.


static func charging(a: ActorStore, i: int) -> bool:
	return (
		a.kinds[i] == ActorStore.Kind.BREAKER
		and a.pick[i] == EliteAi.Attack.ABILITY
		and a.lock_len[i] != 0.0
		and a.state[i] in [EnemyAi.State.WINDUP, EnemyAi.State.ACTIVE, EnemyAi.State.RECOVER]
	)


static func lock_charge(w: World, i: int, e: EliteTable, distance: float) -> void:
	var a := w.actors
	var len := minf(e.range_m, distance + RUN_OUT_M)
	len = EnemyAi.clear_run(w, a.pos(i), a.lock_a[i], len, a.radius[i])
	if len >= e.radius_m:
		a.lock_len[i] = len


static func lane(a: ActorStore, i: int, e: EliteTable) -> Obb:
	var origin := Vector2(a.lock_x[i], a.lock_y[i])
	return AttackShapes.lane(
		origin, a.lock_a[i], absf(a.lock_len[i]) + e.half_width_m, e.half_width_m
	)


static func travelling(a: ActorStore, i: int) -> bool:
	return a.state_t[i] * STEP_M < absf(a.lock_len[i])


static func advance_charge(w: World, i: int) -> void:
	if Engines.frozen(w, i) or Spells.held_still(w, i):
		return
	var a := w.actors
	var done := a.state_t[i] * STEP_M
	var step := minf(STEP_M, absf(a.lock_len[i]) - done)
	# A gate can close after the warning. Never force the actor through it.
	var clear := EnemyAi.clear_run(w, a.pos(i), a.lock_a[i], step, a.radius[i])
	a.set_pos(i, a.pos(i) + Kin.dir(a.lock_a[i]) * clear)
	if clear < step:
		a.lock_len[i] = signf(a.lock_len[i]) * maxf(0.001, done + clear)


static func resolve_charge(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	if a.lock_len[i] <= 0.0 or Spells.held_still(w, i):
		return
	if not AttackShapes.disc_touches(a.pos(i), e.half_width_m, w.player_pos(), w.player.radius_m):
		return
	var before := a.hp[0]
	EliteAi._hit(w, i, e.damage, SimEvent.TAG_MELEE, a.pos(i), EliteAi.CAUSE_CHARGE)
	if a.hp[0] < before:
		a.lock_len[i] *= -1.0


static func radius(age: int, limit: float) -> float:
	if age < 0 or age > TRAVEL_TICKS:
		return 0.0
	return lerpf(INNER_M, limit, float(age) / TRAVEL_TICKS)


static func resolve_waves(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	var age := a.state_t[i] - FIRST_WAVE
	if age < 0 or age > WAVE_GAP + TRAVEL_TICKS or Spells.held_still(w, i):
		return
	var origin := Vector2(a.lock_x[i], a.lock_y[i])
	var delta := w.player_pos() - origin
	var distance := Kin.length(delta)
	var rel := (Kin.angle_of(delta) - a.lock_a[i]) & (PITCH - 1)
	if rel > ARC and rel < PITCH - ARC:
		return  # The hero's centre fits the visible slot. No extra angular padding.
	for j in 2:
		var r := radius(age - j * WAVE_GAP, e.range_m)
		if r == 0.0 or absf(distance - r) > HALF_M + w.player.radius_m:
			continue
		# Breaker has no contact damage. Use its saved contact clock to give a
		# full crest interval of grace even if the hero runs along a crest.
		var k := w.elites.ids.find(a.ids[i]) if w.elites != null else -1
		if k < 0 or w.tick < w.elites.contact_tick[k]:
			return
		w.elites.contact_tick[k] = w.tick + WAVE_GAP
		EliteAi._hit(w, i, e.basic_damage, SimEvent.TAG_AREA, origin, EliteAi.CAUSE_WAVE)
		return


static func read(w: World, i: int) -> Dictionary:
	var a := w.actors
	if (
		a.kinds[i] != ActorStore.Kind.BREAKER
		or a.pick[i] != EliteAi.Attack.ABILITY
		or a.lock_len[i] != 0.0
	):
		return {}
	if a.state[i] not in [EnemyAi.State.WINDUP, EnemyAi.State.ACTIVE, EnemyAi.State.RECOVER]:
		return {}
	var age := a.state_t[i] - FIRST_WAVE if a.state[i] == EnemyAi.State.RECOVER else -FIRST_WAVE
	if age > TRAVEL_TICKS + WAVE_GAP:
		return {}
	var limit := EliteAi.table_of(w, i).range_m
	return {
		"origin": Vector2(a.lock_x[i], a.lock_y[i]),
		"angle": a.lock_a[i],
		"radii": Vector2(radius(age, limit), radius(age - WAVE_GAP, limit)),
		"inner": INNER_M,
		"outer": limit,
		"half_width": HALF_M,
		"half_angle": ARC,
		"sectors": SECTORS,
	}
