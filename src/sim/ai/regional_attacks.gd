class_name RegionalAttacks
extends RefCounted
## The shared attack families keep their actor IDs, armour, collision and authored hits.
## Each ordinary campaign floor adds a light local rule. Use the same native windup
## locks for the warning and strike. No new clock, stream, projectile or saved actor field.

const REVISION := 1
const K := ActorStore.Kind
const SHARED: Array[int] = [
	K.CHARGER,
	K.NEEDLE,
	K.SWARMER,
	K.WARDEN,
	K.ARC_CASTER,
	K.SNIPER,
	K.BOMB_DRONE,
	K.MINE_LAYER,
	K.MENDER,
	K.SHIELD_BEARER,
	K.SPLITTER,
	K.SPLITLING,
	K.HATCHLING,
	K.LENS_DRONE
]
const BEAT := 15
const MAX_PATCHES := 16
const ARM_TICKS := 30


## Only fresh compiled tables enter here. The regular Charger table exists on every
## campaign floor, even when its local cousin takes all the Charger's spawn slots.
static func install(tables: Array[EnemyTable], biome_id: StringName, motion: StringName) -> void:
	for t in tables:
		if not SHARED.has(t.kind):
			continue
		t.regional_biome = biome_id
		t.regional_motion = motion
		if not _rush(t.kind):
			continue
		match motion:
			&"shade", &"glass":
				t.charge_turn = 0  # Straight through the lock, no late correction.
			&"orbit":
				t.charge_turn = maxi(t.charge_turn, 15)  # Hook back from the shoulder.
			&"briar":
				# Stretch the run, including the last step. Its lane is still wall-clipped.
				t.charge_distance_m += 0.8
				t.active_ticks += ceili(0.8 / maxf(0.01, t.charge_speed))


static func biome(w: World) -> StringName:
	var t := w.enemy_table(K.CHARGER)
	return t.regional_biome if t != null else &""


static func revision(w: World) -> int:
	return REVISION if biome(w) != &"" else 0


static func refresh(w: World, tables: Array[EnemyTable]) -> void:
	var t := w.enemy_table(K.CHARGER)
	if t != null and t.regional_biome != &"":
		install(tables, t.regional_biome, t.regional_motion)


static func _rush(kind: int) -> bool:
	return kind == K.CHARGER or kind == K.SWARMER or kind == K.HATCHLING


static func terrain(motion: StringName) -> bool:
	return motion == &"ice" or motion == &"cinder" or motion == &"rubble"


## Early commitments use one aim. The native kernel must never overwrite that lock.
static func early_lock(motion: StringName) -> bool:
	return motion == &"shade" or motion == &"orbit" or motion == &"glass" or motion == &"briar"


static func on_beat(tick: int, ticks: int) -> int:
	return ticks + posmod(-tick - ticks, BEAT)


## After the native lock, random length and any spell choice, still at windup tick zero.
static func windup(w: World, i: int, t: EnemyTable) -> void:
	var a := w.actors
	match t.regional_motion:
		&"shade":
			a.windup[i] += 12
		&"toll":
			a.windup[i] = on_beat(w.tick, a.windup[i] + 4)
		&"orbit", &"glass", &"briar":
			_bend(w, i, t)


## The cast always starts at the same body. Only its direction or a locked marker moves.
## Orbital attacks always open clockwise. Glass attacks alternate their handedness.
static func _bend(w: World, i: int, t: EnemyTable) -> void:
	var a := w.actors
	var motion := t.regional_motion
	var src := a.pos(i)
	var aim := a.lock_a[i]
	var dir := Kin.dir(aim)
	var side := Vector2(-dir.y, dir.x)
	var reach := maxf(1.0, Kin.length(w.player_pos() - src))
	var shift := side * 0.5
	if motion == &"glass":
		var hand := 1 if (a.ids[i] + w.tick / 60) % 2 == 0 else -1
		shift = side * hand * 0.34
		a.windup[i] += 8 if hand < 0 else 0
	elif motion == &"briar":
		# Reach out in front of a moving hero. A stationary hero gives the roots less to follow.
		shift = _capped(w.vel * 16.0, 0.9)
		a.windup[i] += 6
		if _rush(t.kind):
			return
	var angle := Kin.angle_of(dir * reach + shift)
	match t.kind:
		K.WARDEN, K.SPLITTER, K.SPLITLING:
			var center := Vector2(a.lock_x[i], a.lock_y[i])
			if motion == &"briar":
				shift = dir * (0.50 if t.kind == K.WARDEN else 0.32)
			_mark(w, i, center, shift)
		K.SHIELD_BEARER:
			if motion == &"briar":
				_mark(w, i, src, dir * 0.35)
				return
		K.BOMB_DRONE, K.ARC_CASTER:
			if t.kind == K.BOMB_DRONE or a.pick[i] == EnemyAi.Spell.RUNE:
				_mark(w, i, Vector2(a.lock_x[i], a.lock_y[i]), shift)
				angle = Kin.angle_of(Vector2(a.lock_x[i], a.lock_y[i]) - src)
		K.LENS_DRONE:
			# Its ring is rotationally symmetric. Make the orb gap visibly rotate.
			angle = aim + (170 if motion == &"orbit" else (-108 if shift.dot(side) < 0 else 108))
		K.CHARGER, K.HATCHLING, K.SWARMER:
			a.lock_len[i] = EnemyAi.clear_run(w, src, angle, t.charge_distance_m, a.radius[i])
	a.lock_a[i] = angle & 4095
	a.facing[i] = a.lock_a[i]


