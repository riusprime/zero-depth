class_name AbyssSiege
extends RefCounted
## One rift, one pillar at a time. A quarter turn separates consecutive targets.
## Invader IDs survive actor removals and Continue, including the previous
## six-slot encounter with overlapping hunters and pillar attackers.

const S := AbyssState.Mode
const T := AbyssState.Trial
const K := ActorStore.Kind
# Above EGG_GONE the native table yields these three states to script.
const ARRIVE := 10
const APPROACH := 11
const STRIKE := 12
const LEGACY_TELL := 75
# An adjacent walk is ~17.7 m before the first emergence. Even after that,
# the Stalkers still have to appear, cross the lane and wind up their blow.
const TELL := 186
const FOLLOW := 54
const WAVE := TELL + FOLLOW + 330
const HAMMER := 86
const FOLD := 168
const SWALLOW := 142


static func reset(w: World, z: AbyssState) -> void:
	z.quiet()
	z.cycle += 1
	z.trial = T.PATTERNS
	# During a same-tick break a high-damage volley can immediately trigger
	# the next defense. Keep those IDs through phase 9 to suppress drops.
	if z.defense_ticks < 0:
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
	if z.defense_ticks >= 0:
		AbyssWaves.begin(w, z)
	else:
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
	z.defense_ticks = -1
	z.trial = T.DEFENSE
	z.need = 2 if z.cycle == 1 else 3
	# Columns 0..3 hold each pillar's lead Stalker, 4..7 its reinforcement.
	z.invaders = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	z.cursor = 0
	_warn(w, z)


static func focused(z: AbyssState) -> bool:
	return z.trial == T.DEFENSE and not z.defending() and z.invaders.size() == 8


static func _warn(w: World, z: AbyssState) -> void:
	z.shift(S.IDLE, WAVE)
	z.checkpoint_tick = w.tick
	z.cue(w, &"abyss_rift", mouth(z, point(z, z.cursor), false))


## An in-progress six-slot save finishes its original defense before switching.
static func advance(w: World, z: AbyssState) -> void:
	if not focused(z) and z.cursor < 4 and z.age == z.cursor * gap(w, z):
		z.cue(w, &"abyss_rift", mouth(z, point(z, z.cursor), false))


static func _spawn(
	w: World, z: AbyssState, side: int, hunter: bool, reinforcement := false
) -> void:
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
		z.invaders[side + (4 if reinforcement else 0)] = id
		EnemyAi.enter_state(w.actors, i, ARRIVE)
		w.actors.facing[i] = side * 1024


static func _held(w: World, i: int) -> bool:
	return w.actors.frozen_t[i] > 0 or (not w.spell_hold_id.is_empty() and Spells.held_still(w, i))


static func move(w: World, i: int) -> void:
	var z := w.boss_fight.abyss
	var a := w.actors
	if z == null or a.dead[i] != 0 or _held(w, i):
		return
	var slot := z.invaders.find(a.ids[i])
	if slot < 0 or (slot > 3 and not focused(z)):
		return
	var side := slot % 4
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
	# They emerge at exactly the same point, then fan out just enough to
	# strike shoulder to shoulder instead of occupying the same silhouette.
	if focused(z):
		offset += Kin.dir(side * 1024 + 1024) * (0.96 if slot >= 4 else -0.96)
		length = Kin.length(offset)
	var step := 0.058 * ItemProcs.slow_factor(w, i)
	a.set_pos(i, a.pos(i) + offset * (step / length))


## Late resolution lets the hero's last shot interrupt the blow. Spawns happen
## after projectile iteration and cannot act or be struck on their arrival tick.
static func resolve(w: World, z: AbyssState) -> void:
	if w.player_dead():
		return
	if z.defending() or z.traversing():
		AbyssWaves.resolve(w, z)
		return
	if not focused(z):
		_legacy(w, z)
		return
	var side := point(z, z.cursor)
	if z.age == TELL or z.age == TELL + FOLLOW:
		_spawn(w, z, side, false, z.age != TELL)
		z.checkpoint_tick = w.tick
	if z.age < TELL:
		return
	var clear := z.age >= TELL + FOLLOW
	for k in 2:
		var i := w.actors.index_of(z.invaders[side + k * 4])
		if i <= 0 or w.actors.dead[i]:
			continue
		clear = false
		if _strike(w, z, i, side):
			break
	if not clear and not (z.shattered & (1 << side)) and z.age < z.length:
		return
	var lost := 4 - AbyssAnchors.count(z.shattered) < z.need
	if lost or z.cursor == 3:
		_finish(w, z, lost)
		return
	# Never retarget a straggler. Retain the IDs until normal removal so no
	# attacker's retreat can pay out a kill, drops or healing.
	_retire(w, z)
	z.cursor += 1
	_warn(w, z)


static func _strike(w: World, z: AbyssState, i: int, side: int) -> bool:
	if w.actors.state[i] != STRIKE or w.actors.state_t[i] < HAMMER or _held(w, i):
		return false
	var bit := 1 << side
	var target := z.anchor(w, side)
	if Kin.length(w.actors.pos(i) - target) > 1.45:
		return false
	w.actors.state_t[i] = 0
	z.checkpoint_tick = w.tick
	if not (z.cracked & bit):
		z.cracked |= bit
		z.cue(w, &"abyss_crack", target)
		return false
	z.shattered |= bit
	z.cue(w, &"abyss_shatter", target)
	w.actors.dead[i] = 1
	return true


static func _legacy(w: World, z: AbyssState) -> void:
	if z.cursor < 4 and z.age == z.cursor * gap(w, z) + LEGACY_TELL:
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
		if _strike(w, z, i, side) and 4 - AbyssAnchors.count(z.shattered) < z.need:
			_finish(w, z, true)
			return
	if (z.cursor == 4 and clear) or z.age >= z.length:
		_finish(w, z, false)


static func _retire(w: World, z: AbyssState) -> void:
	for id in z.invaders:
		var i := w.actors.index_of(id)
		if i > 0:
			w.actors.dead[i] = 1


static func _finish(w: World, z: AbyssState, lost: bool) -> void:
	_retire(w, z)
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
