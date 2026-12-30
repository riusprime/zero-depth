class_name PowerMagic
extends RefCounted

## Campaign neutral spells share the same four automatic slots as the
## elemental roster. A cast with no usable target leaves the slot ready.
const BEETLE := &"spell_rune_beetle"
const FAULT := &"spell_fault_line"
const HAND := &"spell_second_hand"
const MERGE_R := 0.4
const REPLAY_GAP := 8
const RAM_LIMIT := 240
const CRACK_R := 0.035
const EDGE_GAP := 0.13


static func cast(w: World, t: SpellTable, level: int) -> bool:
	var s := PowerState.ensure(w)
	match t.spell:
		Spells.RUNE_BEETLE:
			if not s.beetle.is_empty():
				return false
			return _launch(w, t, level)
		Spells.FAULT_LINE:
			if not s.cracks.is_empty():
				return false
			return _fault(w, t, level)
		Spells.SECOND_HAND:
			if s.record_until > 0 or Spells.enemies_within(w, w.player_pos(), t.reach_m).is_empty():
				return false
			s.hands.clear()
			s.hand_origin = w.player_pos()
			s.record_until = s.clock + SpellTable.at_i(t.ticks, level)
			s.hand_next = s.record_until
			s.hand_limit = SpellTable.at_i(t.count, level)
			s.hand_share = SpellTable.at_i(t.damage, level)
			s.hand_radius = SpellTable.at_f(t.radius_m, level)
			return true
	return false


static func cancel(w: World, k: int) -> void:
	var s := w.powers
	if s == null:
		return
	match k:
		Spells.RUNE_BEETLE:
			s.beetle.clear()
			s.coatings.clear()
		Spells.FAULT_LINE:
			s.cracks.clear()
		Spells.SECOND_HAND:
			s.hands.clear()
			s.record_until = 0


static func advance(w: World) -> void:
	var s := w.powers
	if not s.beetle.is_empty():
		_ram(w)
	if not s.cracks.is_empty():
		_travel(w)
	if s.record_until > 0 and s.clock >= s.hand_next:
		_replay(w)


## Only successful status application reaches this function. The first
## distinct elements persist between launches and are visible on the shell.
static func coat(w: World, element: StringName) -> void:
	var s := w.powers
	if s.coatings.size() >= 2 or s.coatings.has(String(element)):
		return
	var level := Spells.level(w, Spells.RUNE_BEETLE)
	if level <= 0 or (level < 4 and not s.coatings.is_empty()):
		return
	s.coatings.append(String(element))


static func _launch(w: World, t: SpellTable, level: int) -> bool:
	var s := w.powers
	var at := w.player_pos()
	var r := SpellTable.at_f(t.radius_m, level)
	var seen := PackedInt32Array()
	var i := _nearest(w, at, t.reach_m, r, seen)
	if i < 0:
		return false
	s.beetle = {
		"uid": s.uid(),
		"born": s.clock,
		"start": at,
		"pos": at,
		"seen": seen,
		"id": w.actors.ids[i],
		"end": w.actors.pos(i),
		"reach": t.reach_m,
		"speed": t.speed_m_tick,
		"radius": r,
		"value": SpellTable.at_i(t.damage, level),
		"count": SpellTable.at_i(t.count, level)
	}
	return true


static func _nearest(
	w: World, from: Vector2, reach: float, r: float, seen: PackedInt32Array
) -> int:
	var a := w.actors
	var best := -1
	var d2 := reach * reach
	for i in range(1, a.size()):
		if not Spells.target(w, i) or seen.has(a.ids[i]):
			continue
		var d := Spells.target_distance_squared(w, i, from)
		if d < d2 and w.wall_entry(from, a.pos(i), r) < 0.0:
			best = i
			d2 = d
	return best


