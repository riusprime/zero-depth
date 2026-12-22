extends RefCounted
## One rule for the entire phase. The HUD, 3D effects and attack scheduler read
## these same centres, warnings and windows. Everything stops with hit-stop.

const Calendar := preload("trial_calendar.gd")
const K := ActorStore.Kind
const SECOND := SimTick.TICKS_PER_SECOND
const UP := Vector2(-0.70710678, 0.70710678)
const LANTERN_RADIUS := 3.65
const TETHER_LENGTH := 5.8
const HALF_GAP := 2.45
const HALF_TIDE := 0.85
const HALF_GATE := 2.35
const HALF_WALL := 0.23
const PRINT_RADIUS := 1.95
const HALF_BEAM := 0.95
const PICKUP_RADIUS := 1.2
const BLAST_RADIUS := 5.0
const TIDE_TRAVEL := SECOND * 4
const GATE_PERIOD := SECOND * 9
const PRINT_STEP := 32
const PRINT_DELAY := 2 * PRINT_STEP + SECOND
const PULSE := 12
const GATE_SETS := [Vector2(-8.1, 2.6), Vector2(-2.6, 8.1)]

var active := false
var kind := &""
var age := 0
var duration := 60 * SECOND
var centre := Vector2.ZERO
var radius := 0.0
var throne := Vector2.ZERO

# The Hunt, Blackout and Double Trouble.
var leader_id := -1
var pack_ids := PackedInt32Array()
var lanterns := PackedVector2Array()
var pair_ids := PackedInt32Array()
var guard_id := -1

# The Flood and The Divide. Offsets are measured from the centre of the court.
var axis := Vector2.ZERO
var across := Vector2.ZERO
var front := 0.0
var gap := 0.0
var gates := Vector2.ZERO
var next_gates := Vector2.ZERO
var casting := false

# The Crown.
var prints := PackedVector2Array()
var beam_end := Vector2.ZERO
var spirits := PackedVector2Array()
var blast_tick := -1
var blast_pos := Vector2.ZERO
var dodged := false

var _rng: RngStream
var _dps := 0
var _until := 0
var _next := 0
var _start := 0
var _delay := 0
var _root := 0
var _hit := {}
var _gate_index := 0
var _barriers: Array[Obb] = []
var _open_nav: NavField
var _divided_nav: Array[NavField] = []


func begin(w: World, selected: StringName, r: float, phase: int, dps: int) -> void:
	kind = selected
	active = kind != &""
	centre = w.floor_layout.start_pos
	radius = r
	throne = centre + UP * (radius + 0.75)
	_dps = dps
	_rng = RngStream.derive(w.seed_value, "trial_arena_%d" % phase)
	axis = Kin.dir(512 + 1024 * _rng.range_int(0, 3))
	across = Vector2(-axis.y, axis.x)
	match kind:
		&"blackout":
			for i in 6:
				lanterns.append(centre + Kin.dir(512 + i * 4096 / 6) * (radius * 0.46))
		&"divide":
			_open_nav = w.nav
			for opening in GATE_SETS:
				var field := NavField.new()
				field.build(w.walls + _walls(opening))
				_divided_nav.append(field)
			_open_gates(w, _rng.range_int(0, 1))
			_next = GATE_PERIOD
			_delay = SECOND * 2
		&"flood":
			_next = 6 * SECOND
			_delay = SECOND * 2
		&"crowns_gaze":
			_next = 3 * SECOND
			_delay = 90
		&"echoing_steps", &"tithe":
			_next = 3 * SECOND


func is_curse() -> bool:
	return kind in Calendar.CURSES


func finish(w: World) -> void:
	if not _barriers.is_empty():
		w.remove_barriers(_barriers)
		w.nav = _open_nav
		_barriers.clear()
		_divided_nav.clear()
	active = false
	casting = false


