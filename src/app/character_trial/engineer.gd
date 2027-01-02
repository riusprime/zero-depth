class_name EngineerRig
extends RefCounted
## Workshop devices share power and placement rules. The controller supplies
## a different footprint and cadence per form.

const Wing := preload("drone_wing.gd")
const Tools := preload("workshop_tools.gd")
const STOCK := 2
const REFILL := 7 * SimTick.TICKS_PER_SECOND
const Routing := preload("routing.gd")
const Workshop := preload("workshop.gd")
const FORM := Workshop.Form
const PART := Workshop.Part
const REACH := 6.5
const CLOSE := 1.65
const RANGE := 6.0
const ARC_PERIOD := 48

const Device := preload("res://src/sim/abilities/workshop_device.gd")

var mastery := 0
var charges := STOCK
var tool_cd := 0
var tool_total := 0
var crane := false
var tool := {}
var drones: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var pickup_tick := -1000
var install_tick := -1000
var source := Vector2.ZERO
var dock := Vector2.ZERO
var form := FORM.PRESS
var drawing := false
var anchor := Vector2.ZERO
var held_from := -1
var focus := false
var aim := Vector2.ZERO
var upgrades := Workshop.new()
var dash_count := 0
var devices: Array[Device] = []
var cells: Array[Vector2] = []
var refill := [0, 0, 0]
var carrying := false
var nearby := -1
var target := Vector2.ZERO
var was_dashing := false


func reset(centre: Vector2) -> void:
	cells = [centre + Vector2(-2, 1.3), centre + Vector2(1, -3.4), centre + Vector2(5, 2.4)]


## Restore one charge at a time. Spending the second never resets the first.
func utility(w) -> void:
	if w.action_cd == 0 and charges < STOCK:
		charges += 1
		if charges < STOCK:
			w.action_cd = REFILL
	Tools.step(w, self)
	_cells(w)
	_wear(w)
	Wing.step(w, self)
	if Heat.stalled(w):
		_dash(w, false)


## A busy machine wears at a fixed rate even with rapid attacks, links
## or large packs. Empty swings and idle machines never start the clock.
func _wear(w) -> void:
	for i in range(devices.size() - 1, -1, -1):
		var u := devices[i]
		if w.tick > u.engaged_until or w.actors.size() <= 1:
			continue
		u.wear += 1
		if u.wear >= Device.PLATE_TIME:
			_chip(w, i, true)


func crossfire(w) -> void:
	for i in range(devices.size() - 1, -1, -1):
		if devices[i].in_crossfire(w):
			_chip(w, i)


func _chip(w, i: int, worn := false) -> void:
	var u := devices[i]
	u.wear = 0
	u.plates -= 1
	u.protected_until = w.tick + Device.HIT_GUARD
	if u.plates > 0:
		w.flash(u.pos, 0.87, &"plate_hit")
		if w.feedback != "HERO_RIG_LOST" or w.tick >= w.feedback_until:
			w.say("HERO_RIG_WEAR" if worn else "HERO_RIG_HIT", 150)
		return
	devices.remove_at(i)
	if nearby == i:
		nearby = -1
	elif nearby > i:
		nearby -= 1
	w.flash(u.pos, 1.18, &"machine_break")
	w.say("HERO_RIG_LOST", 135)


