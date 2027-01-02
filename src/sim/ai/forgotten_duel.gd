class_name ForgottenDuel
extends RefCounted
## Script rows in the normal actor store so every weapon, spirit and turret
## can target the double. No player controller, owned cards or damage hooks.

const M := ForgottenState.Move
# Floor 2 to 4, as a share of a Deep Rift Hunter. Separate authored
# opponents compensate for the different amounts of time spent in reach.
const HP_PERMILLE := {
	&"gun": [1690, 1300, 1040],
	&"blade": [1680, 1280, 980],
	&"summoner": [2860, 2130, 1650],
	&"engineer": [1380, 1030, 815],
}
const DAMAGE_PERMILLE := 240
const READY := 18
const TELL := 39
const RECOVERY := 54
const STEP := 21
const CUT_DASH := 11
const CUT_SWING := 19
const CUT_BACK := 44
const CUT_ARC := 730
const CUT_REACH := 2.45
const MINE_FIRE := 19
const LANE_WIDTH := 0.54
const BEAM_SWEEP := 320
const BEAM_TICKS := 30
const BEAM_WIDTH := 0.25
const RECALL_TICKS := 25
const ECHO_WIDTH := 0.44
const SHOT_CAP := 6
const TURRET_CONE := 210
const PRESSURE_CONE := 92
const VOLLEY_CONE := 190


static func spawn(w: World, z: ForgottenState) -> bool:
	var budget := w.enemy_table(ActorStore.Kind.RIFT_HUNTER)
	if (
		budget == null
		or budget.elite == null
		or not ForgottenEncounter.inside(w, z.spawn, ForgottenEncounter.DOUBLE_RADIUS)
	):
		return false
	var scale: Array = HP_PERMILLE.get(z.hero, HP_PERMILLE[&"gun"])
	var hp := maxi(1, budget.hp * int(scale[clampi(w.floor_index - 2, 0, 2)]) / 1000)
	z.damage = maxi(1, budget.elite.damage * DAMAGE_PERMILLE / 1000)
	z.actor_id = w.take_id()
	var a := w.actors
	var i := a.add(
		z.actor_id,
		ActorStore.Kind.FORGOTTEN_SELF,
		ActorStore.TEAM_ENEMY,
		z.spawn,
		ForgottenEncounter.DOUBLE_RADIUS,
		hp,
		0
	)
	a.state[i] = EnemyAi.State.MOVE
	a.power[i] = 1000
	a.freeze_immune[i] = 1
	a.invuln[i] = READY
	a.facing[i] = z.aim
	z.move = M.REST
	z.cycle = 0
	z.age = 0
	z.start = z.spawn
	z.end = z.spawn
	return true


static func dismiss(w: World, z: ForgottenState) -> void:
	for id in z.echoes:
		var i := w.actors.index_of(id)
		if i > 0 and w.actors.kinds[i] == ActorStore.Kind.FORGOTTEN_ECHO:
			w.actors.dead[i] = 1
	z.echoes.clear()
	z.anchors.clear()


static func _echo(w: World, z: ForgottenState, p: Vector2, hp: int) -> void:
	var id := w.take_id()
	var a := w.actors
	var i := a.add(id, ActorStore.Kind.FORGOTTEN_ECHO, ActorStore.TEAM_ENEMY, p, 0.36, hp, 0)
	a.state[i] = EnemyAi.State.MOVE
	a.facing[i] = Kin.angle_of(z.start - p)
	a.power[i] = 1000
	z.echoes.append(id)
	z.anchors.append(p)


static func advance(w: World, z: ForgottenState) -> void:
	var a := w.actors
	var i := a.index_of(z.actor_id)
	if i <= 0 or a.dead[i] or a.kinds[i] != ActorStore.Kind.FORGOTTEN_SELF:
		return
	var p := a.pos(i)
	var to := w.player_pos() - p
	z.age += 1
	if z.move == M.REST:
		a.facing[i] = Kin.angle_of(to)
		var recovery := READY if z.cycle == 0 else RECOVERY
		if z.age < recovery:
			if z.cycle > 0 and z.age > 10:
				_circle(w, z, i, to)
			return
		if a.hp[i] * 2 < a.max_hp[i] and z.cycle % 2 == 0:
			z.move = M.STEP
			z.age = 0
			z.start = p
			var side := 1 if z.cycle % 4 == 0 else -1
			z.end = ForgottenEncounter.fit(w, p + Kin.dir(a.facing[i] + side * 890) * 2.9)
			return
		_warn(w, z, i)
	elif z.move == M.STEP:
		a.set_pos(i, z.start.lerp(z.end, minf(1.0, float(z.age) / STEP)))
		if z.age >= STEP:
			_warn(w, z, i)
	else:
		_commit(w, z, i)


