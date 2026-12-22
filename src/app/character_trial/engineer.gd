class_name EngineerRig
extends RefCounted
## Workshop devices share power and placement rules. The controller supplies
## a different footprint and cadence per form.

const Routing := preload("routing.gd")
const Workshop := preload("workshop.gd")
const FORM := Workshop.Form
const PART := Workshop.Part
const REACH := 6.5
const CLOSE := 1.65
const RANGE := 6.0

const Device := preload("workshop_device.gd")

var mastery := 0
var order_cd := 0
var order_total := 48
var windup := 0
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
var socket := -1
var target := Vector2.ZERO
var was_dashing := false


func reset(centre: Vector2) -> void:
	cells = [centre + Vector2(-2, 1.3), centre + Vector2(1, -3.4), centre + Vector2(5, 2.4)]


func _near(w) -> void:
	var p: Vector2 = w.player_pos()
	nearby = -1
	socket = -1
	var best := CLOSE
	for i in devices.size():
		var d := p.distance_to(devices[i].pos)
		if d <= best and w.sees(p, devices[i].pos):
			nearby = i
			best = d
	for j in cells.size():
		if refill[j] <= w.tick and p.distance_to(cells[j]) <= CLOSE and w.sees(p, cells[j]):
			socket = j
			break


func prompt() -> String:
	if carrying:
		if nearby >= 0 and not devices[nearby].powered:
			return "E    Install cell"
		return "Carrying cell    /    Move to an unpowered machine"
	if socket >= 0:
		return "E    Take power cell"
	if nearby >= 0:
		return "E    Fire machine"
	return "Find a glowing cell   •   E to collect"


func _interact(w) -> void:
	if socket >= 0 and not carrying:
		carrying = true
		refill[socket] = w.tick + 420
		w.flash(cells[socket], 0.75, &"spark")
	elif nearby >= 0:
		var unit := devices[nearby]
		if carrying and not unit.powered:
			unit.powered = true
			carrying = false
			w.cast_tick = w.tick
			w.flash(unit.pos, 1.35, &"spark")
			_drive(w, unit)
		elif w.tick - unit.driven >= 20:
			_drive(w, unit)
	elif not devices.is_empty():
		_command(w)
	else:
		w.say(prompt())


## Each command changes the next attack's footprint. A remote command is
## shared by the whole workshop. Touching a machine bypasses that timer.
func _command(w) -> void:
	if order_cd > 0 or devices.is_empty():
		return
	order_total = Stats.period(w, 48 - mastery * 3)
	order_cd = order_total
	w.cast_tick = w.tick
	for unit in devices:
		_drive(w, unit)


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
		FORM.PRESS, FORM.MINE:
			var old := u.pos
			u.pos = w.clip_path(old, old.move_toward(aim, 2.1 if form == FORM.PRESS else 3.2), 0.23)
			w.flash(old, 0.26, &"drive", u.pos)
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


func configure(row: Array, kind := -1) -> void:
	if kind >= 0 and form != kind:
		form = kind
		upgrades.form = kind
		drawing = false
		held_from = -1
		focus = false
		for unit in devices:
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
	_near(w)
	_workshop(w)
	_near(w)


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


func _dynamo(w) -> void:
	if w.is_dashing() and not was_dashing:
		dash_count += 1
	was_dashing = w.is_dashing()
	if not was_dashing or PART.DYNAMO not in upgrades.parts:
		return
	for unit in devices:
		if unit.dash_id == dash_count or unit.pos.distance_to(w.player_pos()) > 2.0:
			continue
		if w.sees(w.player_pos(), unit.pos):
			unit.dash_id = dash_count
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
	if w.action_cd > 0:
		return
	for unit in devices:
		if unit.pos.distance_to(at) < 0.68:
			w.say("Leave space between machines")
			return
	target = at
	_deploy(w)
	var unit := devices.back() as Device
	unit.end = to
	w.action_cd = Stats.period(w, 20 if form == FORM.MINE else 36)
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
			if w.attack_pressed() and w.action_cd == 0:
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
			if focus and devices.is_empty():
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
	w.flash(u.pos, 0.09, &"rivet", point)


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
	u.pos = w.clip_path(u.pos, u.pos.move_toward(goal, speed), 0.17)
	u.start = u.pos
	u.finish = u.pos
	u.active = u.manual or _prey(w, u.pos, 1.6) >= 0


func _workshop(w) -> void:
	upgrades.tick(w)
	order_cd = maxi(0, order_cd - 1)
	_controls(w)
	_near(w)
	if w.order.pressed & InputFrame.INTERACT:
		_interact(w)
	windup = windup + 1 if w.attacking() and not drawing else 0
	if windup >= 14:
		_command(w)
	_dynamo(w)
	var prism_root := 0
	for unit in devices:
		_ram(w, unit)
		while unit.echo_at >= 0 and w.tick >= unit.echo_at:
			upgrades.slam(w, devices, unit, true)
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
		if unit.live(w.tick) and w.tick >= unit.arc_tick:
			var found := -1
			var best := RANGE
			for i in w.enemies_near(unit.pos, RANGE):
				var pos: Vector2 = w.actors.pos(i)
				var d := pos.distance_to(unit.pos)
				if d <= best and w.sees(unit.pos, pos):
					best = d
					found = i
			if found >= 0:
				var enemy: Vector2 = w.actors.pos(found)
				w.flash(unit.pos, 0.24, &"arc", enemy)
				fired = w.strike(found, 9, unit.pos, unit.root, -1, true) or fired
				unit.arc_tick = w.tick + 48
		if fired:
			w.warm(3 if form == FORM.PRESS else 1)
		unit.fired = w.tick
		var period := upgrades.period() - (6 if unit.centered else 0)
		if boosted and form in [FORM.SAW, FORM.ROVER, FORM.PRISM]:
			period = maxi(5, period / 2)
		unit.next = w.tick + Stats.period(w, period)
