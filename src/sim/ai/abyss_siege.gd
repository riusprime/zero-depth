class_name AbyssSiege
extends RefCounted
## Four telegraphed incursions travel around the court. Stalkers attack the
## pillars, hunters use their normal Void AI. IDs, never rows, survive removals.

const S := AbyssState.Mode
const T := AbyssState.Trial
const K := ActorStore.Kind
# Above EGG_GONE the native table yields these three states to script.
const ARRIVE := 10
const APPROACH := 11
const STRIKE := 12
const TELL := 75
const HAMMER := 86
const FOLD := 168
const SWALLOW := 142


static func reset(w: World, z: AbyssState) -> void:
	z.quiet()
	z.cycle += 1
	z.trial = T.PATTERNS
	z.invaders.clear()
	z.cracked = 0
	z.shattered = 0
	z.cursor = 0
	z.broken = 0
	z.consumed = 0
	z.flights.fill(-1)
	z.need = 0
	z.duration = 0
	z.remaining = 0
	z.pull_break = 0
	z.shift(S.IDLE, 54)
	z.checkpoint_tick = w.tick
	z.cue(w, &"abyss_reform", z.center)


static func gap(w: World, z: AbyssState) -> int:
	return 222 - 12 * mini(2, z.phase) - 6 * clampi(w.loop - 1, 0, 3)


static func point(z: AbyssState, n: int) -> int:
	# Begin at the entrance on cycle one. Reverse and rotate the next procession.
	return posmod(3 + z.cycle - 1 + (n if z.cycle % 2 else -n), 4)


static func mouth(z: AbyssState, side: int, hunter: bool) -> Vector2:
	var turn := 1024 * side + (2048 if hunter else 0)
	return z.center + Kin.dir(turn) * (z.arena_radius * (0.82 if hunter else 0.26))


static func begin(w: World, z: AbyssState) -> void:
	z.quiet()
	z.trial = T.DEFENSE
	z.need = 2 if z.cycle == 1 else 3
	z.invaders = PackedInt32Array([0, 0, 0, 0, 0, 0])
	z.cursor = 0
	z.shift(S.IDLE, 3 * gap(w, z) + TELL + 510)
	z.checkpoint_tick = w.tick
	z.cue(w, &"abyss_rift", mouth(z, point(z, 0), false))


## Called during planning, before the native movement and contact passes.
static func advance(w: World, z: AbyssState) -> void:
	if z.cursor < 4 and z.age == z.cursor * gap(w, z):
		z.cue(w, &"abyss_rift", mouth(z, point(z, z.cursor), false))


static func _spawn(w: World, z: AbyssState, side: int, hunter: bool) -> void:
	var kind := K.VOID_STALKER
	if hunter:
		kind = K.VOID_SENTRY if z.cursor == 0 else K.VOID_KNIGHT
	if w.enemy_table(kind) == null:
		return  # Older isolated attack labs can lack a roster.
	var id := w.add_enemy(kind, mouth(z, side, hunter))
	var i := w.actors.index_of(id)
	SpawnDirector.scale_arrival(w, i, w.run_ticks)
	if hunter:
		z.invaders[4 + z.cursor / 2] = id
	else:
		z.invaders[side] = id
		EnemyAi.enter_state(w.actors, i, ARRIVE)
		w.actors.facing[i] = side * 1024


static func _held(w: World, i: int) -> bool:
	return w.actors.frozen_t[i] > 0 or (not w.spell_hold_id.is_empty() and Spells.held_still(w, i))


