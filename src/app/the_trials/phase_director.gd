extends RefCounted
## A phase has one bell and a finite roster. Landing indicators and the next
## named opponent reserve real space before a group may enter the court.

const Ledger := preload("rewards/trial_rewards.gd")
const Calendar := preload("trial_calendar.gd")
const Arena := preload("trial_arena.gd")
const Formations := preload("trial_formations.gd")
const K := ActorStore.Kind
const SECOND := SimTick.TICKS_PER_SECOND
const TELL := 48
const STAR_AT := 10 * SECOND
const CHAMPIONS := [K.GATEKEEPER, K.WARLORD, K.TIDECALLER, K.CLOCKWORK_JUDGE]
const ELITES := [K.BREAKER, K.RIFT_HUNTER, K.CONDUIT]
const LAST_ENTRY := 90
const MIN_SPACING := 18
const EMPTY_BREAK := 4 * SECOND

var number := 0
var lap := 0
var duration := 0
var limit := 0
var star_kind := -1
var star_id := -1
var marks := PackedVector2Array()
var group_count := 0
var due := 0
var next := 0
var arena := Arena.new()
var roster := Formations.new()
var planned_arrivals := 0
var arrivals := 0
var trimmed := 0
var overtime := false

var _centre := Vector2.ZERO
var _radius := 0.0
var _calendar: Calendar
var _seed_value := 0
var _rng: RngStream
var _heading := 0
var _group := 0
var _member := 0
var _signal_at := 0
var _admit_at := 0
var _star_queued := false
var _star_defeated := false
var _empty_since := -1
var _locked := {}
var _types := PackedInt32Array()
var _deadlines := PackedInt32Array()


func _init(seed_value: int, centre: Vector2, radius: float) -> void:
	_centre = centre
	_radius = radius
	_seed_value = seed_value
	_calendar = Calendar.new(seed_value)


func begin(w: World, phase: int) -> void:
	number = phase
	lap = (phase - 1) / Ledger.CYCLE
	var step := 1 + (phase - 1) % Ledger.CYCLE
	star_kind = -1
	if step == Ledger.CYCLE:
		star_kind = CHAMPIONS[lap % CHAMPIONS.size()]
	elif step == Ledger.CYCLE / 2:
		star_kind = ELITES[lap % ELITES.size()]
	star_id = -1
	overtime = false
	_star_queued = false
	_star_defeated = false
	_empty_since = -1
	_locked.clear()
	_rng = RngStream.derive(_seed_value, "trial_entrances_%d" % phase)
	arena = Arena.new()
	arena.begin(w, _calendar.kind_at(phase), _radius, phase, benchmark(phase))
	var last := roster.lead
	roster = Formations.new()
	roster.plan(_seed_value, phase, last, arena.kind, marked())
	duration = roster.duration
	arena.duration = duration
	limit = roster.limit
	planned_arrivals = roster.budget
	arrivals = 0
	trimmed = 0
	group_count = 0
	_group = 0
	_member = 0
	_heading = _rng.range_int(0, 4095)
	_clear_signals()
	# The first opponent stands well away from the Keeper as the clock starts.
	# Every reinforcement has a separate, fixed warning.
	_signal(w, 0)
	_arrive(w, 0)


## The same single-target reference applies to every loadout. The extra ramp
## covers access to combinations of upgrades from the middle game onwards.
static func benchmark(phase: int) -> int:
	var n := clampi(phase - 1, 0, 100000)
	var base := 40 + 5 * n + n * n / 10
	var growth := clampi(phase - 10, 0, 14)
	return mini(30000000, base + base * growth / 14)


## Lifetimes are expressed in tenths of a second of reference damage.
## Swarmers stay fragile even after the players' strongest area spells arrive.
static func health(phase: int, kind: int) -> int:
	var dps := benchmark(phase)
	if BossAi.is_boss_kind(kind):
		return clampi(18 + (phase - 6) / 2, 18, 32) * dps
	if EliteAi.is_elite_kind(kind):
		return mini(23, 12 + (phase - 1) / 3) * dps
	var n := clampi(phase - 1, 0, 30)
	var tenths := 15 + n * 2
	match EnemyAi.behaviour_of(kind):
		K.SWARMER:
			return clampi(dps / 4, 8, 92)
		K.NEEDLE, K.SNIPER, K.ARC_CASTER:
			tenths = 10 + n
		K.WARDEN:
			tenths = 32 + 4 * n
		K.GRAVITY_NODE:
			tenths = 15 + n
	return maxi(1, dps * tenths / 10)


func marked() -> bool:
	return star_kind >= 0


