class_name BossTideBeats
extends RefCounted
## The Tidecaller's big beats on the shared rhythm (BossBeats): the Pull (its bell, the pull and the push), a row of
## Riptide (all its casts) and a High Tide (its cast and its flood): the player can follow one, not three on their own
## clocks.
## - The order (order_of, compiled into BossBeatTable.orders): a phase plays the big mechanics it has, the latest one
##   first, then round again: High Tide (from ht_phase), Riptide (from rip_phase), the Pull (before mael_phase, when
##   the phase has a `tide` attack). So the first phase is Pull after Pull, the second opens with the Riptide it
##   brings, and the Maelstrom's has no Pull.
## - The hold (BossBeatTable.light is empty, hold_ticks is resume_ticks): from the tick the next beat is due (it may
##   wait for an attack already under way to finish), through the beat, to resume_ticks after it ends, the ring stream
##   and the crossing waves form nothing (BossStream) and the boss starts no other attack (pull_due answers HOLD, the
##   cooldown kept up a tick so the pick waits too).
## - The Pull is the boss's own attack: it starts through BossTide.due when its beat is due and the boss is between
##   attacks with its cooldown over; a Pull that starts some other way (a test, the dev panel) is still taken as the
##   beat running. Riptide and High Tide ask BossBeats.may_begin (BossDance) and report begin and end.
## Pure: no stream is drawn.

const NONE := BossBeatKinds.NONE
const PULL := BossBeatKinds.TIDE_PULL
const RIPTIDE := BossBeatKinds.TIDE_RIPTIDE
const HIGH_TIDE := BossBeatKinds.TIDE_HIGH


## The beats `phase` plays, in order (read live, so a change to the dance table is seen at once).
static func order_of(t: BossTable, d: BossDanceTable, phase: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if phase >= d.ht_phase:
		out.append(HIGH_TIDE)
	if phase >= d.rip_phase:
		out.append(RIPTIDE)
	if phase < d.mael_phase and BossTide.signature_of(t, phase) >= 0:
		out.append(PULL)
	return out


## The next beat of `phase` (NONE when it plays none).
static func next_of(w: World, t: BossTable, d: BossDanceTable, phase: int) -> int:
	var o := order_of(t, d, phase)
	return NONE if o.is_empty() else o[w.boss_fight.beat_k % o.size()]


## True while boss i (the one running the dance) holds its stream, its waves and its other attacks.
static func holds(w: World, i: int) -> bool:
	return w.boss_fight.dance_boss == w.actors.ids[i] and BossBeats.holding(w, i)


## True while boss i's Pull runs: its bell rings, or the room pulls or pushes.
static func pulling(w: World, i: int) -> bool:
	var atk := BossAi.attack_of(w, i)
	if atk == null or atk.move != BossAttackTable.Move.TIDE:
		return false
	var st := w.actors.state[i]
	return st == EnemyAi.State.WINDUP or BossTide.phase_of(w, i) != BossTide.NONE


## BossTide.due for a boss with a dance (entry b, cooldown `cd`): its phase's Pull when the Pull's beat may begin and
## the cooldown is over; HOLD when it waits on the cooldown, or while the rhythm holds the boss's attacks; else -1.
static func pull_due(w: World, i: int, b: int, t: BossTable, cd: int) -> int:
	if w.player_dead():
		return -1
	var phase := w.bosses.phase[b]
	if BossBeats.may_begin(w, i, phase, PULL):
		return BossTide.HOLD if cd > 0 else BossTide.signature_of(t, phase)
	if holds(w, i):
		w.actors.cd[i] = maxi(w.actors.cd[i], 1)  # The pick waits as well as the punish and the gap-closer
		return BossTide.HOLD
	return -1
