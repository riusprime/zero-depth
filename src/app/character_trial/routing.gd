extends RefCounted
## Routing decisions live in the simulation. The renderer reads the same
## crossing and exit as the blade. No child is ever added to devices.
const Gear := preload("workshop.gd")
const F := Gear.Form
const P := Gear.Part


static func _track(m, u):
	if u.rail != Vector2.INF:
		for d in m.devices:
			if d.pos == u.rail:
				return d
		u.rail = Vector2.INF
		u.finish = u.pos
		u.start = u.pos
		u.used_rails.clear()
	return u


static func _crossing(w, m, u, rail, tip: Vector2) -> Dictionary:
	if (
		not P.JUNCTION in m.upgrades.parts
		or u.used_rails.size() >= (2 if w.rank(P.JUNCTION) >= 3 else 1)
	):
		return {}
	var best := {}
	var dist := INF
	for other in m.devices:
		if other == rail or other.pos == other.end or u.used_rails.has(other.pos):
			continue
		var point: Variant = Geometry2D.segment_intersects_segment(
			u.finish, tip, other.pos, other.end
		)
		if point == null:
			continue
		var d: float = u.finish.distance_to(point)
		if d > dist:
			continue
		var intent: Vector2 = (m.aim - point).normalized()
		var straight: float = (tip - point).normalized().dot(intent)
		var heading: Vector2 = (other.end - other.pos).normalized()
		var choice := heading.dot(intent)
		var margin := 0.20 if w.rank(P.JUNCTION) >= 2 else 0.05
		if absf(choice) + margin < straight:
			continue
		var goal: Vector2 = other.end if choice >= 0 else other.pos
		if goal.distance_to(point) < 0.12:
			continue
		best = {"at": point, "to": goal, "dir": 1 if choice >= 0 else -1, "rail": other.pos}
		dist = d
	return best


static func _branch(w, m, u, from: Vector2, to: Vector2, back: Vector2) -> void:
	if P.SPLITTER not in m.upgrades.parts or not u.split.is_empty() or from.distance_to(to) < 0.15:
		return
	u.split = {"pos": from, "from": back, "goal": to, "end": to, "until": w.tick + 95, "seen": {}}
	m.upgrades.note(P.SPLITTER, w.tick)
	w.flash(from, 0.56, &"charge")


static func turn_child(w, u) -> void:
	if u.split.is_empty():
		return
	var child: Dictionary = u.split
	if child.goal == child.end:
		# Continue back along the original rail past the junction.
		child.goal = child.from
	else:
		child.goal = child.end
	if w.rank(P.SPLITTER) >= 3:
		child.seen.clear()
		child.until = w.tick + 95


static func _child(w, m, u, speed: float) -> void:
	if u.split.is_empty():
		return
	var small: Dictionary = u.split
	var from: Vector2 = small.pos
	small.pos = w.clip_path(from, from.move_toward(small.goal, speed), 0.08)
	for i in Gear._targets(w, from, m.upgrades.radius(w) * 0.63, small.pos):
		if small.seen.has(w.actors.ids[i]):
			continue
		small.seen[w.actors.ids[i]] = true
		w.strike(i, 6, from, u.root, P.SPLITTER, true)
	if small.pos.is_equal_approx(small.goal) or from == small.pos or small.until <= w.tick:
		u.split = {}


static func saw(w, m, u) -> void:
	if u.end == u.pos:
		var goal: Vector2 = u.pos.move_toward(w.player_pos(), 6.5)
		if goal.distance_to(u.pos) < 0.75:
			goal = u.pos + Kin.dir(w.aim_angle) * 4
		u.end = w.clip_path(u.pos, goal, 0.12)
	var rail = _track(m, u)
	var tip: Vector2 = rail.end if u.direction > 0 else rail.pos
	if u.root <= 0:
		u.root = w.begin_attack(Gear.POWER[F.SAW])
	var speed := 0.36 if u.surge_until > w.tick else 0.12
	_child(w, m, u, speed)
	u.preview = _crossing(w, m, u, rail, tip)
	if not u.preview.is_empty() and u.finish.distance_to(u.preview.at) <= speed + 0.001:
		u.finish = u.preview.at
		if u.used_rails.is_empty():
			_branch(w, m, u, u.finish, tip, rail.pos if u.direction > 0 else rail.end)
		u.direction = u.preview.dir
		u.rail = u.preview.rail
		u.used_rails.append(rail.pos)
		u.next = w.tick
		m.upgrades.note(P.JUNCTION, w.tick)
		w.flash(u.finish, 0.49, &"charge")
		return
	u.finish = u.finish.move_toward(tip, speed)
	if u.finish.is_equal_approx(tip):
		if u.used_rails.is_empty() and P.SPLITTER in m.upgrades.parts:
			var across: Vector2 = (rail.end - rail.pos).normalized().orthogonal()
			var length := 3.6 if w.rank(P.SPLITTER) >= 2 else 2.45
			if across.dot(m.aim - tip) < 0:
				across = -across
			_branch(w, m, u, tip, w.clip_path(tip, tip + across * length, 0.1), tip)
		u.direction *= -1
		u.next = w.tick
		u.next_root = w.tick + 1
		u.used_rails.clear()


