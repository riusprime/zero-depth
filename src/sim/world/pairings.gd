class_name Pairings
extends RefCounted
## Authored enemy duos in the spawner. After a lead-kind pack's
## spots are chosen, each row of the lead kind whose floor has come and whose partner kind is unlocked rolls its
## chance (ai stream, one draw per eligible row); a hit adds `count` partners on valid walkable spots by placement,
## relative to the pack's anchor and the hero. Partners are limited to the room left under the alive cap (they are the
## first dropped). The spawner never runs in boss rooms, sealed arenas or Lockdown formations, and no partner stands
## in the boss room.

const BEHIND_M := 2.0
const FLANK_M := 4.0
const IN_FRONT_M := 1.5
const ABOVE_BEHIND_M := 2.5
## Nudges tried when a placed spot is not walkable: extra metres outward / inward, then turns (1/4096).
const NUDGE_M: Array[float] = [0.0, 1.0, -1.0, 2.0]
const NUDGE_TURN: Array[int] = [0, 256, -256, 512, -512]


## The rows that roll for a pack of `lead_kind` (indices), in file order.
static func rows_for(
	w: World, t: SpawnTable, lead_kind: int, open_kinds: PackedInt32Array
) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pt := t.pairings
	if pt == null:
		return out
	var family: int = EnemyAi.VARIANT_BASE.get(lead_kind, lead_kind)
	for r in pt.size():
		if pt.lead[r] != family or w.floor_index < pt.from_floor[r]:
			continue
		if SpawnDirector.Region.partner(pt.partner[r], open_kinds) < 0:
			continue
		out.append(r)
	return out


## Rolls the rows for a pack at `anchor` and spawns the partners that fit in `room` (the alive cap's slack left).
## Returns how many arrived.
static func add_partners(
	w: World,
	t: SpawnTable,
	lead_kind: int,
	anchor: Vector2,
	room: int,
	ticks: int,
	open_kinds: PackedInt32Array,
	area: PackComposition = null
) -> int:
	var added := 0
	var pt := t.pairings
	for r in rows_for(w, t, lead_kind, open_kinds):
		# Still draw once per eligible row, even with no slack left.
		var partner := SpawnDirector.Region.partner(pt.partner[r], open_kinds)
		var chance := pt.chance[r]
		if area != null:
			var role := PackComposition.role_of(partner)
			chance = maxi(1, chance * area.saturation(role) / 100) if chance > 0 else 0
		if w.rng_ai.range_int(0, 999) >= chance or added >= room:
			continue
		var spots := spots_for(w, pt.placement[r], mini(pt.count[r], room - added), anchor, area)
		var fired := false
		for q in spots:
			if added >= room:
				break
			w.add_enemy(partner, q)
			SpawnDirector.scale_arrival(w, w.actors.size() - 1, ticks)
			if area != null:
				area.taken.append(q)
				area.counts[PackComposition.role_of(partner)] += 1
			added += 1
			fired = true
		if fired and not w.pairs_seen.has(r):
			w.pairs_seen.append(r)
	return added


## Up to `count` valid spots for `placement` around `anchor`, hero-relative.
static func spots_for(
	w: World, placement: int, count: int, anchor: Vector2, area: PackComposition = null
) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := w.player_pos()
	var away := anchor - p
	away = away.normalized() if Kin.length(away) > 0.001 else Vector2.RIGHT
	if placement == PairingTable.Place.FAR_SIDE:
		var q := _far_side(w, anchor, area)
		if q != Vector2.INF:
			out.append(q)
		return out
	for k in count:
		var base := Vector2.ZERO
		match placement:
			PairingTable.Place.BEHIND:
				base = away * BEHIND_M
			PairingTable.Place.ABOVE_BEHIND:
				base = away * ABOVE_BEHIND_M
			PairingTable.Place.IN_FRONT:
				base = -away * IN_FRONT_M
			_:  # FLANKING: a side per partner, ±90° from the hero's line
				var side := Vector2(-away.y, away.x)
				base = (side if k % 2 == 0 else -side) * FLANK_M
		var q := _valid(w, anchor, base, out, area)
		if q != Vector2.INF:
			out.append(q)
	return out


## The far side of the anchor's room. Keep two candidates during the existing point scan
## so a blocked far wall can cost at most two extra clearance tests.
static func _far_side(w: World, anchor: Vector2, area: PackComposition) -> Vector2:
	var p := w.player_pos()
	var f := w.floor_layout
	var home := f.room_of(anchor) if f != null else -1
	if f != null and home == f.boss_room:
		return Vector2.INF
	var best := Vector2.INF
	var second := Vector2.INF
	var best_d := -1.0
	var second_d := -1.0
	for q in w.spawn_points:
		if f != null and f.room_of(q) != home:
			continue
		var d := (q - p).length_squared()
		if d <= second_d or (area != null and not area.partner_fits(w, q)):
			continue
		if d > best_d:
			second_d = best_d
			second = best
			best_d = d
			best = q
		elif d > second_d:
			second_d = d
			second = q
	if area == null:
		return best
	if best != Vector2.INF and SpawnDirector.spot_ok(w, best, home, w.spawner.min_distance_m):
		return best
	if second != Vector2.INF and SpawnDirector.spot_ok(w, second, home, w.spawner.min_distance_m):
		return second
	return Vector2.INF


## `anchor + base`, nudged until it is a walkable spot of the anchor's room clear of the hero; INF when none is.
static func _valid(
	w: World, anchor: Vector2, base: Vector2, taken: PackedVector2Array, area: PackComposition
) -> Vector2:
	var min_hero_m := w.spawner.min_distance_m if area != null else w.spawner.min_distance_m * 0.5
	var len_b := Kin.length(base)
	var ang := Kin.angle_of(base)
	var home := w.floor_layout.room_of(anchor) if w.floor_layout != null else -1
	for turn in NUDGE_TURN:
		for extra in NUDGE_M:
			var d := len_b + extra
			if d <= 0.5:
				continue
			var q := anchor + Kin.dir(ang + turn) * d
			if (
				not _crowded(q, taken)
				and (area == null or area.partner_fits(w, q))
				and SpawnDirector.spot_ok(w, q, home, min_hero_m)
			):
				return q
	return Vector2.INF


static func _crowded(q: Vector2, taken: PackedVector2Array) -> bool:
	for o in taken:
		if Kin.length(q - o) < 0.8:
			return true
	return false
