class_name SummonerPack
extends RefCounted
## Two independent hunters. Store stable actor IDs, since the actor store
## compacts whenever a prey dies. Every order preserves the next bite time.

enum Form { HUNTERS, STAMPEDE, MOONWHEEL, WARDENS, AMBUSH, PROCESSION }
enum Rune { THREAD, TRAIL, ECHO, REINS, LANTERNS, WIDE, BROOD, SCENT }
const PAYLOADS := [Rune.THREAD, Rune.TRAIL, Rune.ECHO, Rune.REINS, Rune.LANTERNS, Rune.BROOD]
const Swarm := preload("brood.gd")
const FORMS := ["Hunters", "Stampede", "Moonwheel", "Wardens", "Ambush", "Procession"]
const DESCRIPTIONS := [
	"Click a target per spirit. Focus both or split the pack.",
	"Hold to send the pair through foes. Move to bend their return.",
	"Steer a pulsing orbit. Release to circle yourself.",
	"Click to post each guardian. Their expanding rings hit enemies as they pass.",
	"Hold to flank a spot, then release to close both spirits on the pack.",
	"Walk to leave a spirit train. Hold to lash both followers toward your aim."
]
const NAMES := [
	"Soul thread",
	"Ghost trail",
	"Echo pack",
	"Reins",
	"Lanterns",
	"Wide formation",
	"Brood",
	"Blood Scent"
]
const INFO := [
	"A cutting thread joins your spirits. Split them to stretch it through enemies.",
	"Moving spirits leave pools of ghost fire that burn for one second.",
	"Two phantoms repeat the path 0.4 s later. They inherit earlier hit effects.",
	"Each spirit trails a cutting line back to you. Move to sweep it across foes.",
	"Each spirit gains a little orbiting flame. Sweep its outer edge across targets.",
	"Spread the charge, widen the orbit or make hunters circle between bites.",
	"Two spiderlings perform smaller attacks. Recall cuts them back through the pack.",
	"Mark separate prey. Your hunting hound and followers pursue them and change targets on a kill."
]
const COLORS := [
	"#66EEDD", "#FFAACE", "#B0AAFF", "#F8D47B", "#FF9868", "#8CD9FF", "#CA82FF", "#FF776D"
]
const LABELS := ["LINK", "TRAIL", "REPEAT", "TETHER", "ORBIT", "PATH", "HATCH", "HUNT"]
const BASE := 6  # Unmodified attack. Indices 0 through 5 belong to form cards.
const DELAY := 24

const REACH := 12.0
const BITE_TICKS := 36
const RETURN := 15

const Host := preload("spirit_host.gd")
const RECALL_TIME := 180
const Spirit := preload("bound_spirit.gd")

var pair: Array[Spirit] = [Spirit.new(), Spirit.new()]
var form := Form.HUNTERS
var post := 0
var trail := PackedVector2Array()
var pouncing := false
var closing := false
var last_order := 0
var parts: Array[int] = []
var centre := Vector2.ZERO
var flight := 0
var outbound: Array[Vector2] = []
var history: Array[Dictionary] = []
var past := {}
var embers: Array[Dictionary] = []
var contact := {}
var lines: Array[Dictionary] = []
var lanterns: Array[Dictionary] = []
var host: Array[Dictionary] = []
var recall_cd := 0
var recall_total := RECALL_TIME
var guard_until := 0
var guard_next := 0
var guard_pos := Vector2.ZERO
var guard_target := -1
var guard_velocity := Vector2.ZERO
var guard_face := 0
var heat_until := 0
var returning := 0
var aimed := -1
var cycle := 0
var next_cycle := 0
var wheel_angle := 0
var brood: Array[Dictionary] = []
var marks := [-1, -1]
var expires := [0, 0]
var transfers := [0, 0]
var swapped := false
var last_snap := -100
var detached: Array[Dictionary] = []


func configure(kind: int, row: Array, origin: Vector2, levels := 0, depth := 1) -> void:
	parts.assign(row)
	brood.clear()
	detached.clear()
	marks = [-1, -1]
	Host.bind_pack(host, Host.roster(parts, levels, depth), origin)
	lines.clear()
	lanterns.clear()
	history.clear()
	past.clear()
	embers.clear()
	if kind == form:
		return
	form = kind
	cycle = 0
	next_cycle = 0
	wheel_angle = 0
	last_order = 0
	post = 0
	pouncing = false
	closing = false
	trail.clear()
	flight = 0
	returning = 0
	aimed = -1
	for s in pair:
		s.target = -1
	reset(origin)


