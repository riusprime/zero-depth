class_name PrizeCombat
extends RefCounted

const K := RunPowers.Kind


## Wheel bursts on a five-shot cadence. Retaliation is banked until the
## next deliberate attack, so standing in a damage field cannot farm kills.
static func trigger(w: World, angle: int) -> void:
	var s := w.powers
	var at := w.player_pos()
	var wheels := RunPowers.copies(w, K.FLYWHEEL)
	if wheels > 0:
		s.spokes += 1
		if s.spokes >= 5:
			s.spokes = 0
			var center := at + Kin.dir(angle) * 1.65
			if not w.sees(at, center):
				center = at
			s.emit(&"flywheel", &"wheel", at, center, 26, 2.45, 12 * wheels)
			PowerCombat.burst(w, center, 2.45, 12 * wheels, &"flywheel")
	if s.mirror > 0:
		var amount := s.mirror
		s.mirror = 0
		s.emit(&"blood_mirror", &"mirror", at, at, 28, 4.0, amount)
		PowerCombat.burst(w, at, 4.0, amount, &"blood_mirror")


static func hurt(w: World, applied: int) -> void:
	var s := w.powers
	var copies := RunPowers.copies(w, K.MIRROR)
	if copies > 0:
		s.mirror = mini(120 * copies, s.mirror + applied * 2 * copies)
	s.light_ticks = 0
	s.light_ready = false


static func recharge(n: int) -> int:
	return 60 * (9 - n)


static func advance(w: World) -> void:
	var n := RunPowers.copies(w, K.LIGHT)
	if n == 0 or w.powers.light_ready:
		return
	w.powers.light_ticks += 1
	if w.powers.light_ticks >= recharge(n):
		w.powers.light_ready = true
		var at := w.player_pos()
		w.powers.emit(&"last_light", &"lit", at, at, 24, 0.9)


## Only intercept a normal enemy round that would reach the hero this tick.
## Remove the shot before the riposte, which can create new projectiles.
static func intercept(w: World) -> void:
	var p := w.projectiles
	var at := w.player_pos()
	for i in p.size():
		if p.team[i] != ActorStore.TEAM_ENEMY or p.cause_of(i) >= 0:
			continue
		if (p.tags[i] & SimEvent.TAG_PROJECTILE) == 0 or (p.tags[i] & SimEvent.TAG_AREA) != 0:
			continue
		if i < p.look.size() and p.look[i] != "":
			continue
		var owner := w.actors.index_of(p.owner[i])
		if owner <= 0 or not Spells.target(w, owner) or PowerSalvos.elite(w, owner):
			continue
		var a := Vector2(p.pos_x[i], p.pos_y[i])
		var b := a + Vector2(p.vel_x[i], p.vel_y[i])
		var t := Collide.sweep_vs_circle(a, b, p.radius[i], at, w.actors.radius[0] + 0.18)
		if t < 0.0 or not w.sees(a, at) or w.wall_entry(a, a.lerp(b, t), p.radius[i]) >= 0.0:
			continue
		w.powers.light_ready = false
		w.powers.light_ticks = 0
		p.remove_sorted(PackedInt32Array([i]))
		w.powers.emit(&"last_light", &"return", at, w.actors.pos(owner), 20, 1.0, 36)
		PowerCombat.strike(w, owner, at, 36, &"last_light")
		return
