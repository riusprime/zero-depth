class_name ElitePatterns
extends RefCounted
## Extra elite patterns. Only ordinary attack fields cross ticks, including
## through a save. lock_x/y holds the warning origin. lock_len records lane
## travel (negative after contact), tether state or remaining banner HP.
const K := ActorStore.Kind
const S := EnemyAi.State
const BASIC := 0
const ABILITY := 1
const STEP_TICKS := 15
const DUEL_STEP := .059
const LUNGE := .27
const RUN := .39
const SWEEP_TURN := 566
const SWEEP_HALF := 770
const BANK := 820
const GUARD_TICKS := 216
const SLACK := 42
const PULL := 14
const MISS := -1.0


static func owns(kind: int) -> bool:
	return kind >= K.IRON_DUELIST and kind <= K.HARPOONER


## Only outside forces are suppressed. The two measured steps, committed
## charge, dash and wall collision still use the ordinary movement pipeline.
static func braced(a: ActorStore, i: int) -> bool:
	return owns(a.kinds[i]) and (a.state[i] == S.WINDUP or a.state[i] == S.ACTIVE)


## NativeMove resolves heavy vs normal contacts by moving only the normal
## body. Grow the two zero-filled masks only when the first elite braces.
static func brace_pairs(w: World, through: PackedInt32Array, heavy: PackedInt32Array) -> void:
	var a := w.actors
	for id in w.elites.ids:
		var i := a.index_of(id)
		if i > 0 and braced(a, i):
			if heavy.is_empty():
				through.resize(a.size())
				heavy.resize(a.size())
			heavy[i] = 1


static func choose(w: World, i: int, e: EliteTable, dist: float) -> void:
	var a := w.actors
	if a.cd[i] > 0:
		return
	if a.kinds[i] == K.STANDARD_BEARER:
		if dist > e.range_m:
			return
		if not _near_allies(w, i, e):
			if dist <= e.radius_m + w.player.radius_m:
				_sweep(w, i, e)
			return
	elif dist > e.range_m:
		return
	elif not _exit_open(w, a.pos(i), a.facing[i], e.half_width_m):
		a.cd[i] = 12
		return
	a.cd[i] = e.every_ticks
	EliteAi._begin(w, i, ABILITY, e.windup_ticks)
	match a.kinds[i]:
		K.RAMPART:
			_lock(w, i, e.radius_m)
		K.HARPOONER:
			a.lock_len[i] = EnemyAi.clear_run(w, a.pos(i), a.lock_a[i], e.range_m, .05)
		K.IRON_DUELIST:
			_aim_duelist(w, i, e)


## At commitment the player needs one body-width exit beyond the actual
## warning edge. A bank may already leave the player clear of the lane.
## A centimetre of tolerance lets a hero touching a wall step away from it.
static func _exit_open(w: World, at: Vector2, angle: int, width: float) -> bool:
	var p := w.player_pos()
	var side := Kin.dir((angle + 1024) & 4095)
	var offset := (p - at).dot(side)
	var margin := width + w.player.radius_m + .12
	if absf(offset) >= margin:
		return true
	for sign_side: float in [-1.0, 1.0]:
		var goal := p + side * (sign_side * margin - offset)
		if w.wall_entry(p, goal, w.player.radius_m - .01) < 0:
			return true
	return false


static func _lock(w: World, i: int, length: float) -> void:
	var a := w.actors
	a.lock_len[i] = maxf(.001, EnemyAi.clear_run(w, a.pos(i), a.lock_a[i], length, a.radius[i]))


