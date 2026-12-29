class_name PowerSalvos
extends RefCounted

## Permanent stock is a count. Only the next few flights and rolled dice
## become jobs. A long bank therefore has no dependency on projectile slots.
const K := RunPowers.Kind
const NEEDLE_DAMAGE := 9
const NEEDLE_R := 0.045
const ROCKET_PERIOD := 4
const FLIGHT := 12
const ROCKET_DAMAGE := 17
const ROCKET_R := 1.45
const DIE_PERIOD := 14
const ROLL_TICKS := 24
const STRIKE_PERIOD := 4
const DIE_DAMAGE := 16


static func touch(w: World, i: int) -> void:
	if RunPowers.copies(w, K.NEEDLES) == 0:
		return
	var p := w.projectiles
	if p.owner[i] != w.actors.ids[0] or p.ids[i] in w.powers.struck:
		return
	var s := w.powers
	if s.struck.size() >= PowerState.HIT_LOG_LIMIT:
		s.struck.remove_at(0)
	s.struck.append(p.ids[i])


static func embed_projectile(w: World, i: int, wall: int, point: Vector2) -> void:
	if RunPowers.copies(w, K.NEEDLES) == 0:
		return
	var p := w.projectiles
	if p.owner[i] != w.actors.ids[0] or p.ids[i] in w.powers.struck:
		return
	if i < p.second.size() and (p.second[i] & ProjectileStore.REPEAT) != 0:
		return
	var spec := Attacks.projectile_spec(w, i)
	if spec == null or spec.depth != 0 or spec.id != Modifiers.GUN_BOLT:
		return
	if (
		(p.tags[i] & SimEvent.TAG_PROJECTILE) == 0
		or Attacks.projectile_effect(spec, p.tags[i]) != &""
	):
		return
	_embed(w, wall, point)


static func embed_beams(w: World, beams: Array[Dictionary]) -> void:
	if RunPowers.copies(w, K.NEEDLES) == 0:
		return
	var touched := {}
	for b in beams:
		if b.kind == LaserMods.K_MAIN and not (b.hits as PackedInt32Array).is_empty():
			touched[b.lane] = true
	for b in beams:
		if b.kind != LaserMods.K_MAIN or not b.end or not b.wall or touched.has(b.lane):
			continue
		_embed(w, int(b.get("wall_k", -1)), b.to)


## Return the outward normal of the contacted OBB face, including rotated
## walls. Exact corner ties choose the local x axis deterministically.
static func normal(box: Obb, at: Vector2) -> Vector2:
	var v := at - box.center
	var u := v.dot(box.axis_u)
	var z := v.dot(box.axis_v)
	if absf(u) - box.half.x >= absf(z) - box.half.y:
		return box.axis_u if u >= 0.0 else -box.axis_u
	return box.axis_v if z >= 0.0 else -box.axis_v


static func _embed(w: World, wall: int, point: Vector2) -> void:
	var s := w.powers
	var cap := 4 * RunPowers.copies(w, K.NEEDLES)
	if s.needles.size() >= cap or wall < 0 or wall >= w.walls.size():
		return
	var box := w.walls[wall]
	var n := normal(box, point)
	var d := point - box.center
	var surface := box.center + box.axis_u * clampf(d.dot(box.axis_u), -box.half.x, box.half.x)
	surface += box.axis_v * clampf(d.dot(box.axis_v), -box.half.y, box.half.y)
	var at := surface + n * (NEEDLE_R + 0.03)
	if not EnemyAi.clear_of_walls(w, at, NEEDLE_R):
		return
	s.needles.append(
		PowerState.row(
			s.uid(),
			&"wall_of_needles",
			&"embedded",
			surface,
			at,
			at,
			s.clock,
			0,
			NEEDLE_R,
			Kin.angle_of(n),
			s.needles.size(),
			NEEDLE_DAMAGE
		)
	)


static func elite(w: World, i: int) -> bool:
	var a := w.actors
	return (
		BossAi.is_boss_kind(a.kinds[i])
		or EliteAi.is_elite_kind(a.kinds[i])
		or (w.elites != null and w.elites.ids.has(a.ids[i]))
	)


static func trigger(w: World, i: int) -> void:
	var s := w.powers
	var a := w.actors
	var at := a.pos(i)
	var id := a.ids[i]
	if not s.needles.is_empty():
		for needle in s.needles:
			s.tasks.append(
				{
					"kind": K.NEEDLES,
					"next": s.clock + 1 + int(needle.index),
					"left": 1,
					"from": needle.pos,
					"at": at,
					"id": id,
					"index": int(needle.index)
				}
			)
		s.needles.clear()
	var fleet := RunPowers.bank(w, RunPowers.ROCKET_BANK)
	if fleet > 0:
		w.power_bank[RunPowers.ROCKET_BANK] = 0
		if s.rockets == 0:
			s.rocket_index = 0
		s.rockets += fleet
		s.rocket_target = id
		s.rocket_aim = at
	var dice := RunPowers.bank(w, RunPowers.DIE_BANK)
	if dice > 0 and elite(w, i):
		w.power_bank[RunPowers.DIE_BANK] = 0
		if s.die_left == 0:
			s.die_index = 0
		s.die_left += dice
		s.die_target = id
		s.die_aim = at


