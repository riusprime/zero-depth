class_name KeeperPatterns
extends RefCounted
## Resolve the native form once. Multiplying its share by the native lane
## count before resampling the pattern preserves Twin and charge exactly.


static func rank(w: World, id: StringName) -> int:
	for code in w.mod_slots:
		if (
			code >= 0
			and code < w.item_tables.size()
			and w.item_tables[code].id == id
			and not WandLock.off(w, code)
			and AttackSlots.compiles(w, code)
		):
			return maxi(1, CardLevels.base_level(w, code))
	return 0


## Expansion scales the resolved collider. A shared scale must satisfy
## every affected dimension, including a well's aura and pull.
static func _size_limit(w: World, s: AttackSpec, c: AttackContext, radius: float) -> float:
	if RuneExplosion.is_rune(s):
		return 1.0  # Big Shot changes the reach, not the band thickness.
	if Laser.held(s):
		return 1000.0 / LaserMods.width_permille(w, LaserMods.mask(s))
	if s.form == AttackSpec.Form.RING:
		radius = s.radius_m  # Lane spacing is independent of the ring radius.
	var native := s.form_radius_m if s.form_radius_m > 0 else s.radius_m
	if c.wisp:
		native *= Wisps.SHOT_SIZE_PERMILLE / 1000.0
	var limit := native / radius if radius > 0.0 else 1.0
	if s.wave_mm > 0:
		var band := WaveMods.width_mm(w, s, WaveMods.mask(s))
		limit = minf(limit, float(s.wave_mm) / maxi(1, band))
	if s.void_mm > 0:
		var radii := VoidMods.radii(w, s)
		limit = minf(limit, float(s.void_mm) / maxi(1, radii.x))
		if radii.y > 0:
			limit = minf(limit, float(s.void_pull_mm) / radii.y)
	return limit


static func describe(w: World, s: AttackSpec, c: AttackContext, meta: Dictionary) -> Dictionary:
	var lm := LanceMods.mask(s) if s.lance > 0 else 0
	var gm := GlaiveMods.mask(s) if s.glaive > 0 else 0
	var sm := SeekerMods.mask(s) if s.seekers > 0 else 0
	var wm := WaveMods.mask(s) if s.wave_mm > 0 else 0
	var vm := VoidMods.mask(s) if s.void_mm > 0 else 0
	var offsets := Attacks.shot_offsets(s)
	if s.form == AttackSpec.Form.BOLT and s.has_tag(&"weapon"):
		offsets = Abilities.shot_offsets(w, offsets)
	if lm & LanceMods.HALO and c.lance_full:
		offsets = LanceMods.halo_offsets(w, lm, true, s.fan_extra)
	if gm & GlaiveMods.HALO:
		offsets = GlaiveMods.halo_offsets(w, gm, s.fan_extra)
	if sm:
		offsets = SeekerMods.offsets(w, s, sm)
	var radius := s.radius_m * c.size_permille / 1000.0
	radius *= GlaiveMods.wide(w, gm) / 1000.0
	radius *= SeekerMods.wide(w, sm) / 1000.0
	if s.form == AttackSpec.Form.RING:
		radius = minf(Attacks.area_radius(w, s) * 0.3, 0.55)
	var sides := GunForms.lanes(s, radius)
	var turns := GunForms.lane_turns(s)
	var native := offsets.size() * turns.size()
	var share := s.share_permille if s.share_permille > 0 else 1000
	share = Attacks.form_damage(w, s, share, lm, gm, wm, c.lance_full)
	if s.seekers > 0:
		share = SeekerMods.dart_milli(w, s, 1000, sm) / 1000
	var total := native * share
	if RuneExplosion.is_rune(s):
		native = s.twin + 1
		total = 1000 + s.twin * (s.share_permille if s.share_permille > 0 else 700)
	elif Laser.held(s):
		native = s.twin + 1
		total = native * share
	elif s.form == AttackSpec.Form.RING and s.ring_share_permille > 0:
		total = total * s.ring_share_permille / 1000
	var rear := total * s.back_permille / 1000
	if vm & VoidMods.BACKFIRE:
		rear = share * VoidMods.param(w, "back_share") / 1000
	if gm & GlaiveMods.BACKFIRE:
		rear = share * GlaiveMods.param(w, "back_share") / 1000
	if lm & LanceMods.BACKFIRE:
		rear = share * LanceMods.param(w, "back_share") / 1000
	var halo := rank(w, &"halo_shot") > 0 and (s.lance <= 0 or c.lance_full)
	if Laser.held(s):
		if halo:
			native += 3 + s.fan_extra
			total += (3 + s.fan_extra) * s.fan_value(LaserMods.param(w, "halo_share"))
		if rank(w, &"gun_backfire"):
			rear = LaserMods.param(w, "back_share")
	var heavy := rank(w, &"gun_big_shot") > 0
	var want := native + int(rear > 0)
	if meta.shotgun:
		want = 1 + 2 * meta.shotgun + rank(w, &"gun_twin") - int(heavy)
		if halo:
			want = maxi(want, native)
	var split := rank(w, &"split_shot")
	if split > 0:
		split += 1
	var speed := s.speed
	var life := s.life_ticks
	var bounces := s.bounces
	var lap := 0
	if vm:
		speed = VoidMods.speed(w, s)
		life = VoidMods.flight_life(w, s)
		lap = VoidMods.life(w, s) - life
		bounces = VoidMods.bounces(w, s)
	if lm:
		bounces = LanceMods.bounces(w, lm, c.lance_full, bounces)
	if s.glaive > 0:
		speed = GlaiveMods.speed(w, s, gm)
		life = GlaiveMods.life(w, s, gm)
		lap = GlaiveMods.lap_ticks(w, gm)
		life -= lap
		bounces = GlaiveMods.bounces(w, gm, bounces)
	if wm:
		speed = WaveMods.speed(w, s, wm)
		bounces = WaveMods.bounces(w, wm, bounces)
	if sm:
		lap = SeekerMods.lap_ticks(w, sm) + SeekerMods.hold_ticks(w, sm)
		bounces = SeekerMods.bounces(w, sm, bounces)
	if (
		(lm & LanceMods.RICOCHET and c.lance_full)
		or gm & GlaiveMods.RICOCHET
		or sm & SeekerMods.RICOCHET
		or wm & WaveMods.RICOCHET
	):
		bounces += s.ricochet_extra
	var pierce := c.extra_pierce + SeekerMods.pierce(w, sm)
	if sm & SeekerMods.PIERCE:
		pierce += s.pierce_extra
	if meta.expansion:
		meta.limit = _size_limit(w, s, c, radius)
	return {
		"want": want,
		"native": native,
		"total": total,
		"rear": rear,
		"split": split,
		"offsets": offsets,
		"sides": sides,
		"turns": turns,
		"halo": halo,
		"speed": speed,
		"radius": radius,
		"life": life,
		"lap": lap,
		"bounces": bounces,
		"pierce": pierce
	}