func reset(pos: Vector2) -> void:
	centre = pos
	for s in pair:
		s.pos = pos
		s.posted = false
		s.ripple = 0
		s.wave_hits.clear()


func bank() -> int:
	return pair[0].charge + pair[1].charge


## Full stick travel should reach the same point as a distant mouse command.
func order_reach() -> float:
	match form:
		Form.HUNTERS:
			return REACH
		Form.MOONWHEEL:
			return 6.6
		Form.WARDENS, Form.STAMPEDE:
			return 9.0
		_:
			return 8.5


func _choose(w: World) -> int:
	var origin := w.player_pos()
	var aim := Kin.dir(w.aim_angle)
	var best := INF
	var id := -1
	for i in w.enemies_near(origin, REACH):
		var offset := w.actors.pos(i) - origin
		var distance := offset.length()
		var along := aim.dot(offset)
		var side := absf(aim.cross(offset))
		if distance > 1.25 and (along < 0 or side > 0.6 + along * 0.39):
			continue
		var score := side + absf(distance - w.aim_dist_cm * 0.01) * 0.31
		if along < 0:
			score += 1.0
		if score < best and w.sees(origin, w.actors.pos(i)):
			best = score
			id = w.actors.ids[i]
	return id


func _send(w) -> void:
	if aimed == -1:
		w.say("Aim at a visible enemy")
		return
	var chosen: Spirit
	for s in pair:
		if s.target == aimed:
			continue
		if chosen == null:
			chosen = s
		elif s.target < 0:
			if chosen.target >= 0 or chosen.charge > s.charge:
				chosen = s
		elif chosen.target >= 0 and chosen.sent > s.sent:
			chosen = s
	if chosen == null:
		return
	chosen.sent = w.tick
	chosen.target = aimed
	chosen.fresh = true
	w.flash(chosen.pos, 0.38, &"bite")
	w.action_cd = 5


func _begin_recall(w) -> void:
	recall_cd = maxi(0, recall_cd - 1)
	if w.order.pressed & InputFrame.INTERACT and returning == 0 and recall_cd == 0:
		recall_total = maxi(RETURN + 1, Stats.cooldown(w, RECALL_TIME - bank() * 18))
		recall_cd = recall_total
		returning = RETURN
		last_order = 0
		cycle = 0
		next_cycle = 0
		flight = 0
		w.cast_tick = w.tick
		if w.rank(Rune.TRAIL) >= 3:
			for pool in embers:
				_cut(w, pool.pos, pool.pos, 0.82, 7, 82, RETURN, Rune.TRAIL)
		if w.rank(Rune.ECHO) >= 3:
			for frame in history:
				_weave(w, frame, true)
			history.clear()
		for s in pair:
			s.target = -1
			s.homeward = s.pos
			s.posted = false
			s.ripple = 0
		pouncing = false
		closing = false
		trail.clear()


func cool(w) -> void:
	Host.guard(w, self)
	_begin_recall(w)
	if returning > 0:
		Swarm.recall(w, self)
		_recall(w)