static func _circle(w: World, z: ForgottenState, i: int, to: Vector2) -> void:
	var a := w.actors
	var dir := Kin.dir(a.facing[i])
	var side := Vector2(-dir.y, dir.x) * (1 if z.cycle % 4 < 2 else -1)
	var distance := 3.8 if z.hero == &"blade" else 5.0
	var pace := clampf((Kin.length(to) - distance) * 0.52, -0.75, 1.0)
	var next := a.pos(i) + (dir * pace + side * 0.55) * 0.065
	a.set_pos(i, ForgottenEncounter.fit(w, next, 0.94))


## Lock every endpoint before showing a tell. The second half may add a step
## beforehand, never a shorter warning or a second attack over the first.
static func _warn(w: World, z: ForgottenState, i: int) -> void:
	var a := w.actors
	z.age = 0
	z.start = a.pos(i)
	z.hit = false
	z.aim = Kin.angle_of(w.player_pos() - z.start)
	a.facing[i] = z.aim
	var dir := Kin.dir(z.aim)
	var side := Vector2(-dir.y, dir.x)
	var delta := Kin.length(w.player_pos() - z.start)
	z.end = ForgottenEncounter.fit(w, z.start + dir * 12.0, 0.25)
	z.move = M.VOLLEY
	if z.cycle % 2 == 0:
		match z.hero:
			&"gun":
				if z.form == &"laser":
					z.move = M.BEAM
				elif z.form == &"void":
					z.move = M.ORB
			&"blade":
				z.move = M.CUT
				var offset := 1.25 if z.cycle % 4 == 0 else -1.25
				z.end = ForgottenEncounter.fit(
					w, z.start + dir * minf(delta + 0.3, 5.6) + side * offset
				)
				z.aim = Kin.angle_of(w.player_pos() - z.end)
			&"summoner":
				z.move = M.RECALL
				for signum in [-1, 1]:
					var anchor: Vector2 = (
						z.start + dir * clampf(delta + 2.2, 4.0, 9.0) + side * (signum * 1.6)
					)
					_echo(w, z, ForgottenEncounter.fit(w, anchor), maxi(1, a.max_hp[i] / 28))
			&"engineer":
				z.move = M.MINE
				var offset := 2.1 if z.cycle % 4 == 0 else -2.1
				var turret := ForgottenEncounter.fit(w, z.start + side * offset)
				_echo(w, z, turret, maxi(1, a.max_hp[i] / 20))
				z.aim = Kin.angle_of(w.player_pos() - turret)
				z.end = ForgottenEncounter.fit(w, z.start + dir * minf(delta + 2.0, 8.5), 0.32)
	z.cue(w, &"forgotten_tell", z.start)


static func _commit(w: World, z: ForgottenState, i: int) -> void:
	var t := z.age - TELL
	var a := w.actors
	var p := z.start
	match z.move:
		M.CUT:
			if t >= 0:
				if t < CUT_BACK:
					p = z.start.lerp(z.end, minf(1.0, float(t + 1) / CUT_DASH))
					a.facing[i] = z.aim if t <= CUT_SWING else Kin.angle_of(z.start - z.end)
				else:
					p = z.end.lerp(z.start, minf(1.0, float(t - CUT_BACK + 1) / CUT_DASH))
		M.RECALL, M.MINE:
			for k in z.echoes.size():
				var e := a.index_of(z.echoes[k])
				if e < 1:
					continue
				var at := z.anchors[k]
				if z.move == M.RECALL and t >= 0:
					at = at.lerp(z.start, minf(1.0, float(t + 1) / RECALL_TICKS))
				a.set_pos(e, at)
	a.set_pos(i, p)


static func _lane(w: World, start: Vector2, end: Vector2, width: float) -> bool:
	var d := end - start
	var lane := AttackShapes.lane(start, Kin.angle_of(d), Kin.length(d), width)
	return Collide.circle_vs_obb(w.player_pos(), w.actors.radius[0], lane) != Vector2.ZERO


static func _hurt(w: World, z: ForgottenState, from: Vector2) -> void:
	if z.hit or w.player_dead() or not w.sees(from, w.player_pos()):
		return
	z.hit = true
	Damage.hit(
		w,
		0,
		z.damage,
		z.actor_id,
		z.actor_id,
		w.take_root(),
		SimEvent.TAG_AREA,
		from,
		w.player_pos(),
		&"forgotten"
	)