## Register the initial leader or linked pair as part of the ordinary budget.
func landed(w: World, i: int, ordinal: int) -> void:
	var a := w.actors
	if kind == &"double_trouble" and ordinal < 2:
		pair_ids.append(a.ids[i])
	elif kind == &"hunt":
		if ordinal == 0:
			leader_id = a.ids[i]
			a.max_hp[i] = a.max_hp[i] * 2
			a.hp[i] = a.max_hp[i]
		elif leader_id >= 0 and EnemyAi.behaviour_of(a.kinds[i]) == K.CHARGER:
			pack_ids.append(a.ids[i])


func advance(w: World, elapsed: int) -> void:
	dodged = false
	if not active:
		return
	age = elapsed
	match kind:
		&"hunt":
			_hunt(w)
		&"blackout":
			_blackout(w)
		&"double_trouble":
			_double_trouble(w)
		&"flood":
			_flood(w)
		&"divide":
			_divide(w)
		&"echoing_steps":
			_echoing_steps(w)
		&"crowns_gaze":
			_gaze(w)
		&"tithe":
			_tithe(w)


func warning_fraction() -> float:
	if not casting:
		return 0.0
	return clampf(float(age - _start) / maxi(1, _delay), 0.0, 1.0)


func striking() -> bool:
	return casting and age >= _start + _delay


func print_fraction(i: int) -> float:
	return clampf(float(age - _start - i * PRINT_STEP) / PRINT_DELAY, 0.0, 1.0)


func print_striking(i: int) -> bool:
	var t := age - _start - i * PRINT_STEP - PRINT_DELAY
	return t >= 0 and t < PULSE


func threatening(p: Vector2) -> bool:
	if not active:
		return false
	match kind:
		&"flood":
			var local := p - centre
			var ahead := local.dot(axis) - front
			return (
				casting
				and absf(local.dot(across) - gap) > HALF_GAP
				and ahead >= -HALF_TIDE
				and ahead <= 5.5
			)
		&"echoing_steps":
			for i in prints.size():
				var remaining := _start + i * PRINT_STEP + PRINT_DELAY - age
				if (
					remaining >= -PULSE
					and remaining <= 55
					and _near(p, prints[i], PRINT_RADIUS + 1.0)
				):
					return true
		&"crowns_gaze":
			return casting and _start + _delay - age <= 55 and _in_beam(p, 1.0)
		&"divide":
			return casting and absf((p - centre).dot(axis)) < 1.5
	return false


static func _near(p: Vector2, other: Vector2, reach: float) -> bool:
	return p.distance_squared_to(other) <= reach * reach


## Cut across the Keeper's next few steps. Replace only a hunter's ordinary walk
## plan, never the aim or destination of a charge the player has already seen.
func _hunt(w: World) -> void:
	var a := w.actors
	var scatter := leader_id >= 0 and a.index_of(leader_id) < 0
	if scatter:
		leader_id = -1
		_until = age + SECOND
	for n in range(pack_ids.size() - 1, -1, -1):
		var i := a.index_of(pack_ids[n])
		if i < 1 or (leader_id < 0 and age >= _until):
			pack_ids.remove_at(n)
			continue
		if scatter:
			a.cd[i] = maxi(a.cd[i], SECOND + 15)
		if a.state[i] != EnemyAi.State.MOVE:
			continue
		var to := w.player_pos() - a.pos(i)
		var walk := -to
		if leader_id >= 0:
			if to.length_squared() < 3.5 * 3.5:
				continue
			walk = to + w.vel * (20.0 if n % 2 == 0 else 34.0)
		var direction := Kin.dir(Kin.angle_of(walk))
		a.plan_x[i] = direction.x
		a.plan_y[i] = direction.y


func lit(p: Vector2) -> bool:
	for lantern in lanterns:
		if _near(lantern, p, LANTERN_RADIUS):
			return true
	return false


## On the lantern path shooters reveal and track their attack for longer.
func _blackout(w: World) -> void:
	if not lit(w.player_pos()):
		return
	var a := w.actors
	for i in range(1, a.size()):
		if a.state[i] != EnemyAi.State.WINDUP or a.state_t[i] != 0 or a.frozen_t[i] > 0:
			continue
		if EnemyAi.behaviour_of(a.kinds[i]) in [K.NEEDLE, K.SNIPER, K.ARC_CASTER]:
			a.windup[i] += 24


