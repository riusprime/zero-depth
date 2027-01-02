class_name KeeperVolley
extends RefCounted
## A paid shot owns one immutable pattern and a finite list of releases. Only
## plain values cross ticks. Projectile ids, not mutable store indices, bind
## lanes to the shared damage and application ledgers.

const UNIT := 1000000
const PER_HIT_UNIT := UNIT / WandAllowance.HP
const ID_ACCEL := &"gun_accelerator"
const ID_GROW := &"gun_expansion"
const ID_FAN := &"gun_shotgun"
const ID_BURST := &"gun_burst"
const ID_REWIND := &"gun_rewind"


static func lane(w: World, pi: int) -> Dictionary:
	if w.wand_lanes.is_empty() or pi < 0 or pi >= w.projectiles.size():
		return {}
	return w.wand_lanes.get(w.projectiles.ids[pi], {})


static func pool(w: World, meta: Dictionary) -> Dictionary:
	if meta.is_empty():
		return {}
	return w.wand_cycles.get(meta.cycle, {})


static func _bonus(w: World, id: StringName, rank: int) -> int:
	return KeeperWandCards.bonus_bp(id, rank, KeeperWandCards.multiplier(w, id))


static func profile(w: World) -> Dictionary:
	var a := KeeperWandCards.rank(w, ID_ACCEL)
	var g := KeeperWandCards.rank(w, ID_GROW)
	var q := KeeperWandCards.rank(w, ID_FAN)
	var b := KeeperWandCards.rank(w, ID_BURST)
	var r := KeeperWandCards.rank(w, ID_REWIND)
	var bonus := _bonus(w, ID_BURST, b)
	return {
		"accelerator": a,
		"expansion": g,
		"shotgun": q,
		"burst": b,
		"rewind": _bonus(w, ID_REWIND, r) / 10,
		"reverse": 1000 + 250 * r,
		"accel_rate": mini(2000, KeeperWandCards.multiplier(w, ID_ACCEL)) / 1000.0,
		"grow_rate": mini(2000, KeeperWandCards.multiplier(w, ID_GROW)) / 1000.0,
		"reach": [1.0, 0.70, 0.60, 0.55][q],
		"arc": [0, 398, 569, 740][q],
		"close": _bonus(w, ID_FAN, q) / 10,
		"bonus": bonus,
		"beats": 1 if b == 0 else b + 2,
		"returning": false,
		"window": 0,
		"child": false,
		"echo": false,
		"back": false,
		"progress": 0.0,
		"size": 1.0,
		"speed": 1.0,
		"merge": 1.0,
		"limit": 1.0,
	}


static func starting_size(rank: int, width: float, native: float) -> float:
	return minf(0.90 * native, width * (0.65 - 0.05 * rank))


static func ramp(meta: Dictionary, progress: float) -> void:
	meta.progress = clampf(progress, 0.0, 1.0)
	var a: int = meta.accelerator
	if a > 0:
		var t := minf(1.0, meta.progress * meta.accel_rate)
		meta.speed = lerpf(0.75, [1.0, 1.75, 2.25, 3.0][a], t)
	var width: float = meta.merge * (0.75 if meta.shotgun else 1.0)
	var g: int = meta.expansion
	meta.size = width
	if g > 0:
		var t := minf(1.0, meta.progress * meta.grow_rate)
		var start := starting_size(g, width, meta.limit)
		var end := minf(3.0 * meta.limit, width * (1.0 + 0.5 * g))
		meta.size = lerpf(start, end, t)


## Multipliers in ten-thousandths preserve Burst IV's quarter percent.
static func factor(meta: Dictionary) -> int:
	if meta.returning:
		return (10000 if meta.get("disc", false) else 0) + meta.rewind * 10
	var fade := clampf((1.0 - meta.progress) / 0.75, 0.0, 1.0)
	return 10000 + meta.bonus + roundi(meta.close * 10 * fade)


static func damage(w: World, meta: Dictionary, actor_id: int, base_damage: int) -> int:
	if meta.is_empty():
		return base_damage
	var data := pool(w, meta)
	var key := channel(meta, actor_id)
	if meta.get("blast", false):
		key = "blast:" + key
	# Keep a whole-point value for hooks and a high-precision value for
	# the actual hit. Armour and crits apply before HP is rounded.
	var budget: int = base_damage * meta.share * factor(meta) / 10000
	if not meta.get("blast", false):
		meta.contact_units = (budget + PER_HIT_UNIT / 2) / PER_HIT_UNIT
	var value: int = budget + data.get(key, UNIT / 2)
	data[key] = value % UNIT
	return value / UNIT


