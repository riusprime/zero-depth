class_name BossBeatPieces
extends RefCounted
## The set pieces of the Clockwork Judge, the Twin Wardens and the Foundry as beats of the shared rhythm (BossBeats;
## BossBeatKinds dispatches their kinds here): what begins each, whether it still runs and how a kneel stops it. Each
## mechanic's own module does the work; with the beat in its boss's order it no longer keeps a clock of its own.
## - The Judge's Bell (JUDGE_BELL): its cast, its tolls and the Bell's Verdict (BossRewind.begin_bell).
## - The Wardens' whole ward (TWIN_WARD): the violet Warden casts it; passed while it stands. The ward-breaking charge
##   (TWIN_CHARGE): the amber Warden's, only while the ward stands to be broken. Both wait for both bodies to stand
##   between attacks, whoever's turn it is: the rhythm holds both bodies meanwhile, so nothing overlaps, and waiting
##   for a turn the held body never takes would stall them. Through the Rift (TWIN_RIFT) is in no order: BossRift
##   begins it as a beat of its own when its HP mark comes and no beat runs, so the ward's cast and the charge wait.
## - The Foundry's Forged Plate (FOUNDRY_PLATE): its forging, passed while the plate is on. Overpressure
##   (FOUNDRY_OVER): its cast and burn, once a slab is safe for it and no step of the meltdown glows; passed when it has
##   waited the rhythm's wait_ticks.
## Pure: no stream is drawn.

const S := EnemyAi.State


## BossBeatKinds.start for these kinds: boss i (the pair's boss for the Wardens), its rhythm in `phase`.
static func start(w: World, i: int, kind: int, phase: int) -> int:
	match kind:
		BossBeatKinds.JUDGE_BELL:
			return (
				BossBeatKinds.STARTED
				if BossRewind.begin_bell(w, i, phase)
				else BossBeatKinds.PASSED
			)
		BossBeatKinds.TWIN_WARD:
			return _ward(w, i)
		BossBeatKinds.TWIN_CHARGE:
			return _charge(w, i)
		BossBeatKinds.FOUNDRY_PLATE:
			return BossForge.begin_plate(w, i, phase)
		BossBeatKinds.FOUNDRY_OVER:
			var waited := w.tick - w.boss_fight.beat_at
			return BossSlag.begin_over(
				w, i, phase, waited >= BossAi.table_of(w, i).beats.wait_ticks
			)
	return BossBeatKinds.PASSED  # Through the Rift begins itself


## The violet Warden casts the whole ward.
static func _ward(w: World, i: int) -> int:
	var j := BossTwin.partner_of(w, i)
	var wt := BossAi.table_of(w, i).wardens
	if j < 0 or wt == null or wt.ward_attack < 0 or w.boss_fight.wd_boss < 0:
		return BossBeatKinds.PASSED
	if BossWard.full(w, j):
		return BossBeatKinds.PASSED  # It stands already
	if not _free(w, i) or not _free(w, j) or BossWard.stunned(w, j):
		return BossBeatKinds.NOT_YET
	w.boss_fight.wd_ward_due = -1
	BossAi.start_attack(w, j, wt.ward_attack)
	return BossBeatKinds.STARTED


## The amber Warden charges to break the whole ward.
static func _charge(w: World, i: int) -> int:
	var j := BossTwin.partner_of(w, i)
	var wt := BossAi.table_of(w, i).wardens
	if j < 0 or wt == null or wt.ward_charge_attack < 0 or not BossWard.full(w, j):
		return BossBeatKinds.PASSED  # Nothing to break
	if not _free(w, i) or not _free(w, j) or w.boss_fight.wd_dash_t > 0:
		return BossBeatKinds.NOT_YET
	BossAi.start_attack(w, i, wt.ward_charge_attack)
	return BossBeatKinds.STARTED


## True while body i stands between attacks and the hero lives.
static func _free(w: World, i: int) -> bool:
	return w.actors.state[i] == S.MOVE and not w.player_dead()


## BossBeatKinds.running for these kinds.
static func running(w: World, i: int, kind: int) -> bool:
	var fs := w.boss_fight
	match kind:
		BossBeatKinds.JUDGE_BELL:
			return fs.time_bell_at >= 0 or fs.time_bv_at >= 0
		BossBeatKinds.TWIN_WARD:
			var j := BossTwin.partner_of(w, i)
			return j >= 0 and BossWard.casting(w, j)
		BossBeatKinds.TWIN_CHARGE:
			var wt := BossAi.table_of(w, i).wardens
			return wt != null and BossBeatKinds.attacking(w, i, wt.ward_charge_attack)
		BossBeatKinds.TWIN_RIFT:
			return fs.wd_rift_stage != BossRift.NONE
		BossBeatKinds.FOUNDRY_PLATE:
			return fs.fg_cast_from >= 0
		BossBeatKinds.FOUNDRY_OVER:
			return fs.fg_over_from >= 0
	return false


## BossBeatKinds.stop: a kneel ends the beat: a toll awaited and a Bell's Verdict hanging go, a forging stops, an
## Overpressure ends (the Wardens' beats end with the attack the kneel cuts short).
static func stop(w: World, i: int, kind: int) -> void:
	match kind:
		BossBeatKinds.JUDGE_BELL:
			BossRewind.cancel(w)
		BossBeatKinds.FOUNDRY_PLATE:
			w.boss_fight.fg_cast_from = -1
		BossBeatKinds.FOUNDRY_OVER:
			BossSlag.cancel(w, i)


## True when boss table t plays beat `kind` in some phase (its mechanic then keeps no clock of its own there).
static func plays(t: BossTable, kind: int) -> bool:
	return t != null and t.beats != null and t.beats.plays(kind)


## True when boss table t plays beat `kind` in `phase`.
static func plays_in(t: BossTable, phase: int, kind: int) -> bool:
	return plays(t, kind) and t.beats.order_of(phase).has(kind)