func _double_trouble(w: World) -> void:
	if pair_ids.size() < 2:
		return
	var a := w.actors
	var left := a.index_of(pair_ids[0])
	var right := a.index_of(pair_ids[1])
	if left < 1 or right < 1:
		guard_id = -1
		pair_ids.clear()
		return
	if age < _until:
		return
	if not _near(a.pos(left), a.pos(right), TETHER_LENGTH):
		if guard_id >= 0:
			for i in [left, right]:
				a.frozen_t[i] = maxi(a.frozen_t[i], 72)
				a.cd[i] = maxi(a.cd[i], 30)
			_until = age + 4 * SECOND
		guard_id = -1
		return
	guard_id = pair_ids[(age / (SECOND * 2)) % 2]
	var guarded := a.index_of(guard_id)
	# Damage resolves after the action pass decrements invulnerability.
	a.invuln[guarded] = maxi(2, a.invuln[guarded])


## Each crossing locks a reachable opening during the warning. A body can ride
## the crest for a short distance. A dash crosses it without being carried.
func _flood(w: World) -> void:
	if age >= _next and age + _delay + TIDE_TRAVEL <= duration:
		_start = age
		_next = age + 14 * SECOND
		casting = true
		_hit.clear()
		axis = -axis
		var offset := 3.25 if _rng.range_int(0, 1) == 1 else -3.25
		gap = clampf((w.player_pos() - centre).dot(across) + offset, -radius + 5.0, radius - 5.0)
	if not casting:
		return
	var t := age - _start - _delay
	casting = t <= TIDE_TRAVEL
	front = radius * (2.0 * clampf(float(t) / TIDE_TRAVEL, 0.0, 1.0) - 1.0)
	if not striking():
		return
	var a := w.actors
	for i in a.size():
		if i == 0 and w.dash_iframes_active():
			continue
		if i > 0 and a.state[i] in [EnemyAi.State.WINDUP, EnemyAi.State.ACTIVE]:
			continue
		var local := a.pos(i) - centre
		if absf(local.dot(across) - gap) <= HALF_GAP:
			continue
		if absf(local.dot(axis) - front) > HALF_TIDE + a.radius[i]:
			continue
		var carried := int(_hit.get(a.ids[i], 0))
		if carried >= 23:
			continue
		_hit[a.ids[i]] = carried + 1
		var moved := local + axis * (0.105 if i == 0 else 0.135)
		var bound := radius - a.radius[i] - 0.04
		if moved.length_squared() > bound * bound:
			moved = Kin.dir(Kin.angle_of(moved)) * bound
		a.set_pos(i, centre + moved)


func _walls(opening: Vector2) -> Array[Obb]:
	var edges := [
		-radius,
		opening.x - HALF_GATE,
		opening.x + HALF_GATE,
		opening.y - HALF_GATE,
		opening.y + HALF_GATE,
		radius,
	]
	var result: Array[Obb] = []
	for n in range(0, 6, 2):
		var mid: float = (edges[n + 1] + edges[n]) * 0.5
		var half := Vector2(HALF_WALL, (edges[n + 1] - edges[n]) * 0.5)
		result.append(Obb.make(centre + across * mid, half, Kin.angle_of(axis)))
	return result


## Prebuild both navigation fields once. A change moves any body standing in
## the closing gate a short way to its own side, without contact damage.
func _open_gates(w: World, index: int) -> void:
	_gate_index = index
	gates = GATE_SETS[index]
	next_gates = GATE_SETS[1 - index]
	w.remove_barriers(_barriers)
	_barriers = _walls(gates)
	for wall in _barriers:
		w.add_barrier(wall)
		var a := w.actors
		for i in a.size():
			var p := a.pos(i)
			var push := Collide.circle_vs_obb(p, a.radius[i] + 0.03, wall)
			if push != Vector2.ZERO:
				a.set_pos(i, p + push)
	w.nav = _divided_nav[index]
	w.flood_nav()


