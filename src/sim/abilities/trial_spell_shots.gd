class_name TrialSpellShots
extends RefCounted
## Trials flights use a swept segment so a fast projectile cannot pass through a
## thin target. Extra shots belong to the initial volley, never an echo or fork.

const CRESCENT_HALF := 28
const EMBER_TICKS := 28
const HAIL_TICKS := 26
const ACID_TICKS := 24

var _groups: Array[Volley] = []
var _extra_balls: Dictionary[int, int] = {}
var _extra_hits: Dictionary[int, PackedInt32Array] = {}
var _coated: Dictionary[int, int] = {}


class Shot:
	var index: int
	var created: int
	var until: int
	var direction: Vector2
	var prev: Vector2
	var at: Vector2
	var radius: float
	var amount: int
	var secondary: bool
	var hit := PackedInt32Array()
	var returning := false

	func hash_into(h: StateHasher) -> void:
		h.add_int(index)
		h.add_int(created)
		h.add_int(until)
		for p: Vector2 in [direction, prev, at]:
			h.add_f32(p.x)
			h.add_f32(p.y)
		h.add_f32(radius)
		h.add_int(amount)
		h.add_int(int(secondary))
		h.add_ints(hit)
		h.add_int(int(returning))


class Volley:
	var table: SpellTable
	var source: int
	var origin: Vector2
	var flights: Array[Shot] = []
	var secondary_hits := PackedInt32Array()
	var cuts: Dictionary[int, int] = {}
	var left_pool := false

	func _init(w: World, t: SpellTable, from: Vector2) -> void:
		source = w.take_root()
		table = t
		origin = from

	func add(
		tick: int, ticks: int, direction: Vector2, width: float, dmg: int, extra: bool
	) -> void:
		var s := Shot.new()
		s.index = flights.size()
		s.created = tick
		s.until = tick + ticks
		s.direction = direction
		s.prev = origin
		s.at = origin
		s.radius = width
		s.amount = dmg
		s.secondary = extra
		flights.append(s)

	func hash_into(h: StateHasher) -> void:
		h.add_int(table.spell)
		h.add_int(source)
		h.add_f32(origin.x)
		h.add_f32(origin.y)
		h.add_int(flights.size())
		for shot in flights:
			shot.hash_into(h)
		h.add_ints(secondary_hits)
		h.add_int(cuts.size())
		for id in cuts:
			h.add_int(id)
			h.add_int(cuts[id])
		h.add_int(int(left_pool))


func clear() -> void:
	_groups.clear()
	_extra_balls.clear()
	_extra_hits.clear()
	_coated.clear()


func keeps(root: int) -> bool:
	for group in _groups:
		if group.source == root:
			return true
	return false


func hash_into(h: StateHasher) -> void:
	h.add_int(_groups.size())
	for group in _groups:
		group.hash_into(h)
	h.add_int(_extra_balls.size())
	for id in _extra_balls:
		h.add_int(id)
		h.add_int(_extra_balls[id])
	h.add_int(_extra_hits.size())
	for cast_id in _extra_hits:
		h.add_int(cast_id)
		h.add_ints(_extra_hits[cast_id])
	h.add_int(_coated.size())
	for id in _coated:
		h.add_int(id)
		h.add_int(_coated[id])


