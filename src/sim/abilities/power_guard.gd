class_name PowerGuard
extends RefCounted

## Defensive powers consume no pickup or attack events of their own.
const K := RunPowers.Kind
const SHAPE := NativeKindTable.Shape
const SANCTUARY_R := 1.95
const STEP_WINDOW := 6
const MISS_MARGIN := 0.75
const MAX_CUT := 3.6
const SLASH_DELAY := 7


static func orb(w: World) -> int:
	if w.reward_table == null or w.orbs.size() == 0:
		return -1
	var hero := w.player_pos()
	var wounded := w.actors.hp[0] < w.actors.max_hp[0]
	var take := Stats.reach(w, w.reward_table.heal_orb_reach_m) if wounded else -1.0
	var best := -1
	var distance := SANCTUARY_R
	for k in w.orbs.size():
		var at := w.orbs.pos(k)
		var d := Kin.length(at - hero)
		if d <= distance and d > take and w.sees(at, hero):
			best = k
			distance = d
	return best


## Use the same one-tick swept segment as NativeShots. Resolve before its
## compacted hit list is built, so removed bullets cannot hit a second time.
static func intercept(w: World) -> void:
	var s := w.powers
	var left := RunPowers.copies(w, K.HOSPITAL) - s.blocked_at.size()
	var p := w.projectiles
	if left <= 0 or p.size() == 0:
		return
	var k := orb(w)
	if k < 0:
		return
	var center := w.orbs.pos(k)
	var dead := PackedInt32Array()
	for i in p.size():
		if p.team[i] != ActorStore.TEAM_ENEMY or p.cause_of(i) >= 0:
			continue
		if (p.tags[i] & SimEvent.TAG_PROJECTILE) == 0 or (p.tags[i] & SimEvent.TAG_AREA) != 0:
			continue
		if i < p.look.size() and p.look[i] != "":
			continue
		var owner := w.actors.index_of(p.owner[i])
		if owner <= 0 or PowerSalvos.elite(w, owner):
			continue
		var a := Vector2(p.pos_x[i], p.pos_y[i])
		var b := a + Vector2(p.vel_x[i], p.vel_y[i])
		var t := Collide.sweep_vs_circle(a, b, p.radius[i], center, SANCTUARY_R)
		if t < 0.0:
			continue
		var hit := a.lerp(b, t)
		if not w.sees(center, hit) or w.wall_entry(a, hit, p.radius[i]) >= 0.0:
			continue
		dead.append(i)
		s.blocked_at.append(s.clock)
		s.emit(&"field_hospital", &"block", center, hit, 16, SANCTUARY_R, 1, dead.size() - 1)
		if dead.size() >= left:
			break
	if not dead.is_empty():
		p.remove_sorted(dead)


## A last-moment sidestep must actually leave the shape of an active melee
## attack. The short position history covers movement in the final windup
## frames. Standing near a swing, a ranged miss or a hit through a wall fails.
static func sidestep(w: World, before: Vector2) -> void:
	if RunPowers.copies(w, K.CUT) <= 0:
		return
	var s := w.powers
	var hero := w.player_pos()
	var moved := w.move_intent != Vector2i.ZERO or w.dash_iframes_active()
	if s.draw_history.size() >= STEP_WINDOW:
		s.draw_history.remove_at(0)
	s.draw_history.append(before if moved else hero)
	if s.draw_history[0] == hero and before == hero:
		return
	var a := w.actors
	for i in range(1, a.size()):
		if a.state[i] != EnemyAi.State.ACTIVE or a.dead[i] != 0 or Engines.frozen(w, i):
			continue
		if (a.pos(i) - hero).length_squared() > MAX_CUT * MAX_CUT:
			continue
		var kind := a.kinds[i]
		var t := w.enemy_table(kind)
		if t == null or not EnemyAi.sees_player(w, a.pos(i)):
			continue
		var info := NativeKindTable.shape_of(kind, t)
		if (info[1] & SimEvent.TAG_MELEE) == 0:
			continue
		var at := a.pos(i)
		var radius := a.radius[i] + EnemyAi.CONTACT_SLOP_M
		var lane: Obb
		match info[0]:
			SHAPE.CONTACT:
				if a.fire_cd[i] > 0:
					continue
			SHAPE.LOCKED_DISC:
				if a.state_t[i] != 0:
					continue
				at = Vector2(a.lock_x[i], a.lock_y[i])
				radius = t.slam_radius_m
			SHAPE.BASH_LANE, SHAPE.CHAIN_LANE:
				if a.state_t[i] != 0:
					continue
				lane = EnemyAi.bash_lane(w, i)
			SHAPE.HOOK:
				if a.state_t[i] != 0 or not StarfallKinds.is_warper(kind):
					continue
				at = Vector2(a.lock_x[i], a.lock_y[i])
				radius = t.strike_radius_m
			_:
				continue
		var r := a.radius[0]
		if _touch(hero, r, at, radius, lane) or not _touch(hero, r + MISS_MARGIN, at, radius, lane):
			continue
		for past in s.draw_history:
			if past != hero and _touch(past, r, at, radius, lane):
				evaded(w, a.ids[i])
				return