static func _capped(v: Vector2, max_length: float) -> Vector2:
	var n := Kin.length(v)
	return v if n <= max_length else v * (max_length / n)


static func _mark(w: World, i: int, center: Vector2, shift: Vector2) -> void:
	if _open(w, center, center + shift) and _open(w, w.actors.pos(i), center + shift):
		w.actors.lock_x[i] = center.x + shift.x
		w.actors.lock_y[i] = center.y + shift.y


static func _open(w: World, src: Vector2, dst: Vector2) -> bool:
	if not w.solids.is_empty() and w.solids.blocks(src, dst, 0.08):
		return false
	for k in w.walls_along(src, dst, 0.08):
		if Collide.sweep_vs_obb(src, dst, 0.08, w.walls[k]) >= 0.0:
			return false
	return true


## Phase 3, at the end of the tell. Night Rocks drops an ambush if the hero has
## already slipped behind it. Other local releases leave a single footprint.
static func release(w: World, i: int) -> bool:
	var a := w.actors
	var t := w.enemy_table(a.kinds[i])
	if t.regional_motion == &"shade":
		if (w.player_pos() - a.pos(i)).dot(Kin.dir(a.lock_a[i])) < 0.0:
			EnemyAi.enter_state(a, i, EnemyAi.State.RECOVER)
			a.state_t[i] = t.recover_ticks / 2
			return false
	elif terrain(t.regional_motion):
		var spot := Vector2(a.lock_x[i], a.lock_y[i])
		var dir := Kin.dir(a.lock_a[i])
		match t.kind:
			K.CHARGER, K.HATCHLING, K.SWARMER:
				spot += dir * minf(a.lock_len[i], 1.0)
			K.SHIELD_BEARER:
				spot += dir * (a.radius[i] + t.reach_m * 0.5)
			K.NEEDLE, K.SNIPER, K.LENS_DRONE:
				spot += dir * minf(3.0, Kin.length(w.player_pos() - a.pos(i)))
			K.ARC_CASTER:
				if a.pick[i] != EnemyAi.Spell.RUNE:
					spot += dir * minf(3.0, Kin.length(w.player_pos() - a.pos(i)))
		patch(w, i, t, spot)
	return true


## Already-rendered terrain rules. Never evict a signature trail, stack an owner's
## patches, spawn through cover, or burn without half a second of visible warning.
static func patch(w: World, i: int, t: EnemyTable, at: Vector2) -> void:
	var v := w.variants
	var owner := w.actors.ids[i]
	if v.trail_count() >= MAX_PATCHES or v.trail_owner.has(owner):
		return
	if not _open(w, w.actors.pos(i), at):
		return
	var now := w.tick
	match t.regional_motion:
		&"ice":
			v.add_trail(Variants.TRAIL_SLICK, at, 0.68, now, now + 66, 0, 180, 0, owner)
		&"cinder":
			var burn := EnemyAi.powered(w, i, 3)
			v.add_trail(Variants.TRAIL_FIRE, at, 0.60, now, now + 60, ARM_TICKS, burn, 30, owner)
		&"rubble":
			v.add_trail(Variants.TRAIL_RUBBLE, at, 0.76, now, now + 72, 0, 730, 0, owner)


## Mines still have the original body, arming rule and full blast warning.
static func mine(w: World, i: int, t: EnemyTable, previous: int) -> Vector2:
	var a := w.actors
	var src := a.pos(i)
	var dir := Kin.dir(a.lock_a[i])
	var side := Vector2(-dir.y, dir.x)
	var shift := Vector2.ZERO
	match t.regional_motion:
		&"shade":
			shift = -dir * 1.1
		&"orbit":
			shift = side * 1.3
		&"briar":
			shift = dir * 1.4
		&"glass":
			shift = side * (0.9 if (a.ids[i] + previous) % 2 == 0 else -0.9)
		&"ice", &"cinder", &"rubble":
			patch(w, i, t, src + dir * (t.slam_radius_m + 0.6))
	return src + shift if shift != Vector2.ZERO and _open(w, src, src + shift) else src


static func first_heal(w: World, t: EnemyTable) -> int:
	if t.regional_motion == &"toll":
		return on_beat(w.tick, t.heal_period_ticks)
	return t.heal_period_ticks


## Same ally filter, radius, one heal and one visible beam. Ties keep actor order.
static func priority(w: World, j: int, motion: StringName, share: int) -> float:
	var a := w.actors
	match motion:
		&"shade":
			return -Kin.length(a.pos(j) - w.player_pos())
		&"briar":
			return Kin.length(a.pos(j) - w.player_pos())
		&"glass":
			return float(a.hp[j] - a.max_hp[j])
	return float(share)


static func healed(w: World, i: int, j: int, t: EnemyTable) -> void:
	if terrain(t.regional_motion):
		patch(w, i, t, w.actors.pos(j))
	elif t.regional_motion == &"orbit":
		var next := EnemyAi._patient(w, i, t.heal_range_m, &"", j)
		if next >= 0:
			w.actors.pick[i] = w.actors.ids[next]