## Fireball and Venom Orb already have a flight store shared with the view.
## A side shot aims outside the original burst, or just to a side if the pack
## is alone. The node only scales damage on landing, keeping the table intact.
func extras(w: World, t: SpellTable, level: int, balls: int, cast_id: int) -> void:
	var host := w.trial_spells
	var count := mini(2, host.extra_shots.size())
	if count <= 0:
		return
	if t.spell == Spells.ICE_LANCES:
		_extra_lances(w, t, level, count, cast_id)
		return
	if t.spell not in [Spells.FIREBALL, Spells.VENOM_ORB] or w.spell_ball_root.size() <= balls:
		return
	var at := w.player_pos()
	var centre := w.spell_ball_to[balls]
	var avoid := PackedVector2Array([centre])
	var radius := SpellTable.at_f(t.radius_m, level, 3.0)
	var side := Kin.dir(Kin.angle_of(centre - at) + 1024)
	# If there's no second pack, catch a lone target on the edge of a blast.
	# Side pools still occupy new ground. Only the fire bursts share a hit list.
	var spread := radius * (0.79 if t.spell == Spells.FIREBALL else 1.15)
	for n in count:
		var next := Spells.densest_pack(w, at, t.reach_m, avoid, radius)
		var dest := centre + side * (spread if n == 0 else -spread)
		if next >= 0:
			dest = w.actors.pos(next)
		avoid.append(dest)
		Spells.throw_ball(w, t, level, at, dest)
		var root := w.spell_ball_root[-1]
		host._forked[root] = true
		host._group[root] = cast_id
		_extra_balls[root] = host.extra_shots[n]


func _extra_lances(w: World, t: SpellTable, level: int, count: int, cast_id: int) -> void:
	var from := w.player_pos()
	var normal := SpellTable.at_i(t.count, level, 3)
	var nearest := Spells.nearest_n(w, from, t.reach_m, normal + count)
	if nearest.is_empty():
		return
	var skip := PackedInt32Array()
	for n in count:
		var index := (normal + n) % nearest.size()
		var target := nearest[index]
		if not Spells.target(w, target):
			continue
		var point := w.actors.pos(target)
		if not w.sees(from, point):
			continue
		var root := w.take_root()
		w.trial_spells._group[root] = cast_id
		var damage := _portion(SpellTable.at_i(t.damage, level), w.trial_spells.extra_shots[n])
		var ids := Spells.line(w, from, point, t.reach_m, 1 + t.pierce, w.actors.ids[target])
		for id in ids:
			var i := w.actors.index_of(id)
			if not Spells.target(w, i) or skip.has(id) or not w.sees(from, w.actors.pos(i)):
				continue
			point = w.actors.pos(i)
			skip.append(id)
			Spells.hit(w, i, damage, root, from, t)
		Spells.fx(w, Spells.FX_LANCE, from, point, 0.0, t.spell)


static func _portion(damage: int, percent: int) -> int:
	return maxi(1, roundi(damage * clampi(percent, 0, 100) / 100.0))


func is_extra(root: int) -> bool:
	return _extra_balls.has(root)


func land_extra(w: World, t: SpellTable, level: int, at: Vector2, root: int) -> bool:
	if not _extra_balls.has(root):
		return false
	var dmg := _portion(SpellTable.at_i(t.damage, level), _extra_balls[root])
	_extra_balls.erase(root)
	if t.spell == Spells.VENOM_ORB:
		var spot := SpellRoster.pool(w, t, level, at)
		if spot >= 0:
			w.spell_zone_dmg[spot] = dmg
			# Secondary pools cannot be pulled or consumed again by a dash.
			w.spell_zone_aux[spot] = 2
			w.trial_spells.inherit_root(root, w.spell_zone_root[spot])
		return true
	var cast_id: int = w.trial_spells._group.get(root, root)
	if not _extra_hits.has(cast_id):
		_extra_hits[cast_id] = PackedInt32Array()
	var r := SpellTable.at_f(t.radius_m, level, 3.0)
	Spells.fx(w, Spells.FX_BURST, at, at, r, t.spell)
	for i in Spells.enemies_within(w, at, r):
		var id := w.actors.ids[i]
		if _extra_hits[cast_id].has(id) or not w.sees(at, w.actors.pos(i)):
			continue
		_extra_hits[cast_id].append(id)
		Spells.hit(w, i, dmg, root, at, t)
	if _extra_balls.is_empty():
		_extra_hits.clear()
	return true