static func _volley(w: World, z: ForgottenState, p: Vector2, count: int, cone: int) -> void:
	var left := (
		SHOT_CAP - w.projectiles.owner.count(z.actor_id) - w.pending_projectiles_of(z.actor_id)
	)
	var orb := z.move == M.ORB
	var radius := 0.37 if orb else 0.145
	var speed := 0.125 if orb else 0.167
	var amount := z.damage if orb else maxi(1, z.damage * 3 / 4)
	for angle in AttackShapes.pellet_angles(z.aim, cone, count):
		if left <= 0:
			return
		w.queue_projectile(
			z.actor_id,
			ActorStore.TEAM_ENEMY,
			p,
			Kin.dir(angle) * speed,
			amount,
			radius,
			78,
			SimEvent.TAG_PROJECTILE
		)
		w.set_pending_look(&"abyss_spiral")
		left -= 1


static func beam_angle(z: ForgottenState) -> int:
	var t := clampi(z.age - TELL, 0, BEAM_TICKS)
	return z.aim - BEAM_SWEEP + 2 * BEAM_SWEEP * t / BEAM_TICKS


static func strike(w: World, z: ForgottenState) -> void:
	var t := z.age - TELL
	if z.move in [M.REST, M.STEP] or t < 0:
		return
	var a := w.actors
	var i := a.index_of(z.actor_id)
	if i <= 0 or a.dead[i] or a.kinds[i] != ActorStore.Kind.FORGOTTEN_SELF:
		return
	if t == 0:
		z.cue(w, &"forgotten_strike", z.start)
	var done := true
	match z.move:
		M.VOLLEY:
			if z.cycle % 2 != 0:
				_volley(w, z, z.start, 3, PRESSURE_CONE)
			else:
				_volley(w, z, z.start, 5, VOLLEY_CONE)
		M.ORB:
			_volley(w, z, z.start, 1, 0)
		M.BEAM:
			var end := z.start + Kin.dir(beam_angle(z)) * 12.0
			if _lane(w, z.start, end, BEAM_WIDTH):
				_hurt(w, z, z.start)
			done = t >= BEAM_TICKS
		M.CUT:
			if (
				t == CUT_SWING
				and AttackShapes.arc_touches(
					z.end, 0.0, z.aim, CUT_ARC, CUT_REACH, w.player_pos(), a.radius[0]
				)
			):
				_hurt(w, z, z.end)
			if t == CUT_BACK:
				z.hit = false
				z.cue(w, &"forgotten_strike", z.end)
			if (
				t >= CUT_BACK
				and AttackShapes.disc_touches(a.pos(i), LANE_WIDTH, w.player_pos(), a.radius[0])
			):
				_hurt(w, z, a.pos(i))
			done = t >= CUT_BACK + CUT_DASH - 1
		M.RECALL:
			for id in z.echoes:
				var e := a.index_of(id)
				if (
					e > 0
					and not a.dead[e]
					and AttackShapes.disc_touches(a.pos(e), ECHO_WIDTH, w.player_pos(), a.radius[0])
				):
					_hurt(w, z, a.pos(e))
			done = t >= RECALL_TICKS - 1
		M.MINE:
			var e := a.index_of(z.echoes[0])
			if t == 0 and e > 0 and not a.dead[e]:
				_volley(w, z, z.anchors[0], 3, TURRET_CONE)
			if t == MINE_FIRE and _lane(w, z.start, z.end, LANE_WIDTH):
				_hurt(w, z, z.start)
			done = t >= MINE_FIRE
	if done:
		dismiss(w, z)
		z.cycle += 1
		z.move = M.REST
		z.age = 0


