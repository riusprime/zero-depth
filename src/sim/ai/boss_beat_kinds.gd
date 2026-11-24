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
## The Gatekeeper's quake pillars pulse (BossQuake: quake_pulses pulses, then they rest).
const QUAKE := 7
## The Warlord's great javelin (its throw, its quake, its recall), its War Banner and its Duel (BossWarlord).
const WARLORD_JAVELIN := 8
const WARLORD_BANNER := 9
const WARLORD_DUEL := 10
## The Hive Lens's Lattice (BossLattice: its cast and its web), numbered apart (from 41) so that the kinds other
## bosses add keep a range of their own.
const LENS_LATTICE := 41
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
const M := BossAttackTable.Move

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


## The attack of table t's `phase` that beat `kind` starts (ATTACK + k: k; the great javelin: the phase's), or -1.
static func attack_in(t: BossTable, phase: int, kind: int) -> int:
	if kind >= ATTACK:
		return kind - ATTACK
	if kind != WARLORD_JAVELIN or phase < 0 or phase >= t.phase_attacks.size():
		return -1
	for k in t.phase_attacks[phase]:
		if t.attacks[k].move == M.GREAT_JAVELIN:
			return k
	return -1


# --- the kinds --------------------------------------------------------------------------------------------------


## Tries to begin beat `kind` of boss i (phase `phase`) now that it is due and may begin.
static func start(w: World, i: int, kind: int, phase: int) -> int:
	match kind:
		SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART:
			return BossSiegeBeats.start(w, i, kind, phase)
		TIDE_PULL, TIDE_RIPTIDE, TIDE_HIGH:
			return OWNER
		QUAKE:
			return STARTED if BossQuake.pillars_of(w, w.actors.ids[i]).size() > 0 else PASSED
		WARLORD_BANNER, WARLORD_DUEL:
			if not idle(w, i) or BossGreatJavelin.is_out(w, w.actors.ids[i]):
				return NOT_YET
			return STARTED if BossWarlord.begin_beat(w, i, kind) else PASSED
		LENS_LATTICE:
			if not idle(w, i):
				return NOT_YET
			BossLattice.begin(w, i)
			return STARTED
	var t := BossAi.table_of(w, i)
	var k := attack_in(t, phase, kind)
	if k < 0:
		return PASSED
	if kind >= ATTACK and _swarm_full(w, t, t.attacks[k]):
		return PASSED
	if not idle(w, i):
		return NOT_YET
	BossAi.start_attack(w, i, k)
	return STARTED


## True while boss i stands between attacks and the hero lives.
static func idle(w: World, i: int) -> bool:
	return w.actors.state[i] == S.MOVE and not w.player_dead()


## True when attack atk lays eggs or calls hatchlings and the floor already holds the boss's swarm_cap of them (eggs
## and hatchlings counted together).
static func _swarm_full(w: World, t: BossTable, atk: BossAttackTable) -> bool:
	var cap := t.beats.swarm_cap
	if cap <= 0 or atk.enemy_kind < 0 or (atk.move != M.BROOD and atk.move != M.MARKS):
		return false
	return BossAi.alive_of(w, atk.enemy_kind) >= cap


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
		QUAKE:
			return BossQuake.beat_left(w, i) >= 0
		WARLORD_BANNER:
			return w.boss_fight.wl_bn_stage != 0
		WARLORD_DUEL:
			return w.boss_fight.wl_du_stage != 0
		WARLORD_JAVELIN:
			return _javelin_out(w, i)
		LENS_LATTICE:
			return BossLattice.busy(w)
	return attacking(w, i, attack_of(kind))


## The attack index of an ATTACK beat (-1 for a named kind).
static func attack_of(kind: int) -> int:
	return kind - ATTACK if kind >= ATTACK else -1


## True while boss i winds up or strikes with attack k.
static func attacking(w: World, i: int, k: int) -> bool:
	if k < 0 or w.bosses.attack[BossAi.entry_of(w, i)] != k:
		return false
	var s := w.actors.state[i]
	return s == S.WINDUP or s == S.ACTIVE


## True while boss i throws its great javelin or has one out (embedded or flying back).
static func _javelin_out(w: World, i: int) -> bool:
	if BossGreatJavelin.is_out(w, w.actors.ids[i]):
		return true
	var atk := BossAi.attack_of(w, i)
	var s := w.actors.state[i]
	return atk != null and atk.move == M.GREAT_JAVELIN and (s == S.WINDUP or s == S.ACTIVE)


## True when beat `kind` of boss i may begin as far as its own needs go (BossBeats checks the rhythm's): for a beat
## of the boss's data, the hero lives and the attack under way (if any) is a light one.
static func ready(w: World, i: int, kind: int) -> bool:
	match kind:
		SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART:
			return BossSiegeBeats.ready(w, i)
		TIDE_PULL, TIDE_RIPTIDE, TIDE_HIGH:
			return w.actors.state[i] == S.MOVE
		LENS_LATTICE:
			return not w.player_dead() and BossLattice.may_cast(w, i)
	if w.player_dead():
		return false
	var atk := BossAi.attack_of(w, i)
	var t := BossAi.table_of(w, i)
	return atk == null or is_light(t, w.bosses.phase[BossAi.entry_of(w, i)], atk)


## True while beat `kind` is due and boss i must start nothing at all, so that it can begin (a beat that is an attack
## or a cast waits for the boss to be between attacks).
static func needs_idle(w: World, kind: int) -> bool:
	match kind:
		SIEGE_SHOCK:
			return not w.boss_fight.sg_b_x.is_empty()
		WARLORD_JAVELIN, WARLORD_BANNER, WARLORD_DUEL:
			return true
		LENS_LATTICE:
			return true
	return kind >= ATTACK


## The beat boss i runs though the rhythm did not begin it (an attack of the phase's order started as an entry attack,
## a punish or by a test; the Tidecaller's Pull; a great javelin thrown), or NONE. Nothing while it kneels.
static func adopted(w: World, i: int, order: PackedInt32Array) -> int:
	if w.actors.state[i] == BossAi.GATE:
		return NONE
	if BossTideBeats.pulling(w, i):
		return TIDE_PULL
	if order.has(WARLORD_JAVELIN) and _javelin_out(w, i):
		return WARLORD_JAVELIN
	var k := w.bosses.attack[BossAi.entry_of(w, i)]
	if k >= 0 and order.has(ATTACK + k) and attacking(w, i, k):
		return ATTACK + k
	return NONE


## A kneel ends beat `kind` of boss i now (as the hero's death does): what it left on the floor goes with it.
static func stop(w: World, i: int, kind: int) -> void:
	match kind:
		SIEGE_LOCK:
			w.boss_fight.sg_lock_from = -1
		SIEGE_CART:
			BossDoom.cancel(w)
		TIDE_RIPTIDE, TIDE_HIGH:
			BossDance.stop(w, i)
		WARLORD_BANNER, WARLORD_DUEL:
			BossWarlord.cancel(w)
		WARLORD_JAVELIN:
			BossGreatJavelin.on_boss_gone(w, w.actors.ids[i])
		LENS_LATTICE:
			BossLattice.stop(w, i)
