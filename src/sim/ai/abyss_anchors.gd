class_name AbyssAnchors
extends RefCounted
## Only a completed dash sweep can release a crystal. No pickup, damage trigger or
## actor row is attached to an obelisk. Flight is deterministic from the live clock.

const S := AbyssState.Mode
const M := AbyssState.Move
const RECHARGE_CAP := 150
const PULL_BREAK := 18


static func begin(w: World, i: int, z: AbyssState) -> void:
	z.quiet()
	z.need = mini(3, 2 + z.phase)
	z.broken = 0
	z.consumed = 0
	z.flights.fill(-1)
	z.pull_break = 0
	z.cursor = 0
	z.last_dash_tick = -1
	z.retry_tick = -1
	z.attack = M.CONSUMPTION
	z.checkpoint_tick = w.tick
	_credit(w, z)
	_restart(w, z)
	w.bosses.attack[BossAi.entry_of(w, i)] = -1
	EnemyAi.enter_state(w.actors, i, EnemyAi.State.RECOVER)
	z.cue(w, &"abyss_consume", z.center, z.need)


static func _credit(w: World, z: AbyssState) -> void:
	z.refund = w.dash_cooldown_left > RECHARGE_CAP
	w.dash_cooldown_left = mini(w.dash_cooldown_left, RECHARGE_CAP)


## Budget a walk to the first reachable crystal and the remaining quarter chords.
## Movement can overlap a recharge. Leave one entire unrefunded miss in reserve.
static func _restart(w: World, z: AbyssState) -> void:
	var left := z.need - count(z.broken)
	var rules := z.rules(w)
	# Brittle briefly sets movement to zero. Reserve the actual stun instead of
	# treating the whole trip as a 0.001 m/tick crawl after the hero recovers.
	var pace := 1.0 if Curses.stunned(w) else Curses.move_factor(w)
	var speed := minf(w.player.move_speed, ItemProcs.move_speed(w) * pace)
	speed = maxf(0.001, speed * 0.7)  # Walking, central pull and turning room.
	var nearest := INF
	for i in 4:
		if not ((z.broken | z.shattered) & (1 << i)):
			nearest = minf(nearest, Kin.length(z.anchor(w, i) - w.player_pos()))
	var first := ceili((nearest + 2.0 * w.player.radius_m) / speed)
	var leg := ceili((rules.distance_m * 1.415 + w.player.radius_m) / speed)
	var missed := ItemProcs.dash_cooldown_ticks(w)
	var recharge := mini(missed, RECHARGE_CAP)
	# If two nonadjacent anchors remain, allow a full diameter and room round the core.
	if (left == 2 and z.broken != 0) or (left > 1 and z.shattered != 0):
		leg = ceili((2.0 * rules.distance_m + 2.0 * z.data(w).radius_m) / speed)
	z.duration = maxi(first, w.dash_cooldown_left) + (left - 1) * maxi(leg, recharge)
	z.duration += rules.windup_ticks + missed + left * maxi(1, w.player.dash_ticks) + w.cs.stun_t
	z.remaining = z.duration
	z.shift(S.CONSUME, z.duration)


static func count(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1)


static func timeout_damage(w: World, z: AbyssState) -> int:
	var hp := w.actors.max_hp[0]
	var percent := z.rules(w).damage * (1 if z.failures == 0 else 2)
	return mini(hp - 1, maxi(1, hp * percent / 100))


## Blink uses the actual permitted landing. A build without a dash gets the same
## deliberate 0.65 m press as a cracked door, without granting movement or i-frames.
static func touch(w: World, start: Vector2, finish: Vector2, moved := true) -> void:
	var z := w.boss_fight.abyss
	if z == null or not z.sealed() or start == finish:
		return
	# A Rooted interaction can release a crystal, but it does not move the hero.
	if moved:
		z.pull_break = PULL_BREAK
	if z.state != S.CONSUME or z.last_dash_tick == w.tick or count(z.broken) >= z.need:
		return
	var index := -1
	var best := 2.0
	for k in 4:
		if (z.broken | z.shattered) & (1 << k):
			continue
		var t := Collide.sweep_vs_circle(
			start, finish, w.player.radius_m, z.anchor(w, k), z.rules(w).inner_radius_m
		)
		if t >= 0.0 and t < best:
			index = k
			best = t
	if index < 0:
		return
	z.last_dash_tick = w.tick
	z.broken |= 1 << index
	z.flights[index] = z.clock
	z.checkpoint_tick = w.tick
	_credit(w, z)
	z.cue(w, &"abyss_anchor", z.anchor(w, index), index)


## Process flight and the deadline after movement. Count a crystal as committed on
## the contact tick, even when the last flight ends after the deadline.
static func advance(w: World, i: int, z: AbyssState) -> void:
	var rules := z.rules(w)
	for k in 4:
		if z.flights[k] < 0 or z.consumed & (1 << k):
			continue
		if z.clock - z.flights[k] >= rules.active_ticks:
			z.consumed |= 1 << k
			z.checkpoint_tick = w.tick
			z.cue(w, &"abyss_core", z.center, k)
	if count(z.consumed) >= z.need:
		_rupture(w, i, z)
		return
	if count(z.broken) >= z.need or z.age == 0:
		return
	z.remaining -= 1
	if z.remaining in [180, 120, 60]:
		z.cue(w, &"abyss_countdown", z.center, z.remaining / 60)
	if z.remaining > 0:
		return
	var amount := timeout_damage(w, z)
	z.failures += 1
	z.retry_tick = z.clock
	z.cue(w, &"abyss_timeout", w.player_pos(), amount)
	Damage.abyss_timeout(w, z.actor_id, amount)
	if not w.player_dead():
		_restart(w, z)
		z.checkpoint_tick = w.tick


static func _rupture(w: World, i: int, z: AbyssState) -> void:
	if z.traversing():
		AbyssWaves.retire(w, z)
		z.quiet()
	z.phase = mini(2, z.phase + 1)
	z.attack = -1
	z.remaining = 0
	z.exposed = z.rules(w).recover_ticks
	if z.cycle > 0:
		z.exposed += 240  # Nine seconds, including the return journey from a far pillar.
		AbyssGuard.clear_danger(w)
	z.shift(S.RUPTURE, z.exposed)
	z.checkpoint_tick = w.tick
	w.bosses.phase[BossAi.entry_of(w, i)] = z.phase
	EnemyAi.enter_state(w.actors, i, EnemyAi.State.RECOVER)
	z.cue(w, &"abyss_rupture", z.center, z.phase)


static func attraction(w: World, z: AbyssState) -> Vector2:
	return attraction_at(w, z, w.player_pos(), 0)


static func attraction_at(w: World, z: AbyssState, p: Vector2, ahead: int) -> Vector2:
	var toward := z.center - p
	var dist := Kin.length(toward)
	if dist <= 0.001 or z.pull_break > ahead:
		return Vector2.ZERO
	var ratio := 0.16 - 0.10 * count(z.consumed) / maxf(1, z.need)
	if z.traversing():
		ratio *= AbyssWaves.force(z, ahead)
	var speed := minf(w.player.move_speed, ItemProcs.move_speed(w) * Curses.move_factor(w))
	return toward * (speed * ratio / dist)
