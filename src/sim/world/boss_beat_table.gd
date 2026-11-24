class_name BossBeatTable
extends RefCounted
## A boss's fight rhythm in sim units (BossBeats reads it): per phase the order of its big beats (BossBeatKinds ids,
## played round and round), when the first comes, the calm and the gap after each, and the attacks it may still start
## while a beat is due, runs or its hold lasts. Compiled from BossDefinition.beats (BeatCompiler); the Siege Engine's
## and the Tidecaller's come from their own mechanics' tables instead (source), read live (BossBeatKinds). Phases are
## indices (0 = the first); a phase past the arrays' end uses their last entry.

## Where the rhythm's order and spacing come from: this table's own fields, the boss's siege (BossSiegeTable) or its
## dance (BossDanceTable).
const DATA := 0
const SIEGE := 1
const TIDE := 2

var source := DATA
## True when the boss's own mechanic ticks the rhythm (BossSiege, BossDance call BossBeats.advance at their place in
## the tick); false when BossBeats.tick does.
var driven := false
## The beats of each phase, in order (BossBeatKinds; empty: the phase plays none).
var orders: Array[PackedInt32Array] = []
## The first beat of a phase this many ticks after the boss first stands in it.
var first_ticks := PackedInt32Array([180])
## After a beat ends, calm_ticks and then the phase's gap before the next may begin.
var calm_ticks := 180
var gap_ticks := PackedInt32Array([0])
## True when a phase's first round has no gap (the calm only), so a phase cut short by a fast kill still shows its
## whole order.
var first_round_calm := false
## After a beat ends, the boss starts only its light attacks for this long (the calm, or less).
var hold_ticks := 180
## The attacks (indices into the boss's attacks) each phase may start while a beat is due, runs or its hold lasts.
var light: Array[PackedInt32Array] = []
## A beat that cannot begin yet waits this long, then is passed (0: passed at once).
var wait_ticks := 0
## The quake beat (BossBeatKinds.QUAKE): its pillars pulse this many times, then rest.
var quake_pulses := 2
## An attack beat that lays eggs or calls hatchlings is passed while this many of them are on the floor (0: no cap).
var swarm_cap := 0
## True when the boss starts no bullet pattern while one of its eggs lies (two patterns from two places).
var pattern_waits_eggs := false
## True when an attack beat whose attack lays the boss's arena hazards lasts until they are gone (the Twin Wardens'
## Shadow Swords: nothing big starts on their burning floor).
var hazards_last := false


## A rhythm whose order and spacing are its mechanic's (SIEGE, TIDE), ticked by that mechanic.
static func of(from: int) -> BossBeatTable:
	var bt := BossBeatTable.new()
	bt.source = from
	bt.driven = from != DATA
	bt.first_round_calm = true
	return bt


## The beats of `phase`, in order.
func order_of(phase: int) -> PackedInt32Array:
	if orders.is_empty():
		return PackedInt32Array()
	return orders[clampi(phase, 0, orders.size() - 1)]


func first_of(phase: int) -> int:
	return _of(first_ticks, phase)


func gap_of(phase: int) -> int:
	return _of(gap_ticks, phase)


## True when some phase plays beat `kind`.
func plays(kind: int) -> bool:
	for o in orders:
		if o.has(kind):
			return true
	return false


## True when attack k may start in `phase` while the rhythm holds.
func is_light(phase: int, k: int) -> bool:
	if light.is_empty():
		return false
	return light[clampi(phase, 0, light.size() - 1)].has(k)


static func _of(arr: PackedInt32Array, phase: int) -> int:
	if arr.is_empty():
		return 0
	return arr[clampi(phase, 0, arr.size() - 1)]