static func _touch(p: Vector2, r: float, center: Vector2, radius: float, lane: Obb) -> bool:
	if lane != null:
		return Collide.circle_vs_obb(p, r, lane) != Vector2.ZERO
	return AttackShapes.disc_touches(center, radius, p, r)


static func evaded(w: World, owner: int) -> void:
	if RunPowers.copies(w, K.CUT) <= 0:
		return
	var s := w.powers
	var i := w.actors.index_of(owner)
	if not Spells.target(w, i):
		return
	var start := s.clock - w.actors.state_t[i]
	if s.draw_spent == owner and start == s.draw_at:
		return
	s.draw_at = start
	s.draw_spent = owner
	s.draw_id = owner
	s.draw_until = s.clock + RunPowers.CUT_TIME


static func struck(w: World, owner: int) -> void:
	var s := w.powers
	if RunPowers.copies(w, K.CUT) <= 0:
		return
	s.draw_id = -1
	s.draw_history.clear()
	var i := w.actors.index_of(owner)
	if i > 0:
		s.draw_spent = owner
		s.draw_at = s.clock - w.actors.state_t[i]


static func cut(w: World) -> bool:
	var a := w.actors
	var s := w.powers
	var id := s.draw_id
	s.draw_id = -1
	var i := a.index_of(id)
	if s.clock >= s.draw_until or not Spells.target(w, i):
		return false
	var from := w.player_pos()
	var at := a.pos(i)
	if (at - from).length_squared() > MAX_CUT * MAX_CUT:
		return false
	var angle := Kin.angle_of(at - from)
	var behind := at + Kin.dir(angle) * (a.radius[i] + a.radius[0] + 0.12)
	if (
		w.wall_entry(from, behind, a.radius[0]) >= 0.0
		or not EnemyAi.clear_of_walls(w, behind, a.radius[0])
	):
		return false
	a.set_pos(0, behind)
	w.swing_angle = (angle + 2048) & 4095
	a.facing[0] = w.swing_angle
	s.draw_history.clear()
	s.emit(&"draw_cut", &"dash", from, behind, 10, a.radius[0], 0, 0, angle)
	var copies := RunPowers.copies(w, K.CUT)
	var step := PlayerKit.current_step(w)
	# Read the multiplier directly. Spectral slashes cannot consume melee rounding residue.
	var base := Modifiers.step(w, w.combo_step).damage
	var value := maxi(1, base * PlayerBuild.melee_permille(w) * 55 / 100000)
	var job := {
		"kind": K.CUT,
		"next": s.clock + step.active_tick,
		"index": 0,
		"left": copies,
		"id": id,
		"at": at,
		"from": behind,
		"value": value,
		"period": SLASH_DELAY
	}
	s.tasks.append(job)
	return true


static func slash(w: World, job: Dictionary) -> void:
	var i := w.actors.index_of(job.id)
	var from: Vector2 = job.from
	var at: Vector2 = job.at
	if Spells.target(w, i):
		var victim := w.actors.pos(i)
		if (from - victim).length_squared() <= MAX_CUT * MAX_CUT and w.sees(from, victim):
			at = victim
			PowerCombat.strike(w, i, from, job.value, &"draw_cut")
	w.powers.emit(&"draw_cut", &"slash", from, at, 13, 1.25, job.value, job.index)


static func read(w: World, out: Array[Dictionary]) -> void:
	var s := w.powers
	var n := RunPowers.copies(w, K.HOSPITAL)
	if n > 0:
		var k := orb(w)
		if k >= 0:
			var at := w.orbs.pos(k)
			out.append(
				PowerState.row(
					-100000000 - w.orbs.ids[k],
					&"field_hospital",
					&"shelter",
					at,
					at,
					at,
					0,
					0,
					SANCTUARY_R,
					0,
					k,
					n - s.blocked_at.size()
				)
			)
	if s.draw_id >= 0:
		var i := w.actors.index_of(s.draw_id)
		if Spells.target(w, i):
			var at := w.actors.pos(i)
			out.append(
				PowerState.row(
					-2,
					&"draw_cut",
					&"ready",
					w.player_pos(),
					at,
					at,
					s.clock + RunPowers.CUT_TIME - s.draw_until,
					RunPowers.CUT_TIME,
					w.actors.radius[i],
					Kin.angle_of(at - w.player_pos()),
					0,
					RunPowers.copies(w, K.CUT)
				)
			)