func _cells(w) -> void:
	var p: Vector2 = w.player_pos()
	var reach := Stats.reach(w, 1.05)
	if not carrying:
		for j in cells.size():
			if refill[j] <= w.tick and p.distance_to(cells[j]) <= reach and w.sees(p, cells[j]):
				carrying = true
				refill[j] = w.tick + 420
				pickup_tick = w.tick
				source = cells[j]
				w.flash(source, 0.6, &"cell_pick")
				break
	nearby = -1
	var closest := Stats.reach(w, CLOSE)
	for i in devices.size():
		var unit := devices[i]
		var d := p.distance_to(unit.pos)
		if d <= closest and not unit.powered and w.sees(p, unit.pos):
			nearby = i
			closest = d
	if not carrying or nearby < 0:
		return
	var installed := devices[nearby]
	installed.powered = true
	if installed.plates < Device.PLATES and w.feedback in ["HERO_RIG_HIT", "HERO_RIG_WEAR"]:
		w.feedback_until = w.tick
	installed.plates = Device.PLATES
	installed.wear = 0
	carrying = false
	install_tick = w.tick
	dock = installed.pos
	w.flash(dock, 1.0, &"cell_install", p)
	_lightning(w, installed, w.take_root())


## Barrier impacts and Dynamo can still energize a machine. Fixed machines
## keep their placement, even when the ram crosses them.
func _drive(w, u: Device) -> void:
	if u.landing >= 0:
		# Airburst an in-flight shell at its committed target.
		u.landing = w.tick
		u.burst_early = true
	if w.rank(PART.ECHO) >= 3 and u.echo_at >= 0:
		u.echo_at = w.tick
	u.driven = w.tick
	u.surge_until = w.tick + 20 + mastery
	u.manual = true
	u.next = w.tick
	w.flash(w.player_pos(), 0.085, &"drive", u.pos)
	match form:
		FORM.SAW:
			u.direction *= -1
			Routing.turn_child(w, u)
		FORM.MORTAR:
			u.salvo = true
		FORM.ROVER:
			u.end = aim


func _ram(w, unit: Device) -> void:
	var shield: Obb = w.skill.shield
	if shield == null or not w.skill.launched or unit.ram_id == w.skill.until:
		return
	var diff: Vector2 = unit.pos - w.skill.at
	if absf(diff.dot(shield.axis_u)) > 0.56 or absf(diff.dot(shield.axis_v)) > w.skill.WIDTH:
		return
	unit.ram_id = w.skill.until
	unit.charged_until = maxi(unit.charged_until, w.tick + 180)
	w.flash(unit.pos, 1.35, &"charge")
	_drive(w, unit)


## Bring deployed allies through the closing doors without refilling charges,
## plating or cooldowns. Old paths and shells must never cross the seal.
func recall(w: World, at: Vector2) -> void:
	drawing = false
	held_from = -1
	focus = false
	anchor = at
	for d in drones:
		d.pos = at
		d.launch = at
		d.goal = at
		d.due = -1
		d.rounds = 0
	for k in devices.size():
		var unit := devices[k]
		var offset := Kin.dir(4096 * k / devices.size()) * 0.94
		unit.pos = ForgottenEncounter.fit(w, at + offset, 0.47)
		unit.end = ForgottenEncounter.fit(w, unit.pos + Kin.dir(w.aim_angle) * 2.0, 0.47)
		unit.echo_at = -1
		unit.queued_echoes.clear()
		_cancel_path(unit)


func _cancel_path(unit: Device) -> void:
	unit.start = unit.pos
	unit.finish = unit.pos
	unit.active = false
	unit.direction = 1
	unit.landing = -1
	unit.chain_at = -1
	unit.chain_root = 0
	unit.root = 0
	unit.next_root = 0
	unit.split = {}
	unit.preview = {}
	unit.rail = Vector2.INF
	unit.used_rails.clear()
	unit.armed = false
	unit.surge_until = 0
	unit.salvo = false
	unit.manual = false


func configure(row: Array, kind := -1) -> void:
	if kind >= 0 and form != kind:
		form = kind
		upgrades.form = kind
		drawing = false
		held_from = -1
		focus = false
		for unit in devices:
			_cancel_path(unit)
			unit.next = 0
	upgrades.set_parts(row)
	if PART.COOLANT not in row:
		upgrades.patches.clear()
	mastery = row.size()
	while devices.size() > upgrades.capacity():
		devices.pop_front()
	for unit in devices:
		if PART.SPLITTER not in row:
			unit.split = {}
		if PART.JUNCTION not in row:
			unit.preview = {}
		unit.echo_at = -1
		unit.queued_echoes.clear()
		if PART.DYNAMO not in row:
			unit.charged_until = 0


