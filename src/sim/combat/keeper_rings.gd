class_name KeeperRings
extends RefCounted
## Use the existing travelling ring store and geometry. Its age parameter
## becomes distance along the curve and runs backwards on contraction.


static func fire(w: World, spec: AttackSpec, ctx: AttackContext, side: float) -> void:
	var meta := ctx.wand
	var r := Attacks.area_radius(w, spec)
	var speed := spec.speed if spec.speed > 0.0 else SpecForms.BOLT_SPEED
	var ticks := spec.ring_flight if spec.ring_flight > 0 else SpecForms.BOLT_TICKS
	var dir := Kin.dir(ctx.angle)
	if spec.swirl > 0 and spec.swirl_group <= 0 and not meta.shotgun:
		dir = Kin.dir(WandRings.stream(w).range_int(0, 4095) + meta.lane * 677)
	var from := ctx.origin + dir * w.player.radius_m + dir.orthogonal() * side
	var orb := r * WandRings.WOBBLE_PERMILLE / 1000.0 if spec.swirl_group > 0 else 0.0
	var root := w.take_root()
	var c := AttackContext.make(
		ctx.origin, ctx.angle, KeeperVolley.estimate(meta), root, ctx.tags, ctx.effect_id
	)
	meta.ring_age = 0.0
	meta.extent = ticks * meta.reach
	meta.ring_pos = from
	var rings: Dictionary = w.wand_fields.get_or_add("travel", {})
	rings[root] = meta
	ModifierAbilities.add_ring(
		w, from, r, spec, c, 0, [dir * speed, orb, ctx.angle, 1, ticks * 4, 0]
	)


static func get_ring(w: World, k: int) -> Dictionary:
	return w.wand_fields.get("travel", {}).get(w.ab.ring_root[k], {})


static func advance(w: World, k: int, meta: Dictionary) -> void:
	var st := w.ab
	if w.tick <= st.ring_start[k]:
		return
	var t: float = meta.ring_age
	if meta.returning:
		t = maxf(0.0, t - meta.speed * meta.reverse / 1000.0)
	else:
		t = minf(meta.extent, t + meta.speed)
		KeeperVolley.ramp(meta, t / meta.extent)
	var to := ModifierAbilities.travel_centre(
		st.ring_pos[k],
		st.ring_vel[k],
		st.ring_orb[k],
		st.ring_orb_a[k],
		t,
		st.ring_curve[k] if k < st.ring_curve.size() else 0
	)
	var hit_wall := false
	var at: Vector2 = meta.ring_pos
	var clear := 1.0
	for wall in w.walls_along(at, to, WandRings.WALL_GAP_M):
		var hit := Collide.sweep_vs_obb(at, to, WandRings.WALL_GAP_M, w.walls[wall])
		if hit >= 0.0:
			hit_wall = true
			clear = minf(clear, maxf(0.0, hit - 0.001))
	meta.ring_pos = at.lerp(to, clear)
	meta.ring_age = lerpf(meta.ring_age, t, clear)
	if hit_wall or t == 0.0 or t == meta.extent:
		if meta.rewind and not meta.returning and not meta.native_return:
			meta.returning = true
		else:
			st.ring_end[k] = w.tick