func advance(w) -> void:
	lines.clear()
	lanterns.clear()
	aimed = _choose(w) if form == Form.HUNTERS else -1
	while not embers.is_empty() and embers[0].end <= w.tick:
		embers.pop_front()
	# The contact dictionary remains the saved source of truth. Recompute
	# the earliest deadline on a due tick and on the first step after a load.
	if not contact.is_empty() and w.tick >= int(w.step_cache.get(&"contact_due", 0)):
		var deadline := 0
		for key in contact.keys():
			var expiry: int = contact[key]
			if expiry <= w.tick:
				contact.erase(key)
			elif deadline == 0 or expiry < deadline:
				deadline = expiry
		w.step_cache[&"contact_due"] = deadline
	_begin_recall(w)
	var before: int = w.hits
	var charge_before := bank()
	if Rune.SCENT in parts:
		Swarm.refresh_marks(w, self)
	Host.march(w, self)
	if returning > 0:
		Swarm.recall(w, self)
		_recall(w)
		return
	match form:
		BASE:
			_guide(w)
		Form.HUNTERS:
			if w.attack_pressed() and w.action_cd == 0:
				_send(w)
			if (pair[0].target >= 0 or pair[1].target >= 0) and w.tick >= next_cycle:
				_start(w, 9, BITE_TICKS)
			for i in 2:
				_hunt(w, pair[i], i)
		Form.STAMPEDE:
			_stampede(w)
		Form.MOONWHEEL:
			_wheel(w)
		Form.WARDENS:
			_wardens(w)
		Form.AMBUSH:
			_ambush(w)
		Form.PROCESSION:
			_procession(w)
	var active: bool = (
		(form == BASE and w.tick < last_order)
		or form in [Form.MOONWHEEL, Form.PROCESSION]
		or flight > 0
		or pouncing
		or closing
	)
	for s in pair:
		active = active or s.target >= 0 or s.posted
	# One heat clock for the entire formation. Unattended attacks keep it
	# running briefly, while idle orbits and a passive entourage can cool.
	var directing: bool = w.attacking() and form != Form.HUNTERS
	if directing or flight > 0 or closing or pouncing or w.tick < heat_until:
		Heat.fire_tick(w)
	var frame := {"a": pair[0].pos, "b": pair[1].pos, "live": active}
	_weave(w, frame, false)
	if Rune.BROOD in parts:
		Swarm.advance(w, self)
	if Rune.LANTERNS in parts and w.rank(Rune.LANTERNS) >= 3:
		Swarm.shoot(w, self)
	if Rune.REINS in parts and w.rank(Rune.REINS) >= 3 and w.skill.swapped and not swapped:
		for s in pair:
			_cut(w, w.player_pos(), s.pos, 0.5, 9, 81, 12, Rune.REINS)
	swapped = w.skill.swapped
	if Rune.ECHO in parts:
		history.append(frame)
		if history.size() > DELAY + (8 if w.rank(Rune.ECHO) >= 2 else 0):
			past = history.pop_front()
			_weave(w, past, true)
	for pool in embers:
		_cut(w, pool.pos, pool.pos, 0.64, 4, 6, 20, Rune.TRAIL)
	# Weaves, guardian waves and lesser spirits also feed the shared bank.
	if w.hits > before and bank() == charge_before and bank() < 6:
		_fill(pair[0] if pair[0].charge <= pair[1].charge else pair[1], w.tick)


func _start(w, power: int, period: int) -> void:
	cycle = w.begin_attack(power)
	next_cycle = w.tick + Stats.period(w, period)
	if Rune.BROOD in parts:
		Swarm.hatch(w, self)
	if Rune.LANTERNS in parts and w.rank(Rune.LANTERNS) >= 3:
		var dest: Vector2 = w.destination(7.5)
		detached.append({"a": pair[0].pos, "b": dest, "age": 0})


## A tap sends both spirits to the marked point. Hold to guide them and
## release to call them home. Only the Hunters card lets them pursue alone.
func _guide(w) -> void:
	var hero: Vector2 = w.player_pos()
	if w.attacking():
		if w.tick >= last_order:
			w.cast_tick = w.tick
			last_order = w.tick + 26
		else:
			last_order = maxi(last_order, w.tick + 3)
		centre = w.destination(order_reach())
	var live: bool = w.tick < last_order
	if live and w.tick >= next_cycle:
		_start(w, 6, 26)
	var side := (centre - hero).normalized().orthogonal()
	for k in 2:
		var s := pair[k]
		var sign_side := 1.0 if k == 0 else -1.0
		var goal := hero + Vector2(0.61, 0.61) * sign_side
		if live:
			var width := (1.12 if w.rank(Rune.WIDE) >= 2 else 0.76) if Rune.WIDE in parts else 0.36
			if not w.attacking() and w.rank(Rune.WIDE) >= 3:
				width = 0.25
			goal = w.clip_path(centre, centre + side * width * sign_side, 0.12)
		var prev := s.pos
		s.pos = s.pos.move_toward(goal, 0.45)
		if live and w.sees(hero, s.pos) and _cut(w, prev, s.pos, 0.70, 6, k, 30):
			_charge(w, s)