func advance(w) -> void:
	target = w.destination(REACH)
	_workshop(w)


func _deploy(w) -> void:
	if devices.size() == upgrades.capacity():
		var old: Device = devices.pop_front()
		var replacement := Device.new(target)
		if PART.SALVAGE in upgrades.parts:
			replacement.powered = old.powered
			if w.rank(PART.SALVAGE) >= 3 and not devices.is_empty():
				var to: Vector2 = devices[0].pos
				if w.sees(old.pos, to):
					Routing._leg(w, self, old, old.pos, to, 0.68, 16, PART.SALVAGE)
			if w.burst(
				old.pos,
				3.8 if w.rank(PART.SALVAGE) >= 2 else 3.0,
				24,
				&"scrap",
				false,
				PART.SALVAGE
			):
				w.warm(4)
			upgrades.note(PART.SALVAGE, w.tick)
		devices.append(replacement)
	else:
		devices.append(Device.new(target))
		if devices.size() == 3:
			upgrades.note(PART.RACK, w.tick)


## A pass repairs one plate. Dynamo adds its attack on top of the repair.
func _dash(w, can_fire := true) -> void:
	if w.is_dashing() and not was_dashing:
		dash_count += 1
	was_dashing = w.is_dashing()
	if not was_dashing:
		return
	for unit in devices:
		if unit.dash_id == dash_count or unit.pos.distance_to(w.player_pos()) > 2.0:
			continue
		if w.sees(w.player_pos(), unit.pos):
			unit.dash_id = dash_count
			if unit.plates < Device.PLATES:
				unit.plates += 1
				w.flash(unit.pos, 0.96, &"plate_repair")
				if w.feedback in ["HERO_RIG_HIT", "HERO_RIG_WEAR"]:
					w.feedback_until = w.tick
			if not can_fire or PART.DYNAMO not in upgrades.parts:
				continue
			unit.charged_until = w.tick + (300 if w.rank(PART.DYNAMO) >= 2 else 240)
			if w.rank(PART.DYNAMO) >= 3:
				var idx := Workshop.link(w, devices, unit)
				if idx >= 0:
					devices[idx].charged_until = unit.charged_until
			if form == FORM.ROVER:
				_drive(w, unit)
			unit.next = w.tick
			unit.manual = true
			w.flash(unit.pos, 2.0, &"charge")
			upgrades.note(PART.DYNAMO, w.tick)


func _build(w, at: Vector2, to: Vector2) -> void:
	if charges <= 0:
		return
	for unit in devices:
		if unit.pos.distance_to(at) < 0.68:
			w.say("Leave space between machines")
			return
	target = at
	_deploy(w)
	if w.feedback == "HERO_RIG_LOST":
		w.feedback_until = w.tick
	var unit := devices.back() as Device
	unit.end = to
	unit.protected_until = w.tick + 2 * SimTick.TICKS_PER_SECOND
	charges -= 1
	if w.action_cd == 0:
		w.action_cd = REFILL
	w.cast_tick = w.tick
	w.flash(at, 0.75, &"spark")