static func move(w: World, i: int) -> void:
	var z := w.boss_fight.abyss
	var a := w.actors
	if z == null or a.dead[i] != 0 or _held(w, i):
		return
	var side := z.invaders.find(a.ids[i])
	if side < 0 or side > 3:
		return
	a.state_t[i] += 1
	if a.state[i] == ARRIVE:
		if a.state_t[i] >= w.tuning.spawn_in_ticks:
			EnemyAi.enter_state(a, i, APPROACH)
		return
	var offset := z.anchor(w, side) - a.pos(i)
	var length := Kin.length(offset)
	a.facing[i] = Kin.angle_of(offset)
	if length <= 1.4:
		if a.state[i] != STRIKE:
			EnemyAi.enter_state(a, i, STRIKE)
			z.cue(w, &"abyss_threat", a.pos(i))
		return
	if a.state[i] == STRIKE:
		EnemyAi.enter_state(a, i, APPROACH)  # Knockback interrupts a strike.
	var step := 0.058 * ItemProcs.slow_factor(w, i)
	a.set_pos(i, a.pos(i) + offset * (step / length))


## Late resolution lets the hero's last shot interrupt the blow. Spawns happen
## after projectile iteration and cannot act or be struck on their arrival tick.
static func resolve(w: World, z: AbyssState) -> void:
	if w.player_dead():
		return
	if z.cursor < 4 and z.age == z.cursor * gap(w, z) + TELL:
		var side := point(z, z.cursor)
		_spawn(w, z, side, false)
		if z.cursor % 2 == 0:
			_spawn(w, z, side, true)
		z.cursor += 1
		z.checkpoint_tick = w.tick
	var clear := true
	for side in 4:
		var i := w.actors.index_of(z.invaders[side])
		if i <= 0 or w.actors.dead[i]:
			continue
		clear = false
		if w.actors.state[i] != STRIKE or w.actors.state_t[i] < HAMMER or _held(w, i):
			continue
		var bit := 1 << side
		var target := z.anchor(w, side)
		if Kin.length(w.actors.pos(i) - target) > 1.45:
			continue
		w.actors.state_t[i] = 0
		z.checkpoint_tick = w.tick
		if not (z.cracked & bit):
			z.cracked |= bit
			z.cue(w, &"abyss_crack", target)
			continue
		z.shattered |= bit
		z.cue(w, &"abyss_shatter", target)
		w.actors.dead[i] = 1
		if 4 - AbyssAnchors.count(z.shattered) < z.need:
			_finish(w, z, true)
			return
	if (z.cursor == 4 and clear) or z.age >= z.length:
		_finish(w, z, false)


static func _finish(w: World, z: AbyssState, lost: bool) -> void:
	for id in z.invaders:
		var i := w.actors.index_of(id)
		if i > 0:
			w.actors.dead[i] = 1
	AbyssGuard.clear_danger(w)
	if not lost:
		z.trial = T.PATTERNS
		AbyssAnchors.begin(w, w.actors.index_of(z.actor_id), z)
		return
	z.quiet()
	z.trial = T.COLLAPSE
	z.shift(S.IDLE, FOLD)
	z.fall_from = w.player_pos()
	z.checkpoint_tick = w.tick
	z.cue(w, &"abyss_doom", z.center)


## An exclusive cinematic, like the victory. Increasing acceleration winds the
## hero inside the collision rim, then a short pause lets the horizon close.
static func collapse(w: World, z: AbyssState) -> void:
	if w.player_dead():
		return
	z.age += 1
	z.clock += 1
	var u := minf(1.0, float(z.age) / SWALLOW)
	var from := z.fall_from - z.center
	var theta := (Kin.angle_of(from) + int(1110 * u * u)) & 4095
	var radius := Kin.length(from) * (1.0 - u * u * u)
	w.actors.set_pos(0, z.center + Kin.dir(theta) * radius)
	if z.age == SWALLOW:
		z.cue(w, &"abyss_swallow", z.center)
	if z.age < FOLD:
		return
	Damage.abyss_timeout(w, z.actor_id, w.actors.hp[0])
	if not w.player_dead():  # A life-saving relic or a training HP floor.
		w.actors.set_pos(0, z.fall_from)
		reset(w, z)


static func vat_state(s: int) -> int:
	match s:
		ARRIVE:
			return EnemyAi.State.SPAWN
		APPROACH:
			return EnemyAi.State.MOVE
		STRIKE:
			return EnemyAi.State.WINDUP
	return s