func _recall(w) -> void:
	returning -= 1
	for i in 2:
		var s := pair[i]
		var before := s.pos
		s.pos = s.homeward.lerp(w.player_pos(), 1.0 - float(returning) / RETURN)
		if w.sees(before, s.pos):
			_cut(w, before, s.pos, 0.55, 5 + bank(), 26 + i, RETURN + 1)
	if returning > 0:
		return
	centre = w.player_pos()
	var full := bank() == 6
	if full:
		guard_until = w.tick + 300
		guard_next = w.tick + 32
		guard_pos = centre
		guard_target = -1
		guard_velocity = Vector2.ZERO
		guard_face = w.aim_angle
	var power := 78 if full else 9 + bank() * 7
	var radius := Stats.area(w, 3.65 if full else 2.0 + bank() * 0.16)
	w.burst(centre, radius, power, &"guardian" if full else &"recall", true)
	for s in pair:
		s.charge = 0
	history.clear()
	past.clear()


func _stampede(w) -> void:
	var hero: Vector2 = w.player_pos()
	if flight == 0 and w.action_cd == 0 and w.attacking():
		flight = 1
		_start(w, 9, 52)
		outbound.clear()
		w.action_cd = Stats.period(w, 52)
		w.cast_tick = w.tick
		var forward := Kin.dir(w.aim_angle)
		for i in 2:
			var side := (
				forward.orthogonal()
				* ((1.96 if w.rank(Rune.WIDE) >= 2 else 1.54) if Rune.WIDE in parts else 0.54)
				* (1 if i == 0 else -1)
			)
			pair[i].pos = w.clip_path(hero, hero + side, 0.14)
			outbound.append(w.clip_path(pair[i].pos, pair[i].pos + forward * order_reach(), 0.14))
	var arrived := true
	for i in 2:
		var s := pair[i]
		var goal := hero if flight != 1 else outbound[i]
		if flight == 1 and w.rank(Rune.WIDE) >= 3 and not w.attacking():
			goal = (outbound[0] + outbound[1]) * 0.5
		var before := s.pos
		s.pos = s.pos.move_toward(goal, 0.44)
		arrived = arrived and s.pos.is_equal_approx(goal)
		if flight > 0 and w.sees(before, s.pos):
			if _cut(w, before, s.pos, 0.56, 9, i + flight * 2, 36):
				_charge(w, s)
	if arrived:
		flight = 2 if flight == 1 else 0
	if flight == 0:
		for i in 2:
			pair[i].pos = hero + Vector2(0.55, 0.55) * (1 if i == 0 else -1)


func orbit_radius(w = null) -> float:
	if w != null and w.rank(Rune.WIDE) >= 2:
		return 1.28 if w.rank(Rune.WIDE) >= 3 and not w.attacking() else 3.04
	return 2.6 if Rune.WIDE in parts else 1.58


func _wheel(w) -> void:
	var goal: Vector2 = w.destination(order_reach()) if w.attacking() else w.player_pos()
	centre = centre.move_toward(goal, 0.24)
	# With the cursor right on a target the orbit can miss forever. Pulse its
	# core once per half-turn, including inside the wider formation.
	var span := orbit_radius(w)
	wheel_angle = (wheel_angle + roundi(2048.0 / Stats.period(w, 37))) % 4096
	if w.tick >= next_cycle and w.sees(w.player_pos(), centre):
		_start(w, 8, 37)
		var radius := span - 0.59
		w.flash(centre, Stats.area(w, radius), &"ward")
		if _cut(w, centre, centre, radius, 4, 30, 30):
			_charge(w, pair[(w.tick / 37) % 2])
	for i in 2:
		var s := pair[i]
		var radial := Kin.dir(wheel_angle + 2048 * i) * span
		s.pos = w.clip_path(centre, centre + radial, 0.16)
		if _cut(w, s.pos, s.pos, 0.68, 8, i, 20):
			_charge(w, s)


func _fill(s: Spirit, tick: int) -> void:
	var recipient := s if s.charge < 3 else (pair[1] if s == pair[0] else pair[0])
	recipient.charge = mini(3, recipient.charge + 1)
	s.hit = tick


func _charge(w, s: Spirit) -> void:
	_fill(s, w.tick)
	heat_until = maxi(heat_until, w.tick + clampi(next_cycle - w.tick, 24, 55))


