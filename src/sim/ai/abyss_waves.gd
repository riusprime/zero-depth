class_name AbyssWaves
extends RefCounted
## Keep the six crystal attacks and gravity clock independent of the
## eight hunting waves. Slots 0–3 belong to the four crystals.

const M := AbyssState.Move
const WAVE := 450
const DURATION := 6 * WAVE
const TELL := 90
const DASH_WAVE := 240
const DASH_CAST := 330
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
	z.cursor = 0
	z.shift(AbyssState.Mode.IDLE, 24)
	z.lane = AbyssSiege.point(z, 0)
	retire(w, z)
	AbyssHunters.warn(w, z)
	_warn(w, z)


static func _warn(w: World, z: AbyssState) -> void:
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


static func _withdraw(w: World, z: AbyssState, slot: int) -> void:
	var i := w.actors.index_of(z.invaders[slot])
	if i > 0:
		w.actors.dead[i] = 1


static func resolve(w: World, z: AbyssState) -> void:
	if z.traversing():
		AbyssHunters.advance(w, z)
		return
	var age := z.defense_ticks % WAVE
	if age == 0 and z.defense_ticks > 0:
		_withdraw(w, z, z.lane)
		if z.defense_ticks >= DURATION:
			retire(w, z, 2)
			AbyssGuard.clear_danger(w)
			AbyssAnchors.begin(w, w.actors.index_of(z.actor_id), z)
			AbyssHunters.warn(w, z)
			return
		z.lane = _next_intact(z)
		_warn(w, z)
	if age == TELL:
		AbyssSiege._spawn(w, z, z.lane, false)
		z.checkpoint_tick = w.tick
	if z.defense_ticks > 0:
		AbyssHunters.advance(w, z)
	var i := w.actors.index_of(z.invaders[z.lane])
	if i > 0 and not w.actors.dead[i] and AbyssSiege._strike(w, z, i, z.lane):
		if 4 - AbyssAnchors.count(z.shattered) < z.need:
			AbyssSiege._finish(w, z, true)


## Foes from the approach and mixed practice rooms can still be present
## when the court seals. Keep two light melee pursuers for the crossing. Retain
## IDs through phase 9 so none of the dismissed enemies can pay out.
static func retire(w: World, z: AbyssState, keep_light := 0) -> void:
	z.hunter_mask = 0
	z.hunter_since = -1
	var a := w.actors
	for i in range(1, a.size()):
		if a.ids[i] == z.actor_id or BossAi.is_boss_kind(a.kinds[i]):
			continue
		if a.teams[i] != ActorStore.TEAM_ENEMY or not EnemyAi.is_enemy_kind(a.kinds[i]):
			continue
		if not z.invaders.has(a.ids[i]):
			z.invaders.append(a.ids[i])
		var light := a.kinds[i] in [ActorStore.Kind.VOID_STALKER, ActorStore.Kind.VOID_MOTE]
		if keep_light > 0 and light and not a.dead[i]:
			keep_light -= 1
			continue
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
