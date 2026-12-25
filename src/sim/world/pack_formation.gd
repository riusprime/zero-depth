class_name PackFormation
extends RefCounted
## A small, seeded preference among ordinary legal anchors and a layout local to the winner.
## Steering takes over immediately. No AI orders, encounter timers or reserved future spawns.

enum Approach { FREE, REINFORCE, FLANK, INTERCEPT }
enum Shape { SCATTER, LINE, WEDGE, FILE, LOOSE }
const STYLE := RegionalPressure.Style
const MAX_PROBES := 6
const STEP_M := 1.25


## The original map draw is still the starting point. Probe evenly around the stored order.
## With an open retreat, a candidate on another side always outscores one in that gap.
static func anchor_index(
	w: World, area: PackComposition, pts: PackedVector2Array, first: int, kind: int, roll: int
) -> int:
	var approach := approach_for(w, area, kind, roll)
	if pts.size() < 2 or (approach == Approach.FREE and area.retreat < 0):
		return first
	var p := w.player_pos()
	var target := area.nearest
	var ranged := PackComposition.role_of(kind) == PackComposition.Role.PROJECTILE
	if approach == Approach.INTERCEPT:
		target = PackComposition.sector(w.vel)
	elif (
		ranged
		and area.preference == STYLE.CROSSFIRE
		and approach == Approach.FLANK
		and area.shooting
	):
		# Measure the second firing angle from a shooter already in the room.
		for k in PackComposition.SECTORS:
			if area.shooting & (1 << k):
				target = k
				break
	# An approach must arrive soon enough to matter to the fight that suggested it.
	# Favor the first four metres beyond the safe radius over distant room edges.
	var near_m := w.spawner.min_distance_m + 4.0
	var far_m := near_m + 8.0
	var probes := mini(MAX_PROBES, pts.size())
	var best := first
	var best_score := -1000
	for k in probes:
		var idx := (first + k * pts.size() / probes) % pts.size()
		var offset := pts[idx] - p
		var side := PackComposition.sector(offset)
		var diff := absi(target - side)
		var distance := mini(diff, 8 - diff)
		var score := 0
		match approach:
			Approach.REINFORCE, Approach.INTERCEPT:
				score = 4 - distance
			Approach.FLANK:
				score = 4 - 2 * absi(2 - distance)
		if approach != Approach.FREE:
			var d2 := offset.length_squared()
			if d2 <= near_m * near_m:
				score += 2
			elif d2 > far_m * far_m:
				score -= 1
		if ranged and area.shooting & (1 << side):
			score -= 3
		if side == area.retreat:
			score -= 20
		if score > best_score:
			best_score = score
			best = idx
	return best


## A moving player can occasionally meet a group ahead during Build-up.
## At Peak, lean toward the fight already in progress.
static func approach_for(w: World, area: PackComposition, kind: int, roll: int) -> int:
	var peak := w.intensity.mode == IntensityState.Mode.PEAK
	var moving := w.vel.length_squared() > 0.000001
	if (
		area.preference != STYLE.NONE
		and RegionalPressure.bonus(area.preference, PackComposition.role_of(kind), kind) > 0
	):
		if area.preference == STYLE.HUNT and not peak and moving and roll < 40:
			return Approach.INTERCEPT
		if area.total > 0:
			match area.preference:
				STYLE.CROSSFIRE, STYLE.UNSTABLE:
					return Approach.FLANK
				STYLE.SWARM, STYLE.SIEGE:
					return Approach.REINFORCE
	if not peak and roll < 18 and moving:
		return Approach.INTERCEPT
	if area.total == 0 or roll >= 80:
		return Approach.FREE
	if roll < (55 if peak else 38):
		return Approach.REINFORCE
	return Approach.FLANK


static func shape_for(kind: int, count: int, roll: int) -> int:
	if count <= 1 or roll < 20:
		return Shape.SCATTER
	if kind == ActorStore.Kind.SWARMER or count > 5:
		return Shape.LOOSE
	match PackComposition.role_of(kind):
		PackComposition.Role.PROJECTILE, PackComposition.Role.DENIAL:
			return Shape.LINE if roll < 82 else Shape.LOOSE
		PackComposition.Role.COMMITMENT, PackComposition.Role.SUPPORT:
			return Shape.LINE if roll < 65 else Shape.WEDGE
	return Shape.FILE if roll < 45 else Shape.WEDGE


## Attempt one shape. A missing slot returns the ordinary rings as a whole, keeping the
## exact same room, wall clearance and player distance. A solo specialist stays solo.
static func spots(
	w: World, anchor: Vector2, count: int, shape: int, mirror: bool
) -> PackedVector2Array:
	if shape == Shape.SCATTER or count <= 1:
		return SpawnDirector.pack_spots(w, anchor, count)
	var out := PackedVector2Array()
	var home := w.floor_layout.room_of(anchor) if w.floor_layout != null else -1
	var offset := anchor - w.player_pos()
	var away := Kin.dir(Kin.angle_of(offset))
	var side := Vector2(-away.y, away.x)
	if mirror:
		side = -side
	# When there is space between the edge and the safe radius, face the file into the room.
	var depth := count - 1 if shape == Shape.FILE else count / 2
	if Kin.length(offset) >= w.spawner.min_distance_m + depth * STEP_M:
		away = -away
	# Start at the original point even beside a wall. Shift spare columns toward
	# the room interior before making any collision queries.
	var bounds := Rect2()
	var loose_edge := false
	var positive := 0
	var negative := 0
	if home >= 0 and (shape == Shape.LINE or shape == Shape.LOOSE):
		bounds = w.floor_layout.rooms[home].grow(-SpawnDirector.PACK_CLEARANCE_M)
		if shape == Shape.LOOSE:
			var step := side * (STEP_M * 1.15)
			loose_edge = not bounds.has_point(anchor - step)
			if not loose_edge and not bounds.has_point(anchor + step):
				side = -side
				loose_edge = true
	for k in count:
		var q := anchor
		var rank := (k + 1) / 2
		var lateral := side if k % 2 == 1 else -side
		match shape:
			Shape.LINE:
				if k > 0:
					var slot := positive + 1 if positive <= negative else -negative - 1
					if home >= 0 and not bounds.has_point(anchor + side * (STEP_M * slot)):
						slot = -negative - 1 if slot > 0 else positive + 1
					positive = maxi(positive, slot)
					negative = maxi(negative, -slot)
					q += side * (STEP_M * slot)
			Shape.WEDGE:
				q += (lateral * 0.85 + away) * (STEP_M * rank)
			Shape.FILE:
				q += away * (STEP_M * k)
			Shape.LOOSE:
				var row := k / 3
				var column := k % 3 if loose_edge else (k + 1) % 3 - 1
				q += (side * (column * 1.15 + (row % 2) * 0.4) + away * row) * STEP_M
		if not SpawnDirector.spot_ok(w, q, home, w.spawner.min_distance_m):
			return SpawnDirector.pack_spots(w, anchor, count)
		out.append(q)
	return out
