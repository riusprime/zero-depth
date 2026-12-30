class_name PowerCombat
extends RefCounted

## Shared combat entry points. Primaries feed timers exactly once, including a
## release and a whole volley. Secondary damage never feeds primary triggers.
const K := RunPowers.Kind
const BELL_RADIUS := 2.45
const BELL_DELAY := 10
const SHOT_PERIOD := 15
const BARREL_DAMAGE := 8
const STEAM_REACH := 4.0
const STEAM_HALF_TURN := 680
const STEAM_DAMAGE := 18
const DIRECT := SimEvent.TAG_MELEE | SimEvent.TAG_PROJECTILE
const EXCLUDED := SimEvent.TAG_DOT | SimEvent.TAG_ABILITY | SimEvent.TAG_SKILL | SimEvent.TAG_DASH


static func pre_scaled(id: StringName) -> bool:
	return id == &"bellringer" or id == &"passing_sentence" or id == &"spell_second_hand"


static func strike(w: World, i: int, from: Vector2, amount: int, id: StringName, root := 0) -> int:
	if not Spells.target(w, i):
		return 0
	var pid := w.actors.ids[0]
	return Damage.hit(
		w,
		i,
		amount,
		pid,
		pid,
		root if root != 0 else w.take_root(),
		SimEvent.TAG_ABILITY | SimEvent.TAG_AREA,
		from,
		w.actors.pos(i),
		id,
		0
	)


static func burst(w: World, at: Vector2, r: float, amount: int, id: StringName) -> void:
	var a := w.actors
	var root := w.take_root()
	# Actions can run before the broadphase grid has been built for this tick.
	for i in range(1, a.size()):
		if not Spells.target(w, i):
			continue
		var p := a.pos(i)
		if AttackShapes.disc_touches(at, r, p, a.radius[i]) and w.sees(at, p):
			strike(w, i, at, amount, id, root)


static func advance(w: World) -> void:
	var s := w.powers
	s.clock += 1
	s.advance_fx()
	if w.power_counts.size() > K.FLYWHEEL:
		PrizeCombat.advance(w)
	if s.sequence > 0 and s.clock - s.last_attack >= RunPowers.CROSS_GAP:
		s.sequence = 0
	if not s.links.is_empty() and s.clock >= s.link_until:
		s.links.clear()
	if s.clock < s.barrels_until and s.clock >= s.next_shot:
		_shoot(w)
	if (
		s.draw_id >= 0
		and (s.clock >= s.draw_until or not Spells.target(w, w.actors.index_of(s.draw_id)))
	):
		s.draw_id = -1
	while not s.blocked_at.is_empty() and s.clock - s.blocked_at[0] >= RunPowers.BLOCK_TIME:
		s.blocked_at.remove_at(0)
	if s.rockets > 0 or s.die_left > 0:
		PowerSalvos.advance(w)
	if not s.tasks.is_empty():
		_run_tasks(w)
	if not s.beetle.is_empty() or not s.cracks.is_empty() or s.record_until > 0:
		PowerMagic.advance(w)


## Jobs are small, bounded by the number of copies or cadence of each effect.
## Keep launch order for simultaneous impacts. Repeated waves occupy one job.
static func _run_tasks(w: World) -> void:
	var s := w.powers
	var i := 0
	while i < s.tasks.size():
		var job := s.tasks[i]
		if s.clock < int(job.next):
			i += 1
			continue
		match int(job.kind):
			K.BELL:
				_wave(w, job.at, job.value, job.index)
			K.NEEDLES:
				PowerSalvos.recall(w, job)
			K.FLEET:
				PowerSalvos.impact(w, job)
			K.CHARM:
				PowerSalvos.strike(w, job)
			K.CUT:
				PowerGuard.slash(w, job)
		job.left = int(job.left) - 1
		if int(job.left) > 0:
			job.index = int(job.index) + 1
			job.next = s.clock + int(job.period)
			i += 1
		else:
			s.tasks.remove_at(i)