func complete(w: World, elapsed: int) -> bool:
	if elapsed < duration:
		return false
	return not marked() or (star_id >= 0 and w.actors.index_of(star_id) < 0)


func finish(w: World) -> void:
	arena.finish(w)
	_clear_signals()
	trimmed = planned_arrivals - arrivals


func mark_kind(i: int) -> int:
	return _types[i]


func mark_fraction(i: int, elapsed: int) -> float:
	return clampf(1.0 - float(_deadlines[i] - elapsed) / TELL, 0.0, 1.0)


func advance(w: World, elapsed: int) -> void:
	if number >= 13 and not overtime:
		_intercepts(w)
	var waiting := marked() and star_id < 0
	if waiting and not _star_queued and elapsed >= STAR_AT - TELL:
		_star_queued = true
		var point := _landing(w, w.player_pos() + Kin.dir(_heading) * 8.5, true)
		_queue(star_kind, point, STAR_AT)
	if elapsed >= duration and not waiting:
		if not overtime:
			_clear_signals()
			if marked():
				_duel(w)
		return
	if not marks.is_empty() and elapsed >= due:
		_arrive(w, elapsed)
	if star_id >= 0 and not _star_defeated and w.actors.index_of(star_id) < 0:
		_reward_early_kill(elapsed)
	if _star_defeated:
		if w.actors.size() > 1 or not marks.is_empty():
			_empty_since = -1
		elif _empty_since < 0:
			_empty_since = elapsed
	if elapsed + TELL + LAST_ENTRY >= duration or _group >= roster.groups.size():
		return
	if elapsed < _signal_at or (waiting and elapsed + TELL * 2 >= STAR_AT):
		return
	# Delay at capacity. Discard a missed file as the next formation starts.
	# Never unleash an accumulated backlog after a big kill.
	while _group + 1 < roster.groups.size() and _schedule(_group + 1, 0) <= elapsed + TELL:
		_skip_remainder()
	var alive := w.actors.size() - 1
	if alive + marks.size() + int(waiting) >= limit:
		return
	next = _schedule(_group, _member)
	if alive == 0 and marks.is_empty():
		# A quick clear earns a breath. Keep the final file near the bell.
		var grace := SECOND if _group == roster.groups.size() - 1 else 3 * SECOND
		next -= grace
		if _empty_since >= 0:
			# Cancelling a support file can otherwise leave two long gaps
			# back to back. Bring just the next scheduled arrival forward.
			var resume := _empty_since + EMPTY_BREAK
			if _group == roster.groups.size() - 1 and _member == roster.groups[-1].kinds.size() - 1:
				# With a single arrival left, share the space on either side.
				resume = maxi(resume, (_empty_since + duration) / 2)
			next = mini(next, resume)
	if elapsed + TELL >= next:
		_signal(w, elapsed + TELL)


## At the bell the marked opponent keeps its current health, tells and shots.
## The support leaves without invoking any kill, drop or healing hooks.
func _duel(w: World) -> void:
	overtime = true
	trimmed = planned_arrivals - arrivals
	var a := w.actors
	var gone := PackedInt32Array()
	for i in range(1, a.size()):
		if a.ids[i] == star_id or a.dead[i] != 0:
			continue
		gone.append(i)
		var id := a.ids[i]
		var e := w.emit_event(SimEvent.Kind.ENEMY_DISSOLVED, id, id, id, a.pos(i))
		e.amount = a.kinds[i]
	a.remove_sorted(gone)
	var shots := w.projectiles
	gone.clear()
	for i in shots.size():
		if shots.team[i] == ActorStore.TEAM_ENEMY and shots.owner[i] != star_id:
			gone.append(i)
	shots.remove_sorted(gone)
	w.variants = VariantState.new()
	w.mines = MineStore.new()


func _reward_early_kill(elapsed: int) -> void:
	_star_defeated = true
	if _group + 1 >= roster.groups.size():
		return
	_skip_remainder()
	_signal_at = maxi(_signal_at, elapsed + SECOND)


func _skip_remainder() -> void:
	trimmed += roster.groups[_group].kinds.size() - _member
	_group += 1
	_member = 0


func _schedule(group: int, member: int) -> int:
	var file := roster.groups[group]
	var at := file.at + member * file.stride
	if marked() and at >= STAR_AT - 90:
		at += 3 * SECOND
	return at