## A contact can hit several foes, but each foe can be struck only once
## per lane and interval. IDs survive the actor array compacting on death.
func _cut(
	w, a: Vector2, b: Vector2, r: float, power: int, lane: int, gap: int, part := -1, copy := false
) -> bool:
	r = Stats.area(w, r)
	var actors: ActorStore = w.actors
	var hit := false
	var leader := part < 0 and (lane <= 5 or lane in [16, 17, 18, 19, 20, 21, 22, 23, 30])
	var primary := leader and cycle > 0 and lane not in [16, 17]
	if form == Form.PROCESSION and lane in [20, 21]:
		primary = primary and w.tick < next_cycle and a != b
	var root: int = cycle if primary else w.take_root()
	if primary and (form != Form.MOONWHEEL or w.tick < next_cycle):
		w.trace(root, a, b, r, power, lane)
	var end := actors.size()
	var candidates: PackedInt32Array = w.contact_candidates(a, b, r)
	var cursor := 0
	var next := -1
	while next < end:
		var i: int
		if next < 0:
			if cursor == candidates.size():
				break
			i = candidates[cursor]
			cursor += 1
		else:
			i = next
			next += 1
		var key := actors.ids[i] * 128 + lane
		if contact.has(key) or actors.dead[i]:
			continue
		var pos := actors.pos(i)
		var origin := a if a == b else Geometry2D.get_closest_point_to_segment(pos, a, b)
		if origin.distance_to(pos) > r + actors.radius[i] or not w.sees(origin, pos):
			continue
		# A strike can trigger secondary hits. Check every later actor in
		# its live position, even when the initial contact was blocked.
		next = i + 1
		if w.strike(i, power, a, root, part, copy or not primary):
			if leader and Rune.SCENT in parts:
				Swarm.tag(w, self, i, lane % 2)
			hit = true
			var expiry: int = w.tick + Stats.period(w, gap)
			contact[key] = expiry
			if contact.size() == 1 or expiry < int(w.step_cache.get(&"contact_due", 0)):
				w.step_cache[&"contact_due"] = expiry
			w.flash(pos, 0.44, &"bite")
	return hit


func threaded(echo: bool) -> bool:
	return _has(Rune.THREAD, echo)


func _has(id: int, echo: bool) -> bool:
	return id in parts and (not echo or parts.find(id) < parts.find(Rune.ECHO))


func _thread(w, a: Vector2, b: Vector2, echo: bool, tether: bool) -> void:
	if not w.sees(a, b):
		return
	var lane := 11 if tether else 9
	var part := Rune.REINS if tether else Rune.THREAD
	var power := 4 if tether else 7
	if echo:
		part = Rune.ECHO
		power = ceili(power * 0.5)
	var points := [a, b]
	if not tether and w.rank(Rune.THREAD) >= 2:
		var idx := Host.nearest(w, (a + b) * 0.5, 1.3)
		if idx > 0 and w.sees(a, w.actors.pos(idx)) and w.sees(b, w.actors.pos(idx)):
			points.insert(1, w.actors.pos(idx))
	for j in range(1, points.size()):
		Swarm.link(w, self, points[j - 1], points[j], echo, tether)
		_cut(
			w,
			points[j - 1],
			points[j],
			0.35 if tether and w.rank(Rune.REINS) >= 2 else 0.22,
			power,
			lane + int(echo),
			22,
			part,
			echo
		)


func _orbit(w, origin: Vector2, echo: bool, side: int) -> void:
	var angle: int = (w.tick - (DELAY if echo else 0)) * 126 + side * 2048
	var at: Vector2 = w.clip_path(
		origin, origin + Kin.dir(angle) * (1.4 if w.rank(Rune.LANTERNS) >= 2 else 1.05), 0.1
	)
	lanterns.append({"at": at, "origin": origin, "echo": echo})
	_cut(
		w,
		at,
		at,
		0.38,
		3 if echo else 6,
		13 + int(echo),
		16,
		Rune.ECHO if echo else Rune.LANTERNS,
		echo
	)