## Value-only view. Telegraph endpoints come from the same shapes as strike().
static func read(w: World) -> Dictionary:
	var z := w.forgotten
	var f := w.floor_layout
	var a := w.actors
	var doors: Array[Dictionary] = []
	for d in ArenaRooms.doors_of(f, z.room):
		var angle := f.door_angles[d] + (0 if f.door_rooms[d].y == z.room else 2048)
		doors.append(
			{
				"pos": f.door_centers[d],
				"in": Kin.dir(angle),
				"width": f.door_widths[d],
				"depth": f.door_depths[d]
			}
		)
	var i := a.index_of(z.actor_id) if z.phase == ForgottenState.Phase.DUEL else -1
	var echo: Array[Dictionary] = []
	for k in z.echoes.size():
		var j := a.index_of(z.echoes[k])
		if j > 0 and not a.dead[j]:
			echo.append(
				{"pos": a.pos(j), "start": z.anchors[k], "hp": a.hp[j], "max_hp": a.max_hp[j]}
			)
	return {
		"room": z.room,
		"rect": f.rooms[z.room],
		"doors": doors,
		"phase": z.phase,
		"sealed": z.sealed(),
		"elapsed": w.tick - z.phase_tick,
		"hero": z.hero,
		"form": z.form,
		"accent": z.accent,
		"id": z.actor_id,
		"spawn": z.spawn,
		"fall": z.fall,
		"pos": a.pos(i) if i > 0 else z.spawn,
		"hp": a.hp[i] if i > 0 else 0,
		"max_hp": a.max_hp[i] if i > 0 else 1,
		"facing": a.facing[i] if i > 0 else z.aim,
		"move": z.move,
		"age": z.age,
		"aim": z.aim,
		"start": z.start,
		"end": z.end,
		"beam": beam_angle(z),
		"echoes": echo,
		"cone": PRESSURE_CONE if z.cycle % 2 else VOLLEY_CONE,
		"pending": z.pending,
		"winner": z.winner,
		"warnings": _warnings(w, z, echo) if i > 0 else []
	}


static func _ray(w: World, p: Vector2, angle: int, reach: float, width: float) -> Obb:
	var hit := w.wall_entry(p, p + Kin.dir(angle) * reach, width)
	return AttackShapes.lane(p, angle, reach * hit if hit >= 0.0 else reach, width)


static func _warnings(w: World, z: ForgottenState, echoes: Array[Dictionary]) -> Array:
	var t := z.age - TELL
	var amount := clampi(z.age * 1000 / TELL, 0, 1000)
	var out := []
	var lanes: Array[Obb] = []
	var d := z.end - z.start
	match z.move:
		M.VOLLEY, M.ORB:
			var orb := z.move == M.ORB
			var cone := PRESSURE_CONE if z.cycle % 2 else VOLLEY_CONE
			for angle in AttackShapes.pellet_angles(
				z.aim, cone, 1 if orb else (3 if z.cycle % 2 else 5)
			):
				lanes.append(
					_ray(w, z.start, angle, 9.75 if orb else 13.026, 0.37 if orb else 0.075)
				)
		M.CUT:
			if t < CUT_SWING:
				out.append({"shape": &"disc", "center": z.end, "radius": 0.55, "progress": amount})
				out.append(
					{
						"shape": &"arc",
						"center": z.end,
						"angle": z.aim,
						"own_r": 0.0,
						"half_arc": CUT_ARC,
						"reach": CUT_REACH,
						"progress": z.age * 1000 / (TELL + CUT_SWING)
					}
				)
			if t >= 0:
				lanes.append(AttackShapes.lane(z.end, Kin.angle_of(-d), Kin.length(d), LANE_WIDTH))
				amount = mini(1000, t * 1000 / CUT_BACK)
		M.RECALL:
			for e in echoes:
				var to: Vector2 = z.start - e.pos
				if Kin.length(to) > 0.05:
					lanes.append(
						AttackShapes.lane(e.pos, Kin.angle_of(to), Kin.length(to), ECHO_WIDTH)
					)
		M.MINE:
			if t < 0 and not echoes.is_empty():
				out.append(
					{
						"shape": &"arc",
						"center": z.anchors[0],
						"own_r": 0.0,
						"reach": 2.4,
						"angle": z.aim,
						"half_arc": TURRET_CONE,
						"progress": amount
					}
				)
				for angle in AttackShapes.pellet_angles(z.aim, TURRET_CONE, 3):
					lanes.append(_ray(w, z.anchors[0], angle, 13.026, 0.076))
			out.append(
				{
					"shape": &"lane",
					"obb": AttackShapes.lane(z.start, Kin.angle_of(d), Kin.length(d), LANE_WIDTH),
					"progress": z.age * 1000 / (TELL + MINE_FIRE)
				}
			)
		M.BEAM:
			if t < 0:
				out.append(
					{
						"shape": &"sweep",
						"center": z.start,
						"start": z.aim - BEAM_SWEEP,
						"span": BEAM_SWEEP * 2,
						"beam": beam_angle(z),
						"own_r": 0.0,
						"reach": 2.8,
						"progress": amount
					}
				)
			lanes.append(_ray(w, z.start, beam_angle(z), 12.0, BEAM_WIDTH))
	if not lanes.is_empty():
		out.append({"shape": &"lanes", "obbs": lanes, "progress": amount})
	return out
