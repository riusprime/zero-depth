class_name ShardDrops
extends RefCounted
## Kill shards on the floor (v0.10.5 O7b, owner P6, 2026-11-01: "can we also make the shards stay on the floor instead
## of flying around"; "Pick and build"). Starting values, the lead's picks (OWNER_QUESTIONS):
## - Drop: a normal enemy's kill (not a boss, not a shards_by_floor kind) lays its shards at the body as one drop
##   (Rewards.on_kill, tick phase 9), the amount fixed then: the shrine, the shard-gain stat, the curse and the rune
##   affinity all apply at the kill, and Scavenger's crit bonus joins the same drop (RuleCards.on_kill). A drop
##   within MERGE_M adds to the nearest stack with space. Distant drops stay at the kill site.
## - Pick-up: at tick phase 9 (after the item pickups) every drop within REACH_M × the pickup-range stat (Stats.reach)
##   of the live hero is taken: World.shards += its amount, with a SHARDS event at the drop (effect EFFECT). Hoarder
##   and the shop read World.shards, so they count only the shards taken.
## - The portal: RunState.finish_floor credits every drop left (collect_all) before the carry, so none are lost.
## - Instant as before: boss shards, chests, events, containers and the Overrun's bonus; the Overrun counts a kill's
##   shards at the kill.
## Drops never expire on their own. Integer amounts; no RNG.

## Snapshots use signed 32-bit entries. The wallet and total are 64-bit.
const STACK_MAX := 0x7fff_ffff
const MERGE_M := 0.5
const REACH_M := 1.2
const EFFECT := &"shard_pickup"


## Lays `amount` shards at `at` or merges into a nearby stack.
static func drop(w: World, at: Vector2, amount: int) -> void:
	if amount <= 0:
		return
	var s := w.shard_drops
	while amount > STACK_MAX:
		s.add(at, STACK_MAX)
		amount -= STACK_MAX
	# Empty local square is the usual case. Reject it in native code before the exact test.
	if s.size() >= 4 and w.queries != null:
		if not w.queries.pickup_possible(s.pos_x, s.pos_y, at, MERGE_M):
			s.add(at, amount)
			return
	var near := _nearest(s, at)
	if near >= 0:
		var merged := mini(amount, STACK_MAX - s.amounts[near])
		s.amounts[near] += merged
		amount -= merged
	if amount > 0:
		s.add(at, amount)


## Tick phase 9 (after the item pickups): the live hero takes every drop in reach.
static func advance(w: World) -> void:
	var s := w.shard_drops
	if s.size() == 0 or w.player_dead():
		return
	var reach := Affinities.shard_reach(w, Stats.reach(w, REACH_M))
	var p := w.player_pos()
	if (
		s.size() >= 4
		and w.queries != null
		and not w.queries.pickup_possible(s.pos_x, s.pos_y, p, reach)
	):
		return
	var me := w.actors.ids[0]
	var k := 0
	while k < s.size():
		if Kin.length(s.pos(k) - p) > reach:
			k += 1
			continue
		w.shards += s.amounts[k]
		var e := w.emit_event(SimEvent.Kind.SHARDS, me, me, me, s.pos(k))
		e.amount = s.amounts[k]
		e.effect_id = EFFECT
		s.remove_at(k)


## The portal (RunState.finish_floor): every drop left on the floor is credited, without events.
static func collect_all(w: World) -> int:
	var s := w.shard_drops
	var amount := s.total()
	w.shards += amount
	s.seqs.clear()
	s.amounts.clear()
	s.pos_x.clear()
	s.pos_y.clear()
	return amount


## Nearest stack within the merge radius. Keep the oldest on a tie.
static func _nearest(s: ShardDropStore, at: Vector2) -> int:
	var best := -1
	var best_d := MERGE_M * MERGE_M
	for k in s.size():
		if s.amounts[k] == STACK_MAX:
			continue
		var d := (s.pos(k) - at).length_squared()
		if d < best_d or (best < 0 and d == best_d):
			best = k
			best_d = d
	return best