static func _ram(w: World) -> void:
	var s := w.powers
	var b := s.beetle
	if s.clock - int(b.born) >= RAM_LIMIT:
		s.beetle.clear()
		return
	var a := w.actors
	var from: Vector2 = b.pos
	var seen: PackedInt32Array = b.seen
	var r := float(b.radius)
	var i := a.index_of(b.id)
	if not Spells.target(w, i) or w.wall_entry(from, a.pos(i), r) >= 0.0:
		i = _nearest(w, from, b.reach, r, seen)
		if i < 0:
			s.beetle.clear()
			return
		b.id = a.ids[i]
	var at := a.pos(i)
	b.end = at
	var delta := at - from
	var distance := Kin.length(delta)
	var to := at if distance <= float(b.speed) else from + delta * (float(b.speed) / distance)
	var contact := Collide.sweep_vs_circle(from, to, r, at, a.radius[i])
	if contact < 0.0:
		b.pos = to
		return
	b.pos = from.lerp(to, contact)
	s.emit(BEETLE, &"impact", b.pos, at, 14, r, b.value, seen.size(), -1, s.coatings)
	var root := w.take_root()
	if PowerCombat.strike(w, i, from, b.value, BEETLE, root) > 0 and a.dead[i] == 0:
		for element in s.coatings:
			match element:
				"fire":
					Engines.add_burn(w, i, 1, root, BEETLE)
				"lightning":
					Engines.add_shock(w, i, 1, root)
					ElementStack.on_hit(w, i, ElementStack.STORM)
				"frost":
					Engines.add_frost(w, i, 1, root, Engines.EFFECT_FROST)
				"venom":
					Venom.add(w, i, 1, root)
				"bleed":
					Engines.add_bleed(w, i, 1, root)
	seen.append(a.ids[i])
	b.seen = seen
	if seen.size() >= int(b.count):
		s.beetle.clear()
		return
	var next := _nearest(w, b.pos, b.reach, r, seen)
	if next < 0:
		s.beetle.clear()
		return
	b.id = a.ids[next]
	b.end = a.pos(next)
	b.start = b.pos


## Each branch follows the nearest solid to one of its outer corners.
## Query the next segment again after every turn, including newly closed
## doors. No direct damage or eruption can pass through an intervening solid.
static func _fault(w: World, t: SpellTable, level: int) -> bool:
	var s := w.powers
	var from := w.player_pos()
	var goal := Spells.densest_pack(w, from, t.reach_m)
	if goal < 0:
		return false
	var center := w.actors.pos(goal)
	var side := Kin.dir(Kin.angle_of(center - from) + 1024)
	var r := SpellTable.at_f(t.radius_m, level)
	var count := SpellTable.at_i(t.count, level)
	var avoid := PackedVector2Array([center])
	for j in count:
		var end := center
		if j > 0:
			var other := Spells.densest_pack(w, from, t.reach_m, avoid, r)
			if other >= 0:
				end = w.actors.pos(other)
			else:
				var spread := 0.42 if j < 3 else 0.72
				end += side * r * spread * (1.0 if j % 2 == 1 else -1.0)
			avoid.append(end)
		var path := _route(w, from, end, level, j % 2 == 1)
		s.cracks.append(
			{
				"pos": from,
				"path": path,
				"index": j,
				"segment": 0,
				"next": s.clock + j * 3,
				"speed": t.speed_m_tick,
				"radius": r,
				"value": SpellTable.at_i(t.damage, level)
			}
		)
	_travel(w)
	return true


static func _route(
	w: World, from: Vector2, target: Vector2, turns: int, alternate: bool
) -> PackedVector2Array:
	var path := PackedVector2Array()
	var start := from
	for k in turns + 1:
		var edge := 2.0
		var block := -1
		for i in w.walls_along(start, target, CRACK_R):
			var t := Collide.sweep_vs_obb(start, target, CRACK_R, w.walls[i])
			if t >= 0.0 and t < edge:
				edge = t
				block = i
		if block < 0:
			path.append(target)
			break
		var box := w.walls[block]
		var at := start.lerp(target, edge)
		var n := PowerSalvos.normal(box, at)
		var face := at + n * EDGE_GAP
		if w.wall_entry(start, face, CRACK_R) >= 0.0:
			face = start.lerp(at, 0.97)
		path.append(face)
		if k >= turns:
			break
		var tangent := Vector2(-n.y, n.x)
		var half := box.half.y if absf(n.dot(box.axis_u)) > 0.5 else box.half.x
		var middle := face - tangent * (face - box.center).dot(tangent)
		var plus := middle + tangent * (half + EDGE_GAP)
		var minus := middle - tangent * (half + EDGE_GAP)
		var prefer := (plus - target).length_squared() <= (minus - target).length_squared()
		if alternate and k == 0:
			prefer = not prefer
		var corner := plus if prefer else minus
		if path.has(corner) or w.wall_entry(face, corner, CRACK_R) >= 0.0:
			corner = minus if prefer else plus
		if path.has(corner) or w.wall_entry(face, corner, CRACK_R) >= 0.0:
			break
		path.append(corner)
		start = corner
	return path


