class_name WorkshopParts
extends RefCounted
## Ordered Workshop upgrades in both the trial and campaign. Each strike reads the row
## left to right. An echo visits the prefix once and never schedules children.

enum Part {
	MAGNET, HYDRAULICS, ECHO, COOLANT, SHATTER, RELAY, DYNAMO, RACK, SALVAGE, JUNCTION, SPLITTER
}
enum Form { PRESS, SAW, PRISM, MORTAR, MINE, ROVER }
const PAYLOADS := [
	Part.HYDRAULICS, Part.ECHO, Part.SHATTER, Part.RELAY, Part.SALVAGE, Part.SPLITTER
]
const POWER := [11, 10, 5, 29, 39, 9, 8]
const FORMS := ["Press", "Rail saw", "Prism", "Mortar", "Trip mine", "Rover"]
const DESCRIPTIONS := [
	"Click to build. Each piston pounds its own area.",
	"Drag a track or tap to lay one from your feet. Saws patrol it.",
	"Tap to build emitters. Hold to focus every beam on your cursor.",
	"Build a mortar. It lobs delayed shells. Fire manually beside it to aim a shot.",
	"Lay traps that detonate on contact and set off nearby armed mines. They rearm.",
	"Tap to build hunting drills. Hold to steer them as a pack."
]
const BASE := 6  # Sentry, without a form card
const LIMIT := 3
const PULL := 4.0
const CENTRE := 1.15
const LINK_RANGE := 8.0
const NAMES := [
	"Magnet",
	"Hydraulics",
	"Aftershock",
	"Coolant",
	"Shatter",
	"Power Line",
	"Dynamo",
	"Third Machine",
	"Salvage",
	"Junction",
	"Splitter"
]
const INFO := [
	"Draw enemies onto the impact, blade or beam before the next effect.",
	"Crush the centre of each hit. Slows the attack cycle by 0.2 s.",
	"Repeat the attack at its old position with earlier effects at half power.",
	"Chill targets for 2 s. Ordinary enemies also freeze briefly.",
	"Burst chilled foes for area damage. Powered hits also trigger bursts.",
	"A powered machine zaps the line to its closest visible neighbour.",
	"Dash near a machine to fire it and power it for 4 s.",
	"Build three machines. Each attack is 20% narrower.",
	"Replacing a machine detonates the old one and transfers its cell.",
	"Steer saws at crossings. Route attacks through machines or bank them off your shield.",
	"Leave a second attack on the original course. Without a turn, fork on impact."
]
const LABELS := [
	"PULL",
	"IMPACT",
	"REPEAT",
	"FROST",
	"BURST",
	"LINK",
	"DASH",
	"FRAME",
	"RECYCLE",
	"ROUTE",
	"FORK"
]
const COLORS := [
	"#CDA4FF",
	"#FFAB67",
	"#FFDD78",
	"#78DDFF",
	"#94B0FF",
	"#63E6DD",
	"#75F0B3",
	"#E2CB9A",
	"#FF9083",
	"#51F5D4",
	"#FFCD75"
]
const PRESETS := [
	[Part.MAGNET, Part.HYDRAULICS, Part.ECHO],
	[Part.COOLANT, Part.SHATTER, Part.RACK],
	[Part.DYNAMO, Part.RELAY, Part.RACK],
	[Part.HYDRAULICS, Part.SALVAGE, Part.DYNAMO]
]
const PRESET_NAMES := ["Pile driver", "Icebreaker", "Power grid", "Demolition"]
const PICKS := [
	[Part.MAGNET, Part.COOLANT, Part.DYNAMO],
	[Part.HYDRAULICS, Part.SHATTER, Part.RELAY],
	[Part.ECHO, Part.SALVAGE, Part.RACK]
]

var form := Form.PRESS
var parts: Array[int] = []
var patches: Array[Dictionary] = []
var pulls: Array[Dictionary] = []
var chilled := {}  # Stable actor id -> expiry tick
var triggers := PackedInt32Array()
var last_trigger := PackedInt32Array()


func _init() -> void:
	triggers.resize(NAMES.size())
	last_trigger.resize(NAMES.size())
	last_trigger.fill(-1000)


static func valid(row: Array, limit := LIMIT) -> bool:
	if row.size() > limit:
		return false
	for id in row:
		if typeof(id) != TYPE_INT or id < 0 or id >= NAMES.size() or row.count(id) != 1:
			return false
	return true


func set_parts(row: Array) -> void:
	assert(valid(row, 8))
	parts.assign(row)
	if not parts.has(Part.COOLANT):
		chilled.clear()


func note(id: int, tick: int) -> void:
	triggers[id] += 1
	last_trigger[id] = tick


func capacity() -> int:
	return 3 if Part.RACK in parts else 2


func radius(w: World = null) -> float:
	var r: float = (
		[2.45, 0.98, 0.42, 2.7, 3.15, 1.13, 0.30][form]
		* (rack_width(w) if Part.RACK in parts else 1.0)
	)
	return Stats.area(w, r) if w else r


func rack_width(w) -> float:
	return 0.7 + 0.1 * w.rank(Part.RACK) if w != null and w.has_method("rank") else 0.8


