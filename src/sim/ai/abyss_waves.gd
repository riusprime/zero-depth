class_name AbyssWaves
extends RefCounted
## Active-clock defense. Slots 0..3 follow the four crystals, 4..7 are
## independent hunters. Never recycle an ID while its death is being processed.

const K := ActorStore.Kind
const M := AbyssState.Move
const WAVE := 450
const DURATION := 6 * WAVE
const TELL := 90
const REFILL := 315
const DASH_WAVE := 240
const DASH_CAST := 330
const SQUADS := [
	[K.VOID_STALKER, K.VOID_MOTE, K.VOID_MOTE, K.VOID_WEAVER],
	[K.VOID_STALKER, K.VOID_MOTE, K.VOID_MOTE, K.VOID_SENTRY, K.VOID_SENTRY],
	[K.VOID_STALKER, K.VOID_KNIGHT, K.VOID_STALKER, K.VOID_WEAVER],
	[K.VOID_STALKER, K.VOID_MOTE, K.VOID_MOTE, K.VOID_RAY, K.VOID_SENTRY],
]
const PERIOD := 450
const WARN := 60
const RAMP := 36
const HOLD := 90
const RELEASE := 48


## Only the new timed defenses can spend the last shell. A saved older
## fight without that clock retains its original opening and recovery.
static func broken_shell(z: AbyssState) -> bool:
	return z.state == AbyssState.Mode.RUPTURE and z.cycle >= 3 and z.defense_ticks >= DURATION


static func begin(w: World, z: AbyssState) -> void:
	z.quiet()
	z.trial = AbyssState.Trial.DEFENSE
	z.defense_ticks = 0
	z.need = 2 if z.cycle == 1 else 3
	if z.invaders.is_empty():
		z.invaders.resize(8)
	z.cursor = 0
	z.shift(AbyssState.Mode.IDLE, 24)
	z.lane = AbyssSiege.point(z, 0)
	_warn(w, z)


static func _warn(w: World, z: AbyssState) -> void:
	_reserve_hunters(w, z)
	z.checkpoint_tick = w.tick
	z.cue(w, &"abyss_rift", AbyssSiege.mouth(z, z.lane, false))


static func next_side(z: AbyssState) -> int:
	if z.defense_ticks >= DURATION - WAVE:
		return -1
	return _next_intact(z)


static func _next_intact(z: AbyssState) -> int:
	var hand := 1 if z.cycle % 2 else -1
	for step in range(1, 5):
		var side := (z.lane + hand * step) & 3
		if not (z.shattered & (1 << side)):
			return side
	return -1


static func squad(z: AbyssState) -> Array:
	return SQUADS[(z.defense_ticks / WAVE + z.phase) % SQUADS.size()]


static func hunter_mouth(z: AbyssState) -> Vector2:
	# Open from alternating flanks. Late waves approach along the same rim as
	# the threatened crystal, leaving the opposite arc clear for retreat.
	var index := z.defense_ticks / WAVE
	var hand := 1 if index % 2 else -1
	var angle := z.lane * 1024 + hand * (1480 - 430 * z.phase)
	if z.traversing():
		angle = z.lane * 1024 + 2048 * ((z.defense_ticks - DURATION) / DASH_WAVE)
	return z.center + Kin.dir(angle & 4095) * (z.arena_radius * 0.79)


# Commit the count when the tear opens. Later kills stay gone until the
# next scheduled warning, even if the player resumes on the last tick.
static func _reserve_hunters(w: World, z: AbyssState) -> void:
	z.hunter_mask = 0
	var count := 2 if z.traversing() else squad(z).size() - 1
	for k in count:
		var i := w.actors.index_of(z.invaders[4 + k])
		if i < 0 or w.actors.dead[i] or (z.defending() and replacing(w, z, 4 + k)):
			z.hunter_mask |= 1 << k


static func _spawn(w: World, z: AbyssState, slot: int, kind: int) -> void:
	if not (z.hunter_mask & (1 << (slot - 4))):
		return
	if w.enemy_table(kind) == null or w.actors.index_of(z.invaders[slot]) >= 0:
		return
	var at := hunter_mouth(z)
	var tangent := Kin.dir((Kin.angle_of(at - z.center) + 1024) & 4095)
	at += tangent * (float(slot - 4) - 1.5) * 1.05
	var id := w.add_enemy(kind, at)
	z.invaders[slot] = id
	SpawnDirector.scale_arrival(w, w.actors.index_of(id), w.run_ticks)


static func replacing(w: World, z: AbyssState, slot: int) -> bool:
	var i := w.actors.index_of(z.invaders[slot])
	return i > 0 and w.actors.kinds[i] != squad(z)[slot - 3]


static func _withdraw(w: World, z: AbyssState, slot: int) -> void:
	var i := w.actors.index_of(z.invaders[slot])
	if i > 0:
		w.actors.dead[i] = 1