func _divide(w: World) -> void:
	if age >= _next and _next < duration:
		_open_gates(w, 1 - _gate_index)
		_next = age + GATE_PERIOD
	_start = _next - _delay
	casting = age >= _start and _next < duration


func _echoing_steps(w: World) -> void:
	if age >= _next and age + PRINT_DELAY + 2 * PRINT_STEP + PULSE <= duration:
		_start = age
		_next = age + 8 * SECOND
		prints.clear()
		casting = true
	if not casting:
		return
	var elapsed := age - _start
	if prints.size() < 3 and elapsed >= prints.size() * PRINT_STEP:
		prints.append(w.player_pos())
	for n in prints.size():
		if not print_striking(n):
			continue
		if elapsed == PRINT_DELAY + n * PRINT_STEP:
			_hit.clear()
			_root = w.take_id()
		for i in w.actors.size():
			if _near(w.actors.pos(i), prints[n], PRINT_RADIUS):
				_strike(w, i, 13, 2)
	if elapsed >= PRINT_DELAY + 2 * PRINT_STEP + PULSE:
		casting = false
		prints.clear()


## A ray from the throne through the Keeper's position at lock. The point
## farthest along the ray on the rim is shared by hit testing and rendering.
func _gaze(w: World) -> void:
	if age >= _next and age + _delay + PULSE <= duration:
		_start = age
		_next = age + 7 * SECOND
		_hit.clear()
		_root = w.take_id()
		casting = true
		axis = Kin.dir(Kin.angle_of(w.player_pos() - throne))
		across = Vector2(-axis.y, axis.x)
		var delta := centre - throne
		var side := delta.dot(across)
		var reach := delta.dot(axis) + sqrt(maxf(0.0, radius * radius - side * side))
		beam_end = throne + axis * reach
	if age >= _start + _delay + PULSE:
		casting = false
	if not striking():
		return
	for i in w.actors.size():
		if _in_beam(w.actors.pos(i), 0.0):
			_strike(w, i, 18, 3)


func _in_beam(p: Vector2, margin: float) -> bool:
	return absf((p - throne).dot(across)) <= HALF_BEAM + margin


func _strike(w: World, i: int, hp: int, seconds: int) -> void:
	var a := w.actors
	if _hit.has(a.ids[i]) or a.dead[i] != 0:
		return
	_hit[a.ids[i]] = true
	if i == 0:
		dodged = w.dash_iframes_active()
	var p := a.pos(i)
	var amount := hp if i == 0 else _dps * seconds
	Damage.hit(w, i, amount, _root, 0, _root, SimEvent.TAG_AREA, p, p, kind)


func _tithe(w: World) -> void:
	if age >= _next:
		_next = age + 3 * SECOND
		var shift := _rng.range_int(-680, 680)
		spirits.append(centre + Kin.dir(Kin.angle_of(-UP) + shift) * (radius - 0.8))
	for n in range(spirits.size() - 1, -1, -1):
		var p := spirits[n]
		if _near(p, w.player_pos(), PICKUP_RADIUS):
			spirits.remove_at(n)
			_blast(w, p)
		elif _near(p, throne, 1.0):
			spirits.remove_at(n)
			_protect_pursuer(w)
		else:
			spirits[n] += Kin.dir(Kin.angle_of(throne - p)) * (4.8 / SECOND)
	if age >= _until or w.actors.index_of(guard_id) < 0:
		guard_id = -1


func _blast(w: World, p: Vector2) -> void:
	blast_tick = w.tick
	blast_pos = p
	_hit.clear()
	_root = w.take_id()
	for i in range(1, w.actors.size()):
		if _near(p, w.actors.pos(i), BLAST_RADIUS):
			_strike(w, i, 0, 3)


func _protect_pursuer(w: World) -> void:
	var a := w.actors
	for i in range(1, a.size()):
		if a.dead[i] == 0 and EnemyAi.behaviour_of(a.kinds[i]) in [K.CHARGER, K.WARDEN, K.SWARMER]:
			_until = age + 2 * SECOND
			guard_id = a.ids[i]
			a.invuln[i] = maxi(a.invuln[i], 2 * SECOND)
			return
