class_name TrialSpellForms
extends RefCounted
## Active, movement-driven Trials spells. Each entry belongs to a single cast,
## has a finite life and records actor ids rather than unstable row indices.

const SECOND := SimTick.TICKS_PER_SECOND
const EMBER_RADIUS := 2.0
const GATE_WIDTH := 0.44
const FIRE_WIDTH := 0.70
const WIRE_WIDTH := 0.48
const FIRE_WALL_LIFE := 4 * SECOND
const GATE_LIFE := 4 * SECOND
const WHEEL_LIFE := 210
const LINK_LIFE := 150
const BLOOM_LIFE := 144
const THREAD_LIFE := 210
const THREAD_BONUS := 90
const PRIMED_LIFE := 5 * SECOND

var _active: Array[Form] = []
var _hits := 0
var _last_hit := -1
var _last_swing := -1


class Form:
	var table: SpellTable
	var source: int
	var created: int
	var until: int
	var pulse: int
	var target_id := -1
	var points := PackedVector2Array()
	var touched := PackedInt32Array()
	var angle := 0
	var last_dash := -1
	var dash_target := Vector2.ZERO
	var extended := 0
	var primed := false
	var fired := false
	var contact := false
	var first := false

	func _init(w: World, t: SpellTable, life: int) -> void:
		table = t
		source = w.take_root()
		created = w.tick
		until = w.tick + life
		pulse = w.tick

	func fraction(now: int) -> float:
		return clampf(float(until - now) / maxi(1, until - created), 0.0, 1.0)

	func hash_into(h: StateHasher) -> void:
		h.add_int(table.spell)
		h.add_int(source)
		h.add_int(created)
		h.add_int(until)
		h.add_int(pulse)
		h.add_int(target_id)
		h.add_int(points.size())
		for p in points:
			h.add_f32(p.x)
			h.add_f32(p.y)
		h.add_ints(touched)
		h.add_int(angle)
		h.add_int(last_dash)
		h.add_f32(dash_target.x)
		h.add_f32(dash_target.y)
		h.add_int(extended)
		h.add_int(int(primed))
		h.add_int(int(fired))
		h.add_int(int(contact))
		h.add_int(int(first))


func clear() -> void:
	_active.clear()
	_hits = 0
	_last_hit = -1
	_last_swing = -1


func keeps(root: int) -> bool:
	for form in _active:
		if form.source == root:
			return true
	return false


func hash_into(h: StateHasher) -> void:
	h.add_int(_hits)
	h.add_int(_last_hit)
	h.add_int(_last_swing)
	h.add_int(_active.size())
	for form in _active:
		form.hash_into(h)


func _start(w: World, t: SpellTable, life: int, cast_id: int) -> Form:
	var f := Form.new(w, t, life)
	_active.append(f)
	w.trial_spells._group[f.source] = cast_id
	w.trial_spells._activate(cast_id)
	return f


## Targeting and movement both respect a new wall between the Keeper and the pack.
static func _toughest(w: World, reach: float, prefer_pool := false) -> int:
	var best := -1
	var best_hp := -1
	var in_pool := false
	for i in Spells.enemies_within(w, w.player_pos(), reach):
		var at := w.actors.pos(i)
		if not w.sees(w.player_pos(), at):
			continue
		var pooled := prefer_pool and _in_pool(w, at)
		if pooled and not in_pool:
			best_hp = -1
			in_pool = true
		if in_pool and not pooled:
			continue
		if w.actors.hp[i] > best_hp:
			best = i
			best_hp = w.actors.hp[i]
	return best


static func _in_pool(w: World, at: Vector2) -> bool:
	for k in w.spell_zone_kind.size():
		if w.spell_zone_kind[k] not in [SpellZones.POOL, SpellZones.PUFF]:
			continue
		var r := w.spell_zone_r[k]
		if w.tick < w.spell_zone_end[k] and w.spell_zone_pos[k].distance_squared_to(at) <= r * r:
			return true
	return false


