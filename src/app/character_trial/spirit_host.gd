extends RefCounted
## Each equipped rune binds its own kind of lesser spirit. Higher ranks and
## later floors grow the host. Dictionary state travels in the normal snapshot.

const WOLF := 0
const RAM := 1
const MOTH := 2
const SENTINEL := 3
const CAT := 4
const SHADE := 5
# Model 6 is the form-less fox.
const SPIDER := 7
const HOUND := 8
const KIN := [MOTH, WOLF, SHADE, SENTINEL, RAM, CAT, SPIDER, HOUND]
const LIMIT := 8


static func roster(parts: Array[int], levels: int, depth: int) -> PackedInt32Array:
	var kinds := PackedInt32Array()
	for part in parts:
		kinds.append(KIN[part])
	if not parts.is_empty():
		for k in mini(LIMIT - kinds.size(), levels + maxi(0, depth - 1) / 2):
			kinds.append(KIN[parts[k % parts.size()]])
	return kinds


static func bind_pack(host: Array[Dictionary], kinds: PackedInt32Array, origin: Vector2) -> void:
	while host.size() > kinds.size():
		host.pop_back()
	for k in kinds.size():
		if k == host.size():
			host.append(
				{
					"pos": origin,
					"to": origin,
					"next": 0,
					"kind": kinds[k],
					"pounce": 0,
					"face": 0,
					"hit": -100
				}
			)
		host[k].kind = kinds[k]


static func nearest(w: World, at: Vector2, r: float, leash := 0.0) -> int:
	var found := -1
	for i in w.enemies_near(at, r):
		if w.actors.dead[i] or w.actors.invuln[i] > 0:
			continue
		var point := w.actors.pos(i)
		if leash > 0.0 and point.distance_to(w.player_pos()) > leash:
			continue
		var d := point.distance_to(at)
		if d <= r and w.sees(at, point):
			r = d
			found = i
	return found


static func march(w, pack) -> void:
	var hero: Vector2 = w.player_pos()
	var count: int = pack.host.size()
	for k in count:
		var s: Dictionary = pack.host[k]
		var radial := Kin.dir((4096 * k / count + w.tick * 9) % 4096)
		var anchor := hero + radial * (1.9 if k % 2 == 0 else 2.6)
		if s.pos.distance_to(hero) > 13.0:
			s.pos = hero
		if pack.returning > 0:
			s.pos = s.pos.move_toward(hero, 0.82)
			s.pounce = 0
			continue
		if s.pounce > 0:
			var before: Vector2 = s.pos
			s.pos = before.move_toward(s.to, 0.55)
			s.pounce -= 1
			pack._cut(w, before, s.pos, 0.54, 6, 40 + k, 20)
			if s.pos.is_equal_approx(s.to):
				s.pounce = 0
			continue
		var hunt_at: Vector2 = (
			pack.pair[k % 2].pos if s.kind in [WOLF, CAT, HOUND, SPIDER] else hero
		)
		var enemy: int = pack.Swarm.prey(w, pack, k % 2)
		if enemy < 0 or not w.sees(s.pos, w.actors.pos(enemy)):
			enemy = nearest(w, hunt_at, 6.7)
		var goal := anchor
		if enemy >= 0:
			var target: Vector2 = w.actors.pos(enemy)
			s.face = Kin.angle_of(target - s.pos)
			match s.kind:
				WOLF, CAT, HOUND, SPIDER:
					goal = target + radial * 0.28
					if (
						s.kind in [CAT, SPIDER]
						and s.pos.distance_to(target) < 3.0
						and w.tick >= s.next
						and w.sees(s.pos, target)
					):
						s.pos = goal
					if (
						s.pos.distance_to(target) < w.actors.radius[enemy] + 0.62
						and w.tick >= s.next
						and w.sees(s.pos, target)
					):
						w.strike(enemy, 7 if s.kind == CAT else 5, s.pos, w.take_root(), -1, true)
						s.next = w.tick + Stats.period(w, 58 if s.kind == CAT else 39)
						s.hit = w.tick
				RAM:
					if w.tick >= s.next and w.sees(s.pos, target):
						s.to = w.clip_path(s.pos, target + Kin.dir(s.face) * 1.6, 0.10)
						s.next = w.tick + Stats.period(w, 79)
						s.pounce = 24
						s.hit = w.tick
				MOTH:
					if w.tick >= s.next and w.sees(s.pos, target):
						w.flash(s.pos, 0.085, &"arc", target)
						w.strike(enemy, 5, s.pos, w.take_root(), -1, true)
						s.next = w.tick + Stats.period(w, 56)
						s.hit = w.tick
				SENTINEL:
					goal = hero.move_toward(target, 1.38)
					if w.tick >= s.next and s.pos.distance_to(target) < 2.1:
						w.burst(s.pos, Stats.area(w, 2.1), 5, &"ward", true)
						s.next = w.tick + Stats.period(w, 88)
						s.hit = w.tick
				SHADE:
					goal = pack.pair[k % 2].pos + radial * 0.72
					pack._cut(w, s.pos, s.pos, 0.67, 4, 40 + k, 31)
		else:
			s.face = w.aim_angle
		s.pos = s.pos.move_toward(goal, 0.21 if s.kind == WOLF else 0.16)
	guard(w, pack)


## Commit to nearby prey until it dies, breaks sight or leaves the leash.
## A recalled guardian is independent of the two leaders and of heat stalls.
static func guard(w, pack) -> void:
	if pack.guard_until <= w.tick:
		return
	var at: Vector2 = pack.guard_pos
	var hero: Vector2 = w.player_pos()
	var a: ActorStore = w.actors
	var i := a.index_of(pack.guard_target) if pack.guard_target >= 0 else -1
	if (
		i < 1
		or a.dead[i]
		or a.invuln[i] > 0
		or hero.distance_to(a.pos(i)) > 11.0
		or not w.sees(at, a.pos(i))
	):
		i = nearest(w, at, 9.0, 11.0)
		pack.guard_target = a.ids[i] if i > 0 else -1
	var target := a.pos(i) if i > 0 else hero
	var distance := at.distance_to(target)
	var stop := 1.35 if i > 0 else 1.95
	var direction := at.direction_to(target)
	if i < 1 and not w.sees(at, hero) and w.nav != null:
		# Follow the same doorway route as pursuing enemies on the way home.
		var path: Vector2 = w.nav.direction(at)
		if path != Vector2.ZERO:
			direction = path
			stop = 0.0
	var desired := direction * minf(0.103, maxf(0.0, distance - stop) * 0.20)
	pack.guard_velocity = pack.guard_velocity.move_toward(desired, 0.013)
	if distance > stop:
		var step: Vector2 = pack.guard_velocity.limit_length(distance - stop)
		pack.guard_pos = w.clip_path(at, at + step, 0.17)
	else:
		pack.guard_velocity = Vector2.ZERO
	if i > 0 or distance > stop:
		pack.guard_face = Kin.angle_of(direction)
	if (
		i > 0
		and w.tick >= pack.guard_next
		and pack.guard_pos.distance_to(target) < 2.4
		and w.sees(pack.guard_pos, target)
	):
		w.burst(pack.guard_pos, Stats.area(w, 2.7), 15 + pack.host.size(), &"ward", true)
		pack.guard_next = w.tick + Stats.period(w, 54)
