class_name SpawnDirector
extends RefCounted
## Continuous, controlled spawning in tick phase 9 (PLAN v0.2.0 L6; PD-05 flipped; hordes v0.4.0 SC, F7/F10). v0.4.0
## TU: with a difficulty curve (SpawnTable.curve) "tier" below reads "the curve's danger tier", the cap and interval
## are the curve's share of the tier's, kinds open by phase and a phase may cap the pack size. Run
## time counts while the player lives; every tier_ticks of it is a new danger tier. While fewer enemies than
## cap(floor, tier) are alive, a pack arrives every interval(tier) ticks:
## - its kind is a weighted pick (ai stream) among the kinds unlocked at this tier. On campaign floors
##   local roles bias the draw. A separate seed chooses an approach and a formation for that pack only.
## - its anchor a pick (map stream) among the spawn points at least min_distance_m from the player, in the player's
##   room or a neighbouring one (never the boss room), preferring those within edge_band_m of their room's walls;
## - its size the kind's fixed pack (SpawnMixEntry.pack > 0: a Swarmer pack of 8), or a draw (map stream) from
##   the floor's range, never past the cap;
## - the fallback is a ring around the anchor (anchor first, then 6 spots at PACK_STEP_M, then 12 at twice
##   that), each in the anchor's room, clear of walls and at least min_distance_m from the player;
## - v0.5.0 EV curses: Swarm Call adds to every pack's size (still under the cap); a Wandering Drone defence runs the
##   interval clock twice as fast; the first pack after a room's elite arrived is one smaller (Elites);
## - each arrives with its max HP and damage scaled by the tier (SpawnTable; the floor scaling is already in the
##   compiled enemy tables, RunState.scale_enemies), then the floor's hidden catch-up (CatchUp).
## With no anchor far enough, that pack is skipped and the interval starts again.
## With the intensity director (SpawnTable.intensity) packs come only while it builds up or
## peaks (Intensity.sending); pulling back and quiet hold them (the interval clock runs down and waits at 0). It
## leaves the floor curve, tier scaling, legal roster and ceiling intact.
## While the hero stands in an unsolved puzzle's room (a calm room of
## World.interactables) the interval clock runs one tick in four, so new packs come at a quarter of the rate; the
## enemies already out keep fighting, and normal spawning resumes once it's solved or the hero leaves the room.
## Once or twice a floor a horde surge of the biome's critter (Surges), on its own clock.

## Distance between the rings of a pack's spots, and their count per ring.
const PACK_STEP_M := 1.1
const RING_SPOTS: Array[int] = [1, 6, 12]
## Clearance a pack spot keeps from every wall (as FloorParams.spawn_clearance).
const PACK_CLEARANCE_M := 0.9