static func echoes(w: World, s: AttackSpec, ctx: AttackContext, meta: Dictionary) -> Array:
	var result := []
	if s.repeat_delay_ticks > 0 and not Laser.held(s) and not RuneExplosion.is_rune(s):
		for n in 1 if meta.burst else maxi(1, s.repeats):
			result.append(
				Vector2i(
					s.repeat_delay_ticks + n * ModifierRuntime.REPEAT_GAP_TICKS,
					s.repeat_damage_permille
				)
			)
	elif rank(w, &"gun_echo"):
		if Laser.held(s):
			result.append(
				Vector2i(
					LaserMods.ticks(LaserMods.param(w, "echo_delay_ms")),
					LaserMods.param(w, "echo_share")
				)
			)
		if RuneExplosion.is_rune(s):
			result.append(
				Vector2i(RuneMods.param(w, "echo_delay_ticks"), RuneMods.param(w, "echo_share"))
			)
		if s.glaive > 0:
			result.append(
				Vector2i(
					GlaiveMods.ticks(GlaiveMods.param(w, "echo_delay_ms")),
					GlaiveMods.param(w, "echo_share")
				)
			)
		elif s.lance > 0:
			result.append(
				Vector2i(
					LanceMods.ticks(LanceMods.param(w, "echo_delay_ms")),
					LanceMods.param(w, "echo_share")
				)
			)
		elif s.wave_mm > 0:
			result.append(
				Vector2i(
					WaveMods.ticks(WaveMods.param(w, "echo_delay_ms")),
					WaveMods.param(w, "echo_share")
				)
			)
		elif s.seekers > 0:
			result.append(
				Vector2i(SeekerMods.param(w, "echo_delay_ticks"), SeekerMods.param(w, "echo_share"))
			)
	if not ctx.wisp and not w.starbound.is_empty():
		for n in Starbound.echo_repeats(w, w.launch_count):
			result.append(
				Vector2i(Starbound.ECHO_DELAY_TICKS + n * ModifierRuntime.REPEAT_GAP_TICKS, 1000)
			)
	return result