func core(w: World = null) -> float:
	var r: float = [CENTRE, 0.55, 0.17, 1.36, 1.65, 0.65, 0.20][form]
	if w != null and w.has_method("rank") and w.rank(Part.HYDRAULICS) >= 2:
		r *= 1.24
	return Stats.area(w, r) if w else r


func period() -> int:
	return [49, 15, 12, 43, 86, 19, 32][form] + (12 if Part.HYDRAULICS in parts else 0)


func tick(w) -> void:
	while not pulls.is_empty() and pulls.front().due <= w.tick:
		var pull: Dictionary = pulls.pop_front()
		_pull(w, pull.a, pull.b, true)
	while not patches.is_empty() and patches.front().until <= w.tick:
		patches.pop_front()
	for patch in patches:
		for i in _targets(w, patch.pos, 0.86):
			chilled[w.actors.ids[i]] = w.tick + 60
			w.actors.frozen_t[i] = (
				maxi(w.actors.frozen_t[i], 2)
				if not BossAi.is_boss_kind(w.actors.kinds[i])
				else w.actors.frozen_t[i]
			)
	for id in chilled.keys():
		if chilled[id] <= w.tick or w.actors.index_of(id) < 0:
			chilled.erase(id)


static func link(w: World, machines: Array, unit) -> int:
	var best := LINK_RANGE + (2.5 if w.has_method("rank") and w.rank(Part.RELAY) >= 2 else 0.0)
	var dest := -1
	for i in machines.size():
		var pos: Vector2 = machines[i].pos
		var distance := pos.distance_to(unit.pos)
		if machines[i] != unit and distance <= best and w.sees(unit.pos, pos):
			dest = i
			best = distance
	return dest


## Re-evaluate positions after every operation. The grid was built before a
## Magnet moved anyone. A trial room only has a handful of actors.
static func _targets(w: World, at: Vector2, r: float, end := Vector2.INF) -> PackedInt32Array:
	var result := PackedInt32Array()
	var a := w.actors
	for i in range(1, a.size()):
		if a.dead[i] or a.invuln[i] > 0:
			continue
		var near := (
			at
			if end == Vector2.INF or end == at
			else Geometry2D.get_closest_point_to_segment(a.pos(i), at, end)
		)
		if near.distance_to(a.pos(i)) <= r + a.radius[i] and w.sees(near, a.pos(i)):
			result.append(i)
	return result


func _pull(w, at: Vector2, end: Vector2, echo: bool) -> bool:
	var moved := false
	var a: ActorStore = w.actors
	var reach: float = (
		(PULL if form == Form.PRESS else 2.4) + (0.8 if w.rank(Part.MAGNET) >= 2 else 0.0)
	)
	for i in _targets(w, at, reach, end):
		if BossAi.is_boss_kind(a.kinds[i]):
			continue
		var pos := a.pos(i)
		var near := at if end == at else Geometry2D.get_closest_point_to_segment(pos, at, end)
		var travel := minf(1.0 if echo else 2.0, pos.distance_to(near) - core(w) * 0.5)
		if travel <= 0:
			continue
		var dest := pos.move_toward(near, travel)
		var clear := true
		for wall in w.walls_along(pos, dest, a.radius[i]):
			if Collide.sweep_vs_obb(pos, dest, a.radius[i], w.walls[wall]) >= 0.0:
				clear = false
				break
		if clear:
			a.set_pos(i, dest)
			moved = true
			w.flash(pos, 0.06, &"pull", dest)
	if moved:
		_mark(w, at, end, reach, &"magnet")
		if not echo and w.rank(Part.MAGNET) >= 3:
			pulls.append({"due": w.tick + 11, "a": at, "b": end})
	return moved


func _frost(w, at: Vector2, end: Vector2, echo: bool) -> bool:
	var reached := false
	for i in _targets(w, at, radius(w), end):
		if not reached and w.rank(Part.COOLANT) >= 3 and not echo and patches.size() < 8:
			patches.append({"pos": w.actors.pos(i), "until": w.tick + 36})
		chilled[w.actors.ids[i]] = w.tick + (170 if w.rank(Part.COOLANT) >= 2 else 120)
		if not BossAi.is_boss_kind(w.actors.kinds[i]):
			w.actors.frozen_t[i] = maxi(w.actors.frozen_t[i], 8 if echo else 16)
		reached = true
	if reached:
		_mark(w, at, end, radius(w), &"frost")
	return reached


func _shatter(w, at: Vector2, end: Vector2, echo: bool, finisher: bool) -> bool:
	var landed := false
	var bursts := 0
	var reach := 1.96 if w.rank(Part.SHATTER) >= 2 else 1.52
	var queue := _targets(w, at, radius(w), end)
	var extra := false
	while not queue.is_empty():
		var i := queue[0]
		queue.remove_at(0)
		if not chilled.erase(w.actors.ids[i]) and not finisher:
			continue
		var origin: Vector2 = w.actors.pos(i)
		var root: int = w.take_root()
		for victim in _targets(w, origin, reach):
			if (
				w.rank(Part.SHATTER) >= 3
				and not extra
				and chilled.has(w.actors.ids[victim])
				and not queue.has(victim)
			):
				extra = true
				queue.append(victim)
			landed = (
				w.strike(
					victim,
					9 if echo else 18,
					origin,
					root,
					Part.ECHO if echo else Part.SHATTER,
					true
				)
				or landed
			)
		w.flash(origin, reach, &"shatter")
		bursts += 1
		if bursts == 3:
			break
	return landed