class Region:
	## Each regional variant occupies its own family's slot. Only the regional pair and
	## the local variant receive a turn at the front of a formation. The floor curve,
	## cap, threat and placement checks remain the sole authority on legal arrivals.
	const K := ActorStore.Kind
	const MAX_SHARED := 2
	const INTRO := [
		K.SCRAP_HOUND,
		K.DIM_NEEDLE,
		K.KILN_BEETLE,
		K.FROST_SPITTER,
		K.STAR_WARPER,
		K.THORNBACK,
		K.CHAIN_WRAITH,
		K.CARPET_RIDER,
		K.VOID_STALKER
	]

	## Only substitute a variant once its row opens. Custom tables missing that row
	## or compiled enemy keep the shared kind. The Void has a fully native pool.
	static func allows(w: World, t: SpawnTable, row: int, ticks: int) -> bool:
		var kind := t.kinds[row]
		if w.roster_kinds.has(kind):
			return true
		if w.roster_kinds.has(K.VOID_STALKER):
			return false
		if row < t.biome_only.size() and t.biome_only[row] != 0:
			return false
		for variant in w.roster_kinds:
			if EnemyAi.VARIANT_BASE.get(variant, -1) != kind:
				continue
			var slot := t.kinds.find(variant)
			if slot >= 0 and t.row_open(slot, ticks) and w.enemy_table(variant) != null:
				return false
		return true

	## Authored partner requests are by family. Resolve them against the same open
	## rows as the leader. A locked row can never join through a pairing.
	static func partner(kind: int, open: PackedInt32Array) -> int:
		if open.has(kind):
			return kind
		for candidate in open:
			if EnemyAi.VARIANT_BASE.get(candidate, -1) == kind:
				return candidate
		return -1

	## One legal lead on the first pack and after two shared leads. Avoid repeating
	## control/support or a hidden ambusher as a guaranteed lead. Until a safer row
	## opens normal weighted draws continue, including the authored ambush chance.
	static func weights_for(
		w: World,
		t: SpawnTable,
		open: PackedInt32Array,
		weights: PackedInt32Array,
		area: PackComposition = null
	) -> PackedInt32Array:
		if w.roster_kinds.is_empty() or t.curve == null:
			return weights
		var count := w.intensity.regional_packs if area != null else 0
		if count > 0 and count <= MAX_SHARED:
			return weights
		var adjusted := PackedInt32Array()
		adjusted.resize(weights.size())
		var best := 0
		for k in open.size():
			var kind := t.kinds[open[k]]
			if weights[k] <= 0 or not w.roster_kinds.has(kind) or kind == K.ROCK_LURKER:
				continue
			var role := PackComposition.role_of(kind)
			if area != null and area.saturation(role) <= 45:
				continue
			var priority := 1
			if area != null and count == 0:
				if kind in INTRO:
					priority = 2
			elif area != null and kind != w.intensity.regional_last:
				priority = 2
			if priority > best:
				adjusted.fill(0)
				best = priority
			if priority == best:
				adjusted[k] = weights[k]
		return adjusted if best > 0 else weights

	## Count only landed packs, never a skipped interval, a surge or a boss add.
	## The saved value is one plus the shared streak. Zero means no local yet.
	static func landed(w: World, kind: int) -> void:
		if w.roster_kinds.has(kind):
			w.intensity.regional_packs = 1
			w.intensity.regional_last = kind
		elif w.intensity.regional_packs > 0:
			w.intensity.regional_packs = mini(MAX_SHARED + 1, w.intensity.regional_packs + 1)


static func advance(w: World) -> void:
	var t := w.spawner
	if t == null or w.player_dead():
		return
	if w.run_ticks == 0:
		w.spawn_cd = t.interval_now(0)
	w.run_ticks += 1
	if w.spawn_cd > 0:
		# Q22, Interactables.spawn_clock_step: in an unsolved puzzle's room the clock runs at a quarter
		var step := Interactables.spawn_clock_step(w)
		if step > 0:
			w.spawn_cd = maxi(0, w.spawn_cd - step - Events.spawn_haste(w))  # Wandering Drone
	var population := Intensity.advance(w)  # Nearby and total alive, before any new arrivals
	var alive := Surges.advance(w, population.x, population.y)
	if w.spawn_cd > 0:
		return
	if calm_antechamber(w, t):
		return
	if not Intensity.sending(w):  # Pulling back or quiet: no new packs (the enemies out stay)
		return
	# The cap and the interval follow the floor's difficulty curve (SpawnTable.cap_now, interval_now).
	# No Overrun multiplier any more: a sealed arena (the Overrun too) pauses this director (Arenas).
	var ticks := w.run_ticks - 1
	if alive < 0:
		alive = WaveDirector.enemies_alive(w)
	var room := t.cap_now(w.floor_index, ticks) - alive
	if room <= 0:
		return
	w.spawn_cd = Intensity.interval(w, t.interval_now(ticks), population.x)  # The build-up's ramp
	_spawn_pack(w, t, ticks, room)


## Whether the hero stands in the boss room's host room on the calm-antechamber floor.
static func calm_antechamber(w: World, t: SpawnTable) -> bool:
	var f := w.floor_layout
	if t.calm_antechamber_floor <= 0 or w.floor_index != t.calm_antechamber_floor or f == null:
		return false
	return f.boss_host_room >= 0 and f.room_of(w.player_pos()) == f.boss_host_room