static func _aim_duelist(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	var to := w.player_pos() - a.pos(i)
	a.lock_x[i] = a.pos_x[i]
	a.lock_y[i] = a.pos_y[i]
	a.lock_a[i] = Kin.angle_of(to)
	a.facing[i] = a.lock_a[i]
	_lock(w, i, clampf(Kin.length(to) - e.radius_m, 0, e.range_m - e.radius_m))


static func _sweep(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	a.cd[i] = e.every_ticks
	EliteAi._begin(w, i, BASIC, e.windup_ticks)


static func _bank(w: World, i: int, e: EliteTable) -> bool:
	var a := w.actors
	var to := Kin.angle_of(w.player_pos() - a.pos(i))
	var angle := Kin.turn_toward(a.facing[i], to, BANK)
	if Kin.angle_diff(angle, a.facing[i]) < 192:
		var turn := 1 if ((to - a.facing[i]) & 4095) < 2048 else -1
		angle = (a.facing[i] + turn * 192) & 4095
	if not _exit_open(w, a.pos(i), angle, e.half_width_m):
		return false
	a.facing[i] = angle
	EliteAi._begin(w, i, BASIC, e.basic_windup_ticks)
	_lock(w, i, e.basic_range_m)
	return true


static func wind(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	if a.kinds[i] == K.IRON_DUELIST and a.pick[i] == ABILITY:
		if a.state_t[i] <= STEP_TICKS * 2 and not w.player_dead():
			_aim_duelist(w, i, e)
			# After its second step the Duelist stops tracking. Recheck
			# the final direction before raising the guard.
			if a.state_t[i] == STEP_TICKS * 2:
				if not _exit_open(w, a.pos(i), a.lock_a[i], e.half_width_m):
					a.cd[i] = 12
					EnemyAi.enter_state(a, i, S.MOVE)


static func start(w: World, i: int) -> void:
	var a := w.actors
	if a.kinds[i] == K.STANDARD_BEARER and a.pick[i] == ABILITY:
		a.lock_len[i] = banner_hp(a, i)


static func active(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	var age := a.state_t[i]
	var special := a.pick[i] == ABILITY
	var can_follow := not w.player_dead() and EnemyAi.sees_player(w, a.pos(i))
	match a.kinds[i]:
		K.IRON_DUELIST:
			if special:
				if age * LUNGE < absf(a.lock_len[i]):
					return
				if can_follow:
					EliteAi._begin(w, i, BASIC, e.basic_windup_ticks)
					return
		K.RAMPART:
			if age * RUN < absf(a.lock_len[i]):
				return
			if special and not crashed(a, i, e) and can_follow and _bank(w, i, e):
				return
		K.STANDARD_BEARER:
			if special:
				if age < GUARD_TICKS and _near_allies(w, i, e):
					return
				if (
					can_follow
					and Kin.length(w.player_pos() - a.pos(i)) <= e.radius_m + w.player.radius_m
				):
					_sweep(w, i, e)
					return
				a.lock_len[i] = 0.0
				a.cd[i] = mini(a.cd[i], 36)
		K.HARPOONER:
			if a.lock_len[i] > 0 and age < SLACK + PULL:
				return
			if a.lock_len[i] > 0:
				a.lock_len[i] = 0.0
	EnemyAi.enter_state(a, i, S.RECOVER)


static func move(w: World, i: int) -> void:
	var a := w.actors
	if Engines.frozen(w, i) or Spells.held_still(w, i) or w.player_dead():
		return
	var kind := a.kinds[i]
	var age := a.state_t[i]
	if a.state[i] == S.WINDUP:
		if kind == K.IRON_DUELIST and a.pick[i] == ABILITY and age < STEP_TICKS * 2:
			if age % STEP_TICKS < 10 and a.lock_len[i] > DUEL_STEP:
				a.set_pos(i, a.pos(i) + Kin.dir(a.lock_a[i]) * DUEL_STEP)
		return
	if a.state[i] != S.ACTIVE:
		return
	if kind == K.HARPOONER and a.lock_len[i] > 0 and age >= SLACK:
		if _escaped(w, i):
			_miss(w, i)
			return
		var to := a.pos(i) - w.player_pos()
		var amount := minf(EliteAi.table_of(w, i).radius_m / PULL, Kin.length(to) - 1.15)
		if amount > 0 and not w.is_dashing():
			a.set_pos(0, w.player_pos() + Kin.dir(Kin.angle_of(to)) * amount)
	if kind != K.RAMPART and (kind != K.IRON_DUELIST or a.pick[i] != ABILITY):
		return
	var speed := RUN if kind == K.RAMPART else LUNGE
	var step := minf(speed, absf(a.lock_len[i]) - age * speed)
	var clear := EnemyAi.clear_run(w, a.pos(i), a.lock_a[i], step, a.radius[i])
	a.set_pos(i, a.pos(i) + Kin.dir(a.lock_a[i]) * clear)
	if clear < step:
		a.lock_len[i] = signf(a.lock_len[i]) * maxf(.001, age * speed + clear)


static func _miss(w: World, i: int) -> void:
	var a := w.actors
	var to := w.player_pos() - a.pos(i)
	var angle := a.lock_a[i] if a.state_t[i] == 0 else Kin.angle_of(to)
	var length := a.lock_len[i] if a.state_t[i] == 0 else Kin.length(to)
	var clipped := EnemyAi.clear_run(w, a.pos(i), angle, length, .05)
	var tip := a.pos(i) + Kin.dir(angle) * clipped
	a.facing[i] = angle
	a.lock_x[i] = tip.x
	a.lock_y[i] = tip.y
	a.lock_len[i] = MISS


static func _escaped(w: World, i: int) -> bool:
	var a := w.actors
	var line := w.player_pos() - a.pos(i)
	if not EnemyAi.sees_player(w, a.pos(i)):
		return true
	# A dash along the rope does not sever it. Check the lateral component
	# while slack, including the first tightening tick before movement.
	return w.is_dashing() and absf(w.dash_dir.cross(Kin.dir(Kin.angle_of(line)))) > .55


## A newly solid wall or another heavy can still force a braced body
## away from its mark. Cancel the displaced strike instead of restoring
## a stale position through a wall or hitting from an invisible origin.
static func _dislodged(a: ActorStore, i: int) -> bool:
	var kind := a.kinds[i]
	var duel := kind == K.IRON_DUELIST and a.pick[i] == ABILITY
	var expected := origin(a, i)
	if a.state[i] == S.WINDUP:
		if duel and a.state_t[i] < STEP_TICKS * 2:
			return false
	elif kind == K.RAMPART or duel:
		var step := RUN if kind == K.RAMPART else LUNGE
		var distance := minf((a.state_t[i] + 1) * step, absf(a.lock_len[i]))
		expected += Kin.dir(a.lock_a[i]) * distance
	elif kind == K.HARPOONER and a.lock_len[i] < 0:
		return false  # Already reeling. The stored point is the loose tip.
	return a.pos(i).distance_squared_to(expected) > .05 * .05


static func resolve(w: World, i: int, e: EliteTable) -> void:
	var a := w.actors
	if braced(a, i) and _dislodged(a, i):
		a.cd[i] = 12
		EnemyAi.enter_state(a, i, S.MOVE)
		return
	if a.state[i] != S.ACTIVE or Spells.held_still(w, i):
		return
	var age := a.state_t[i]
	var kind := a.kinds[i]
	var p := w.player_pos()
	var r := w.player.radius_m
	var special := a.pick[i] == ABILITY
	var amount := e.damage if special else e.basic_damage
	var cause := EliteAi.CAUSE_ABILITY if special else EliteAi.CAUSE_BASIC
	if kind == K.HARPOONER:
		if a.lock_len[i] <= 0:
			return
		if (
			age == 0
			and (
				w.dash_iframes_active()
				or Collide.circle_vs_obb(p, r, lane(a, i, e)) == Vector2.ZERO
			)
		):
			_miss(w, i)
		elif _escaped(w, i):
			_miss(w, i)
		else:
			# Only a landed hook pivots with the player. A miss stays on the
			# painted lane. The taut line now follows the dash check exactly.
			a.facing[i] = Kin.angle_of(p - a.pos(i))
			if age == SLACK:
				EliteAi._hit(w, i, amount, SimEvent.TAG_PROJECTILE, a.pos(i), cause)
		return
	if kind == K.STANDARD_BEARER:
		if not special and age == 0 and AttackShapes.disc_touches(origin(a, i), e.radius_m, p, r):
			EliteAi._hit(w, i, e.damage, SimEvent.TAG_AREA, a.pos(i), cause)
		return
	if kind == K.IRON_DUELIST and not special:
		var angle := (a.lock_a[i] + sweep_turn(w, i)) & 4095
		if (
			age == 0
			and AttackShapes.arc_touches(
				origin(a, i), 0.0, angle, SWEEP_HALF, e.basic_range_m, p, r
			)
		):
			EliteAi._hit(w, i, amount, SimEvent.TAG_MELEE, a.pos(i), cause)
		return
	if a.lock_len[i] <= 0 or Collide.circle_vs_obb(p, r, lane(a, i, e)) == Vector2.ZERO:
		return
	var reach := e.radius_m if kind == K.IRON_DUELIST else e.half_width_m
	if AttackShapes.disc_touches(a.pos(i), reach, p, r):
		EliteAi._hit(w, i, amount, SimEvent.TAG_MELEE, a.pos(i), cause)
		a.lock_len[i] = -a.lock_len[i]


static func origin(a: ActorStore, i: int) -> Vector2:
	return Vector2(a.lock_x[i], a.lock_y[i])


static func lane(a: ActorStore, i: int, e: EliteTable) -> Obb:
	var length := absf(a.lock_len[i])
	if a.kinds[i] == K.IRON_DUELIST:
		length += e.radius_m
	elif a.kinds[i] == K.RAMPART:
		length += e.half_width_m
	return AttackShapes.lane(origin(a, i), a.lock_a[i], length, e.half_width_m)


static func sweep_turn(w: World, i: int) -> int:
	if w.elites != null and w.elites.left_sweeps.has(w.actors.ids[i]):
		return -SWEEP_TURN
	return SWEEP_TURN


static func warning(w: World, i: int, e: EliteTable, base: Dictionary) -> Dictionary:
	var a := w.actors
	base.ground = true
	base.tracked = true
	base.locked = true
	if a.kinds[i] == K.IRON_DUELIST:
		if a.pick[i] == BASIC:
			(
				base
				. merge(
					{
						"shape": &"arc",
						"center": origin(a, i),
						"own_r": 0.0,
						"reach": e.basic_range_m,
						"angle": (a.lock_a[i] + sweep_turn(w, i)) & 4095,
						"half_arc": SWEEP_HALF,
					}
				)
			)
			return base
		base.locked = a.state_t[i] >= STEP_TICKS * 2
	if a.kinds[i] == K.STANDARD_BEARER:
		if a.pick[i] == ABILITY:
			base.ground = false
			base.shape = &"cast"
		else:
			base.merge({"shape": &"disc", "center": origin(a, i), "radius": e.radius_m})
	else:
		base.merge({"shape": &"lane", "obb": lane(a, i, e)})
	return base


static func crashed(a: ActorStore, i: int, e: EliteTable) -> bool:
	var full := e.radius_m if a.pick[i] == ABILITY else e.basic_range_m
	return absf(a.lock_len[i]) < full - .001


static func vulnerable(a: ActorStore, i: int, e: EliteTable) -> bool:
	match a.kinds[i]:
		K.IRON_DUELIST:
			return a.pick[i] == BASIC
		K.RAMPART:
			return crashed(a, i, e)
		K.STANDARD_BEARER, K.HARPOONER:
			return a.lock_len[i] < 0
	return false


static func armour(w: World, i: int, from: Vector2) -> Array[int]:
	var a := w.actors
	var angle := Kin.angle_diff(a.facing[i], Kin.angle_of(from - a.pos(i)))
	var directional := from != a.pos(i)
	var punish := EliteAi.vulnerable(w, i)
	match a.kinds[i]:
		K.IRON_DUELIST:
			var guard := (
				a.state[i] == S.WINDUP and a.pick[i] == ABILITY and a.state_t[i] >= STEP_TICKS * 2
			)
			if guard and directional and angle < 768:
				return [350, SimEvent.TAG_ARMOURED]
			punish = (
				directional
				and angle >= 1280
				and (punish or guard or a.pick[i] == BASIC and a.state[i] == S.WINDUP)
			)
		K.RAMPART:
			punish = punish and directional and angle >= 640
	if punish:
		return [EliteAi.vulnerable_permille(w, i), SimEvent.TAG_WEAK_SPOT]
	return [1000, 0]


static func banner_hp(a: ActorStore, i: int) -> int:
	return maxi(1, a.max_hp[i] / 6)


static func planted(a: ActorStore, i: int) -> bool:
	return (
		a.kinds[i] == K.STANDARD_BEARER
		and a.state[i] == S.ACTIVE
		and a.pick[i] == ABILITY
		and a.lock_len[i] > 0
		and a.dead[i] == 0
	)


## The planted pole stands in front of the braced bearer inside its hitbox.
## Hits break the pole first. Overkill passes through on the same hit.
static func absorb(a: ActorStore, i: int, amount: int) -> int:
	var taken := mini(amount, int(a.lock_len[i]))
	a.lock_len[i] -= taken
	if a.lock_len[i] <= 0:
		a.lock_len[i] = MISS
		EnemyAi.enter_state(a, i, S.RECOVER)
	return taken


static func _inside(w: World, i: int, j: int, radius: float) -> bool:
	var a := w.actors
	if i == j or a.dead[j] != 0 or a.teams[j] != a.teams[i]:
		return false
	var to := a.pos(j) - a.pos(i)
	var dist := Kin.length(to)
	return (
		dist <= radius
		and not BossAi.is_boss_kind(a.kinds[j])
		and EnemyAi.clear_run(w, a.pos(i), Kin.angle_of(to), dist, .05) >= dist
	)


static func _near_allies(w: World, i: int, e: EliteTable) -> bool:
	for j in range(1, w.actors.size()):
		if _inside(w, i, j, e.range_m):
			return true
	return false


static func guarded(w: World, j: int) -> bool:
	var s := w.elites
	for k in s.size():
		if s.kinds[k] != K.STANDARD_BEARER:
			continue
		var i := w.actors.index_of(s.ids[k])
		if i >= 0 and planted(w.actors, i) and _inside(w, i, j, EliteAi.table_of(w, i).range_m):
			return true
	return false