func cast(w: World, t: SpellTable, cast_id: int) -> bool:
	if t.spell == TrialSpellBook.ARC_LASH:
		return _arc(w, t, cast_id)
	var a := w.actors
	var at := w.player_pos()
	var i := _toughest(w, t.reach_m, t.spell == TrialSpellBook.BLIGHT_BLOOM)
	if i < 0:
		return false
	var target := a.pos(i)
	match t.spell:
		TrialSpellBook.CINDER_WHEEL:
			var wheel := _start(w, t, WHEEL_LIFE, cast_id)
			wheel.angle = Kin.angle_of(target - at)
			for n in 3:
				wheel.points.append(at + Kin.dir(wheel.angle + n * 1365) * EMBER_RADIUS)
		TrialSpellBook.FURNACE_WALL, TrialSpellBook.GLACIER_GATE:
			_make_wall(w, t, cast_id, target)
		TrialSpellBook.THUNDERSTEP:
			var step := _start(w, t, PRIMED_LIFE, cast_id)
			step.primed = true
		TrialSpellBook.BLIGHT_BLOOM:
			var bloom := _start(w, t, BLOOM_LIFE, cast_id)
			bloom.target_id = a.ids[i]
			bloom.points.append(target)
			bloom.contact = _in_pool(w, target)
			Spells.status(w, i, t, bloom.source)
		TrialSpellBook.RED_THREAD:
			var tether := _start(w, t, THREAD_LIFE, cast_id)
			tether.target_id = a.ids[i]
			tether.dash_target = target
			tether.points = PackedVector2Array([at, target])
		_:
			return false
	return true


func advance(w: World) -> void:
	for j in range(_active.size() - 1, -1, -1):
		var f := _active[j]
		if f.table.spell == TrialSpellBook.BLIGHT_BLOOM:
			_bloom(w, f)
		elif w.tick < f.until:
			match f.table.spell:
				TrialSpellBook.CINDER_WHEEL:
					_orbit(w, f)
				TrialSpellBook.FURNACE_WALL:
					_fire(w, f)
				TrialSpellBook.GLACIER_GATE:
					_gate(w, f)
				TrialSpellBook.THUNDERSTEP:
					_step(w, f)
				TrialSpellBook.RED_THREAD:
					_tether(w, f)
		if w.tick >= f.until:
			_active.remove_at(j)


func weapon_hit(w: World, event: SimEvent) -> void:
	var host := w.trial_spells
	if host._cards.has(&"long_arc"):
		_hits = mini(5, _hits + 1) if w.tick - _last_hit <= SECOND else 1
		_last_hit = w.tick
	if event == null or not host._cards.has(&"bellows") or event.root_id == _last_swing:
		return
	var close := (
		event.tags & SimEvent.TAG_PROJECTILE
		and event.pos.distance_squared_to(w.player_pos()) <= 9.0
	)
	if event.tags & SimEvent.TAG_MELEE or close:
		_last_swing = event.root_id
		for f in _active:
			if f.table.spell == TrialSpellBook.CINDER_WHEEL:
				f.extended = mini(35, f.extended + 10)
				host.last_trigger[&"bellows"] = w.tick


func finish(w: World, id: int) -> void:
	var host := w.trial_spells
	if host._cards.has(&"early_bloom"):
		for f in _active:
			if (
				f.table.spell == TrialSpellBook.BLIGHT_BLOOM
				and f.target_id == id
				and f.until > w.tick
			):
				f.until = w.tick
				host.last_trigger[&"early_bloom"] = w.tick


## One angular clock per wheel. A dash detaches one ember, which then flies
## independently with the projectile runner. Contact is limited per body per beat.
func _orbit(w: World, f: Form) -> void:
	var host := w.trial_spells
	var at := w.player_pos()
	if w.is_dashing() and not host._was_dashing and host._cards.has(&"shooting_star"):
		var tip := f.points[f.points.size() - 1]
		host.shots.release(w, f.table, f.source, tip, w.dash_dir)
		host.last_trigger[&"shooting_star"] = w.tick
		f.points.resize(f.points.size() - 1)
		if f.points.is_empty():
			f.until = w.tick
			return
	if w.tick >= f.pulse:
		f.touched.clear()
		f.pulse = w.tick + 18
	f.angle = (f.angle + 37 + f.extended) & 4095
	for n in f.points.size():
		var old := f.points[n]
		var tip := at + Kin.dir(f.angle + n * 1365) * EMBER_RADIUS
		f.points[n] = tip
		for i in range(1, w.actors.size()):
			if not Spells.target(w, i) or f.touched.has(w.actors.ids[i]):
				continue
			var p := w.actors.pos(i)
			if (
				not TrialSpells._on_line(p, old, tip, 0.46 + w.actors.radius[i])
				or not w.sees(at, p)
			):
				continue
			f.touched.append(w.actors.ids[i])
			_strike(w, f, i, f.table.damage[0], old)