static func primary(w: World, angle: int, blade: bool) -> void:
	var s := w.powers
	var gap := s.clock - s.last_attack
	if gap >= RunPowers.BELL_WAIT and RunPowers.copies(w, K.BELL) > 0:
		s.bell_ready = true
	s.last_attack = s.clock
	if w.power_counts.size() > K.FLYWHEEL:
		PrizeCombat.trigger(w, angle)
	if blade and s.draw_id >= 0 and PowerGuard.cut(w):
		angle = w.swing_angle
	if s.valve > 0:
		_steam(w, angle)
	if RunPowers.copies(w, K.CROSS) > 0:
		s.sequence = 1 if gap >= RunPowers.CROSS_GAP else s.sequence + 1
		if s.sequence >= RunPowers.CROSS_NEED:
			s.sequence = 0
			if s.clock >= s.barrels_until:
				s.barrel_start = s.clock
				s.barrel_key = s.next_uid
				s.next_uid += RunPowers.CAP[K.CROSS]
				_shoot(w)
			s.barrels_until = s.clock + RunPowers.CROSS_TIME


static func on_hit(
	w: World,
	i: int,
	carried: int,
	got: int,
	tags: int,
	effect_id: StringName,
	proc_pct: int,
	at: Vector2
) -> void:
	if effect_id != &"" or proc_pct < 100 or (tags & DIRECT) == 0 or (tags & EXCLUDED) != 0:
		return
	var s := w.powers
	if s.record_until > s.clock:
		PowerMagic.record(w, at, carried)
	if not s.needles.is_empty() or not w.power_bank.is_empty():
		PowerSalvos.trigger(w, i)
	var links := RunPowers.copies(w, K.SENTENCE)
	if links > 0:
		_sentence(w, i, got, links)
	if s.bell_ready:
		s.bell_ready = false
		var amount := maxi(1, (carried * 40 + 50) / 100)
		_wave(w, at, amount, 0)
		var n := RunPowers.copies(w, K.BELL)
		if n > 1:
			s.tasks.append(
				{
					"kind": K.BELL,
					"at": at,
					"left": n - 1,
					"index": 1,
					"value": amount,
					"next": s.clock + BELL_DELAY,
					"period": BELL_DELAY
				}
			)


static func _wave(w: World, at: Vector2, value: int, index: int) -> void:
	w.powers.emit(&"bellringer", &"wave", at, at, 20, BELL_RADIUS, value, index)
	burst(w, at, BELL_RADIUS, value, &"bellringer")


static func _sentence(w: World, i: int, got: int, n: int) -> void:
	var s := w.powers
	var a := w.actors
	var id := a.ids[i]
	var at := a.pos(i)
	for k in range(s.links.size() - 1, -1, -1):
		if s.links[k] == id or not Spells.target(w, a.index_of(s.links[k])):
			s.links.remove_at(k)
	while s.links.size() > n:
		s.links.remove_at(0)
	var quarter := maxi(1, (got + 2) / 4)
	for k in s.links.size():
		var j := a.index_of(s.links[k])
		if Spells.target(w, j):
			s.emit(&"passing_sentence", &"share", at, a.pos(j), 10, 0.16, quarter, k)
			strike(w, j, at, quarter, &"passing_sentence")
	if a.dead[i] == 0:
		s.links.append(id)
	s.link_until = s.clock + RunPowers.LINK_TIME


static func can_vent(w: World) -> bool:
	return Heat.vent_ready(w) and w.heat.milli >= w.heat.table.perfect_vent_milli