func _signal(w: World, at: int) -> void:
	var file := roster.groups[_group]
	if _member == 0:
		group_count += 1
		file.origin = w.player_pos()
		_heading = (_heading + file.turn) & 4095
		var inward := _centre - file.origin
		if inward.length_squared() > 25.0:
			_heading = (Kin.angle_of(inward) + _rng.range_int(-570, 570)) & 4095
		# Commit the entire formation before showing its first mark. Late
		# files approach from either side of the projected route.
		var cut := _crossing() and file.shape == Formations.FILES
		if cut or (number >= 7 and file.shape in [Formations.CRESCENT, Formations.WEDGE]):
			var ahead := _ahead(w, SECOND * 2) - file.origin
			if ahead.length_squared() > 16.0:
				var offset := file.sign_side * 192 if cut else 0
				_heading = (Kin.angle_of(ahead) + offset) & 4095
		file.heading = _heading
	var p := _landing(w, file.position(_member), false)
	_queue(file.kinds[_member], p, at)
	_signal_at = maxi(1, at - TELL + file.stride)
	_member += 1
	if _member >= file.kinds.size():
		_group += 1
		_member = 0


## A sweeping run along the rim leads to a different interception point from
## a straight sprint. Changing course after the warning fools both predictions.
func _ahead(w: World, ticks: int) -> Vector2:
	var p := w.player_pos()
	var local := p - _centre
	var distance := Kin.length(local)
	if distance > 4.0:
		var tangent := Vector2(-local.y, local.x) / distance
		var speed := w.vel.dot(tangent)
		if absf(speed) > 0.85 * Kin.length(w.vel):
			var turn := roundi(4096.0 * speed * ticks / (TAU * distance))
			return _centre + Kin.dir(Kin.angle_of(local) + turn) * distance
	return p + w.vel * ticks


func _crossing() -> bool:
	return number >= Formations.CROSSINGS_FROM and not arena.active


## Only redirect walking enemies. The normal speed, collision and attack
## limits still apply. The Divide keeps control of the route through its gates.
func _intercepts(w: World) -> void:
	var a := w.actors
	var moving := w.vel.length_squared() >= 0.001
	var crossing := _crossing()
	var flank := not marked() or crossing
	var flankers := 2 if moving and flank and arena.kind != &"divide" else 0
	var blockers := 2 if flankers > 0 and crossing else 0
	for i in range(1, a.size()):
		var kind := a.kinds[i]
		if crossing and kind in [K.SNIPER, K.SPLIT_SNIPER, K.NEEDLE]:
			_crossfire(w, i)
		elif blockers > 0 and kind in [K.WARDEN, K.RUBBLE_WARDEN]:
			if _redirect(w, i, 144):
				blockers -= 1
		elif kind == K.EMBER_CHARGER or kind == K.FROST_CHARGER:
			if a.state[i] == EnemyAi.State.WINDUP:
				_charge(w, i, moving)
				continue
			_locked.erase(a.ids[i])
			# One hunter cuts the next bend, one takes a wider route.
			var ticks := 126 if crossing and flankers == 1 else 84
			if flankers > 0 and _redirect(w, i, ticks):
				flankers -= 1


func _redirect(w: World, i: int, ticks: int) -> bool:
	var a := w.actors
	if a.state[i] != EnemyAi.State.MOVE or a.frozen_t[i] > 0:
		return false
	var lane := Kin.dir(Kin.angle_of(_ahead(w, ticks) - a.pos(i)))
	a.plan_x[i] = lane.x
	a.plan_y[i] = lane.y
	return true


## Aim only on the first frame of a tell. A veteran keeps the normal
## approach if it could not reach the crossing point in one charge.
func _charge(w: World, i: int, moving: bool) -> void:
	var a := w.actors
	if a.state_t[i] != 0 or _locked.has(a.ids[i]):
		return
	_locked[a.ids[i]] = true
	if not moving or a.frozen_t[i] > 0:
		return
	var t := w.enemy_table(a.kinds[i])
	var from := Vector2(a.lock_x[i], a.lock_y[i])
	var arrival := _ahead(w, a.windup[i]) - from
	var flight := roundi(Kin.length(arrival) / t.charge_speed)
	var to := _ahead(w, a.windup[i] + mini(flight, 24)) - from
	var aim := Kin.angle_of(to)
	var run := EnemyAi.clear_run(w, from, aim, t.charge_distance_m, a.radius[i])
	if run + a.radius[i] >= Kin.length(to):
		a.lock_a[i] = aim
		a.facing[i] = aim
		a.lock_len[i] = run