static func _strike(w: World, f: Form, i: int, amount: int, from: Vector2) -> void:
	var root := w.take_root()
	Spells.hit(w, i, amount, root, from, f.table, &"", f.source)
	Spells.status(w, i, f.table, root)


static func _rim(w: World, point: Vector2) -> Vector2:
	var c := w.floor_layout.start_pos if w.floor_layout != null else Vector2.ZERO
	return c + (point - c).limit_length(w.trial_spells.orb_rim_m)


func _make_wall(w: World, t: SpellTable, cast_id: int, target: Vector2) -> void:
	var fire := t.spell == TrialSpellBook.FURNACE_WALL
	var f := _start(w, t, FIRE_WALL_LIFE if fire else GATE_LIFE, cast_id)
	var at := w.player_pos()
	var forward := Kin.dir(Kin.angle_of(target - at))
	var side := forward.orthogonal()
	var distance := Kin.length(target - at)
	var mid := at + forward * minf(distance, 3.2 if fire else 2.2)
	f.angle = Kin.angle_of(forward)
	if fire and w.trial_spells._cards.has(&"fire_cage"):
		# Bow the ends toward the Keeper so a mobile target can be driven back across.
		w.trial_spells.last_trigger[&"fire_cage"] = w.tick
		mid = target + forward * 0.4
		f.points.append(_rim(w, mid - side * 3.1 - forward * 2.4))
		f.points.append(_rim(w, mid - side * 1.55))
		f.points.append(_rim(w, mid + side * 1.55))
		f.points.append(_rim(w, mid + side * 3.1 - forward * 2.4))
	else:
		var reach := 3.5 if fire else 2.9
		f.points = PackedVector2Array([_rim(w, mid - side * reach), _rim(w, mid + side * reach)])


static func _along(f: Form, at: Vector2, width: float) -> bool:
	for j in range(1, f.points.size()):
		if TrialSpells._on_line(at, f.points[j - 1], f.points[j], width):
			return true
	return false


static func _sweep(w: World, f: Form, width: float, amount: int) -> void:
	var root := w.take_root()
	for i in range(1, w.actors.size()):
		if not Spells.target(w, i) or not _along(f, w.actors.pos(i), width + w.actors.radius[i]):
			continue
		Spells.hit(w, i, amount, root, f.points[0], f.table, &"", f.source)
		Spells.status(w, i, f.table, root)


func _fire(w: World, f: Form) -> void:
	if w.tick >= f.pulse:
		_sweep(w, f, FIRE_WIDTH, f.table.damage[0])
		f.pulse = w.tick + 27
	if w.tick < f.last_dash or not w.trial_spells._cards.has(&"backdraft"):
		return
	var touches := _along(f, w.player_pos(), FIRE_WIDTH)
	if touches and not f.contact:
		w.trial_spells.last_trigger[&"backdraft"] = w.tick
		f.last_dash = w.tick + SECOND
		for end: Vector2 in [f.points[0], f.points[-1]]:
			var d := end - w.player_pos()
			w.trial_spells.shots.release(
				w, f.table, f.source, w.player_pos(), d.normalized(), Kin.length(d)
			)
	f.contact = touches