## Through the original victim and another metre beyond. Each intercepted
## enemy is struck once per needle. The first solid clips the entire path.
static func recall(w: World, job: Dictionary) -> void:
	var a := w.actors
	var from: Vector2 = job.from
	var target := a.index_of(job.id)
	var at: Vector2 = a.pos(target) if Spells.target(w, target) else job.at
	var to := at + Kin.dir(Kin.angle_of(at - from)) * 1.1
	var edge := w.wall_entry(from, to, NEEDLE_R)
	if edge >= 0.0:
		to = from.lerp(to, edge)
	var root := w.take_root()
	w.powers.emit(&"wall_of_needles", &"recall", from, to, 10, NEEDLE_R, NEEDLE_DAMAGE, job.index)
	for i in range(1, a.size()):
		if not Spells.target(w, i):
			continue
		if (
			Collide.sweep_vs_circle(from, to, NEEDLE_R, a.pos(i), a.radius[i]) >= 0.0
			and w.sees(from, a.pos(i))
		):
			PowerCombat.strike(w, i, from, NEEDLE_DAMAGE, &"wall_of_needles", root)


static func _lock(w: World, id: int, aim: Vector2, only_elite: bool) -> int:
	var a := w.actors
	var held := a.index_of(id)
	if Spells.target(w, held) and (only_elite or w.sees(w.player_pos(), a.pos(held))):
		return held
	var best := -1
	var d2 := INF
	for i in range(1, a.size()):
		if not Spells.target(w, i) or (only_elite and not elite(w, i)):
			continue
		var d := (a.pos(i) - aim).length_squared()
		if d < d2 and w.sees(w.player_pos(), a.pos(i)):
			best = i
			d2 = d
	return best


static func advance(w: World) -> void:
	var s := w.powers
	if s.rockets > 0 and s.clock >= s.rocket_next:
		_rocket(w)
	if s.die_left > 0 and s.clock >= s.die_next:
		_roll(w)


static func _rocket(w: World) -> void:
	var s := w.powers
	s.rocket_next = s.clock + ROCKET_PERIOD
	var i := _lock(w, s.rocket_target, s.rocket_aim, false)
	if i < 0:
		# No viable target. Return unlaunched stock for the next weapon hit.
		RunPowers.deposit(w, RunPowers.ROCKET_BANK, s.rockets)
		s.rockets = 0
		return
	s.rocket_target = w.actors.ids[i]
	s.rocket_aim = w.actors.pos(i)
	s.rockets -= 1
	s.emit(
		&"treasure_fleet",
		&"rocket",
		w.player_pos(),
		s.rocket_aim,
		FLIGHT,
		ROCKET_R,
		ROCKET_DAMAGE,
		s.rocket_index
	)
	s.tasks.append(
		{
			"kind": K.FLEET,
			"next": s.clock + FLIGHT,
			"left": 1,
			"at": s.rocket_aim,
			"from": w.player_pos(),
			"index": s.rocket_index
		}
	)
	s.rocket_index += 1


static func impact(w: World, job: Dictionary) -> void:
	var at: Vector2 = job.at
	var from: Vector2 = job.from
	var edge := w.wall_entry(from, at, 0.0)
	if edge >= 0.0:
		at = from.lerp(at, maxf(0.0, edge - 0.001))
	w.powers.emit(&"treasure_fleet", &"impact", from, at, 16, ROCKET_R, ROCKET_DAMAGE, job.index)
	PowerCombat.burst(w, at, ROCKET_R, ROCKET_DAMAGE, &"treasure_fleet")


static func _roll(w: World) -> void:
	var s := w.powers
	s.die_next = s.clock + DIE_PERIOD
	var i := _lock(w, s.die_target, s.die_aim, true)
	if i < 0:
		RunPowers.deposit(w, RunPowers.DIE_BANK, s.die_left)
		s.die_left = 0
		return
	s.die_target = w.actors.ids[i]
	s.die_aim = w.actors.pos(i)
	var serial := RunPowers.bank(w, RunPowers.ROLL_SERIAL)
	var rng := RngStream.derive(w.seed_value, "combat:bad_luck:%d" % serial)
	var roll := rng.range_int(1, 6)
	RunPowers.deposit(w, RunPowers.ROLL_SERIAL, 1)
	s.die_left -= 1
	s.emit(
		&"bad_luck_charm", &"die", w.player_pos(), s.die_aim, ROLL_TICKS, 0.28, roll, s.die_index
	)
	s.tasks.append(
		{
			"kind": K.CHARM,
			"next": s.clock + ROLL_TICKS,
			"id": s.die_target,
			"at": s.die_aim,
			"left": roll,
			"roll": roll,
			"die": s.die_index,
			"index": 0,
			"period": STRIKE_PERIOD
		}
	)
	s.die_index += 1


static func strike(w: World, job: Dictionary) -> void:
	var i := _lock(w, job.id, job.at, true)
	var at: Vector2 = w.actors.pos(i) if i > 0 else job.at
	w.powers.emit(&"bad_luck_charm", &"strike", w.player_pos(), at, 10, 0.4, job.roll, job.die)
	if i > 0:
		PowerCombat.strike(w, i, w.player_pos(), DIE_DAMAGE, &"bad_luck_charm")