static func live_room(w: World, s: AttackSpec, fit: int) -> int:
	if s.form == AttackSpec.Form.RING:
		return mini(fit, WandRings.RINGS_MAX - w.ab.ring_pos.size())
	if s.form != AttackSpec.Form.BOLT:
		return fit
	fit = mini(fit, w.tuning.player_shots_max - w.player_projectiles())
	var cap := s.alive_max
	if s.void_mm:
		return mini(fit, VoidMods._room(w))
	if s.glaive:
		cap = GlaiveMods.param(w, "live_max")
	if s.wave_mm:
		cap = WaveMods.param(w, "live_max")
	if s.seekers:
		cap = SeekerMods.param(w, "live_max")
	if cap > 0:
		fit = mini(fit, cap - w.player_projectiles_of(s.id))
	return maxi(0, fit)


static func angles(
	w: World, s: AttackSpec, p: Dictionary, meta: Dictionary, row: Dictionary, fit: int
) -> Dictionary:
	var turns := PackedInt32Array()
	var sides := PackedFloat32Array()
	var rear := maxi(1, (fit + 1) / 3) if fit > 1 and p.rear > 0 else 0
	var front := fit - rear
	var primary := (front - 1) / 2
	if p.halo:
		primary = 0
	var offsets: PackedInt32Array = p.offsets
	if s.swirl and not meta.shotgun and s.form == AttackSpec.Form.BOLT:
		offsets = WandRings.swirl_offsets(w, offsets)
	for j in fit:
		var n := front if j < front else rear
		var k := j if j < front else j - front
		var turn := 0 if j < front else 2048
		var side := 0.0
		if p.halo:
			turn += (4096 * k + 2048 * (row.beat % 2)) / n
		elif meta.shotgun:
			if n > 1:
				turn += roundi((k / float(n - 1) - 0.5) * meta.arc)
		elif not RuneExplosion.is_rune(s):
			var pick := (2 * k + 1) * int(p.native) / (2 * n)
			var li := pick % int(p.turns.size())
			turn += offsets[mini(offsets.size() - 1, pick / int(p.turns.size()))] + p.turns[li]
			side = p.sides[li]
		turns.append(turn)
		sides.append(side)
	return {"turns": turns, "sides": sides, "primary": primary, "front": front}


static func bolt(w: World, s: AttackSpec, ctx: AttackContext, side: float, p: Dictionary) -> void:
	var meta := ctx.wand
	var dir := Kin.dir(ctx.angle)
	var r: float = p.radius
	var gap: float = (
		w.player.radius_m + r * meta.size + Attacks.MUZZLE_GAP_M
		if ctx.muzzle_m < 0.0
		else ctx.muzzle_m
	)
	var muzzle: Vector2 = ctx.origin + dir * gap + Vector2(-dir.y, dir.x) * side
	# A wide muzzle, including either Twin offset, cannot spawn beyond a thin wall.
	var clear := 1.0
	for wall in w.walls_along(ctx.origin, muzzle, r * meta.size):
		var hit := Collide.sweep_vs_obb(ctx.origin, muzzle, r * meta.size, w.walls[wall])
		if hit >= 0.0:
			clear = minf(clear, hit)
	muzzle = ctx.origin.lerp(muzzle, clear)
	var speed: float = p.speed
	var life: int = p.life
	meta.disc = s.glaive > 0 and not meta.child
	meta.meters = speed * life * meta.reach * (0.5 if meta.disc else 1.0)
	meta.radius = r
	meta.velocity = speed
	meta.lap = p.lap
	meta.born = w.tick
	meta.path = [muzzle]
	meta.hits = {}
	meta.distance = 0.0
	meta.last_pos = muzzle
	meta.direction = ctx.angle
	if s.swirl > 0 and meta.shotgun:
		var seed_value := "%s:%d:%d:%d" % [WandRings.STREAM, meta.cycle, meta.beat, meta.lane]
		meta.swirl = RngStream.derive(w.seed_value, seed_value).range_int(
			-WandRings.SWIRL_HALF, WandRings.SWIRL_HALF
		)
	meta.field = s.void_mm > 0 or s.wave_mm > 0
	meta.timed = s.void_mm > 0 and not meta.child and not meta.echo
	meta.mine = s.mine_ticks > 0
	var approx := KeeperVolley.estimate(meta)
	w.queue_projectile(
		w.actors.ids[0],
		ActorStore.TEAM_PLAYER,
		muzzle,
		dir * speed * meta.speed,
		approx,
		r * meta.size,
		maxi(1, life + p.lap),
		ctx.tags,
		p.bounces,
		s.key
	)
	if s.seekers:
		w.set_pending_milli(approx * 1000)
	if p.pierce:
		w.set_pending_pierce(p.pierce)
	var kind := (
		ProjectileStore.SECONDARY
		if ctx.secondary or meta.back or (s.share_permille > 0 and not meta.primary)
		else 0
	)
	if ctx.repeat:
		kind |= ProjectileStore.REPEAT
	if kind:
		w.set_pending_second(kind)
	var slot := FusionFlight.slot(w, s, ctx)
	if slot >= 0 and not meta.child:
		w.set_pending_fusion(slot)
	var link := Remnants.link_of(s) if not s.hooks.is_empty() else null
	if link != null:
		w.set_pending_link(link.child.key)
	w.set_pending_wand(meta)