func _gate(w: World, f: Form) -> void:
	var host := w.trial_spells
	var a := w.actors
	var shatter := false
	if w.is_dashing() and host._cards.has(&"icefall") and _along(f, w.player_pos(), GATE_WIDTH):
		host.last_trigger[&"icefall"] = w.tick
		shatter = true
		var at := w.player_pos()
		var root := w.take_root()
		Spells.fx(w, Spells.FX_NOVA, at, at, 4.0, f.table.spell)
		for j in Spells.enemies_within(w, at, 4.0):
			Spells.freeze(w, j, SECOND, root, f.table)
			_strike(w, f, j, 2 * f.table.damage[0], at)
	for i in range(1, a.size()):
		if shatter or not Spells.target(w, i):
			continue
		var point := a.pos(i)
		if not _along(f, point, GATE_WIDTH + a.radius[i]):
			continue
		var charging := EnemyAi._charges(a.kinds[i]) and a.state[i] == EnemyAi.State.ACTIVE
		if charging:
			a.state[i] = EnemyAi.State.RECOVER
			a.state_t[i] = 0
			a.lock_len[i] = 0.0
			if host._cards.has(&"avalanche"):
				host.last_trigger[&"avalanche"] = w.tick
				var tip := _rim(w, point - Kin.dir(a.lock_a[i]) * 6.0)
				Spells.fx(w, Spells.FX_LANCE, point, tip, 0.0, f.table.spell)
				host._line_hit(w, f.table, f.source, f.table.damage[0], point, tip, 0.54)
		if f.touched.has(a.ids[i]):
			continue
		f.touched.append(a.ids[i])
		Spells.freeze(w, i, 48, f.source, f.table)
		_strike(w, f, i, f.table.damage[0], point)
		shatter = f.touched.size() >= 4
	if shatter:
		var centre := (f.points[0] + f.points[1]) * 0.5
		Spells.fx(w, Spells.FX_SHATTER, centre, centre, 2.9, f.table.spell)
		f.until = w.tick


func _arc(w: World, t: SpellTable, cast_id: int) -> bool:
	var reach := t.reach_m
	var host := w.trial_spells
	var buffed := _hits >= 2 and w.tick - _last_hit <= SECOND and host._cards.has(&"long_arc")
	if buffed:
		reach += _hits * 0.6
	var point := w.player_pos()
	var visited := PackedInt32Array()
	var source := w.take_root()
	for n in 4:
		var i := Spells.nearest(w, point, reach if n == 0 else 3.8, visited)
		if i < 0 or not w.sees(point, w.actors.pos(i)):
			break
		if n == 0:
			host._group[source] = cast_id
			host._activate(cast_id)
			if buffed:
				host.last_trigger[&"long_arc"] = w.tick
		visited.append(w.actors.ids[i])
		var target := w.actors.pos(i)
		Spells.fx(w, Spells.FX_ZAP, point, target, 0.0, t.spell)
		Spells.hit(w, i, t.damage[0], source, point, t)
		Spells.status(w, i, t, source)
		point = target
	if visited.is_empty():
		return false
	if host._cards.has(&"feedback"):
		var first := w.actors.index_of(visited[0])
		if Spells.target(w, first) and w.sees(point, w.actors.pos(first)):
			host.last_trigger[&"feedback"] = w.tick
			if visited.size() == 1:
				point = w.player_pos()
			Spells.fx(w, Spells.FX_JUMP, point, w.actors.pos(first), 0.0, t.spell)
			Spells.hit(w, first, t.damage[0], w.take_root(), point, t, &"", source)
	return true


## The charge follows the player until the next dash. After landing, the Keeper
## can hold the far endpoint for a second pulse, then cross the wire to split it.
func _step(w: World, f: Form) -> void:
	var host := w.trial_spells
	var at := w.player_pos()
	if f.primed:
		if not w.is_dashing():
			return
		f.points = PackedVector2Array([host._origin, at])
		f.primed = false
		f.created = w.tick
		f.until = w.tick + LINK_LIFE
	if not f.first:
		f.points[1] = at
		if w.is_dashing():
			return
		f.first = true
		_sweep(w, f, WIRE_WIDTH, 2 * f.table.damage[0])
		f.pulse = w.tick + 21
		Spells.fx(w, Spells.FX_ZAP, f.points[0], at, 0.0, f.table.spell)
		return
	if w.tick >= f.pulse:
		if host._cards.has(&"aftershock") and at.distance_squared_to(f.points[1]) <= 1.44:
			host.last_trigger[&"aftershock"] = w.tick
			_sweep(w, f, WIRE_WIDTH, f.table.damage[0])
			Spells.fx(w, Spells.FX_ZAP, f.points[0], f.points[1], 0.0, f.table.spell)
		f.pulse = f.until
	if not f.fired and host._cards.has(&"forked_path"):
		var close := _along(f, at, WIRE_WIDTH)
		if not close:
			f.contact = true
		elif f.contact:
			for i in Spells.nearest_n(w, at, 5.5, 3):
				if not w.sees(at, w.actors.pos(i)):
					continue
				host.last_trigger[&"forked_path"] = w.tick
				Spells.fx(w, Spells.FX_JUMP, at, w.actors.pos(i), 0.0, f.table.spell)
				_strike(w, f, i, f.table.damage[0], at)
				f.fired = true