## A late volley commits the entire tell up front. Continuing to move along
## the same path risks a hit, reversing or changing radius clears the shot.
func _crossfire(w: World, i: int) -> void:
	var a := w.actors
	var id := a.ids[i]
	if a.state[i] != EnemyAi.State.WINDUP:
		_locked.erase(id)
		return
	if a.state_t[i] == 0 and not _locked.has(id):
		var from := a.pos(i)
		var to := _ahead(w, a.windup[i]) - from
		if a.kinds[i] == K.NEEDLE:
			var t := w.enemy_table(K.NEEDLE)
			for step in 3:
				var flight := roundi(
					(Kin.length(to) - a.radius[i] - t.bolt_radius_m) / t.bolt_speed
				)
				to = _ahead(w, a.windup[i] + clampi(flight, 0, t.bolt_life_ticks)) - from
		_locked[id] = Kin.angle_of(to)
	if _locked.has(id):
		# Native enemies normally track for part of the windup.
		a.lock_a[i] = _locked[id]
		a.facing[i] = a.lock_a[i]


func _queue(kind: int, p: Vector2, at: int) -> void:
	marks.append(p)
	_types.append(kind)
	_deadlines.append(at)
	due = mini(due, at) if marks.size() > 1 else at


func _clear_signals() -> void:
	marks.clear()
	_types.clear()
	_deadlines.clear()
	due = 0
	next = 0
	_signal_at = 0
	_admit_at = 0


## Aim inward at the rim and keep the approach clear of the Keeper and
## spectral walls. A dash onto a pending mark forces a new, full warning.
func _landing(w: World, intended: Vector2, star: bool) -> Vector2:
	var bound := _radius - (2.55 if star else 1.4)
	var p := intended
	var inward := Kin.angle_of(_centre - w.player_pos())
	for n in 24:
		if n > 0:
			var turn := ((n + 1) / 2) * (1 if n % 2 == 0 else -1) * 157
			p = w.player_pos() + Kin.dir(inward + turn) * (6.6 + (n % 4) * 1.3)
		if p.distance_squared_to(_centre) > bound * bound:
			p = _centre + Kin.dir(Kin.angle_of(p - _centre)) * bound
		if _clear(w, p, star) and _separated(w, p, star):
			return p
	# No preferred formation slot left. The deadline check still protects
	# the player if their position changes before the warning finishes.
	return _centre + Kin.dir(inward) * (bound * 0.6)


func _clear(w: World, p: Vector2, star: bool) -> bool:
	var reach := 3.2 if star else 2.0
	if p.distance_squared_to(w.player_pos()) < reach * reach:
		return false
	return arena.kind != &"divide" or EnemyAi.clear_of_walls(w, p, 0.75)


func _separated(w: World, p: Vector2, star: bool) -> bool:
	for mark in marks:
		if mark.distance_squared_to(p) < 1.0:
			return false
	var a := w.actors
	for i in range(1, a.size()):
		var gap := a.radius[i] + (1.7 if star else 0.55)
		if p.distance_squared_to(a.pos(i)) < gap * gap:
			return false
	return true


func _arrive(w: World, elapsed: int) -> void:
	var pick := _deadlines.find(due)
	var kind := _types[pick]
	var star := kind == star_kind
	var p := marks[pick]
	if not star and elapsed < _admit_at:
		return
	if not _clear(w, p, star):
		marks[pick] = _landing(w, p, star)
		_deadlines[pick] = elapsed + TELL
	elif star or w.actors.size() - 1 < limit:
		_spawn(w, kind, p)
		_admit_at = elapsed + MIN_SPACING
		marks.remove_at(pick)
		_types.remove_at(pick)
		_deadlines.remove_at(pick)
	due = 0 if marks.is_empty() else _deadlines[0]
	for at in _deadlines:
		due = mini(due, at)


func _spawn(w: World, kind: int, p: Vector2) -> void:
	var id := -1
	if BossAi.is_boss_kind(kind):
		for b in w.boss_tables.size():
			if w.boss_tables[b].kind == kind:
				id = w.spawn_boss(b, p)
				break
	elif EliteAi.is_elite_kind(kind):
		id = Elites.spawn(w, kind, p, Elites.Source.DEV)
	else:
		id = w.add_enemy(kind, p)
	var a := w.actors
	var i := a.index_of(id)
	assert(i > 0, "Missing Trials enemy definition")
	a.max_hp[i] = health(number, kind)
	a.hp[i] = a.max_hp[i]
	# Give the new Keeper room to recover while the first champions arrive.
	# Pressure ramps between phases even within the same six-phase cycle.
	a.power[i] = mini(1800, 625 + number * 18)
	if BossAi.is_boss_kind(kind):
		a.power[i] = a.power[i] * mini(1000, 620 + number * 20) / 1000
	if kind == star_kind:
		star_id = id
	else:
		a.cd[i] = 24 + 14 * (arrivals % 3)
		a.fire_cd[i] = a.cd[i]
		a.invuln[i] = mini(a.invuln[i], 18)
	arena.landed(w, i, arrivals)
	arrivals += 1