static func channel(meta: Dictionary, actor_id: int) -> String:
	return (
		"%d:%d:%d:%d:%d"
		% [actor_id, int(meta.returning), int(meta.child), int(meta.echo), int(meta.back)]
	)


static func estimate(meta: Dictionary) -> int:
	return maxi(1, (int(meta.base) * meta.share * factor(meta) / 10000 + UNIT / 2) / UNIT)


## Extra launches consume only unassigned or reserved signature slots. They
## cannot steal future scheduled beats from an already paid attack.
static func spend(w: World, meta: Dictionary, want: int) -> int:
	var data := pool(w, meta)
	if data.is_empty():
		return 0
	var n := mini(want, data.spare)
	data.spare -= n
	var fit := ShotCap.room(w, n, false)
	ShotCap.spend(w, fit)
	return fit


static func children(w: World, meta: Dictionary, want: int) -> int:
	if meta.is_empty() or meta.returning or meta.child:
		return 0
	var n := mini(want, meta.children)
	meta.children = 0
	var fit := ShotCap.room(w, n, false)
	ShotCap.spend(w, fit)
	return fit


static func schedule(period: int, beats: int, gap: int) -> Array:
	var result := []
	var step := mini(gap, (period - 1) / maxi(1, beats - 1))
	for i in beats:
		var delay := i * step if period >= beats else i * period / beats
		if not result.is_empty() and result[-1].delay == delay:
			result[-1].weight += 1
		else:
			result.append({"delay": delay, "weight": 1, "beat": i, "echo": 0})
	return result


static func allocate(rows: Array, want: int, cap: int, split: int) -> int:
	var parents := mini(want * rows.size(), maxi(rows.size(), cap / 2) if split > 0 else cap)
	if split > 0:
		parents = mini(parents, 6)
	var shards := mini(cap - parents, parents * split)
	var previous := 0
	for i in rows.size():
		var count := parents / rows.size() + int(i < parents % rows.size())
		rows[i].count = count
		rows[i].children = []
		for j in count:
			rows[i].children.append(shards / parents + int(previous + j < shards % parents))
		previous += count
	return cap - parents - shards


