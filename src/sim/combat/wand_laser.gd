class_name WandLaser
extends RefCounted
## The native lance strikes on its launch tick. Accelerator changes the visible
## front. Rewind then sweeps the recorded legs in reverse against live bodies.


static func fire(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var meta := ctx.wand
	var copy := spec.copy()
	copy.reach_m *= meta.reach
	var mask := LaserMods.mask(spec)
	var angle := LaserMods.heading(w, mask, ctx.angle)
	var width := LaserMods.width_permille(w, mask)
	KeeperVolley.ramp(meta, 0.0)
	var radius := spec.radius_m * width / 1000.0
	var offset := 0.0
	if spec.twin > 0 and not meta.shotgun:
		var lanes := GunForms.lanes(spec, Laser.LANE_RADIUS_M)
		offset = lanes[mini(int(meta.lane), lanes.size() - 1)]
	var way := LaserMods.lane_start(w, ctx.origin, angle, offset)
	if mask & LaserMods.HOMING:
		# A fan keeps its quarter-range spread before bending toward targets.
		var seek_origin := ctx.origin
		if meta.shotgun:
			seek_origin += Kin.dir(angle) * copy.reach_m * 0.25
		var routes := LaserHoming.routes(w, copy, seek_origin, angle, 1)
		if not routes.is_empty() and not routes[0].ids.is_empty():
			var start: Vector2 = way.from
			way = LaserHoming.bow(
				w,
				copy,
				seek_origin,
				angle,
				0,
				PackedFloat32Array([offset]),
				PackedInt32Array([0]),
				routes[0],
				radius * meta.size
			)
			if meta.shotgun:
				way.pts.insert(0, way.from)
				way.from = start
	var path := LaserMods._path(w, copy, mask, way, radius, meta)
	var beams: Array[Dictionary] = path.legs
	if beams.is_empty():
		return false
	var full := Laser.shot_damage(
		w, Laser.full_milli_of(spec, ctx.damage) * LaserMods.damage_permille(w, mask) / 1000
	)
	var row := {
		"meta": meta,
		"full": full,
		"falloff": 1000,
		"root": w.take_root(),
		"tags": ctx.tags,
		"seen": {},
		"reach": copy.reach_m,
		"legs": [],
		"tick": w.tick,
		"front": 0.0,
		"length": 0.0,
		"key": spec.key
	}
	var landed := false
	for b in beams:
		b.kind = LaserMods.K_MAIN
		b.lane = meta.lane
		b.wmul = roundi(1000.0 * b.width / spec.radius_m)
		b.end = false
		row.length = b.start + Kin.length(b.to - b.from)
		landed = _strike(w, spec, row, b) or landed
		var leg := b.duplicate()
		leg.erase("hits")
		leg.erase("at")
		row.legs.append(leg)
	beams[-1].end = true
	row.legs[-1].end = true
	KeeperVolley.ramp(meta, row.length / copy.reach_m)
	if meta.primary and not meta.echo and meta.beat == 0:
		var end := AttackContext.make(ctx.origin, ctx.angle, full, row.root, ctx.tags, &"")
		end.wand = meta
		Attacks.run_on_end(w, spec, end, path.tip)
	if mask & LaserMods.SPLIT and path.first > 0:
		_split(w, spec, path, row, radius)
	if not meta.echo and not meta.back:
		if not w.fusions.is_empty():
			if meta.beat == 0 and meta.primary:
				var rail := beams
				if meta.shotgun and meta.angle != ctx.angle:
					var center := LaserMods.lane_start(w, ctx.origin, meta.angle, 0.0)
					var trace := LaserMods._path(w, copy, mask, center, radius, meta.duplicate())
					rail = trace.legs
					for b in rail:
						b.lane = 0
						b.kind = LaserMods.K_MAIN
				LiveRail.cast(w, spec, rail, full)
			RangedFusions.beam(w, beams, full, meta)
		if w.powers != null and meta.primary and meta.beat == 0 and meta.rewind == 0:
			PowerSalvos.embed_beams(w, beams)
	if meta.accelerator or (meta.rewind and not meta.native_return):
		var pending: Array = w.wand_fields.get_or_add("beams", [])
		pending.append(row)
		_step(w, spec, row)
	else:
		LaserMods.record(w, beams, true)
	return landed


static func _strike(w: World, spec: AttackSpec, row: Dictionary, b: Dictionary) -> bool:
	var meta: Dictionary = row.meta
	var landed := false
	var c := AttackContext.make(
		b.from, Kin.angle_of(b.to - b.from), row.full, row.root, row.tags, &""
	)
	c.wand = meta
	c.secondary = meta.echo or meta.back or meta.child
	c.repeat = meta.echo
	c.feed_x = maxi(1, LaserMods.param(w, "lance_feed"))
	for j in b.hits.size():
		var i: int = b.hits[j]
		var id := w.actors.ids[i]
		if row.seen.has(id):
			continue
		row.seen[id] = true
		if not meta.returning and not meta.child:
			meta.progress = clampf((b.start + Kin.length(b.at[j] - b.from)) / row.reach, 0.0, 1.0)
		c.damage = KeeperVolley.damage(w, meta, id, int(row.full) * row.falloff / 1000)
		c.base_damage = row.full
		row.falloff = Laser.falloff_next(w, row.falloff)
		landed = Laser.hit(w, spec, c, i, b.from, b.at[j], not meta.echo) or landed
	return landed


static func _split(
	w: World, spec: AttackSpec, path: Dictionary, row: Dictionary, radius: float
) -> void:
	var want := 2 + spec.split_extra
	var fit := KeeperVolley.children(w, row.meta, want)
	if fit <= 0:
		return
	var share := spec.split_value(LaserMods.param(w, "split_share"))
	var spread := LaserMods.deg(LaserMods.param(w, "split_deg"))
	var rays: Array[Dictionary] = []
	for j in fit:
		var angle := (
			int(path.first_heading) + (0 if fit == 1 else -spread + 2 * spread * j / (fit - 1))
		)
		var b := LaserMods.ray(
			w,
			path.first_at,
			Kin.dir(angle),
			LaserMods.mm(LaserMods.param(w, "split_mm")),
			radius * row.meta.size,
			Laser.ALL,
			{int(path.first): true}
		)
		LaserMods._tag(
			b,
			LaserMods.K_SPLIT,
			row.meta.lane,
			share,
			roundi(1000.0 * radius * row.meta.size / spec.radius_m)
		)
		var child := row.duplicate()
		child.meta = row.meta.duplicate()
		child.meta.child = true
		child.meta.share = int(row.meta.share) * want * share / (fit * 1000)
		child.seen = {}
		child.falloff = 1000
		_strike(w, spec, child, b)
		rays.append(b)
	LaserMods.record(w, rays, true)


static func advance(w: World) -> void:
	var rows: Array = w.wand_fields.beams
	for k in range(rows.size() - 1, -1, -1):
		var row: Dictionary = rows[k]
		if row.tick == w.tick:
			continue
		var spec := Modifiers.book(w).find(row.key)
		if spec == null or w.player_dead() or _step(w, spec, row):
			rows.remove_at(k)
	if rows.is_empty():
		w.wand_fields.erase("beams")


static func _step(w: World, spec: AttackSpec, row: Dictionary) -> bool:
	var meta: Dictionary = row.meta
	var shown: Array[Dictionary] = []
	var back: bool = meta.returning
	var old: float = row.front
	if back:
		row.front = maxf(0.0, old - row.reach * meta.speed * meta.reverse / 7000.0)
	else:
		KeeperVolley.ramp(meta, old / row.reach)
		row.front = minf(
			row.length, old + row.reach * meta.speed / (7.0 if meta.accelerator else 1.0)
		)
	for j in row.legs.size():
		var b: Dictionary = row.legs[-j - 1 if back else j]
		var length := Kin.length(b.to - b.from)
		var lower := maxf(b.start, row.front if back else 0.0)
		var upper := minf(b.start + length, old if back else row.front)
		if upper <= lower or length <= 0.0001:
			continue
		var leg := b.duplicate()
		leg.front = true
		leg.returning = back
		# An advancing tip has no wall impact until the front actually reaches it.
		if back or upper < b.start + length:
			leg.wall = false
			leg.impact = false
		var dir: Vector2 = (b.to - b.from) / length
		leg.from = b.from + dir * ((upper if back else lower) - b.start)
		leg.to = b.from + dir * ((lower if back else upper) - b.start)
		if back:
			var radius: float = (
				spec.radius_m
				* LaserMods.width_permille(w, LaserMods.mask(spec))
				* meta.size
				/ 1000.0
			)
			var hit := LaserMods.ray(w, leg.from, -dir, upper - lower, radius, Laser.ALL, {})
			leg.to = hit.to
			leg.wmul = roundi(radius / spec.radius_m * 1000)
			_strike(w, spec, row, hit)
			if hit.wall:
				leg.wall = true
				leg.impact = true
				shown.append(leg)
				row.front = 0.0
				break
		shown.append(leg)
	if not shown.is_empty():
		LaserMods.record(w, shown, true)
	if back:
		return row.front <= 0.0
	if row.front < row.length:
		return false
	if meta.rewind <= 0 or meta.native_return:
		return true
	KeeperVolley.ramp(meta, row.length / row.reach)
	meta.returning = true
	row.falloff = 1000
	row.seen = {}
	return false