func _weave(w, frame: Dictionary, echo: bool) -> void:
	if not frame.live:
		return
	if echo:
		_cut(w, frame.a, frame.a, 0.56, 5, 7, 24, Rune.ECHO, true)
		_cut(w, frame.b, frame.b, 0.56, 5, 8, 24, Rune.ECHO, true)
	if threaded(echo):
		_thread(w, frame.a, frame.b, echo, false)
	if _has(Rune.REINS, echo):
		_thread(w, w.player_pos(), frame.a, echo, true)
		_thread(w, w.player_pos(), frame.b, echo, true)
	if _has(Rune.LANTERNS, echo):
		_orbit(w, frame.a, echo, 0)
		_orbit(w, frame.b, echo, 1)
	if _has(Rune.TRAIL, echo) and w.tick % 9 == 0:
		for point: Vector2 in [frame.a, frame.b]:
			if not embers.any(func(e): return e.pos.distance_to(point) < 0.48):
				embers.append(
					{"pos": point, "end": w.tick + (90 if w.rank(Rune.TRAIL) >= 2 else 60)}
				)


func _hunt(w, s: Spirit, index: int) -> void:
	var a: ActorStore = w.actors
	var i := a.index_of(s.target) if s.target >= 0 else -1
	var side := 1.0 if index == 0 else -1.0
	var home: Vector2 = w.player_pos() + Vector2(0.61, 0.61) * side
	if i < 1 or a.dead[i] or a.pos(i).distance_to(w.player_pos()) > REACH + 3.0:
		s.target = -1
		s.pos = s.pos.move_toward(home, 0.27)
		return
	var prey := a.pos(i)
	var offset := Vector2(0.7, 0.7) * side * (a.radius[i] + 0.22)
	if not w.sees(s.pos, prey):
		s.pos = s.pos.move_toward(home, 0.29)
		if not w.sees(w.player_pos(), prey):
			s.target = -1
		return
	if Rune.WIDE in parts and w.tick + 6 < s.next_bite and (w.rank(Rune.WIDE) < 3 or w.attacking()):
		offset = (
			Kin.dir(w.tick * 65 + index * 2048)
			* (a.radius[i] + (1.55 if w.rank(Rune.WIDE) >= 2 else 1.1))
		)
		offset = w.clip_path(prey, prey + offset, 0.12) - prey
	var goal := prey + offset * (0.32 if w.tick >= s.next_bite else 1.0)
	s.pos = s.pos.move_toward(goal, 0.36)
	if w.tick < s.next_bite or s.pos.distance_to(prey) > a.radius[i] + 0.29:
		return
	if cycle == 0:
		_start(w, 9, BITE_TICKS)
	w.trace(cycle, s.pos, prey, 0.56, 9, index)
	if w.strike(i, 9, s.pos, cycle):
		if Rune.SCENT in parts:
			Swarm.tag(w, self, i, index)
		if s.fresh and not BossAi.is_boss_kind(a.kinds[i]):
			a.frozen_t[i] = maxi(8, a.frozen_t[i])
		s.fresh = false
		_charge(w, s)
		s.next_bite = w.tick + Stats.period(w, BITE_TICKS)
		w.flash(prey, 0.52, &"bite")


## The two rings run on independent clocks. A moving target crossing the same
## wave twice only gets hit once, even when actor rows compact.
func _ward_radius(w) -> float:
	var wide := 4.7 if Rune.WIDE in parts else 3.5
	if w.rank(Rune.WIDE) >= 2:
		wide = 3.0 if w.rank(Rune.WIDE) >= 3 and not w.attacking() else 5.4
	return Stats.area(w, wide)


func _wardens(w) -> void:
	if w.attack_pressed() and w.action_cd == 0:
		var s := pair[post]
		s.posted = true
		s.anchor = w.destination(order_reach())
		s.ripple = 0.0
		s.wave_hits.clear()
		s.next_bite = w.tick
		post = 1 - post
		w.cast_tick = w.tick
		w.action_cd = 12
	for i in 2:
		var s := pair[i]
		if s.posted and s.anchor.distance_to(w.player_pos()) > 16.0:
			s.posted = false
		if not s.posted:
			s.pos = s.pos.move_toward(w.player_pos() + Vector2(0.65, 0.65) * (1 - 2 * i), 0.38)
			continue
		s.pos = s.pos.move_toward(s.anchor, 0.51)
		if not s.pos.is_equal_approx(s.anchor):
			continue
		if w.tick >= s.next_bite:
			_start(w, 14, 55)
			s.wave_root = cycle
			w.trace(cycle, s.pos, s.pos, _ward_radius(w), 14)
			s.ripple = 0.01
			s.wave_hits.clear()
			s.next_bite = w.tick + Stats.period(w, 55)
		if s.ripple > 0:
			_pulse(w, s)