func cast(w: World, t: SpellTable, cast_id: int, natural: bool) -> bool:
	var at := w.player_pos()
	var nearest := -1
	for i in Spells.nearest_n(w, at, t.reach_m, w.actors.size()):
		if w.sees(at, w.actors.pos(i)):
			nearest = i
			break
	if nearest < 0:
		return false
	var host := w.trial_spells
	var group := Volley.new(w, t, at)
	_groups.append(group)
	host._group[group.source] = cast_id
	host._activate(cast_id)
	var angle := Kin.angle_of(w.actors.pos(nearest) - at)
	var count := mini(2, host.extra_shots.size()) if natural else 0
	var spread := 59
	if t.spell == TrialSpellBook.HAIL_VOLLEY and host._cards.has(&"broadside"):
		if absf(Kin.dir(angle).cross(Vector2(w.move_intent).normalized())) >= 0.55:
			spread = 183
			host.last_trigger[&"broadside"] = w.tick
	var total := 3 if t.spell == TrialSpellBook.HAIL_VOLLEY else 5
	if t.spell == TrialSpellBook.CRESCENT_BLADES:
		total = 2
	for n in range(total + count):
		var extra := n >= total
		var dmg := _portion(t.damage[0], host.extra_shots[n - total]) if extra else t.damage[0]
		var side := 1 if n % 2 == 0 else -1
		var rank := (n + 1) / 2
		match t.spell:
			TrialSpellBook.HAIL_VOLLEY:
				var aim := Kin.dir(angle + rank * side * spread)
				group.add(w.tick + n * 5, HAIL_TICKS, aim * t.reach_m, 0.28, dmg, extra)
			TrialSpellBook.ACID_FAN:
				var aim := Kin.dir(angle + rank * side * 155)
				group.add(w.tick, ACID_TICKS, aim * t.reach_m, 0.30, dmg, extra)
			TrialSpellBook.CRESCENT_BLADES:
				var aim := Kin.dir(angle + (side * 245 if extra else 0))
				# Both curves meet the original mark on their turnaround.
				var reach := minf(t.reach_m, at.distance_to(w.actors.pos(nearest)) + 0.2)
				group.add(w.tick, CRESCENT_HALF * 2, aim * reach, 0.46, dmg, extra)
	return true


## A dash flings one orbiting ember. A crossing of the Furnace Wall sends two
## flames to its ends. Neither can give rise to another projectile.
func release(
	w: World, t: SpellTable, source: int, at: Vector2, direction: Vector2, length := 9.0
) -> void:
	var group := Volley.new(w, t, at)
	_groups.append(group)
	w.trial_spells.inherit_root(source, group.source)
	var ticks := maxi(2, roundi(EMBER_TICKS * length / 9.0))
	group.add(w.tick, ticks, direction * length, 0.55, t.damage[0] * 2, false)


func advance(w: World) -> void:
	if not _coated.is_empty():
		for id: int in _coated.keys():
			if _coated[id] <= w.tick or w.actors.index_of(id) < 0:
				_coated.erase(id)
	for k in range(_groups.size() - 1, -1, -1):
		var group := _groups[k]
		for index in range(group.flights.size() - 1, -1, -1):
			var shot := group.flights[index]
			if w.tick < shot.created:
				continue
			_fly(w, group, shot)
			if shot.until <= w.tick:
				group.flights.remove_at(index)
		if group.flights.is_empty():
			_groups.remove_at(k)


func _fly(w: World, group: Volley, s: Shot) -> void:
	var t := group.table
	s.prev = s.at
	var u := clampf(float(w.tick - s.created) / maxi(1, s.until - s.created), 0.0, 1.0)
	if t.spell == TrialSpellBook.CRESCENT_BLADES:
		var side := 1.0 if s.index % 2 == 0 else -1.0
		var arc := u * 2.0 if u <= 0.5 else (1.0 - u) * 2.0
		var bend := arc * (1.0 - arc) * 4.0 * side
		var base := group.origin
		if u > 0.5:
			bend *= -1.0
			if not s.returning:
				s.returning = true
				s.hit.clear()
			if w.trial_spells._cards.has(&"homing_moon"):
				base = w.player_pos().lerp(group.origin, arc)
				w.trial_spells.last_trigger[&"homing_moon"] = w.tick
		s.at = base + s.direction * arc + s.direction.normalized().orthogonal() * bend
	else:
		s.at = group.origin + s.direction * u
	if not w.sees(s.prev, s.at):
		s.until = w.tick
		return
	for i in range(1, w.actors.size()):
		var id := w.actors.ids[i]
		if (
			not Spells.target(w, i)
			or s.hit.has(id)
			or (s.secondary and group.secondary_hits.has(id))
		):
			continue
		var point := w.actors.pos(i)
		if not TrialSpells._on_line(point, s.prev, s.at, s.radius + w.actors.radius[i]):
			continue
		if not w.sees(s.prev, point):
			continue
		s.hit.append(id)
		if s.secondary:
			group.secondary_hits.append(id)
			Spells.hit(w, i, s.amount, w.take_root(), s.prev, t, &"", group.source)
		else:
			_hit(w, group, s, i)
		if t.spell == TrialSpellBook.ACID_FAN:
			s.until = w.tick
			return


