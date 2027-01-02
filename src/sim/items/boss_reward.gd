class_name BossReward
extends RefCounted
## The boss's reward (v0.5.5 AR; owner X1: "we are also missing a big reward from killing the boss", X1b: "Pick a
## legendary card"). Tick phase 9, after the boss flow: the tick the floor's boss dies (BossFlow.opened_tick), a
## legendary altar (RewardStore.Kind.LEGENDARY, free) appears where the boss rose (FloorLayout.boss_spawn, a clear
## spot). Opening it offers a pick of 3 from the legendary tier only (Offers.roll_legendary, the loot stream); a
## cancel keeps it for later like any altar. One per floor (World.legendary_id stays set after the pick). No
## legendary table, no altar. v0.8.0 RR (owner O33, "Infinite loops should eventually allow players to accumulate
## extremely powerful combinations"): on loop L the altar gives LegendaryTable.extra_picks(L) more picks: after a
## pick it stays, its offer cleared, and the next open rolls a fresh one (its own Legendary chance).
## A card taken here is taken as anywhere else (the v0.6.5
## WN5b level-5 rule, on_pick and level_after, is gone); the altar's choices are an upgrade, an advanced or trigger
## card and a legendary stat card (Offers.roll_legendary).


static func advance(w: World) -> void:
	if w.legendary_table == null or w.legendary_id != -1 or w.boss_flow == null:
		return
	if w.boss_flow.opened_tick < 0 or w.floor_layout == null or w.floor_layout.boss_room < 0:
		return
	w.legendary_id = w.add_reward(RewardStore.Kind.LEGENDARY, w.floor_layout.boss_spawn, 0)
	w.legendary_picks = w.legendary_table.extra_picks(w.loop) + int(heart_bonus(w))


## On later visits the three outdoor pillars earn another choice at this same altar.
## First-clear status belongs to this fight, even after the profile records the win.
static func heart_bonus(w: World) -> bool:
	var z := w.boss_fight.abyss
	var flow := w.boss_flow
	return (
		z != null
		and not z.first_clear
		and z.state >= AbyssState.Mode.VICTORY
		and w.legendary_table != null
		and flow != null
		and flow.boss_index == z.table
		and flow.pillar_ticks.count(VoidPillars.CHARGE_TICKS) == VoidPillars.COUNT
	)


## A card was just taken from reward i. True when it is the legendary altar with picks left: one is used,
## the offer is cleared (its other cards back in the pool) and the altar stays for the next open (Rewards.choose then
## keeps it). A cleared Heart saves each spent pick together with the resulting offer state.
static func another_pick(w: World, i: int) -> bool:
	if not is_legendary(w, i):
		return false
	var z := w.boss_fight.abyss
	if z != null and z.state == AbyssState.Mode.CLEARED and w.legendary_id == w.rewards.ids[i]:
		z.checkpoint_tick = w.tick
	if w.legendary_picks <= 0:
		return false
	w.legendary_picks -= 1
	w.rewards.set_offer(i, PackedInt32Array())
	w.rewards.rolled[i] = 0
	return true


static func is_legendary(w: World, i: int) -> bool:
	return w.rewards.kind[i] == RewardStore.Kind.LEGENDARY