static func resolve(w: World, z: AbyssState) -> void:
	if z.traversing():
		var dash_age := (z.defense_ticks - DURATION) % DASH_WAVE
		if dash_age == 0:
			_reserve_hunters(w, z)
		elif dash_age == TELL:
			_spawn(w, z, 4, K.VOID_MOTE)
			_spawn(w, z, 5, K.VOID_MOTE)
			z.hunter_mask = 0
		return
	var age := z.defense_ticks % WAVE
	if age == 0 and z.defense_ticks > 0:
		_withdraw(w, z, z.lane)
		if z.defense_ticks >= DURATION:
			# Leave two pursuers, but cancel any locked beam and dense volley.
			_withdraw(w, z, 6)
			_withdraw(w, z, 7)
			AbyssGuard.clear_danger(w)
			AbyssAnchors.begin(w, w.actors.index_of(z.actor_id), z)
			_reserve_hunters(w, z)
			return
		z.lane = _next_intact(z)
		if squad(z).size() == 4:
			_withdraw(w, z, 7)
		_warn(w, z)
	if age == REFILL - TELL:
		_reserve_hunters(w, z)
	if age == TELL - 1:
		# A matching survivor keeps fighting. Rotate only the roles which
		# change with the incoming squad, after their replacements are shown.
		for slot in range(4, squad(z).size() + 3):
			if replacing(w, z, slot):
				_withdraw(w, z, slot)
	if age == TELL or age == REFILL:
		if age == TELL:
			AbyssSiege._spawn(w, z, z.lane, false)
		var team := squad(z)
		for j in range(1, team.size()):
			_spawn(w, z, j + 3, team[j])
		z.hunter_mask = 0
		z.checkpoint_tick = w.tick
	var i := w.actors.index_of(z.invaders[z.lane])
	if i > 0 and not w.actors.dead[i] and AbyssSiege._strike(w, z, i, z.lane):
		if 4 - AbyssAnchors.count(z.shattered) < z.need:
			AbyssSiege._finish(w, z, true)


## Campaign foes dissolve on entry. A mixed practice room can still have
## other attackers. Let normal phase-9 removal discard their rows without
## any rewards, just as it does for the encounter's own waves.
static func retire(w: World, z: AbyssState) -> void:
	z.hunter_mask = 0
	var a := w.actors
	for i in range(1, a.size()):
		if a.ids[i] == z.actor_id or BossAi.is_boss_kind(a.kinds[i]):
			continue
		if a.teams[i] == ActorStore.TEAM_ENEMY and EnemyAi.is_enemy_kind(a.kinds[i]):
			if not z.invaders.has(a.ids[i]):
				z.invaders.append(a.ids[i])
			a.dead[i] = 1


## A single slow cadence with holes on the four crystal axes. Retain the
## ordinary pulse speed, muzzle safety, projectile identity and walk check.
static func dash_cast(w: World, z: AbyssState) -> void:
	if (z.defense_ticks - DURATION) % DASH_CAST != 45:
		return
	if AbyssAnchors.count(z.broken) >= z.need:
		return
	z.clear_launches()
	z.attack = M.PULSE
	var muzzle := z.data(w).radius_m + AbyssAttacks.MUZZLE_OFFSET
	var tick := z.clock + z.data(w).attacks[M.PULSE].windup_ticks
	for k in 8:
		var angle := 256 + k * 512
		AbyssAttacks._add(z, z.center + Kin.dir(angle) * muzzle, angle, tick)
	if AbyssSafety.path(w, z).is_empty():
		z.clear_launches()
		z.attack = M.CONSUMPTION
		return
	z.cue(w, &"abyss_charge", z.center, M.PULSE)


## Keep all force decisions on the fixed clock. Drift follows a full second
## of debris lift, then tapers to zero before the next wave.
static func beat(z: AbyssState, ahead := 0) -> int:
	var elapsed := z.defense_ticks + ahead
	if z.traversing():
		elapsed -= DURATION
	elif not z.defending() or elapsed >= DURATION:
		return -1
	return posmod(elapsed - 60, PERIOD)


static func force(z: AbyssState, ahead := 0) -> float:
	var t := beat(z, ahead) - WARN
	if t <= 0 or t >= RAMP + HOLD + RELEASE:
		return 0.0
	if t < RAMP:
		return float(t) / RAMP
	return minf(1.0, float(RAMP + HOLD + RELEASE - t) / RELEASE)


static func lift(z: AbyssState) -> float:
	var t := beat(z)
	if t < 0:
		return 0.0
	if t < WARN:
		return float(t) / WARN
	return minf(1.0, maxf(0.0, float(WARN + RAMP + HOLD + RELEASE - t) / RELEASE))