static func _leg(w, m, u, a: Vector2, b: Vector2, r: float, hit: int, part: int) -> bool:
	var dest: Vector2 = a if a == b else w.clip_path(a, b, 0.06)
	var landed := false
	w.flash(a, 0.14, &"wire" if part == P.JUNCTION else &"drive", dest)
	m.upgrades._mark(w, a, dest, r, &"impact")
	for i in Gear._targets(w, a, r, dest):
		landed = w.strike(i, hit, a, u.root, part, true) or landed
	m.upgrades.note(part, w.tick)
	return landed


static func _pivot(w, m, u) -> Vector2:
	if w.skill.active(w.tick) and w.skill.shield != null and w.sees(u.pos, w.skill.at):
		return w.skill.at
	var idx := Gear.link(w, m.devices, u)
	if idx >= 0:
		return m.devices[idx].pos
	var dir: Vector2 = (m.aim - u.pos).normalized()
	var tip: Vector2 = w.clip_path(u.pos, u.pos + dir * 6.5, 0.12)
	# With no other machine, use a visible wall for a bank shot.
	if tip.distance_to(u.pos) < 6.45 and tip.distance_to(u.pos) > 0.25:
		return tip
	return Vector2.INF


static func impact(w, m, u, boosted: bool) -> bool:
	var parts: Array = m.upgrades.parts
	var split := P.SPLITTER in parts
	var turn := P.JUNCTION in parts
	if m.form == F.SAW or (not split and not turn):
		return false
	var hit := false
	var at: Vector2 = u.finish
	var aim: Vector2 = (at - u.pos).normalized()
	if aim == Vector2.ZERO:
		aim = Kin.dir(w.aim_angle)
	var pivot := _pivot(w, m, u) if turn else Vector2.INF
	var p: int = Gear.POWER[m.form]
	var radius: float = m.upgrades.radius(w)
	var r := minf(radius, 0.62)
	if turn and w.rank(P.JUNCTION) >= 2:
		r *= 1.24
	if pivot != Vector2.INF:
		hit = _leg(w, m, u, u.pos, pivot, r, (p + 1) / 2, P.JUNCTION)
		var out: Vector2 = pivot.move_toward(m.aim, 7.5)
		if m.form in [F.PRISM, Gear.BASE, F.MORTAR]:
			if w.rank(P.JUNCTION) >= 3:
				for other in m.devices:
					if other != u and other.pos != pivot and w.sees(pivot, other.pos):
						hit = _leg(w, m, u, pivot, other.pos, r, (p + 1) / 2, P.JUNCTION) or hit
						pivot = other.pos
						out = pivot.move_toward(m.aim, 7.5)
						break
			if not w.sees(pivot, out) or out.is_equal_approx(pivot):
				var i: int = m._prey(w, pivot, 7.5)
				if i > 0:
					out = w.actors.pos(i)
			hit = _leg(w, m, u, pivot, out, r, (p + 1) / 2, P.JUNCTION) or hit
		elif m.form == F.PRESS and boosted:
			u.pos = w.clip_path(u.pos, u.pos.move_toward(pivot, 1.3), 0.23)
	if split:
		var reach := 2.8 if w.rank(P.SPLITTER) >= 2 else 1.8
		for side in [-1, 1]:
			var goal: Vector2 = at + aim.orthogonal() * side * reach
			if m.form in [F.PRISM, Gear.BASE]:
				var from: Vector2 = u.pos if m.form == F.PRISM else at
				goal += aim * (2.5 if m.form == Gear.BASE else 0.0)
				hit = _leg(w, m, u, from, goal, r * 0.8, (p + 1) / 2, P.SPLITTER) or hit
			else:
				goal = w.clip_path(at, goal, 0.08)
				var size := radius * (0.78 if u.burst_early else 0.59)
				hit = _leg(w, m, u, goal, goal, size, (p + 1) / 2, P.SPLITTER) or hit
				w.flash(at, 0.11, &"drive", goal)
	u.burst_early = false
	return hit


static func trip(w, m, u) -> bool:
	if P.JUNCTION not in m.upgrades.parts or P.RELAY not in m.upgrades.parts or not u.live(w.tick):
		return false
	var idx := Gear.link(w, m.devices, u)
	if idx < 0:
		return false
	var to: Vector2 = m.devices[idx].pos
	if Gear._targets(w, u.pos, 0.40, to).is_empty():
		return false
	m.upgrades.note(P.JUNCTION, w.tick)
	return true


static func bank(w, m, u, goal: Vector2) -> Vector2:
	if P.JUNCTION not in m.upgrades.parts:
		return goal
	if u.bent_until > w.tick:
		return u.bend
	if not w.skill.active(w.tick) or w.skill.shield == null:
		return goal
	var wall: Obb = w.skill.shield
	var gap: Vector2 = u.pos - w.skill.at
	if absf(gap.dot(wall.axis_u)) > 0.59 or absf(gap.dot(wall.axis_v)) > w.skill.WIDTH:
		return goal
	var dir: Vector2 = (goal - u.pos).normalized()
	if dir.is_zero_approx():
		dir = Kin.dir(w.aim_angle)
	u.bend = w.clip_path(u.pos, u.pos + dir.bounce(wall.axis_u) * 5, 0.16)
	u.bent_until = w.tick + 16
	u.surge_until = maxi(u.surge_until, u.bent_until)
	m.upgrades.note(P.JUNCTION, w.tick)
	w.flash(u.pos, 0.7, &"charge")
	return u.bend