func _pulse(w, s: Spirit) -> void:
	s.ripple += 0.18
	var a: ActorStore = w.actors
	var hit := false
	for i in w.enemies_near(s.pos, s.ripple + 0.22):
		if s.wave_hits.has(a.ids[i]) or not w.sees(s.pos, a.pos(i)):
			continue
		if absf(s.pos.distance_to(a.pos(i)) - s.ripple) > a.radius[i] + 0.22:
			continue
		if w.strike(i, 14, s.pos, s.wave_root):
			if Rune.SCENT in parts:
				Swarm.tag(w, self, i, pair.find(s))
			s.wave_hits[a.ids[i]] = true
			hit = true
			w.flash(a.pos(i), 0.44, &"bite")
	if hit:
		_charge(w, s)
	if s.ripple > _ward_radius(w):
		s.ripple = 0.0


func _ambush(w) -> void:
	if w.attacking() and w.action_cd == 0 and not closing:
		pouncing = true
		centre = w.destination(order_reach())
		var flank := (
			Kin.dir(w.aim_angle).orthogonal()
			* ((5.0 if w.rank(Rune.WIDE) >= 2 else 4.4) if Rune.WIDE in parts else 2.85)
		)
		for i in 2:
			var s := pair[i]
			var edge: Vector2 = w.clip_path(centre, centre + flank * (1 - 2 * i), 0.15)
			s.pos = s.pos.move_toward(edge, 0.62)
			if _cut(w, s.pos, s.pos, 0.61, 6, 16 + i, 26):
				_charge(w, s)
		last_order = w.tick
	elif pouncing:
		pouncing = false
		closing = true
		_start(w, 21, 43)
		w.trace(cycle, centre, centre, Stats.area(w, 2.1), 21, 24)
		if Rune.SCENT in parts:
			Swarm.flank(w, self)
		w.cast_tick = w.tick
		w.action_cd = Stats.period(w, 43)
	if closing:
		var landed := true
		for i in 2:
			var s := pair[i]
			var prev := s.pos
			s.pos = s.pos.move_toward(centre, 0.91 if w.rank(Rune.WIDE) >= 3 else 0.63)
			if w.sees(prev, s.pos) and _cut(w, prev, s.pos, 0.85, 10, 18 + i, 25):
				_charge(w, s)
			landed = landed and s.pos.is_equal_approx(centre)
		if landed:
			closing = false
			w.burst(centre, Stats.area(w, 2.1), 21, &"recall", true, -1, cycle)
	elif not pouncing:
		for i in 2:
			pair[i].pos = pair[i].pos.move_toward(
				w.player_pos() + Vector2(0.6, 0.6) * (1 - 2 * i), 0.27
			)


func _procession(w) -> void:
	var p: Vector2 = w.player_pos()
	var n := (38 if w.rank(Rune.WIDE) >= 2 else 32) if Rune.WIDE in parts else 20
	if (
		w.tick >= next_cycle
		and w.player_pos() != (trail[-1] if not trail.is_empty() else p)
		and not w.attacking()
	):
		_start(w, 7, 36)
	trail.append(p)
	if trail.size() > n * 2 + 1:
		trail.remove_at(0)
	if w.attacking() and w.action_cd == 0:
		centre = w.destination(order_reach())
		_start(w, 12, 48)
		w.action_cd = Stats.period(w, 48)
		last_order = w.tick
		w.cast_tick = w.tick
		flight = 1
	for i in 2:
		var s := pair[i]
		var prev := s.pos
		var distance := 12 if w.rank(Rune.WIDE) >= 3 and not w.attacking() else n
		var delayed := trail[maxi(0, trail.size() - 1 - distance * (1 + i))]
		var rush: bool = (
			flight == 1 and w.tick - last_order >= i * 9 and w.tick - last_order < 18 + i * 9
		)
		var goal := centre if rush else delayed
		s.pos = s.pos.move_toward(goal, 0.65 if rush else 0.48)
		if (
			w.sees(prev, s.pos)
			and _cut(w, prev, s.pos, 0.86, 12 if rush else 7, 20 + i + int(rush) * 2, 23)
		):
			_charge(w, s)
	if w.tick - last_order >= 27:
		flight = 0