static func split(w: World, hook: AttackHook, parent: Dictionary, ctx: AttackContext) -> bool:
	var s := hook.child
	var want := maxi(1, s.count)
	var n := KeeperVolley.children(w, parent, live_room(w, s, want))
	if n == 0:
		return false
	# ShotCap.tree may have merged four shards into three before this hit.
	# Keep the compiled geometry but pay the original siblings' damage once.
	var siblings: int = KeeperVolley.pool(w, parent).pattern.split
	for j in n:
		var meta := fragment(parent, hook.damage_permille, want, n, siblings)
		if meta.expansion:
			meta.limit = _size_limit(w, s, ctx, s.radius_m)
			KeeperVolley.ramp(meta, parent.progress)
		ctx.wand = meta
		ctx.angle = (
			(int(parent.direction) + (roundi(s.spread * (j / float(n - 1) - 0.5)) if n > 1 else 0))
			& 4095
		)
		ctx.secondary = true
		bolt(
			w,
			s,
			ctx,
			0.0,
			{
				"radius": s.radius_m,
				"speed": s.speed,
				"life": s.life_ticks,
				"lap": 0,
				"pierce": 0,
				"bounces": s.bounces
			}
		)
	return true


static func fragment(
	parent: Dictionary, share: int, want: int, fit: int, siblings := 0
) -> Dictionary:
	var meta := parent.duplicate()
	meta.child = true
	meta.children = 0
	meta.start_progress = parent.progress
	meta.share = int(parent.share) * share * maxi(want, siblings) / (1000 * fit)
	meta.credit = int(parent.credit) * want / fit
	meta.merge = ShotCap.grow_permille(want, fit, 2000) / 1000.0
	KeeperVolley.ramp(meta, parent.progress)
	return meta


## Native split events retain their own trigger and stats. The reservation
## belongs to this parent, so missing another parent cannot improve the hit.
static func branch(w: World, i: int, spec: AttackSpec, origin: Vector2, target := -1) -> bool:
	var parent := KeeperVolley.lane(w, i)
	if parent.is_empty():
		return false
	if parent.child or parent.returning or not parent.children:
		return true
	var p := w.projectiles
	var want := 2 + spec.split_extra
	var speed := spec.speed
	var radius: float = parent.radius
	var life := spec.life_ticks
	var share := 0
	var turn := 0
	var bounces := 0
	if spec.glaive:
		share = GlaiveMods.param(w, "split_share")
		speed = GlaiveMods.speed(w, spec, GlaiveMods.mask(spec))
		life = maxi(
			1, roundi(GlaiveMods.mm(GlaiveMods.param(w, "split_len_mm")) / maxf(speed, 0.001))
		)
		radius *= GlaiveMods.param(w, "split_wide") / 1000.0
		turn = 4096 * GlaiveMods.param(w, "split_deg") / 360
	elif spec.seekers:
		share = SeekerMods.param(w, "split_share")
		want = SeekerMods.param(w, "split_count") + spec.split_extra
		turn = 4096 * SeekerMods.param(w, "split_deg") / 360
		bounces = SeekerMods.bounces(w, SeekerMods.mask(spec), 0)
	elif spec.wave_mm:
		share = WaveMods.param(w, "split_share")
		speed = WaveMods.speed(w, spec, WaveMods.mask(spec))
		life = maxi(1, roundi(WaveMods.mm(WaveMods.param(w, "split_len_mm")) / maxf(speed, 0.001)))
		turn = 4096 * WaveMods.param(w, "split_deg") / 360
	elif spec.void_mm:
		want = VoidMods.mini_count(spec)
		share = VoidMods.param(w, "split_share")
		speed = 0.0
		life = VoidMods.ticks(VoidMods.param(w, "split_life_ms"))
	var fit := KeeperVolley.children(w, parent, live_room(w, spec, want))
	var heading := Kin.angle_of(Vector2(p.vel_x[i], p.vel_y[i]))
	for k in fit:
		var angle := heading + (turn - 2 * turn * k / (fit - 1) if fit > 1 else 0)
		var at := origin
		if spec.void_mm:
			angle = heading + k * 4096 / fit
			at = BombMods.clear_point(
				w, at, Kin.dir(angle), VoidMods.mm(VoidMods.param(w, "split_dist_mm"))
			)
		var meta := fragment(parent, spec.split_value(share), want, fit)
		meta.native_return = false
		meta.skip = w.actors.ids[target] if target >= 0 else -1
		var ctx := AttackContext.make(at, angle, parent.base, 0, p.tags[i], &"")
		ctx.wand = meta
		ctx.depth = 1
		ctx.secondary = true
		ctx.muzzle_m = 0.0 if target < 0 else w.actors.radius[target] + radius * meta.size + 0.02
		bolt(
			w,
			spec,
			ctx,
			0.0,
			{
				"radius": radius,
				"speed": speed,
				"life": life,
				"lap": 0,
				"pierce": 0,
				"bounces": bounces
			}
		)
	return true


