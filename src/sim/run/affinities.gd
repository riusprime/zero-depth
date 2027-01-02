class_name Affinities
extends RefCounted
## The selected seal travels independently of the robe. It is locked for the run.
## None adds no state. The floor builds the other seals from their compiled tables.

const EMBER_RADIUS_M := 1.0
const ASTRAL_DASH_M := 5.0
const EFFECT_WARD := &"guardian_ward"
const EFFECT_JUMP := &"venom_jump"
## ProcLedger code of a poison jump (after Venom's spread, 70).
const CODE_JUMP := 71


## The floor's affinity state from `table` (null: None, no state).
static func setup(w: World, table: AffinityTable) -> void:
	if table == null:
		w.affinity = null
		return
	var s := AffinityState.new()
	s.table = table
	s.ward = table.ward_charges
	w.affinity = s
	prepare_status(w)


## A seal works from the very first room. Learned engines supply their own numbers.
## Only the seal's action applies the status, so a plain shot stays plain.
static func prepare_status(w: World) -> void:
	if w.affinity == null:
		return
	var m := w.item_mods
	match w.affinity.table.id:
		&"ember":
			if m.burn_max_stacks <= 0:
				m.burn_max_stacks = 3
				m.burn_damage = 2
				m.burn_period_ticks = 30
				m.burn_duration_ticks = 120
		&"storm":
			if m.shock_threshold <= 0:
				m.shock_threshold = 2
				# Keep the charge through a full dash cooldown, even for slower heroes.
				m.shock_ticks = maxi(240, w.player.dash_cooldown_ticks + 90)
				m.shock_damage = 20
				m.shock_jumps = 2
				m.shock_range_m = 4.0
		&"venom":
			if m.poison_max_stacks <= 0:
				m.poison_max_stacks = 4
				m.poison_damage = 1
				m.poison_period_ticks = 30
				m.poison_ticks = 180


## Poison the opening hit before on_kill, even on a one-hit kill.
static func opening_hit(w: World, i: int, root: int) -> void:
	var a := w.actors
	if w.affinity.table.id == &"venom" and a.hp[i] == a.max_hp[i] and a.poison_stacks[i] == 0:
		Venom.add(w, i, 1, root)


static func shard_reach(w: World, reach: float) -> float:
	if w.affinity == null or w.affinity.table.id != &"astral":
		return reach
	return reach + ASTRAL_DASH_M if w.is_dashing() else reach * 0.8


static func clear_arena(w: World) -> void:
	if w.affinity != null and w.affinity.table.ward_charges > 0:
		w.affinity.ward = w.affinity.table.ward_charges


## A1 Ember: a burn's duration in ticks.
static func burn_ticks(w: World, base: int) -> int:
	if w.affinity == null or w.affinity.table.burn_duration_permille == 1000:
		return base
	return base * w.affinity.table.burn_duration_permille / 1000


## Offers: item `idx`'s weight per mille (1000 without an affinity).
static func card_permille(w: World, idx: int) -> int:
	if w.affinity == null:
		return 1000
	var p := w.affinity.table.card_permille
	return p[idx] if idx < p.size() else 1000


## Ember and Storm use the full swept path. A given target is grazed once per dash.
static func dash_hit(w: World, before: Vector2) -> void:
	var s := w.affinity
	if s == null or not w.is_dashing() or w.player_dead():
		return
	var ember := s.table.id == &"ember"
	var reach := EMBER_RADIUS_M if ember else s.table.dash_shock_radius_m
	if reach <= 0.0:
		return
	if w.dash_ticks_left == w.player.dash_ticks:  # the dash began this tick
		s.dash_tick = w.tick
		s.dash_shocked = PackedInt32Array()
	var a := w.actors
	var now := w.player_pos()
	for i in range(1, a.size()):
		if a.teams[i] == ActorStore.TEAM_PLAYER or a.dead[i] == 1 or s.dash_shocked.has(a.ids[i]):
			continue
		if (
			Collide.sweep_vs_circle(before, now, reach, a.pos(i), a.radius[i]) < 0.0
			or not w.sees(now, a.pos(i))
		):
			continue
		s.dash_shocked.append(a.ids[i])
		if w.dash_root == 0:
			w.dash_root = w.take_root()
		if ember:
			ItemEffects.on_melee_hit(w, i, w.dash_root)
			continue
		s.shocks += 1
		Engines.add_shock(w, i, s.table.dash_shock_stacks, w.dash_root)


## A3 Venom: enemy `i` died poisoned with `n` stacks under root `root` (Venom.on_kill): the stacks jump to the nearest
## living enemy within poison_jump_m (the lower index on a tie).
static func on_poison_kill(w: World, i: int, n: int, root: int) -> void:
	var s := w.affinity
	if s == null or s.table.poison_jump_m <= 0.0 or n <= 0:
		return
	var a := w.actors
	var at := a.pos(i)
	var best := -1
	var best_d := 0.0
	for j in w.enemies_near(at, s.table.poison_jump_m):
		if j == i:
			continue
		var d := (a.pos(j) - at).length_squared()
		if best < 0 or d < best_d or (d == best_d and j < best):
			best = j
			best_d = d
	if best < 0 or not w.proc_ledger.try_mark(root, CODE_JUMP, a.ids[best], w.tick):
		return
	s.jumps += 1
	Venom.add(w, best, n, root)
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, a.ids[0], a.ids[0], a.ids[best], a.pos(best))
	e.root_id = root
	e.amount = n
	e.effect_id = EFFECT_JUMP


## A5 Guardian (Damage.hit): a hit about to damage the hero. True when a ward took it (spent, its event emitted).
static func ward_blocks(w: World) -> bool:
	var s := w.affinity
	if s == null or s.ward <= 0:
		return false
	s.ward -= 1
	s.ward_tick = w.tick
	var pid := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, pid, pid, pid, w.player_pos())
	e.effect_id = EFFECT_WARD
	return true


## A5 Guardian: `amount` run shards picked up, times shard_permille (rounded half up; unchanged without one).
static func shards(w: World, amount: int) -> int:
	if w.affinity == null or w.affinity.table.shard_permille == 1000 or amount <= 0:
		return amount
	return (amount * w.affinity.table.shard_permille + 500) / 1000
