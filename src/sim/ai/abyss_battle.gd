class_name AbyssBattle
extends RefCounted
## The Heart never enters the ordinary add waves or stagger loop. Walk into the
## arena first, then seal its rim until the final shell breaks. Local live ticks
## follow the AI phase, with contact, flight and deadlines after movement.

const S := AbyssState.Mode
const M := AbyssState.Move
const E := EnemyAi.State
const RETRY := 12


static func think(w: World, i: int) -> void:
	var z := w.boss_fight.abyss
	if w.player_dead() or z.state >= S.VICTORY:
		return
	if z.state == S.APPROACH:
		if Kin.length(z.walker(w) - z.center) > z.arena_radius - w.player.radius_m:
			return
		z.shift(S.RISE, w.tuning.boss_intro_ticks)
		z.checkpoint_tick = w.tick
		z.cue(w, &"abyss_rise", z.center)
	else:
		z.clock += 1
		z.age += 1
		z.pull_break = maxi(0, z.pull_break - 1)
		z.exposed = maxi(0, z.exposed - 1)
		AbyssAttacks.expire(w, z)
		_advance(w, z)
	_sync(w, i, z)


static func _advance(w: World, z: AbyssState) -> void:
	if AbyssWaves.broken_shell(z):
		# Keep the vulnerable pose and live hit effects. Only damage ends the fight.
		z.age = mini(z.age, z.length)
		z.exposed = z.length
		return
	if z.trial == AbyssState.Trial.DEFENSE:
		if not z.defending():
			AbyssSiege.advance(w, z)
			return
		z.defense_ticks += 1
	if z.state == S.CONSUME:
		if z.traversing():
			z.defense_ticks += 1
			AbyssWaves.dash_cast(w, z)
		return
	if z.attack == M.RAY and z.state in [S.CHARGE, S.TARGET]:
		var aim := Kin.angle_of(w.player_pos() - z.center)
		z.heading = Kin.turn_toward(z.heading, aim, 40 if z.state == S.CHARGE else 80)
	if z.age < z.length:
		return
	match z.state:
		S.RISE:
			if z.cycle > 0 and z.defense_ticks >= 0:
				AbyssWaves.begin(w, z)
			else:
				z.shift(S.IDLE, 24)
		S.IDLE, S.RUPTURE:
			if z.cycle == 0 or z.defending():
				_schedule(w, z)
			elif z.state == S.RUPTURE:
				AbyssSiege.reset(w, z)
			else:
				_sequence(w, z)
		S.CHARGE:
			if z.attack == M.RAY:
				z.shift(S.TARGET, z.data(w).attacks[M.RAY].track_ticks)
			else:
				_release(w, z)
		S.TARGET:
			# Check the actual locked line, taking account of movement during charge.
			if AbyssSafety.path(w, z).is_empty():
				_rest(z)
			else:
				z.shift(S.LOCK, z.data(w).attacks[M.RAY].lock_ticks)
				z.cue(w, &"abyss_lock", z.center, M.RAY)
		S.LOCK:
			_release(w, z)
		S.FIRE:
			z.clear_launches()
			z.shift(S.RECOVER, z.data(w).attacks[z.attack].recover_ticks)
		S.RECOVER:
			_rest(z)


static func _rest(z: AbyssState) -> void:
	z.attack = -1
	z.clear_launches()
	z.sweep = 0
	z.shift(S.IDLE, RETRY)


