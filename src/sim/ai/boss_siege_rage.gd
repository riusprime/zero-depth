class_name BossSiegeRage
extends RefCounted
## The Siege Engine's rage (BossSiegeTable.rage_*; BossFightStore.sg_rage_*): an ammo cart that reaches him enrages
## him for rage_ticks (the owner: "he enrages and for 10 seconds and goes faster and does more things"; a haste: "i
## didnt mean movement speed"). Run by BossSiege in tick phase 6, after his think.
## - His own attacks are hasted: their wind-ups and his cooldowns run rage_haste per mille faster (one tick more of
##   each on that share of the ticks, spread evenly), and after a light attack (BossSiegeBeats.LIGHT: the turrets'
##   cross, the rail) he keeps no cooldown, so they chain with no gap. Their active time and his recovery (the
##   window to punish him) are as ever.
## - His movement speed does not change. Nor does the rhythm (BossBeats): the big beats keep their own clocks, so they
##   stay apart, and a beat's own attack (the Shockwave under the cover rule) keeps its whole wind-up, so its warning
##   reads as ever.
## - It ends of its time, with the fight (BossSiege.cancel) or with him (BossFightStore.clear_siege).
## Pure: no stream is drawn.

## STATUS_APPLY (source the boss): the rage begins (amount = its ticks).
const RAGE := &"siege_rage"


## BossDoom: the cart reached boss i; he rages from now.
static func begin(w: World, i: int, st: BossSiegeTable) -> void:
	if st.rage_ticks <= 0:
		return
	var fs := w.boss_fight
	fs.sg_rage_from = w.tick
	fs.sg_rage_until = w.tick + st.rage_ticks
	var id := w.actors.ids[i]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, id, w.actors.pos(i))
	e.effect_id = RAGE
	e.amount = st.rage_ticks


## Ticks of rage left (0 none).
static func left(w: World) -> int:
	return maxi(0, w.boss_fight.sg_rage_until - w.tick)


## Ends the rage at once.
static func cancel(w: World) -> void:
	w.boss_fight.sg_rage_until = 0


## BossSiege.advance: the haste of a raging boss i (the class comment's rule).
static func advance(w: World, i: int, st: BossSiegeTable) -> void:
	var fs := w.boss_fight
	if w.tick >= fs.sg_rage_until:
		return
	var a := w.actors
	var b := BossAi.entry_of(w, i)
	var n := w.tick - fs.sg_rage_from
	var extra := (n + 1) * st.rage_haste / 1000 - n * st.rage_haste / 1000
	var atk := BossAi.attack_of(w, i) if w.bosses.attack[b] >= 0 else null
	if extra > 0 and a.state[i] == EnemyAi.State.WINDUP and atk != null:
		if not BossSiege.covers(w, i, atk):
			a.state_t[i] = mini(a.state_t[i] + extra, atk.windup_ticks)
	if a.cd[i] <= 0:
		return
	var last := w.bosses.last_attack[b]
	var t := BossAi.table_of(w, i)
	var light := last >= 0 and BossSiegeBeats.LIGHT.has(t.attacks[last].move)
	if a.state[i] == EnemyAi.State.MOVE and light:
		a.cd[i] = 0
	else:
		a.cd[i] = maxi(0, a.cd[i] - extra)
