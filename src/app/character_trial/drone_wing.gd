extends RefCounted
## Air support travels with the player. A stable slot keeps its own fuse,
## burst and cooldown when the player changes weapon or reorders cards.
const P := WorkshopParts.Part
const FLIGHT := 23
const SLOTS := [P.GUN_DRONE, P.MEDIC, P.BOMBER]
const RANGE := 6.5
const BURST := 3
const ROUND_GAP := 4
const GUN_PERIOD := 53
const BOMB_PERIOD := 114


static func _bomb_period(w: World) -> int:
	# A drone commits to one airborne payload at a time.
	return maxi(FLIGHT + 1, Stats.auto_period(w, BOMB_PERIOD))


static func _stagger(w: World, kind: int, slot: int) -> int:
	if slot == 0:
		return 0
	return _bomb_period(w) / 2 if kind == P.BOMBER else slot * Stats.auto_period(w, 15)


static func step(w, rig) -> void:
	var fleet: Array[Dictionary] = rig.drones
	var index := 0
	for kind in SLOTS:
		if kind not in rig.upgrades.parts:
			continue
		var rank: int = w.rank(kind)
		var count := rank if kind == P.GUN_DRONE else (2 if kind == P.BOMBER and rank == 3 else 1)
		for j in count:
			var id: int = kind * 3 + j
			while index < fleet.size() and fleet[index].id < id:
				fleet.remove_at(index)
			if index == fleet.size() or fleet[index].id != id:
				var now: int = w.tick
				var at: Vector2 = w.player_pos()
				fleet.insert(
					index,
					{
						"id": id,
						"kind": kind,
						"pos": at,
						"aim": w.aim_angle,
						"next": now + _stagger(w, kind, j),
						"launch": at,
						"goal": at,
						"fired": -1000,
						"due": -1,
						"rounds": 0
					}
				)
			index += 1
	if index != fleet.size():
		fleet.resize(index)
	for i in index:
		var d := fleet[i]
		var angle: int = 384 + w.tick * 4 + 4096 * i / index
		var hero: Vector2 = w.player_pos()
		var offset := Kin.dir(angle) * (1.3 + 0.095 * index)
		var follow: Vector2 = d.pos.lerp(hero + offset, 0.155)
		d.pos = w.clip_path(hero, follow, 0.12)
		if w.tick - d.fired > 25:
			d.aim = w.aim_angle
		if d.kind == P.MEDIC:
			_rescue(w, rig, d)
		else:
			_attack(w, rig, d)


static func _rescue(w, rig, d: Dictionary) -> void:
	if w.tick < d.next or not w.is_dashing() or rig.was_dashing:
		return
	var a: ActorStore = w.actors
	var hp := 2 + 2 * int(w.rank(P.MEDIC))
	var applied := mini(hp, a.max_hp[0] - a.hp[0])
	if applied <= 0 or rig._prey(w, w.player_pos(), 5.0) < 0:
		return
	a.hp[0] += applied
	w.heal_tick = w.tick
	var h: SimEvent = w.emit_event(SimEvent.Kind.HEAL, a.ids[0], a.ids[0], a.ids[0], w.player_pos())
	h.amount = hp
	h.amount_applied = applied
	h.effect_id = &"engineer_18"
	d.next = w.tick + Stats.cooldown(w, 6 * SimTick.TICKS_PER_SECOND)
	d.fired = w.tick
	d.aim = Kin.angle_of(w.player_pos() - d.pos)
	rig.upgrades.note(P.MEDIC, w.tick)


## Automatic defence uses the nearest threat. Holding primary prioritizes
## enemies by aim position, still requiring a clear shot from the drone.
static func _target(w, rig, at: Vector2) -> int:
	if not w.attacking():
		return rig._prey(w, at, RANGE)
	var aim: Vector2 = w.destination(RANGE)
	var best := INF
	var found := -1
	for i in w.enemies_near(at, RANGE):
		if w.actors.dead[i] or w.actors.invuln[i] > 0:
			continue
		var pos: Vector2 = w.actors.pos(i)
		var score := aim.distance_squared_to(pos)
		if score < best and at.distance_squared_to(pos) <= RANGE * RANGE and w.sees(at, pos):
			best = score
			found = i
	return found


static func _attack(w, rig, d: Dictionary) -> void:
	if d.due >= 0:
		if w.tick < d.due:
			return
		d.due = -1
		var radius := 2.1 if w.rank(P.BOMBER) >= 2 else 1.6
		w.burst(d.goal, Stats.area(w, radius), 20, &"drone_blast", false, P.BOMBER)
	if w.tick < d.next or Heat.stalled(w):
		return
	var prey := _target(w, rig, d.pos)
	if prey < 0:
		d.rounds = 0
		d.next = w.tick + 5
		return
	d.launch = d.pos
	d.goal = w.actors.pos(prey)
	d.aim = Kin.angle_of(d.goal - d.pos)
	d.fired = w.tick
	if d.kind == P.BOMBER:
		d.due = w.tick + FLIGHT
		d.next = w.tick + _bomb_period(w)
		rig.upgrades.note(P.BOMBER, w.tick)
		w.warm(1)
		return
	if d.rounds == 0:
		d.rounds = BURST
		rig.upgrades.note(P.GUN_DRONE, w.tick)
		w.warm(1)
	w.strike(prey, 3, d.pos, w.take_root(), P.GUN_DRONE, true)
	d.rounds -= 1
	# Haste shortens the gaps inside a burst too. Deduct them from the
	# first-to-first period so the same bonus is never counted twice.
	var gap := Stats.auto_period(w, ROUND_GAP)
	if d.rounds > 0:
		d.next = w.tick + gap
	else:
		d.next = w.tick + maxi(gap, Stats.auto_period(w, GUN_PERIOD) - (BURST - 1) * gap)
