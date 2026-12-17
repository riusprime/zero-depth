extends RefCounted


## Stable IDs keep a scent attached across actor compaction. Only two
## hunting lanes exist even when several leaders hit on the same tick.
static func prey(w, pack, lane: int) -> int:
	var idx: int = w.actors.index_of(pack.marks[lane]) if pack.marks[lane] >= 0 else -1
	if idx <= 0 or w.actors.dead[idx] or w.actors.invuln[idx] > 0:
		return -1
	return idx


static func tag(w, pack, idx: int, lane: int) -> void:
	if idx < 1 or w.actors.dead[idx] or w.actors.invuln[idx] > 0:
		return
	var id: int = w.actors.ids[idx]
	if pack.marks.has(id):
		return
	if prey(w, pack, lane) > 0:
		lane = 1 - lane
	if prey(w, pack, lane) > 0:
		return
	pack.marks[lane] = id
	pack.expires[lane] = w.tick + (195 if w.rank(pack.Rune.SCENT) >= 2 else 125)
	pack.transfers[lane] = 0


static func refresh_marks(w, pack) -> void:
	for lane in 2:
		var old: int = pack.marks[lane]
		if old < 0:
			continue
		var idx := prey(w, pack, lane)
		if (
			w.tick >= pack.expires[lane]
			or (idx > 0 and w.player_pos().distance_to(w.actors.pos(idx)) > 14)
		):
			pack.marks[lane] = -1
			continue
		if idx > 0:
			continue
		pack.marks[lane] = -1
		var s = pack.pair[lane]
		if pack.transfers[lane] < (2 if w.rank(pack.Rune.SCENT) >= 3 else 1):
			var next := _nearest(w, pack, s.pos, 6.6, lane)
			if next > 0:
				pack.marks[lane] = w.actors.ids[next]
				pack.transfers[lane] += 1
				if s.target == old:
					s.target = pack.marks[lane]
				if w.rank(pack.Rune.BROOD) >= 3 and lane < pack.brood.size():
					pack.brood[lane].until += 24


static func _nearest(w, pack, at: Vector2, reach: float, lane: int) -> int:
	var best := -1
	for i in w.enemies_near(at, reach):
		if w.actors.dead[i] or w.actors.invuln[i] > 0 or w.actors.ids[i] == pack.marks[1 - lane]:
			continue
		var p: Vector2 = w.actors.pos(i)
		var d := p.distance_to(at)
		if d <= reach and w.sees(at, p):
			best = i
			reach = d
	return best


static func hatch(w, pack) -> void:
	for lane in 2:
		var s = pack.pair[lane]
		if lane >= pack.brood.size():
			pack.brood.append({"pos": s.pos, "face": w.aim_angle, "hit": -100})
		var child: Dictionary = pack.brood[lane]
		child.born = w.tick
		child.until = w.tick + (94 if w.rank(pack.Rune.BROOD) >= 2 else 66)
		child.anchor = s.pos
		child.orbit = 0.85
		child.launched = false
		child.extended = false