func _controls(w) -> void:
	var held: bool = (w.order.held & InputFrame.PRIMARY) != 0
	aim = w.player_pos() + Kin.dir(w.aim_angle) * clampf(w.aim_dist_cm * 0.01, 0.65, 11.0)
	match form:
		Workshop.BASE, FORM.PRESS, FORM.MORTAR, FORM.MINE:
			if w.attack_pressed():
				_build(w, target, target)
		FORM.SAW:
			if w.attack_pressed() and charges > 0:
				drawing = true
				anchor = target
			if drawing:
				var drag := anchor.move_toward(aim, 7.5)
				var to: Vector2 = w.clip_path(anchor, drag, 0.12)
				if not held:
					drawing = false
					if anchor.distance_to(to) < 0.85:
						# A tap lays a lane from the player to the chosen point.
						_build(w, target, w.player_pos())
					else:
						_build(w, anchor, to)
				else:
					target = to
		FORM.PRISM, FORM.ROVER:
			if w.attack_pressed():
				held_from = w.tick
				anchor = target
			focus = held and held_from >= 0 and w.tick - held_from >= 9
			if focus and devices.is_empty() and w.tick - held_from == 9:
				_build(w, anchor, anchor)
			if not held and held_from >= 0:
				if w.tick - held_from < 9:
					_build(w, anchor, anchor)
				held_from = -1


func _shape(w, unit: Device) -> void:
	unit.active = true
	match form:
		Workshop.BASE:
			_sentry(w, unit)
		FORM.PRESS:
			unit.start = unit.pos
			unit.finish = unit.pos
		FORM.SAW:
			if unit.next_root > 0 and w.tick >= unit.next_root:
				unit.root = 0
				unit.next_root = 0
			Routing.saw(w, self, unit)
		FORM.PRISM:
			unit.start = unit.pos
			unit.finish = w.clip_path(unit.pos, unit.pos.move_toward(aim, 10.5), 0.065)
			unit.active = focus or unit.manual
		FORM.MORTAR:
			_mortar(w, unit)
		FORM.MINE:
			_mine(w, unit)
		FORM.ROVER:
			_rover(w, unit)


## No form equipped. Each sentry turns to one visible enemy and fires a
## rivet. A manual shot aims at the cursor. Only the small impact can splash.
func _sentry(w, u: Device) -> void:
	u.active = false
	if w.tick < u.next:
		return
	var prey := _prey(w, u.pos, 6.0)
	if prey < 0 and not u.manual:
		return
	var point: Vector2 = (
		w.clip_path(u.pos, u.pos.move_toward(aim, 6.0), 0.05) if u.manual else w.actors.pos(prey)
	)
	u.start = point
	u.finish = point
	u.active = true
	w.flash(u.pos, 0.09, &"sentry_shot", point)


func _prey(w, at: Vector2, r: float) -> int:
	var found := -1
	for i in w.enemies_near(at, r):
		var pos: Vector2 = w.actors.pos(i)
		if w.actors.dead[i] or w.actors.invuln[i] > 0:
			continue
		var distance := at.distance_to(pos)
		if distance <= r and w.sees(at, pos):
			r = distance
			found = i
	return found


## Shells commit to a point for the whole flight. An aimed shot can
## lead a moving pack, or a ram can keep it inside the landing circle.
func _mortar(w, u: Device) -> void:
	u.active = false
	if u.landing >= 0:
		if w.tick >= u.landing:
			u.landing = -1
			u.active = true
		return
	if u.next > w.tick:
		return
	var prey := _prey(w, u.pos, 10.5)
	if prey < 0 and not u.manual:
		return
	u.start = u.pos.move_toward(aim, 10.5) if u.manual else w.actors.pos(prey)
	u.finish = u.start
	u.root = w.begin_attack(Workshop.POWER[FORM.MORTAR])
	u.landing = w.tick + 24
	u.manual = false


func _mine(w, u: Device) -> void:
	u.start = u.pos
	u.finish = u.pos
	u.armed = w.tick >= u.next
	var wire := u.armed and u.chain_at < 0 and Routing.trip(w, self, u)
	u.active = (
		u.armed
		and (
			u.manual
			or (u.chain_at >= 0 and w.tick >= u.chain_at)
			or (u.chain_at < 0 and (_prey(w, u.pos, 1.48) >= 0 or wire))
		)
	)
	if not u.active:
		return
	u.armed = false
	u.root = u.chain_root if u.chain_root > 0 else w.begin_attack(Workshop.POWER[FORM.MINE])
	u.chain_at = -1
	var linked := Workshop.link(w, devices, u) if wire else -1
	for other in devices:
		if (
			other != u
			and other.next <= w.tick
			and other.chain_at < 0
			and (u.pos.distance_to(other.pos) <= 5.0 or (linked >= 0 and devices[linked] == other))
			and w.sees(u.pos, other.pos)
		):
			other.chain_at = w.tick + 9
			other.chain_root = u.root


