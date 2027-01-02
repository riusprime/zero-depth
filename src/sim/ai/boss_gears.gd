class_name BossGears
extends RefCounted
## The Clockwork Judge's stopped gears are solid cover flanking the hour-orb route.
## Their walls block both sides' shots and bodies. An unobstructed walk through all
## three orbs is reserved before raising any of them (including beside corners).
## - Fair (fits): it keeps the hero's width plus PASS_SLACK_M from every wall and every other gear, so each is an
##   island in the free floor and none closes a way or seals an orb in; it keeps BODY_MARGIN_M from every living
##   body (never on the hero or the Judge) and never covers an orb.
## - It goes when its time is up, with its boss, with the next wave and when the fight ends (BossTime.advance).
## Pure: no stream is drawn; everything follows from the positions.

## A gear keeps this much clear of every living body's edge.
const BODY_MARGIN_M := 0.5
## A gear keeps the hero's width plus this from every wall and other gear.
const PASS_SLACK_M := 0.15
## The gap to the walls is tested with circles this far apart along the gear; SCALLOP_M covers what they miss
## between two of them.
const SAMPLE_M := 0.5
const SCALLOP_M := 0.05
## drop(): the gears whose time is up, or every gear.
const DUE := -1
const ALL := -2


## Gear k as the wall it is.
static func obb(bs: BossFightStore, k: int) -> Obb:
	return Obb.make(
		Vector2(bs.gear_x[k], bs.gear_y[k]), Vector2(bs.gear_hx[k], bs.gear_hy[k]), bs.gear_a[k]
	)


## Every standing gear as a wall.
static func obbs(w: World) -> Array[Obb]:
	var out: Array[Obb] = []
	for k in w.boss_fight.gear_x.size():
		out.append(obb(w.boss_fight, k))
	return out


## Probe the flanks first. Rotate around the route if either flank touches a wall.
static func raise(w: World, i: int, tt: BossTimeTable, orbs: PackedVector2Array) -> int:
	if orbs.is_empty() or tt.gear_count <= 0:
		return 0
	var hero := w.player_pos()
	var centre := (hero + orbs[-1]) * 0.5
	var heading := Kin.angle_of(orbs[-1] - hero)
	var n := 0
	for r: float in [5.0, 8.0, 3.5]:
		for k in 16:
			var angle := (heading + 1024 + (k * 7 % 16) * 256) & 4095
			var along := (angle + 1024) & 4095
			var c := centre + Kin.dir(angle) * r
			if fits(w, c, tt.gear_half, along, orbs):
				_add(w, w.actors.ids[i], c, tt.gear_half, along, tt.gear_ticks)
				n += 1
				if n == tt.gear_count:
					break
		if n == tt.gear_count:
			break
	if n > 0:
		BossSignatures.set_nav_extra(w)
	return n


## True when a gear (half its length and width `half`, lying along angle `along`) fits at c: the rule in the class
## comment. The gap to the walls is the gear's middle line grown by its half width and the gap, tested as circles
## along it: that capsule holds the whole box grown by the gap.
static func fits(w: World, c: Vector2, half: Vector2, along: int, orbs: PackedVector2Array) -> bool:
	var u := Kin.dir(along)
	var a := c - u * half.x
	var b := c + u * half.x
	var room := w.bosses.arena
	if room.has_area() and not (room.has_point(a) and room.has_point(b)):
		return false
	var actors := w.actors
	for j in actors.size():
		if actors.dead[j] == 0:
			if seg_dist(actors.pos(j), a, b) < actors.radius[j] + half.y + BODY_MARGIN_M:
				return false
	var pr := w.player.radius_m
	var bs := w.bosses
	for k in bs.pk_x.size():
		if seg_dist(Vector2(bs.pk_x[k], bs.pk_y[k]), a, b) < half.y + maxf(bs.pk_r[k], pr * 2.0):
			return false
	var candidate := Obb.make(c, half, along)
	var previous := w.player_pos()
	for p: Vector2 in orbs:
		if seg_dist(p, a, b) < half.y + pr * 2.0:
			return false
		if Collide.sweep_vs_obb(previous, p, pr + PASS_SLACK_M, candidate) >= 0.0:
			return false
		previous = p
	var reach := half.y + pr * 2.0 + PASS_SLACK_M + SCALLOP_M
	var steps := int(half.x * 2.0 / SAMPLE_M) + 1
	for s in steps + 1:
		if not EnemyAi.clear_of_walls(w, a + (b - a) * (float(s) / steps), reach):
			return false
	return true


## How far p is from the segment a-b.
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.dot(ab)
	if len2 <= 0.0:
		return Kin.length(p - a)
	return Kin.length(p - (a + ab * clampf((p - a).dot(ab) / len2, 0.0, 1.0)))


static func _add(w: World, boss_id: int, c: Vector2, half: Vector2, along: int, ticks: int) -> void:
	var bs := w.boss_fight
	bs.gear_x.append(c.x)
	bs.gear_y.append(c.y)
	bs.gear_hx.append(half.x)
	bs.gear_hy.append(half.y)
	bs.gear_a.append(along)
	bs.gear_from.append(w.tick)
	bs.gear_until.append(w.tick + ticks)
	bs.gear_boss.append(boss_id)
	w.add_barrier(obb(bs, bs.gear_x.size() - 1))


## Removes the gears whose time is up (DUE), every gear (ALL) or every gear of boss `which`, walls and all.
static func drop(w: World, which: int = DUE) -> void:
	var bs := w.boss_fight
	var gone: Array[Obb] = []
	for k in range(bs.gear_x.size() - 1, -1, -1):
		var due := bs.gear_until[k] <= w.tick
		if which == ALL or bs.gear_boss[k] == which or (which == DUE and due):
			gone.append(obb(bs, k))
			bs.remove_gear(k)
	if not gone.is_empty():
		w.remove_barriers(gone)
		BossSignatures.set_nav_extra(w)


## The gears for the view (WorldReader.boss_time's "gears"): each {"centre", "half" (half its length, half its
## width), "angle" (1/4096 turns, along its length), "age" (ticks since it rose), "left" (ticks until it goes)}.
static func rows(w: World) -> Array:
	var out := []
	var bs := w.boss_fight
	for k in bs.gear_x.size():
		(
			out
			. append(
				{
					"centre": Vector2(bs.gear_x[k], bs.gear_y[k]),
					"half": Vector2(bs.gear_hx[k], bs.gear_hy[k]),
					"angle": bs.gear_a[k],
					"age": w.tick - bs.gear_from[k],
					"left": bs.gear_until[k] - w.tick,
				}
			)
		)
	return out
