class_name AbyssGuard
extends RefCounted
## Blocking happens before any attack roll or on-contact proc. Keep the final clamp
## at the common HP writer too, so dots, chained damage and delayed abilities agree.

const S := AbyssState.Mode
const KIND := ActorStore.Kind.HEART_OF_THE_ABYSS


static func blocked(w: World, target: int, at: Vector2) -> bool:
	var z := w.boss_fight.abyss
	if target == 0:
		return (
			(z.state == S.CONSUME and not z.traversing())
			or z.state == S.VICTORY
			or (z.cycle > 0 and z.state == S.RUPTURE)
			or z.trial == AbyssState.Trial.COLLAPSE
		)
	if w.actors.kinds[target] != KIND or not z.protected():
		return false
	if z.absorbing() and w.tick - z.absorb_tick >= 4:
		z.absorb_tick = w.tick
		var point := at
		if Kin.length(point - z.center) < 0.1:
			var dir := Kin.dir(Kin.angle_of(w.player_pos() - z.center))
			point += dir * z.data(w).radius_m
		z.cue(w, &"abyss_absorb", point)
	return true


static func scale(w: World, target: int, amount: int) -> int:
	var z := w.boss_fight.abyss
	if z.protected():
		return 0
	if z.exposed > 0:
		# A floor-three Twin gun with one secondary can finish in three
		# openings. Keep the original damage for earlier saves and lab casts.
		var pm := AbyssState.WEAK_PM
		if z.defense_ticks >= AbyssWaves.DURATION:
			pm = AbyssState.DEFENSE_WEAK_PM
		amount = (amount * pm + 500) / 1000
	return mini(amount, maxi(0, w.actors.hp[target] - BossGates.floor_hp(w, target)))


## Change state immediately. A second hit in the same volley already sees the closed shell.
static func landed(w: World, i: int) -> void:
	var z := w.boss_fight.abyss
	if w.actors.hp[i] <= 0:
		z.quiet()
		z.shift(S.VICTORY, 180 if z.first_clear else 75)
		z.checkpoint_tick = w.tick
		z.cue(w, &"abyss_victory", z.center, int(z.first_clear))
		w.bosses.attack[BossAi.entry_of(w, i)] = -1
		EnemyAi.enter_state(w.actors, i, EnemyAi.State.RECOVER)
	elif z.cycle > 0:
		# On the first opening phase 1's remaining gate is 35%. Close promptly
		# at the floor so an overpowered hero never attacks an unresponsive target.
		if z.phase == 1 and w.actors.hp[i] <= BossGates.floor_hp(w, i):
			AbyssSiege.reset(w, z)
	elif z.phase < 2 and w.actors.hp[i] <= BossGates.floor_hp(w, i):
		AbyssAnchors.begin(w, i, z)


## Flush after the native projectile walk has released its row indices. Until then
## blocked() already prevents all hostile effects on the hero. The four obelisks
## and all Heart attacks live in z, so quiet() cancels every pending cast at once.
static func clear_danger(w: World) -> void:
	FinalBoss.clear_shots(w)
	if w.mines.size() > 0:
		w.mines = MineStore.new()
	if w.variants.trail_count() > 0:
		w.variants = VariantState.new()


## Bend only nearby moving shots, after their normal steering. Their actual center
## contact is consumed by ProjectileContacts before its on-hit and end hooks.
static func bend(w: World) -> void:
	var z := w.boss_fight.abyss
	var p := w.projectiles
	for i in p.size():
		if p.team[i] != ActorStore.TEAM_PLAYER:
			continue
		var to := z.center - Vector2(p.pos_x[i], p.pos_y[i])
		if absf(to.x) > 5.0 or absf(to.y) > 5.0 or Kin.length(to) > 5.0:
			continue
		var v := Vector2(p.vel_x[i], p.vel_y[i])
		var speed := Kin.length(v)
		if speed < 0.001:
			continue
		var next := Kin.dir(Kin.turn_toward(Kin.angle_of(v), Kin.angle_of(to), 92)) * speed
		p.vel_x[i] = next.x
		p.vel_y[i] = next.y


## Preserve the zero-HP row while its final visual runs. Only after the gift does
## ordinary death cleanup grant the altar and let BossFlow open the existing exits.
static func victory(w: World, frame: InputFrame) -> void:
	var z := w.boss_fight.abyss
	var old := z.age
	# A between-tick kill can enter victory before phase 9 has a chance to drain a volley.
	if old == 0:
		clear_danger(w)
	var skip := old >= AbyssState.SKIP_AFTER and (frame.pressed & InputFrame.INTERACT) != 0
	z.age = z.length - 1 if skip and old < z.length - 1 else old + 1
	if old < z.burst_tick() and z.age >= z.burst_tick():
		z.cue(w, &"abyss_burst", z.center)
	if old < z.gift_tick() and z.age >= z.gift_tick():
		z.cue(w, &"abyss_gift", w.player_pos(), int(z.first_clear))
		z.checkpoint_tick = w.tick
	if z.age < z.length:
		return
	var i := w.actors.index_of(z.actor_id)
	if i >= 0:
		w.actors.dead[i] = 1
	z.actor_id = 0
	z.shift(S.CLEARED, 0)
	z.checkpoint_tick = w.tick
	w._remove_dead()
	if w.boss_flow != null:
		w.boss_flow.advance(w)
	BossReward.advance(w)
	w._apply_spawns()