func _hit(w: World, group: Volley, s: Shot, i: int) -> void:
	var host := w.trial_spells
	var a := w.actors
	var t := group.table
	var id := a.ids[i]
	var point := a.pos(i)
	var root := w.take_root()
	var chilled := a.frost_stacks[i] > 0 or a.frozen_t[i] > 0
	if Spells.hit(w, i, s.amount, root, s.prev, t, &"", group.source) <= 0:
		return
	Spells.status(w, i, t, root)
	match t.spell:
		TrialSpellBook.HAIL_VOLLEY:
			if s.index == 2 and chilled and host._cards.has(&"shatter"):
				host.last_trigger[&"shatter"] = w.tick
				Spells.fx(w, Spells.FX_SHATTER, point, point, 1.8, t.spell)
				SpellZones._area(w, t, point, 1.8, t.damage[0], w.take_root(), group.source)
		TrialSpellBook.ACID_FAN:
			if host._cards.has(&"splashback"):
				_coated[id] = w.tick + 180
			if (
				not group.left_pool
				and host._cards.has(&"runoff")
				and point.distance_squared_to(group.origin) <= 9.0
			):
				group.left_pool = true
				host.last_trigger[&"runoff"] = w.tick
				host.forms.small_pool(w, t, point, group.source)
		TrialSpellBook.CRESCENT_BLADES:
			var previous: int = group.cuts.get(id, 0)
			group.cuts[id] = previous | (1 << s.index)
			if previous != 3 and group.cuts[id] == 3 and host._cards.has(&"eclipse"):
				host.last_trigger[&"eclipse"] = w.tick
				Engines.add_bleed(w, i, 2, root)
				Spells.fx(w, Spells.FX_HEMO, point, point, 0.7, t.spell)


## One bolt or blade finisher consumes each coat. A killing hit can still
## trigger after its target leaves the actor store at the end of the tick.
func splashback(w: World, id: int, impact: Vector2) -> void:
	if not _coated.has(id):
		return
	_coated.erase(id)
	var i := w.actors.index_of(id)
	var point := w.actors.pos(i) if i > 0 else impact
	var behind := point + (point - w.player_pos()).normalized() * 1.7
	var t := Spells.table(w, TrialSpellBook.ACID_FAN)
	w.trial_spells.last_trigger[&"splashback"] = w.tick
	Spells.fx(w, Spells.FX_DISCHARGE, behind, behind, 1.9, t.spell)
	SpellZones._area(w, t, behind, 1.9, t.damage[0], w.take_root())


func read(w: World, out: Array) -> void:
	for group in _groups:
		var kind := &"ember"
		match group.table.spell:
			TrialSpellBook.CRESCENT_BLADES:
				kind = &"crescent"
			TrialSpellBook.ACID_FAN:
				kind = &"acid"
			TrialSpellBook.HAIL_VOLLEY:
				kind = &"hail"
		for s in group.flights:
			if w.tick < s.created:
				continue
			var fraction := clampf(float(s.until - w.tick) / maxi(1, s.until - s.created), 0.0, 1.0)
			out.append([kind, s.prev, s.at, s.radius, fraction, group.source * 8 + s.index])
