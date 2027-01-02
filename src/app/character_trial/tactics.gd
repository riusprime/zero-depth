class_name HeroTactics
extends RefCounted
## Character skills work with every form, even with no summons assigned or machines built.
## The first cast opens a recast window. The cooldown starts at the first cast.

const LURE := 210
const HOLD := 240
const RAM := 32
const WIDTH := 1.72
const DEPTH := 0.144
const COOLDOWN := 480

var until := 0
var swapped := false
var launched := false
var at := Vector2.ZERO
var facing := 0
var shield: Obb
var blocked := 0
var saved := 0
var collected := 0
var pickup_until := 0
var last_saving := 0


func active(t: int) -> bool:
	return until > t


func pickup(w, count: int) -> void:
	collected += count
	pickup_until = w.tick + 100
	if w.skill_cd > 0:
		last_saving = mini(60, w.skill_cd)
		w.skill_cd -= last_saving
	else:
		last_saving = mini(60, 180 - saved)
		saved += last_saving


func update(w, spirit: bool) -> void:
	if not active(w.tick):
		shield = null
	if launched and active(w.tick):
		var to := at + Kin.dir(facing) * 0.17
		var point: Vector2 = w.clip_path(at, to, 0.12)
		if point.distance_to(to) > 0.001:
			until = w.tick
			shield = null
		else:
			at = to
			_set_box()
	if not (w.order.pressed & InputFrame.SKILL):
		return
	if active(w.tick):
		if spirit and not swapped:
			var start: Vector2 = w.player_pos()
			# A room can seal after the lure lands. A refused exchange leaves
			# the lure intact so it can still be used from a legal position.
			if not w.blink_may_land(start, at):
				return
			w.actors.set_pos(0, at)
			w.actors.invuln[0] = maxi(w.actors.invuln[0], 22)
			w.dash_ticks_left = 0
			w.vel = Vector2.ZERO
			w.flash(start, 0.17, &"swap", at)
			w.flash(at, 1.3, &"recall")
			at = start
			swapped = true
			w.cast_tick = w.tick
		elif not spirit and not launched:
			launched = true
			until = w.tick + RAM
			w.cast_tick = w.tick
			w.flash(at, 0.95, &"charge")
		return
	if w.skill_cd > 0:
		return
	var origin: Vector2 = w.player_pos()
	facing = w.aim_angle
	if spirit:
		var goal := origin + Kin.dir(facing) * clampf(w.aim_dist_cm * 0.01, 1.0, 7.5)
		at = w.clip_path(origin, goal, w.actors.radius[0] + 0.03)
	else:
		at = w.clip_path(origin, origin + Kin.dir(facing) * 1.6, DEPTH)
	if at.distance_to(origin) < 0.48:
		w.say("Aim away from the wall")
		return
	until = w.tick + (LURE if spirit else HOLD)
	w.skill_cd = maxi(1, Stats.cooldown(w, COOLDOWN) - saved)
	saved = 0
	w.cast_tick = w.tick
	swapped = false
	launched = false
	blocked = 0
	if not spirit:
		_set_box()
	w.flash(at, 1.12, &"recall" if spirit else &"charge")


func _set_box() -> void:
	shield = Obb.make(at, Vector2(DEPTH, WIDTH), facing)


## Only the enemy-facing side catches bodies. A charging enemy can't skip
## the front edge. The hero, machines and bosses never get moved by the ram.
func push(w) -> void:
	if shield == null or not active(w.tick):
		return
	var a: ActorStore = w.actors
	for i in range(1, a.size()):
		if a.dead[i] or BossAi.is_boss_kind(a.kinds[i]):
			continue
		var pos := a.pos(i)
		var d := pos - at
		var depth := d.dot(shield.axis_u)
		if absf(d.dot(shield.axis_v)) > WIDTH + a.radius[i] or depth < -DEPTH - a.radius[i]:
			continue
		var overlap := DEPTH + a.radius[i] - depth
		if overlap <= 0 or not w.sees(at, pos):
			continue
		var goal := pos + shield.axis_u * (overlap + 0.005)
		a.set_pos(i, w.clip_path(pos, goal, a.radius[i]))
		if launched:
			a.frozen_t[i] = maxi(4, a.frozen_t[i])


## Intercept hostile shots before the normal native sweep. A shot that would
## contact the player first still goes through the normal hit resolution.
func intercept(w) -> void:
	if shield == null or not active(w.tick):
		return
	var p: ProjectileStore = w.projectiles
	var gone := PackedInt32Array()
	for i in p.size():
		if p.team[i] != ActorStore.TEAM_ENEMY:
			continue
		var start := Vector2(p.pos_x[i], p.pos_y[i])
		var to := start + Vector2(p.vel_x[i], p.vel_y[i])
		var hit := Collide.sweep_vs_obb(start, to, p.radius[i], shield)
		if hit < 0:
			continue
		var hero := Collide.sweep_vs_circle(
			start, to, p.radius[i], w.player_pos(), w.actors.radius[0]
		)
		if hero >= 0 and hero < hit:
			continue
		var contact := start.lerp(to, hit)
		if not w.sees(at, contact) or not w.sees(start, contact):
			continue
		blocked += 1
		gone.append(i)
		w.flash(contact, 0.47, &"charge")
	if not gone.is_empty():
		p.remove_sorted(gone)