static func fire(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var meta := profile(w)
	meta.cycle = w.take_root()
	meta.start = w.tick
	var period := maxi(1, (ItemEffects.shot_period_milli_of(w, spec) + w.shot_carry) / 1000)
	if ctx.wisp:
		period = maxi(1, spec.wisp_ticks)
	var rows := schedule(period, meta.beats, 8 - meta.burst)
	meta.last = w.tick + rows[-1].delay
	meta.native_return = WandAllowance.native_return(w, spec, ctx)
	var pattern := KeeperPatterns.describe(w, spec, ctx, meta)
	meta.native = pattern.native
	var cap := ShotCap.per_attack(w)
	if cap <= 0:
		cap = 12
	var signature := mini(cap - rows.size(), WandAllowance.signature(w, spec, ctx))
	if spec.void_mm > 0 and VoidMods.mask(spec) & VoidMods.ECHO:
		signature = mini(cap - rows.size(), signature + 1)
	var echoes := KeeperPatterns.echoes(w, spec, ctx, meta)
	var reserved := mini(echoes.size(), maxi(0, cap - signature - rows.size()))
	var spare := allocate(rows, pattern.want, cap - signature - reserved, pattern.split)
	for i in reserved:
		var extra := mini(spare, pattern.want - 1)
		spare -= extra
		rows.append(
			{
				"delay": echoes[i].x,
				"weight": 1,
				"beat": 0,
				"echo": echoes[i].y,
				"count": 1 + extra,
				"children": []
			}
		)
	var data := {
		"meta": meta,
		"pattern": pattern,
		"spare": signature + spare,
		"key": spec.key,
		"size": ctx.size_permille,
		"full": ctx.lance_full,
		"damage": ctx.damage,
		"angle": ctx.angle,
		"tags": ctx.tags,
		"muzzle": ctx.muzzle_m,
		"pierce": ctx.extra_pierce,
		"emitter": ctx.emitter,
		"wisp": ctx.wisp,
		"until": w.tick + 180,
		"form": AttackSlots.form_id(w),
		"floor": w.floor_index,
		"slots": w.mod_slots.duplicate(),
	}
	w.wand_cycles[meta.cycle] = data
	var first: Dictionary = rows.pop_front()
	for row: Dictionary in rows:
		row.cycle = meta.cycle
		row.due = w.tick + row.delay
		w.wand_queue.append(row)
	return _release(w, spec, ctx, data, first)


static func advance(w: World) -> void:
	if w.wand_cycles.is_empty():
		return
	var spec := Modifiers.bolt(w)
	var dead := w.player_dead()
	for j in range(w.wand_queue.size() - 1, -1, -1):
		var row: Dictionary = w.wand_queue[j]
		var data: Dictionary = w.wand_cycles[row.cycle]
		if (
			dead
			or spec.key != data.key
			or data.floor != w.floor_index
			or data.slots != w.mod_slots
			or data.form != AttackSlots.form_id(w)
			or not KeeperWandCards.active(w)
		):
			w.wand_queue.remove_at(j)
			continue
		if w.tick < row.due:
			continue
		w.wand_queue.remove_at(j)
		var pos := w.player_pos()
		var angle := Curses.shot_angle(w, spec) if not row.echo else int(data.angle)
		if data.wisp:
			pos = Wisps.pos(w, data.emitter, WispMods.count(w, spec))
			var foe := Wisps.target(w, pos, spec)
			if foe >= 0:
				angle = Kin.angle_of(w.actors.pos(foe) - pos)
		var ctx := AttackContext.make(pos, angle, data.damage, 0, data.tags, &"")
		ctx.size_permille = data.size
		ctx.lance_full = data.full
		ctx.muzzle_m = data.muzzle
		ctx.extra_pierce = data.pierce
		ctx.wisp = data.wisp
		ctx.repeat = ctx.wisp or row.echo > 0
		ctx.secondary = row.echo > 0
		var previous := w.strike_spec
		w.strike_spec = spec
		_release(w, spec, ctx, data, row)
		w.strike_spec = previous
	for id: int in w.wand_cycles.keys():
		if w.tick > w.wand_cycles[id].until:
			w.wand_cycles.erase(id)


static func _release(
	w: World, spec: AttackSpec, ctx: AttackContext, data: Dictionary, row: Dictionary
) -> bool:
	var pattern: Dictionary = data.pattern
	var root: bool = row.beat == 0 and not row.echo and not ctx.wisp
	var fit := ShotCap.room(w, row.count, root)
	fit = KeeperPatterns.live_room(w, spec, fit)
	if fit <= 0:
		return false
	var original := ctx.angle
	var lead := {}
	var aim := KeeperPatterns.angles(w, spec, pattern, data.meta, row, fit)
	for j in fit:
		var meta: Dictionary = data.meta.duplicate()
		meta.beat = row.beat
		meta.echo = row.echo > 0
		meta.lanes = fit
		meta.lane = j
		meta.angle = original
		meta.primary = j == aim.primary
		meta.back = j >= aim.front
		meta.children = row.children[j] if j < row.children.size() else 0
		var n: int = fit - aim.front if meta.back else aim.front
		meta.front_lanes = aim.front
		var total: int = pattern.rear if meta.back else pattern.total
		var credit: int = 1 if meta.back else pattern.native
		var weight: int = row.weight * (row.echo if meta.echo else 1000)
		var denominator: int = n * meta.beats
		meta.share = (total * weight + denominator / 2) / denominator
		meta.credit = (credit * UNIT * row.weight + denominator / 2) / denominator
		meta.merge = ShotCap.grow_permille(pattern.want, fit, 2000) / 1000.0
		meta.base = ctx.damage
		ramp(meta, 0.0)
		ctx.angle = (original + aim.turns[j]) & 4095
		ctx.wand = meta
		if not root or j > 0:
			ShotCap.spend(w, 1)
		if Laser.held(spec):
			Laser.fire(w, spec, ctx)
		elif RuneExplosion.is_rune(spec):
			RuneExplosion.fire(w, spec, ctx)
		elif spec.form == AttackSpec.Form.RING:
			KeeperRings.fire(w, spec, ctx, aim.sides[j])
		else:
			KeeperPatterns.bolt(w, spec, ctx, aim.sides[j], pattern)
		if meta.primary:
			lead = meta
	ctx.wand = lead
	ctx.angle = original
	return true


static func prune(w: World) -> void:
	if w.wand_lanes.is_empty():
		return
	for sid: int in w.wand_lanes.keys():
		if not w.projectiles.ids.has(sid):
			w.wand_lanes.erase(sid)
		else:
			pool(w, w.wand_lanes[sid]).until = w.tick + 120


static func hash_into(w: World, h: StateHasher) -> void:
	if w.wand_cycles.is_empty() and w.wand_fields.is_empty() and w.wand_lanes.is_empty():
		return
	h.add_string(
		CanonicalValue.sha256_hex([w.wand_cycles, w.wand_queue, w.wand_lanes, w.wand_fields])
	)