static func _travel(w: World) -> void:
	var s := w.powers
	var j := 0
	while j < s.cracks.size():
		var c := s.cracks[j]
		if s.clock < int(c.next):
			j += 1
			continue
		var path: PackedVector2Array = c.path
		var from: Vector2 = c.pos
		if int(c.segment) >= path.size():
			s.emit(FAULT, &"eruption", from, from, 26, c.radius, c.value, c.index)
			PowerCombat.burst(w, from, c.radius, c.value, FAULT)
			s.cracks.remove_at(j)
			continue
		var to := path[int(c.segment)]
		var edge := w.wall_entry(from, to, CRACK_R)
		if edge >= 0.0:
			to = from.lerp(to, maxf(0.0, edge - 0.005))
			c.segment = path.size()
		else:
			c.segment = int(c.segment) + 1
		var duration := maxi(6, ceili(Kin.length(to - from) / float(c.speed)))
		s.emit(FAULT, &"fissure", from, to, duration, CRACK_R, c.value, c.index)
		c.next = s.clock + duration
		c.pos = to
		j += 1


## Merge before scaling and rounding so fast volleys keep their total.
## Move the merged mark to the most recent position in reverse replay order.
static func record(w: World, at: Vector2, value: int) -> void:
	var s := w.powers
	if s.record_until <= s.clock or value <= 0:
		return
	for j in range(s.hands.size() - 1, -1, -1):
		var h := s.hands[j]
		if ((h.at as Vector2) - at).length_squared() <= MERGE_R * MERGE_R:
			h.raw = int(h.raw) + value
			h.at = at
			s.hands.remove_at(j)
			s.hands.append(h)
			return
	if s.hands.size() >= s.hand_limit:
		s.hands.remove_at(0)
	s.hands.append({"uid": s.uid(), "at": at, "born": s.clock, "raw": value})


static func _amount(s: PowerState, h: Dictionary) -> int:
	return maxi(1, (int(h.raw) * s.hand_share + 50) / 100)


static func _replay(w: World) -> void:
	var s := w.powers
	if s.hands.is_empty():
		s.record_until = 0
		return
	var h: Dictionary = s.hands.pop_back()
	var amount := _amount(s, h)
	s.emit(HAND, &"strike", s.hand_origin, h.at, 18, s.hand_radius, amount, s.hands.size())
	PowerCombat.burst(w, h.at, s.hand_radius, amount, HAND)
	s.hand_next = s.clock + REPLAY_GAP
	if s.hands.is_empty():
		s.record_until = 0


static func read(w: World, out: Array[Dictionary]) -> void:
	var s := w.powers
	if not s.beetle.is_empty():
		var b := s.beetle
		out.append(
			PowerState.row(
				b.uid,
				BEETLE,
				&"ram",
				b.start,
				b.end,
				b.pos,
				s.clock - int(b.born),
				RAM_LIMIT,
				b.radius,
				Kin.angle_of((b.end as Vector2) - (b.pos as Vector2)),
				(b.seen as PackedInt32Array).size(),
				b.value,
				s.coatings
			)
		)
		out[-1]["speed"] = b.speed
	for j in s.hands.size():
		var h := s.hands[j]
		out.append(
			PowerState.row(
				h.uid,
				HAND,
				&"mark",
				s.hand_origin,
				h.at,
				h.at,
				s.clock - int(h.born),
				0,
				s.hand_radius,
				0,
				j,
				_amount(s, h)
			)
		)
		# The newest recorded point comes down first. Recompute when a hit joins
		# an earlier imprint so anticipation follows the actual replay queue.
		out[-1]["until_strike"] = (
			maxi(0, s.hand_next - s.clock) + (s.hands.size() - 1 - j) * REPLAY_GAP
		)