static func child_spawn(w: World, i: int, meta: Dictionary) -> void:
	var p := w.projectiles
	var s := w.mx
	var spec := Attacks.projectile_spec(w, i)
	if spec == null:
		return
	if spec.glaive:
		p.ret[i] = 0
		p.pierce_left[i] = GlaiveMods.SMALL_PIERCE
		var k := GlaiveMods.row_of(s, p.ids[i])
		if k >= 0:
			s.gm_kind[k] |= GlaiveMods.F_SMALL | GlaiveMods.F_NOFOLLOW
	elif spec.seekers:
		var k := SeekerMods.row_of(s, p.ids[i])
		if k >= 0:
			s.sk_kind[k] |= SeekerMods.F_CHILD | SeekerMods.F_NOFOLLOW
			s.sk_aux[k] = meta.skip + 1
	elif spec.wave_mm:
		var k := WaveMods.row_of(s, p.ids[i])
		if k >= 0:
			s.wm_kind[k] |= WaveMods.F_SMALL | WaveMods.F_NOFOLLOW
			s.wm_w[k] = s.wm_w[k] * WaveMods.param(w, "split_wide") / 1000
	elif spec.void_mm:
		var k := VoidMods.row_of(s, p.ids[i])
		if k >= 0:
			s.vm_kind[k] |= VoidMods.F_NOFOLLOW | VoidMods.F_STOPPED
			s.vm_aura[k] = meta.get("aura", VoidMods.param(w, "split_aura_mm"))
			s.vm_pull[k] = meta.get("pull", VoidMods.param(w, "split_pull_mm"))


static func void_echo(
	w: World, i: int, spec: AttackSpec, at: Vector2, aura: int, pull: int
) -> void:
	var parent := KeeperVolley.lane(w, i)
	if parent.child or parent.echo or parent.beat > 0 or live_room(w, spec, 1) <= 0:
		return
	if KeeperVolley.spend(w, parent, 1) == 0:
		return
	var meta := parent.duplicate()
	meta.echo = true
	meta.children = 0
	meta.returning = false
	meta.share = int(meta.share) * VoidMods.param(w, "echo_share") / 1000
	meta.aura = maxi(1, aura * VoidMods.param(w, "echo_aura") / 1000)
	meta.pull = maxi(1, pull * VoidMods.param(w, "echo_pull") / 1000)
	meta.erase("end_tick")
	meta.erase("out_ticks")
	KeeperVolley.ramp(meta, 0.0)
	var life := maxi(1, VoidMods.flight_life(w, spec) * VoidMods.param(w, "echo_life") / 1000)
	var ctx := AttackContext.make(at, parent.direction, parent.base, 0, w.projectiles.tags[i], &"")
	ctx.wand = meta
	ctx.repeat = true
	ctx.secondary = true
	ctx.muzzle_m = 0.0
	bolt(
		w,
		spec,
		ctx,
		0.0,
		{"radius": spec.radius_m, "speed": 0.0, "life": life, "lap": 0, "pierce": 0, "bounces": 0}
	)