func _rover(w, u: Device) -> void:
	var prey := _prey(w, u.pos, 6.0)
	var goal: Vector2 = w.player_pos()
	if u.surge_until > w.tick:
		goal = u.end
	elif focus:
		goal = aim
	elif prey >= 0:
		goal = w.actors.pos(prey)
	if u.pos.distance_to(w.player_pos()) > 13.0:
		u.pos = w.player_pos()
	goal = Routing.bank(w, self, u, goal)
	u.end = goal
	var speed := 0.34 if u.surge_until > w.tick else (0.165 if focus else 0.09)
	speed *= Stats.move_permille(w) * 0.001
	u.pos = w.clip_path(u.pos, u.pos.move_toward(goal, speed), 0.17)
	u.start = u.pos
	u.finish = u.pos
	u.active = u.manual or _prey(w, u.pos, 1.6) >= 0


func _workshop(w) -> void:
	upgrades.tick(w)
	_controls(w)
	_dash(w)
	var prism_root := 0
	for unit in devices:
		_ram(w, unit)
		while unit.echo_at >= 0 and w.tick >= unit.echo_at:
			if upgrades.slam(w, devices, unit, true):
				unit.engaged_until = w.tick + 2 * SimTick.TICKS_PER_SECOND
			unit.advance_echo()
		_shape(w, unit)
		if unit.next > w.tick or not unit.active:
			continue
		var boosted: bool = unit.manual or unit.salvo or w.tick < unit.surge_until
		if form == FORM.PRISM:
			if prism_root == 0:
				prism_root = w.begin_attack(Workshop.POWER[form])
			unit.root = prism_root
		elif form not in [FORM.MORTAR, FORM.MINE, FORM.SAW]:
			unit.root = w.begin_attack(Workshop.POWER[form])
		unit.centered = false
		var fired := upgrades.slam(w, devices, unit, false, boosted)
		fired = Routing.impact(w, self, unit, boosted) or fired
		unit.chain_root = 0
		unit.salvo = false
		unit.manual = false
		if form == FORM.SAW:
			unit.start = unit.finish
		var period := upgrades.period() - (6 if unit.centered else 0)
		if boosted and form in [FORM.SAW, FORM.ROVER, FORM.PRISM]:
			period = maxi(5, period / 2)
		unit.next = w.tick + Stats.auto_period(w, period)
		if unit.live(w.tick):
			fired = _lightning(w, unit, unit.root, period) or fired
		if fired:
			unit.engaged_until = w.tick + 2 * SimTick.TICKS_PER_SECOND
			w.warm(3 if form == FORM.PRESS else 1)
		unit.fired = w.tick


func _lightning(w, unit: Device, root: int, base_period := 0) -> bool:
	if w.tick < unit.arc_tick:
		return false
	var found := _prey(w, unit.pos, RANGE)
	if found < 0:
		return false
	w.flash(unit.pos, 0.18, &"arc", w.actors.pos(found))
	var delay := Stats.auto_period(w, ARC_PERIOD)
	if base_period > 0:
		# Powered arcs ride machine attacks. Rounding the two clocks independently
		# could make a faster Prism wait five pulses instead of four (45 vs 4 × 11).
		var pulses := (ARC_PERIOD + base_period - 1) / base_period
		delay = mini(delay, pulses * (unit.next - w.tick))
	unit.arc_tick = w.tick + delay
	return w.strike(found, 9, unit.pos, root, -1, true)
