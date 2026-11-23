class_name BossBeatKinds
extends RefCounted
## The kinds of big beat BossBeats schedules, behind one dispatcher (a match on the kind, no function table): what
## starts each, whether it still runs, what it needs before it may begin, and how a kneel stops it. A kind is a named
## set piece of one boss (its own module does the work) or ATTACK + k: the boss's attack k started as a beat when it
## is between attacks.
## Pure: no stream is drawn.

const NONE := 0
const SIEGE_LOCK := 1
const SIEGE_SHOCK := 2
const SIEGE_CART := 3
const TIDE_PULL := 4
const TIDE_RIPTIDE := 5
const TIDE_HIGH := 6
## Attack k of the boss as a beat: ATTACK + k.
const ATTACK := 1000
## start()'s answers: the beat began; it is passed (it cannot come this time); try again RETRY_TICKS later; not yet
## (try again next tick); the boss's own mechanic begins it (it asks may_begin).
const STARTED := 1
const PASSED := 2
const RETRY := 3
const NOT_YET := 0
const OWNER := 4
## A beat that found no way (a cart with no open lane): the next try this many ticks later.
const RETRY_TICKS := 60

const S := EnemyAi.State

# --- the rhythm's numbers, from the table's source --------------------------------------------------------------


## The beats of table t's `phase`, in order.
static func order_of(t: BossTable, phase: int) -> PackedInt32Array:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return BossSiegeBeats.order_of(t, t.siege, phase)
		BossBeatTable.TIDE:
			return BossTideBeats.order_of(t, t.dance, phase)
	return t.beats.order_of(phase)


## A phase's first beat this many ticks after the boss first stands in it.
static func first_of(t: BossTable, phase: int) -> int:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return t.siege.beat_first_ticks
		BossBeatTable.TIDE:
			return t.dance.first_ticks(phase)
	return t.beats.first_of(phase)


## The calm after each beat, ticks.
static func calm_of(t: BossTable) -> int:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return t.siege.beat_calm_ticks
		BossBeatTable.TIDE:
			return t.dance.calm_ticks
	return t.beats.calm_ticks


## The gap after the calm in `phase`, ticks.
static func gap_of(t: BossTable, phase: int) -> int:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return t.siege.gap_ticks(phase)
		BossBeatTable.TIDE:
			return t.dance.gap_ticks(phase)
	return t.beats.gap_of(phase)


## After a beat ends, the boss starts only its light attacks for this long, ticks.
static func hold_of(t: BossTable) -> int:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return t.siege.beat_calm_ticks
		BossBeatTable.TIDE:
			return t.dance.resume_ticks
	return t.beats.hold_ticks


## True when attack atk of table t may start in `phase` while the rhythm holds.
static func is_light(t: BossTable, phase: int, atk: BossAttackTable) -> bool:
	match t.beats.source:
		BossBeatTable.SIEGE:
			return BossSiegeBeats.LIGHT.has(atk.move)
		BossBeatTable.TIDE:
			return false
	return t.beats.is_light(phase, t.attacks.find(atk))


# --- the kinds --------------------------------------------------------------------------------------------------


## The attack index of an ATTACK beat (-1 for a named kind).
static func attack_of(kind: int) -> int:
	return kind - ATTACK if kind >= ATTACK else -1


## Tries to begin beat `kind` of boss i (phase `phase`) now that it is due and may begin.
static func start(w: World, i: int, kind: int, phase: int) -> int:
	match kind:
		SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART:
			return BossSiegeBeats.start(w, i, kind, phase)
		TIDE_PULL, TIDE_RIPTIDE, TIDE_HIGH:
			return OWNER
	var k := attack_of(kind)
	if k < 0:
		return PASSED
	if w.actors.state[i] != S.MOVE or w.player_dead():
		return NOT_YET
	BossAi.start_attack(w, i, k)
	return STARTED


## True while beat `kind` of boss i still runs.
static func running(w: World, i: int, kind: int) -> bool:
	match kind:
		SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART:
			return BossSiegeBeats.running(w, i, kind)
		TIDE_PULL:
			return BossTideBeats.pulling(w, i)
		TIDE_RIPTIDE:
			return w.boss_fight.dance_rip_from >= 0
		TIDE_HIGH:
			return w.boss_fight.dance_ht_from >= 0
	return attacking(w, i, attack_of(kind))


## True while boss i winds up or strikes with attack k.
static func attacking(w: World, i: int, k: int) -> bool:
	if k < 0 or w.bosses.attack[BossAi.entry_of(w, i)] != k:
		return false
	var s := w.actors.state[i]
	return s == S.WINDUP or s == S.ACTIVE


## True when beat `kind` of boss i may begin as far as its own needs go (BossBeats checks the rhythm's).
static func ready(w: World, i: int, kind: int) -> bool:
	match kind:
		SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART:
			return BossSiegeBeats.ready(w, i)
		TIDE_PULL, TIDE_RIPTIDE, TIDE_HIGH:
			return w.actors.state[i] == S.MOVE
	return true


## True while beat `kind` is due and boss i must start nothing at all, so that it can begin (an attack beat waits for
## the boss to be between attacks).
static func needs_idle(w: World, kind: int) -> bool:
	if kind == SIEGE_SHOCK:
		return not w.boss_fight.sg_b_x.is_empty()
	return kind >= ATTACK


## The beat boss i runs though the rhythm did not begin it (an attack of the phase's order started as an entry attack,
## a punish or by a test; the Tidecaller's Pull), or NONE.
static func adopted(w: World, i: int, order: PackedInt32Array) -> int:
	if BossTideBeats.pulling(w, i):
		return TIDE_PULL
	var k := w.bosses.attack[BossAi.entry_of(w, i)]
	if k >= 0 and order.has(ATTACK + k) and attacking(w, i, k):
		return ATTACK + k
	return NONE