static func _schedule(w: World, z: AbyssState) -> void:
	# Hunters' independent shots must not starve the Heart's turn.
	if z.defending():
		if w.projectiles.owner.has(z.actor_id) or w.pending_projectiles_of(z.actor_id) > 0:
			_rest(z)
			return
	elif AbyssAttacks.hostiles(w, z):
		_rest(z)
		return
	var order := z.data(w).phase_attacks[z.phase]
	for k in order.size():
		var j := (z.cursor + k) % order.size()
		var slot := order[j]
		var wells := z.well_pos.size()
		if slot == M.WELLS and wells > 0:
			continue
		if slot != M.RAY and wells > 1:
			continue
		AbyssAttacks.propose(w, z, slot)
		if AbyssSafety.path(w, z).is_empty():
			z.well_pos.resize(wells)
			z.well_born.resize(wells)
			continue
		z.cursor = (j + 1) % order.size()
		z.series += 1
		z.shift(S.CHARGE, z.data(w).attacks[slot].windup_ticks)
		z.cue(w, &"abyss_charge", z.center, slot)
		return
	_rest(z)


## One danger at a time. Wells disperse after a short solo passage.
## A rejected ray lock does not advance the score, nor can a rejected proposal
## leave a live well behind. A later loop still uses the normal denser volleys.
static func _sequence(w: World, z: AbyssState) -> void:
	if AbyssAttacks.hostiles(w, z):
		_rest(z)
		return
	if not z.well_born.is_empty():
		var a := z.data(w).attacks[M.WELLS]
		if z.clock - z.well_born[0] < a.windup_ticks + 150:
			_rest(z)
			return
		z.quiet()
	var order := [M.PULSE, M.WELLS, M.RAY]
	if z.phase > 0:
		order = [M.WELLS, M.BARRAGE, M.RAY, M.SPIRAL]
	if z.phase > 1:
		order.insert(1, M.PULSE)
	if z.cursor >= order.size():
		AbyssSiege.begin(w, z)
		return
	var slot: int = order[z.cursor]
	AbyssAttacks.propose(w, z, slot)
	if AbyssSafety.path(w, z).is_empty():
		z.quiet()
		_rest(z)
		return
	z.shift(S.CHARGE, z.data(w).attacks[slot].windup_ticks)
	z.cue(w, &"abyss_charge", z.center, slot)


static func _release(w: World, z: AbyssState) -> void:
	if z.cycle > 0 and not z.defending():
		z.cursor += 1
		z.series += 1
	var ticks := 1
	if z.attack == M.RAY:
		ticks = z.data(w).attacks[M.RAY].active_ticks
	elif not z.launch_at.is_empty():
		ticks = z.launch_at[-1] - z.clock + 1
	z.shift(S.FIRE, ticks)
	z.cue(w, &"abyss_fire", z.center, z.attack)


static func _sync(w: World, i: int, z: AbyssState) -> void:
	var state := E.RECOVER
	match z.state:
		S.RISE:
			state = E.SPAWN
		S.IDLE:
			state = E.MOVE
		S.CHARGE, S.TARGET, S.LOCK:
			state = E.WINDUP
		S.FIRE:
			state = E.ACTIVE
	var b := BossAi.entry_of(w, i)
	w.bosses.attack[b] = z.attack if z.attack != M.CONSUMPTION else -1
	w.actors.state[i] = state
	w.actors.state_t[i] = z.age
	w.actors.facing[i] = z.ray_angle() if z.attack == M.RAY else z.heading


static func pull(w: World) -> Vector2:
	var z := w.boss_fight.abyss
	if not z.sealed():
		return Vector2.ZERO
	if z.state == S.CONSUME:
		return AbyssAnchors.attraction(w, z)
	return AbyssAttacks.pull(w, z, w.player_pos())


static func after_move(w: World, start: Vector2) -> void:
	var z := w.boss_fight.abyss
	if not z.sealed() or w.player_dead():
		return
	var delta := w.player_pos() - z.center
	var r := Kin.length(delta)
	var limit := z.arena_radius - w.player.radius_m
	if r > limit:
		w.actors.set_pos(0, z.center + delta * (limit / r))
	if w.blink_tick == w.tick:
		AbyssAnchors.touch(w, w.blink_from, start)
	if w.dash_ticks_left > 0:
		AbyssAnchors.touch(w, start, w.player_pos())