func _bloom(w: World, f: Form) -> void:
	var i := w.actors.index_of(f.target_id)
	if Spells.target(w, i):
		f.points[0] = w.actors.pos(i)
		var touching := _in_pool(w, f.points[0])
		if w.tick < f.until and (touching or not f.contact):
			f.contact = touching
			return
	# A kill also detonates the mark where the carrier was last seen.
	var at := f.points[0]
	f.until = w.tick
	Spells.fx(w, Spells.FX_DISCHARGE, at, at, 3.25, f.table.spell)
	SpellZones._area(w, f.table, at, 3.25, f.table.damage[0], w.take_root(), f.source)
	if w.trial_spells._cards.has(&"seedbed"):
		w.trial_spells.last_trigger[&"seedbed"] = w.tick
		small_pool(w, f.table, at, f.source)


func small_pool(w: World, t: SpellTable, at: Vector2, source: int) -> void:
	var spot := SpellZones.add(w, SpellZones.POOL, t, 1, at, 1.8, 135, 3)
	if spot >= 0:
		w.trial_spells.inherit_root(source, w.spell_zone_root[spot])


func _tether(w: World, f: Form) -> void:
	var host := w.trial_spells
	var i := w.actors.index_of(f.target_id)
	var at := w.player_pos()
	if not Spells.target(w, i) or not w.sees(at, w.actors.pos(i)):
		f.until = w.tick
		return
	var end := w.actors.pos(i)
	if w.is_dashing() and not host._was_dashing:
		# Use the marker's position on dash start. A body can be pushed
		# ahead by the dash before the simulation samples the next point.
		f.dash_target = f.points[1]
	f.points[0] = at
	f.points[1] = end
	if (
		host._cards.has(&"close_knit")
		and at.distance_squared_to(end) <= 6.25
		and f.extended < THREAD_BONUS
	):
		f.extended += 1
		f.until += 1
		host.last_trigger[&"close_knit"] = w.tick
	if w.is_dashing() and host._cards.has(&"sever"):
		var radius := w.actors.radius[0] + w.actors.radius[i]
		# The native solver keeps bodies apart. Count the leading edge sweeping
		# through the mark, including a target that the dash has pushed ahead.
		var towards := (at - host._origin).dot(f.dash_target - host._origin) > 0.0
		if towards and TrialSpells._on_line(f.dash_target, host._origin, at, radius):
			host.last_trigger[&"sever"] = w.tick
			Spells.fx(w, Spells.FX_HEMO, end, end, 3.0, f.table.spell)
			SpellZones._area(w, f.table, end, 3.0, f.table.damage[0] * 4, w.take_root(), f.source)
			f.until = w.tick
			return
	if w.tick >= f.pulse:
		f.pulse = w.tick + 30
		_sweep(w, f, 0.30, f.table.damage[0])


func read(w: World, out: Array) -> void:
	for f in _active:
		var remaining := f.fraction(w.tick)
		var root := f.source * 8
		match f.table.spell:
			TrialSpellBook.CINDER_WHEEL:
				for n in f.points.size():
					var tip := f.points[n]
					var tangent := (tip - w.player_pos()).orthogonal() * 0.05
					out.append([&"ember", tip + tangent, tip, 0.34, remaining, root + n])
			TrialSpellBook.FURNACE_WALL:
				for n in range(1, f.points.size()):
					out.append(
						[
							&"furnace_wall",
							f.points[n - 1],
							f.points[n],
							FIRE_WIDTH,
							remaining,
							root + n
						]
					)
			TrialSpellBook.GLACIER_GATE:
				out.append([&"glacier_gate", f.points[0], f.points[1], GATE_WIDTH, remaining, root])
			TrialSpellBook.THUNDERSTEP:
				if f.primed:
					out.append(
						[&"charged_step", w.player_pos(), w.player_pos(), 0.6, remaining, root]
					)
				else:
					out.append(
						[&"thunderstep", f.points[0], f.points[1], WIRE_WIDTH, remaining, root]
					)
			TrialSpellBook.BLIGHT_BLOOM:
				out.append([&"blight_bloom", f.points[0], f.points[0], 0.6, remaining, root])
			TrialSpellBook.RED_THREAD:
				out.append([&"red_thread", f.points[0], f.points[1], 0.3, remaining, root])