## Spawn points at least min_distance_m from the player, in their stored order. On a floor, only in the player's
## room or a neighbouring one (PLAN v0.2.0 "Spawning"), never the boss room; in a doorway (no room), any room
## qualifies.
static func far_points(w: World, ordinary_only := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := w.player_pos()
	var near := PackedInt32Array()
	var boss_room := -1
	if w.floor_layout != null:
		boss_room = w.floor_layout.boss_room
		var room := w.floor_layout.room_of(p)
		if room >= 0:
			near = w.floor_layout.neighbours(room)
			near.append(room)
	for q in w.spawn_points:
		if Kin.length(q - p) < w.spawner.min_distance_m:
			continue
		if w.floor_layout != null:
			var qr := w.floor_layout.room_of(q)
			if qr == boss_room or (not near.is_empty() and not near.has(qr)):
				continue
			if ordinary_only and (qr < 0 or Surges.barred_room(w.floor_layout, qr)):
				continue
		out.append(q)
	return out


## The far points within edge_band_m of their room's walls (all of them off a floor), or every far point when none
## is that close to an edge.
static func anchor_points(w: World, ordinary_only := false) -> PackedVector2Array:
	var far := far_points(w, ordinary_only)
	if w.floor_layout == null:
		return far
	var edge := PackedVector2Array()
	for q in far:
		var r := w.floor_layout.room_of(q)
		if r < 0:
			continue
		var rect := w.floor_layout.rooms[r]
		var to_edge := minf(
			minf(q.x - rect.position.x, rect.end.x - q.x),
			minf(q.y - rect.position.y, rect.end.y - q.y)
		)
		if to_edge <= w.spawner.edge_band_m:
			edge.append(q)
	return edge if not edge.is_empty() else far


## Indices into the mix that may spawn at `ticks` of floor time (open by tier or by curve phase, with a compiled
## enemy table). a biome's own kind (SpawnTable.biome_only: a signature or a variant) only
## on a floor of that biome (World.roster_kinds); so every biome spawns its roster: the shared core, its own kinds and
## the floor-unlocked kinds.
static func unlocked(w: World, t: SpawnTable, ticks: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in t.kinds.size():
		if t.row_open(k, ticks) and w.enemy_table(t.kinds[k]) != null and in_roster(w, t, k, ticks):
			out.append(k)
	return out


## A local variant takes the shared row's place when its curve opens.
static func in_roster(w: World, t: SpawnTable, k: int, ticks := -1) -> bool:
	return Region.allows(w, t, k, w.run_ticks if ticks < 0 else ticks)


## Up to `count` spots for a pack around `anchor`, in ring order (the anchor first): each in the anchor's room (on a
## floor), clear of walls by PACK_CLEARANCE_M and at least min_distance_m from the player.
static func pack_spots(w: World, anchor: Vector2, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := w.player_pos()
	var home := w.floor_layout.room_of(anchor) if w.floor_layout != null else -1
	for ring in RING_SPOTS.size():
		var n: int = RING_SPOTS[ring]
		for k in n:
			if out.size() >= count:
				return out
			var q := anchor
			if ring > 0:
				q = anchor + Kin.dir(k * 4096 / n + ring * 256) * (PACK_STEP_M * ring)
			if Kin.length(q - p) < w.spawner.min_distance_m:
				continue
			if home >= 0 and w.floor_layout.room_of(q) != home:
				continue
			if not _clear(w, q):
				continue
			out.append(q)
	return out


## Whether `q` is a walkable spot of room `home` (-1: any), clear of walls, away from the hero, and not
## in the boss room.
static func spot_ok(w: World, q: Vector2, home: int, min_hero_m: float) -> bool:
	if Kin.length(q - w.player_pos()) < min_hero_m:
		return false
	if w.floor_layout != null:
		var qr := w.floor_layout.room_of(q)
		if (
			qr == w.floor_layout.boss_room
			or w.floor_layout.arena_rooms.has(qr)
			or (home >= 0 and qr != home)
		):
			return false
	return _clear(w, q)


static func _clear(w: World, q: Vector2) -> bool:
	var r := PACK_CLEARANCE_M
	for k in w.walls_near(Rect2(q.x - r, q.y - r, r * 2.0, r * 2.0)):
		if Collide.circle_vs_obb(q, r, w.walls[k]) != Vector2.ZERO:
			return false
	return true


static func _spawn_pack(w: World, t: SpawnTable, ticks: int, room: int) -> void:
	var campaign := t.curve != null and t.intensity != null
	var pts := anchor_points(w, campaign)
	var open := unlocked(w, t, ticks)
	if pts.is_empty() or open.is_empty():
		return
	var weights := PackedInt32Array()
	for k in open:
		weights.append(t.weights[k])
	var area: PackComposition
	if campaign:
		area = PackComposition.new()
		area.preference = RegionalPressure.for_pack(w)
		area.read_area(w)
		area.adjust_weights(t, open, weights)
		weights = Region.weights_for(w, t, open, weights, area)
	var pick := Offers.pick(w.rng_ai, weights)  # Regional lead rows may mask out the rest.
	if pick < 0:
		return
	var entry := open[pick]
	var kind := t.kinds[entry]
	var first := w.rng_map.range_int(0, pts.size() - 1)
	var anchor := pts[first]
	var size := t.packs[entry] if entry < t.packs.size() else 0
	if size <= 0:
		size = w.rng_map.range_int(t.pack_min(w.floor_index), t.pack_max(w.floor_index))
	if t.pack_cap_now(ticks) > 0:  # The phase's largest pack
		size = mini(size, t.pack_cap_now(ticks))
	size = Intensity.pack_size(w, t, entry, size)  # One smaller while the hero struggles
	size = Elites.escort_size(w, size)  # ELITES.md E0: one smaller beside a room's elite
	if (
		campaign
		and w.run_floor == 1
		and w.intensity.regional_packs == 0
		and w.roster_kinds.has(kind)
	):
		size = 1  # Show the local creature alone before a group can rush a new player.
	size = mini(size, room)
	var spots: PackedVector2Array
	if area != null:
		var rng := RngStream.derive(w.seed_value, "ai:pack:%d" % ticks)
		var choice := PackFormation.anchor_index(w, area, pts, first, kind, rng.range_int(0, 99))
		var shape := PackFormation.shape_for(kind, size, rng.range_int(0, 99))
		anchor = pts[choice]
		spots = PackFormation.spots(w, anchor, size, shape, rng.chance_permille(500))
		if spots.size() < size and choice != first:
			# A more interesting angle must never shrink a pack that fit at the original point.
			var original := pack_spots(w, pts[first], size)
			if original.size() > spots.size():
				spots = original
				anchor = pts[first]
	else:
		spots = pack_spots(w, anchor, size)
	if area != null and not spots.is_empty():
		Region.landed(w, kind)
	for k in spots.size():
		w.add_enemy(kind, spots[k])
		scale_arrival(w, w.actors.size() - 1, ticks)
		# A Deep floor's room no longer brings an elite in its first pack (v0.5.5 DS's
		# deep_elite is gone). World.deep_elite_rooms stays for the saves that hold it. no spawn becomes an
		# elite any more (the Marked curse is gone); elites come from elite rooms (Elites).
	# An authored duo's partners join the pack (only in the cap's slack left, so they are dropped first)
	if t.pairings != null and not spots.is_empty():
		var open_kinds := PackedInt32Array()
		for k in open:
			open_kinds.append(t.kinds[k])
		if area != null:
			area.taken = spots
		Pairings.add_partners(w, t, kind, anchor, room - spots.size(), ticks, open_kinds, area)


## An enemy arriving now (actor i, just added): max HP and damage scaled by the danger tier (SpawnTable; the floor
## scaling is already in the compiled tables), then the Overrun's ×1.5 when it arrives there. also every
## enemy that joins mid-fight through World.queue_enemy (Splitlings, boss summons), so they match the spawner's.
## `ticks`: the floor time the tier is read at.
static func scale_arrival(w: World, i: int, ticks: int) -> void:
	var t := w.spawner
	if t == null:
		return
	var hp := t.hp_now(w.enemy_table(w.actors.kinds[i]).hp, ticks)
	w.actors.hp[i] = hp
	w.actors.max_hp[i] = hp
	w.actors.power[i] = t.power_now(ticks)
	Overrun.on_spawn(w, i)  # An Overrun enemy (x1.5 on the tier's HP and power)
	CatchUp.on_enemy(w, i)  # The floor's hidden catch-up, HP x m and damage x sqrt(m)