static func advance(w, pack) -> void:
	if pack.brood.is_empty():
		return
	var live := 0
	var scented: bool = pack.Rune.SCENT in pack.parts
	for lane in 2:
		var child: Dictionary = pack.brood[lane]
		if child.until <= w.tick:
			continue
		live += 1
		var lead = pack.pair[lane]
		var side := 1 if lane == 0 else -1
		var age: int = w.tick - child.born
		var before: Vector2 = child.pos
		var goal: Vector2 = lead.pos
		if scented and prey(w, pack, lane) < 0:
			var idx := _nearest(w, pack, goal, 4.7, lane)
			if idx > 0:
				tag(w, pack, idx, lane)
		var enemy := prey(w, pack, lane)
		if enemy < 0:
			enemy = prey(w, pack, 1 - lane)
		var radial := Kin.dir(w.tick * 116 + lane * 2048)
		if enemy > 0 and w.sees(before, w.actors.pos(enemy)):
			goal = w.actors.pos(enemy)
		match pack.form:
			_ when pack.form == pack.Form.MOONWHEEL:
				child.anchor = goal
				var radius := 0.85 if enemy < 0 else minf(1.7, w.actors.radius[enemy] + 0.36)
				child.orbit = radius
				goal += radial * radius
			_ when pack.form == pack.Form.STAMPEDE:
				if pack.flight == 2 or child.launched:
					child.launched = true
					goal = child.anchor
				else:
					goal = lead.pos + radial * 0.36
			_ when pack.form == pack.Form.WARDENS:
				if lead.posted and lead.ripple > 0.0:
					goal = lead.pos + Kin.dir(child.born * 126 + lane * 2048) * lead.ripple
					if (
						not child.launched
						and lead.ripple >= 1.04
						and pack.Rune.LANTERNS in pack.parts
					):
						child.launched = true
						w.flash(goal, 1.66, &"ward")
						pack._cut(w, goal, goal, 1.66, 6, 74 + lane, 24, pack.Rune.BROOD, true)
			_ when pack.form == pack.Form.PROCESSION:
				if pack.flight == 1:
					goal = pack.centre if age >= 5 + lane * 8 else lead.pos
			_ when pack.form == pack.Form.AMBUSH:
				if enemy < 0:
					goal = pack.centre
			_:
				if enemy < 0:
					goal = lead.pos + radial * 0.54 * side
		var reach := 0.66 if pack.form == pack.Form.STAMPEDE else 0.46
		child.pos = w.clip_path(before, before.move_toward(goal, reach), 0.065)
		if before != child.pos:
			child.face = Kin.angle_of(child.pos - before)
		# The children share a hit interval when hunting one boss.
		if pack._cut(w, before, child.pos, 0.51, 6, 70, 14, pack.Rune.BROOD, true):
			child.hit = w.tick
			if (
				w.rank(pack.Rune.BROOD) >= 3
				and not child.extended
				and enemy > 0
				and w.actors.dead[enemy]
			):
				child.extended = true
				child.until += 24
	if live == 0:
		pack.brood.clear()
	elif live == 2 and pack.Rune.THREAD in pack.parts:
		var a: Vector2 = pack.brood[0].pos
		var b: Vector2 = pack.brood[1].pos
		if w.sees(a, b):
			link(w, pack, a, b, false, false)
			pack._cut(w, a, b, 0.145, 4, 71, 22, pack.Rune.THREAD, true)


static func recall(w, pack) -> void:
	for child in pack.brood:
		var before: Vector2 = child.pos
		child.pos = before.lerp(w.player_pos(), 1.0 / pack.returning)
		pack._cut(w, before, child.pos, 0.45, 8, 72, pack.RETURN + 1, pack.Rune.BROOD, true)
	if pack.returning == 1:
		pack.brood.clear()


static func flank(w, pack) -> void:
	for lane in 2:
		var idx := prey(w, pack, lane)
		if idx < 1:
			continue
		var at: Vector2 = w.actors.pos(idx)
		var from: Vector2 = w.clip_path(at, at + (at - pack.centre).normalized() * 1.75, 0.1)
		w.flash(from, 0.17, &"arc", at)
		pack._cut(w, from, at, 0.5, 9, 76 + lane, 22, pack.Rune.SCENT, true)


static func link(w, pack, a: Vector2, b: Vector2, echo: bool, tether: bool) -> void:
	if not tether and w.rank(pack.Rune.THREAD) >= 3 and w.tick >= pack.last_snap + 22:
		for line in pack.lines:
			if line.tether or a == line.b or b == line.a:
				continue
			var point: Variant = Geometry2D.segment_intersects_segment(a, b, line.a, line.b)
			if point != null:
				pack.last_snap = w.tick
				w.flash(point, 1.1, &"ward")
				pack._cut(w, point, point, 1.1, 10, 78, 22, pack.Rune.THREAD, true)
				break
	pack.lines.append({"a": a, "b": b, "echo": echo, "tether": tether})


static func shoot(w, pack) -> void:
	for orb in pack.detached:
		orb.age += 1
		var t := clampf(orb.age / 15.0, 0, 2)
		var pos: Vector2 = orb.a.lerp(orb.b, 1 - absf(t - 1))
		pack.lanterns.append({"at": pos, "origin": orb.a, "echo": false})
		pack._cut(w, pos, pos, 0.49, 8, 79, 16, pack.Rune.LANTERNS, true)
	while not pack.detached.is_empty() and pack.detached[0].age >= 30:
		pack.detached.pop_front()