static func _steam(w: World, angle: int) -> void:
	var s := w.powers
	s.valve -= 1
	var at := w.player_pos()
	var end := at + Kin.dir(angle) * STEAM_REACH
	s.emit(&"pressure_valve", &"steam", at, end, 24, STEAM_REACH, STEAM_DAMAGE, s.valve, angle)
	var a := w.actors
	var root := w.take_root()
	for i in range(1, a.size()):
		if not Spells.target(w, i):
			continue
		var delta := a.pos(i) - at
		if delta.length_squared() > STEAM_REACH * STEAM_REACH:
			continue
		if Kin.angle_diff(angle, Kin.angle_of(delta)) <= STEAM_HALF_TURN and w.sees(at, a.pos(i)):
			Heat._vent_push(w, i, at, STEAM_REACH)
			strike(w, i, at, STEAM_DAMAGE, &"pressure_valve", root)


static func _barrel(w: World, j: int) -> Dictionary:
	var s := w.powers
	var sign_i := 1 if j % 2 == 0 else -1
	var rank := j / 2
	var aim := w.aim_angle
	# Aim across the reticle. The first pair converges on a typical foe at 5–6 m.
	var angle := (aim - sign_i * (65 + 92 * rank)) & 4095
	var at := w.player_pos()
	var offset := (
		Kin.dir(aim + sign_i * 1024) * (0.54 + 0.27 * rank) + Kin.dir(aim) * (0.36 - 0.14 * rank)
	)
	var edge := w.wall_entry(at, at + offset, 0.08)
	if edge >= 0.0:
		offset *= maxf(0.0, edge - 0.03)
	return PowerState.row(
		s.barrel_key + j,
		&"crossfire",
		&"barrel",
		at,
		at + offset,
		at + offset,
		s.clock - s.barrel_start,
		s.barrels_until - s.barrel_start,
		0.16,
		angle,
		j,
		BARREL_DAMAGE
	)


static func _shoot(w: World) -> void:
	var s := w.powers
	s.next_shot = s.clock + SHOT_PERIOD
	var a := w.actors
	for j in RunPowers.copies(w, K.CROSS):
		var b := _barrel(w, j)
		var from: Vector2 = b.pos
		var to := from + Kin.dir(b.angle) * 11.0
		var edge := w.wall_entry(from, to, 0.08)
		var best := edge if edge >= 0.0 else 1.0
		var target := -1
		for i in range(1, a.size()):
			if not Spells.target(w, i):
				continue
			var t := Collide.sweep_vs_circle(from, to, 0.08, a.pos(i), a.radius[i])
			if t >= 0.0 and t < best:
				best = t
				target = i
		s.emit(&"crossfire", &"shot", from, from.lerp(to, best), 9, 0.09, BARREL_DAMAGE, j, b.angle)
		if target > 0:
			strike(w, target, from, BARREL_DAMAGE, &"crossfire")


static func read(w: World, out: Array[Dictionary]) -> void:
	var s := w.powers
	if s.clock < s.barrels_until:
		for j in RunPowers.copies(w, K.CROSS):
			out.append(_barrel(w, j))
	for needle in s.needles:
		var r := needle.duplicate(true)
		r.age = s.clock - int(r.age)
		out.append(r)
	if s.links.size() >= 2:
		for j in s.links.size():
			var i := w.actors.index_of(s.links[j])
			if Spells.target(w, i):
				var at := w.actors.pos(i)
				out.append(
					PowerState.row(
						-100 - s.links[j],
						&"passing_sentence",
						&"seal",
						at,
						at,
						at,
						s.clock + RunPowers.LINK_TIME - s.link_until,
						RunPowers.LINK_TIME,
						w.actors.radius[i],
						0,
						j,
						25
					)
				)
	if RunPowers.copies(w, K.VALVE) > 0 and can_vent(w):
		var at := w.player_pos()
		out.append(
			PowerState.row(
				-1,
				&"pressure_valve",
				&"ready",
				at,
				at,
				at,
				0,
				0,
				STEAM_REACH,
				w.aim_angle,
				0,
				s.valve
			)
		)
	PowerGuard.read(w, out)