func _wire(w, machines: Array, unit, echo: bool) -> bool:
	if not unit.live(w.tick):
		return false
	var idx := link(w, machines, unit)
	if idx < 0:
		return false
	var hit := _zap(w, unit.pos, machines[idx].pos, echo)
	if w.rank(Part.RELAY) >= 3 and machines.size() == 3:
		for other in machines:
			if (
				other != unit
				and other != machines[idx]
				and other.pos.distance_to(unit.pos) <= 10.5
				and w.sees(other.pos, unit.pos)
			):
				hit = _zap(w, unit.pos, other.pos, echo) or hit
	return hit


func _zap(w, start: Vector2, to: Vector2, echo: bool) -> bool:
	var landed := false
	var root: int = w.take_root()
	w.flash(start, 0.12, &"wire", to)
	for i in range(1, w.actors.size()):
		var pos: Vector2 = w.actors.pos(i)
		var near := Geometry2D.get_closest_point_to_segment(pos, start, to)
		if near.distance_to(pos) <= 0.55 + w.actors.radius[i] and w.sees(near, pos):
			landed = (
				w.strike(i, 7 if echo else 14, near, root, Part.ECHO if echo else Part.RELAY, true)
				or landed
			)
	return landed


func _mark(w, a: Vector2, b: Vector2, r: float, style: StringName) -> void:
	if a == b:
		w.flash(a, r, style)
	else:
		w.flash(a, r * 2.0, style, b)
		w.flashes.back()["lane"] = true


## One footprint for all parts. A piston uses a disc, a saw sweeps the
## distance travelled since its last pulse, and a prism uses the whole ray.
func slam(w, machines: Array, unit, echo: bool, boosted := false) -> bool:
	var a: Vector2 = unit.echo_from if echo else unit.start
	var b: Vector2 = unit.echo_to if echo else unit.finish
	var landed := false
	var reach := radius(w) * (1.24 if echo and w.rank(Part.ECHO) >= 2 else 1.0)
	for part in parts:
		var used := false
		match part:
			Part.MAGNET:
				used = _pull(w, a, b, echo)
			Part.HYDRAULICS:
				var root: int = w.take_root()
				for i in _targets(w, a, core(w), b):
					var damage := 18 if form == Form.PRESS else 8
					used = (
						w.strike(
							i,
							damage / 2 if echo else damage,
							a,
							root,
							Part.ECHO if echo else Part.HYDRAULICS,
							true
						)
						or used
					)
					if not echo and w.rank(Part.HYDRAULICS) >= 3:
						unit.centered = true
				_mark(w, a, b, core(w), &"impact")
				landed = landed or used
			Part.COOLANT:
				used = _frost(w, a, b, echo)
			Part.SHATTER:
				used = _shatter(w, a, b, echo, unit.live(w.tick))
				landed = landed or used
			Part.RELAY:
				used = _wire(w, machines, unit, echo)
				landed = landed or used
			Part.ECHO:
				if echo:
					break
				unit.schedule_echo(w.tick + maxi(1, mini(18, Stats.period(w, period()) - 1)), a, b)
		if used:
			note(part, w.tick)
	var power: int = POWER[form]
	if boosted and not echo:
		# Fan the beam or split the shell. Both side hits use real weapon
		# contacts but never schedule another echo or fork.
		if form in [Form.PRISM, Form.MORTAR, BASE] and Part.SPLITTER not in parts:
			for side in [-1, 1]:
				var aim: Vector2 = b - unit.pos
				var offset := aim.normalized().orthogonal() * float(side)
				var spot: Vector2 = w.clip_path(
					unit.pos, b + offset * (1.9 if form == Form.MORTAR else 1.1), 0.05
				)
				var from: Vector2 = unit.pos if form == Form.PRISM else spot
				var rad := radius(w) * 0.75
				var split_root: int = w.take_root()
				w.flash(unit.pos, 0.10, &"drive", spot)
				_mark(w, from, spot, rad, &"impact")
				for i in _targets(w, from, rad, spot):
					landed = w.strike(i, (power + 1) / 2, from, split_root, -1, true) or landed
		else:
			power += (power + 2) / 3
	var root: int = unit.root if unit.root > 0 else w.take_root()
	if not echo:
		w.trace(root, a, b, reach, power, machines.find(unit))
	for i in _targets(w, a, reach, b):
		landed = (
			w.strike(
				i,
				(power + 1) / 2 if echo else power,
				a,
				root,
				Part.ECHO if echo else -1,
				echo or unit.chain_root != 0
			)
			or landed
		)
	_mark(w, a, b, reach, &"echo" if echo else &"press")
	if echo:
		note(Part.ECHO, w.tick)
	return landed
