class_name WandAllowance
extends RefCounted
## A paid cycle owns its status, repeat and forged attack allowances. Keys use
## stable actor ids and native window indices, never a projectile store index.

const R := FusionRecipes.Recipe
const ONE := 1000000
const HP := 10000


static func signature(w: World, spec: AttackSpec, _ctx: AttackContext) -> int:
	if w.fusions.is_empty():
		return 0
	if Laser.held(spec) and Fusions.active(w, R.PRISM_BLOOM) >= 0:
		return 3
	if spec.lance > 0 and Fusions.active(w, R.FAULT_STAR) >= 0:
		return 6
	if spec.glaive > 0 and Fusions.active(w, R.TWIN_REAP) >= 0:
		return 2
	if spec.seekers > 0 and Fusions.active(w, R.MURMURATION) >= 0:
		return 2
	if spec.void_mm > 0 and Fusions.active(w, R.EVENT_HORIZON) >= 0:
		return 1
	return 0


static func native_return(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	if spec.glaive > 0:
		return true
	if w.fusions.is_empty():
		return false
	if spec.wave_mm > 0:
		return Fusions.active(w, R.RIPTIDE) >= 0
	if spec.lance > 0 and ctx.lance_full:
		return Fusions.active(w, R.RETURN_STROKE) >= 0
	return Laser.held(spec) and Fusions.active(w, R.AFTERIMAGE) >= 0


static func turn(w: World, pi: int, at: Vector2) -> void:
	if not w.fusions.is_empty() and Fusions.active(w, R.FAULT_STAR) >= 0:
		FusionFlight.finish(w, pi, at)


static func lead(meta: Dictionary) -> bool:
	return meta.is_empty() or (not meta.echo and not meta.child and not meta.back and meta.primary)


## Each ordinal along a trail belongs to a single beat and lane. A blocked
## throw loses its unplaced marks instead of awarding them to another throw.
static func trail(meta: Dictionary, ordinal: int) -> bool:
	if meta.is_empty():
		return true
	return (
		not meta.returning
		and ordinal % int(meta.beats) == meta.beat
		and (ordinal / int(meta.beats)) % int(meta.lanes) == meta.lane
	)


static func once(w: World, meta: Dictionary, key: String) -> bool:
	if meta.is_empty():
		return true
	var pool := KeeperVolley.pool(w, meta)
	if pool.has(key):
		return false
	pool[key] = true
	return true


static func key_for(meta: Dictionary, target: int) -> String:
	return "%d:%d:%d:%d:%d" % [meta.window, target, int(meta.back), int(meta.child), int(meta.echo)]


## Consume only the portion this target actually intersected. A return may
## complete a missed stack, but never increases the original stack ceiling.
static func credit(w: World, meta: Dictionary, target: int) -> int:
	if meta.is_empty():
		return ONE
	var pool := KeeperVolley.pool(w, meta)
	var key := "credit:" + key_for(meta, target)
	var old := int(pool.get(key, 0))
	var limit := maxi(1, meta.native) * ONE
	var total := mini(limit, old + int(meta.credit))
	# Integer shares of e.g. three equal lanes can leave a few millionths.
	if limit - total <= 12:
		total = limit
	pool[key] = total
	return total - old


static func hook(w: World, meta: Dictionary, target: int) -> bool:
	if meta.is_empty():
		return true
	var pool := KeeperVolley.pool(w, meta)
	var suffix := key_for(meta, target)
	var issued := int(pool.get("hook:" + suffix, 0))
	var earned := ceili(float(pool.get("credit:" + suffix, 0)) / ONE)
	if issued >= earned:
		return false
	pool["hook:" + suffix] = issued + 1
	return true


## Each visible path occupies a slice of the native volley. A merged pellet
## can carry several original lanes. Sample those rolls on first contact,
## then keep them for later beats, different targets and the return.
static func rolls(w: World, meta: Dictionary, units: int, chance: int) -> Array[int]:
	if chance <= 0:
		return [units, 0]
	var native := 1 if meta.back else maxi(1, meta.native)
	var paths := 1 if meta.back else maxi(1, int(meta.get("front_lanes", meta.lanes)))
	var slot := 0 if meta.back else mini(paths - 1, meta.lane)
	var low := slot * native
	var high := low + native
	var ledger := KeeperVolley.pool(w, meta)
	var sum := 0
	var tags := 0
	var crits := PackedInt32Array()
	for original in range(low / paths, (high - 1) / paths + 1):
		var width := mini(high, (original + 1) * paths) - maxi(low, original * paths)
		var key := "roll:" + key_for(meta, original)
		if not ledger.has(key):
			ledger[key] = w.rng_crit.range_int(0, 999)
		var roll: int = ledger[key]
		var rate := 1000
		if roll < chance:
			crits.append(original)
			tags |= SimEvent.TAG_CRIT
			if w.loop >= 2 and roll < chance - 1000:
				rate = Stats.double_crit_mult(w)
				tags |= SimEvent.TAG_DOUBLE_CRIT
			else:
				rate = Stats.crit_mult(w)
		sum += width * rate
	meta.crits = crits
	return [units * sum / (1000 * native), tags]


## Award each native critical event once, even if four Twin lanes had
## to share one remaining visible projectile.
static func critical_count(w: World, meta: Dictionary, kind: String) -> int:
	if meta.is_empty():
		return 1
	var count := 0
	for lane in meta.get("crits", []):
		if once(w, meta, kind + key_for(meta, lane)):
			count += 1
	return count


## Use private carry for a paid attack. Blocked hits never reach this
## step. Fractions cannot migrate to another target or to a later attack.
static func settle(w: World, meta: Dictionary, target: int, units: int, kind: String) -> int:
	var ledger := KeeperVolley.pool(w, meta)
	var key := kind + KeeperVolley.channel(meta, target)
	var value := units + int(ledger.get(key, HP / 2))
	ledger[key] = value % HP
	return value / HP


## Consume fractional shares separately for each element. Every-N counters
## advance on original hit opportunities only. A Twin lane retains the
## secondary proc factor even if compression merged it into the main lane.
static func feed(w: World, i: int, root: int, spec: AttackSpec, pm: int) -> void:
	var meta := w.wand_hit
	var pool := KeeperVolley.pool(w, meta)
	var key := key_for(meta, w.actors.ids[i])
	var end := int(pool.get("credit:" + key, 0))
	var start := maxi(0, end - w.wand_credit)
	var amounts := [0, 0, 0, 0, 0]
	var elements := [&"burn", &"bleed", &"frost", &"shock", &"poison"]
	while start < end:
		var lane := start / ONE
		var idx := "feed:%s:%d" % [key, lane]
		if not pool.has(idx):
			w.engine_bolt_hits += 1
			pool[idx] = w.engine_bolt_hits
		var next := mini(end, (lane + 1) * ONE)
		var rate := pm
		if not meta.echo and not meta.back and not meta.child:
			rate = maxi(1000, rate)
		if lane > 0 and not meta.echo and not meta.back:
			rate = rate * SecondaryProc.permille(w) / 1000
		for e in elements.size():
			var id: StringName = elements[e]
			var stacks := spec.stacks_of(id)
			if stacks <= 0 or not Engines._every(pool[idx], spec.every_of(id)):
				continue
			var carry := "element:%s:%d" % [key, e]
			var amount := int(pool.get(carry, 0)) + stacks * rate * (next - start)
			var whole := maxi(0, amount / (ONE * 1000))
			if e == 0 and lane == 0 and start == 0 and rate >= 1000:
				whole = maxi(1, whole)
			pool[carry] = amount - whole * (ONE * 1000)
			amounts[e] += whole
		start = next
	if amounts[0] > 0:
		Engines.add_burn(w, i, amounts[0], root, Engines.EFFECT_CINDER_SHOT)
	elif meta.returning and spec.stacks_of(&"burn") > 0 and w.actors.burn_stacks[i] > 0:
		if once(w, meta, "refresh:" + key):
			w.actors.burn_t[i] = Affinities.burn_ticks(w, w.item_mods.burn_duration_ticks)
	if amounts[1] > 0:
		Engines.add_bleed(w, i, amounts[1], root)
	if amounts[2] > 0:
		Engines.add_frost(w, i, amounts[2], root, Engines.EFFECT_FROST)
	if amounts[3] > 0:
		Engines.add_shock(w, i, amounts[3], root)
	if amounts[4] > 0:
		Venom.add(w, i, amounts[4], root)


## Copy only damage which actually landed. Combine simultaneous contacts
## before spending a jump, stored reward or link, in original hit order.
static func collect(
	w: World, id: int, carried: int, got: int, tags: int, root: int, at: Vector2
) -> void:
	var meta := w.wand_hit
	var key := "%d:%s" % [meta.cycle, key_for(meta, id)]
	var pending: Dictionary = w.wand_fields.get_or_add("copies", {})
	if pending.has(key):
		pending[key].carried += carried
		pending[key].got += got
		return
	if once(w, meta, "copy:" + key):
		pending[key] = {
			"id": id, "carried": carried, "got": got, "tags": tags, "root": root, "at": at
		}


static func flush(w: World) -> void:
	if not w.wand_fields.has("copies"):
		return
	var pending: Dictionary = w.wand_fields.copies
	w.wand_fields.erase("copies")
	for row: Dictionary in pending.values():
		var i := w.actors.index_of(row.id)
		if i <= 0:
			continue
		if w.powers != null:
			PowerCombat.on_hit(w, i, row.carried, row.got, row.tags, &"", 100, row.at)
		if not w.starbound.is_empty():
			Starbound.on_player_hit(w, i, row.carried, row.tags, &"", 100, row.root)
