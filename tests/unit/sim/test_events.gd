# gdlint: disable=max-public-methods
extends GutTest
## v0.5.0 EV (PLAN R3): each of the eight events, through the sim's own interact and pick: the panel opens and the
## world waits; every choice pays its cost, gives its reward (and its curse) and closes the event; a refused choice
## changes nothing; Leave keeps the event and its rolled cards; the same seed and inputs give the same outcomes.
## Each test turns pedestal 0 of a real floor into the event under test (EventLab.set_event, labelled test setup).

const SEED := 4242


func _world(id: StringName, curses: Array = []) -> World:
	var w := EventLab.world(SEED, 1, &"blade", curses)
	EventLab.set_event(w, id)
	return w


func _kill(w: World, id: int) -> void:
	var i := w.actors.index_of(id)
	w.actors.invuln[i] = 0
	var at := w.actors.pos(i)
	Damage.hit(w, i, w.actors.hp[i] * 10, 0, 0, w.take_root(), 0, at, at)


func test_the_panel_opens_waits_and_leave_keeps_the_event() -> void:
	var w := _world(&"unstable_core")
	EventLab.open(w)
	assert_eq(w.ev.open, 0, "the panel is open")
	assert_eq(w.ev.rolled[0], 1, "its cards were rolled")
	var cards := w.ev.roll_card.slice(0, 2)
	var run := w.run_ticks
	var hp := w.actors.hp[0]
	EventLab.idle(w, 30)
	assert_eq(w.run_ticks, run, "the world waits while the panel is open")
	assert_eq(w.ev.open, 0)
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	assert_eq(w.ev.open, -1, "Leave closes it")
	assert_eq(w.ev.state[0], Events.State.READY, "and keeps the event")
	assert_eq(w.actors.hp[0], hp, "nothing paid")
	EventLab.open(w)
	assert_eq(w.ev.roll_card.slice(0, 2), cards, "reopening shows the same cards")


func test_unstable_core_trades_hp_for_one_epic_stat_card() -> void:
	var w := _world(&"unstable_core")
	EventLab.open(w)
	var code := w.ev.roll_card[0]
	assert_eq(Offers.type_of(code), Offers.STAT)
	assert_eq(Offers.rarity_of(code), Stats.Rarity.EPIC, "an epic stat card")
	var stat := Offers.stat_of(code)
	var before := Stats.value(w, stat)
	var max_hp := w.actors.max_hp[0]
	var hp := w.actors.hp[0]
	EventLab.pick(w, 1)
	assert_eq(w.ev.open, -1)
	assert_eq(w.ev.state[0], Events.State.DONE, "the pedestal goes dark")
	assert_ne(Stats.value(w, stat), before, "the card applied")
	if stat != Stats.Stat.MAX_HP and stat != Stats.Stat.GLASS_CANNON:
		assert_eq(hp - w.actors.hp[0], max_hp * 250 / 1000, "25 % of max HP")
	assert_true(w.curses_owned.is_empty(), "no curse on that choice")
	assert_eq(Events.table(w, 0).choice_count(), 1)


func test_echo_mirror_needs_a_raised_stat_and_repeats_it_with_a_curse() -> void:
	var w := _world(&"echo_mirror")
	EventLab.open(w)
	assert_eq(Events.block(w, 0, 0), Events.NEED_NOTHING_TO_GAIN, "nothing to echo yet")
	EventLab.pick(w, 1)
	assert_eq(w.ev.open, 0, "a refused pick keeps the panel open")
	assert_gt(w.ev.denied_tick, -1)
	var v := _world(&"echo_mirror")
	Stats.add_card(v, Stats.Stat.DAMAGE, Stats.Rarity.COMMON)  # test setup: a raised stat
	EventLab.open(v)
	assert_eq(v.ev.roll_card[0], Offers.stat_code(Stats.Stat.DAMAGE, Stats.Rarity.RARE))
	var before := Stats.value(v, Stats.Stat.DAMAGE)
	EventLab.pick(v, 1)
	assert_gt(Stats.value(v, Stats.Stat.DAMAGE), before, "a rare damage card")
	assert_eq(v.curses_owned.size(), 1, "and a curse")
	var u := _world(&"echo_mirror")
	EventLab.open(u)
	var hp := u.actors.hp[0]
	EventLab.pick(u, 2)
	assert_eq(u.shards, 0, "there is no hidden second offer")
	assert_eq(hp, u.actors.hp[0])


func test_spiral_only_appears_at_an_altar_and_cleanses_both_halves() -> void:
	var w := EventLab.world(SEED, 1, &"gun")
	var spiral := EventLab.curse_index(w, &"wound_spiral")
	assert_eq(w.ev.curses[spiral].weight, 0, "ordinary curse rolls skip this pact")
	for i in w.item_tables.size():
		if w.item_tables[i].id == &"gun_spiral":
			assert_false(ItemPool.usable(w, i), "no Spiral cards in new drafts")
	var before := Modifiers.bolt(w)
	assert_eq(before.spiral, 0)
	EventLab.set_event(w, &"wound_spiral")
	EventLab.open(w)
	assert_eq(Events.table(w, 0).choice_count(), 1)
	assert_eq(Events.block(w, 0, 0), Events.OK)
	EventLab.pick(w, 1)
	assert_true(w.curses_owned.has(spiral))
	assert_gt(Modifiers.bolt(w).spiral, 0)
	assert_eq(Curses.shot_damage(w, 100), 135)
	assert_true(Curses.cleanse(w))
	assert_eq(Modifiers.bolt(w).spiral, 0)
	assert_eq(Curses.shot_damage(w, 100), 100)
	var blade := _world(&"wound_spiral")
	EventLab.open(blade)
	assert_ne(Events.block(blade, 0, 0), Events.OK, "a pure melee run cannot take Spiral")


func test_new_floors_only_draw_the_two_devices_and_single_pacts() -> void:
	var w := EventLab.world(SEED, 1, &"gun")
	var kinds := {}
	for draw in 40:
		var index := Events.draw_event(w, PackedInt32Array(), Events.POOL_COMMON)
		assert_gte(index, 0)
		kinds[w.ev.events[index].id] = true
		var pact := Events.draw_event(w, PackedInt32Array(), Events.POOL_CURSE)
		assert_gte(pact, 0)
		assert_true(w.ev.events[pact].curse_room)
		assert_eq(w.ev.events[pact].choice_count(), 1)
	assert_eq(kinds.size(), 2)
	assert_true(kinds.has(&"unstable_core"))
	assert_true(kinds.has(&"wandering_drone"))


func test_scrap_heap_buys_or_digs_up_a_mod() -> void:
	var w := _world(&"scrap_heap")
	EventLab.open(w)
	assert_eq(Events.block(w, 0, 0), Events.NEED_SHARDS, "35 shards needed")
	EventLab.pick(w, 1)
	assert_eq(w.ev.state[0], Events.State.READY, "refused: nothing changed")
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	w.shards = 50  # test setup
	EventLab.open(w)
	var mod := w.ev.roll_card[0]
	assert_eq(Offers.type_of(mod), Offers.MOD)
	EventLab.pick(w, 1)
	assert_eq(w.shards, 15, "paid 35")
	assert_true(w.items_owned.has(mod), "the mod is yours")
	var v := _world(&"scrap_heap")
	EventLab.open(v)
	var dug := v.ev.roll_card[1]
	var hp := v.actors.hp[0]
	EventLab.pick(v, 2)
	assert_true(v.items_owned.has(dug))
	assert_eq(hp - v.actors.hp[0], v.actors.max_hp[0] * 150 / 1000, "Dig costs 15 % HP")


func test_overclock_vent_overheats_now_for_more_overclock_damage() -> void:
	var w := _world(&"overclock_vent")
	EventLab.open(w)
	EventLab.pick(w, 1)
	assert_true(Heat.stalled(w), "the stall: you can't attack for a moment")
	assert_eq(w.ev.overclock_bonus, 300, "+30 % Overclock damage this floor")
	EventLab.idle(w, w.heat.table.stall_ticks + 2)
	w.heat.milli = w.heat.table.overclock_threshold * HeatTable.MILLI  # test setup: back at Overclock
	Heat._retier(w)
	var mult := Heat.attacker_mult(w, 1, w.actors.ids[0], SimEvent.TAG_MELEE, &"")
	assert_eq(mult, 1000 + w.heat.table.overclock_damage_permille + 300)


func test_blood_price_costs_max_hp_for_the_run_and_levels_an_ability() -> void:
	var w := _world(&"blood_price")
	var weapon := w.ability_owned[0]
	var max_hp := w.actors.max_hp[0]
	EventLab.open(w)
	assert_eq(w.ev.roll_card[0], Offers.ability_code(weapon), "the only ability: the weapon")
	EventLab.pick(w, 1)
	assert_eq(Abilities.level_of(w, weapon), 2, "it levels up")
	assert_almost_eq(w.actors.max_hp[0], max_hp * 880 / 1000, 1, "12 % less max HP")
	var carry := RunCarry.take(w, 0)
	assert_eq(carry[&"stat_values"][Stats.Stat.MAX_HP], 880, "for the run")


func test_wandering_drone_pays_once_you_held_the_ring_for_20_seconds() -> void:
	var w := _world(&"wandering_drone")
	w.spawner = null  # test setup: no spawns in the way of the count
	EventLab.open(w)
	EventLab.pick(w, 1)
	assert_eq(w.ev.defend, 0)
	assert_eq(Events.spawn_haste(w), 1, "spawns come twice as fast meanwhile")
	w.actors.set_pos(0, w.ev.pos(0) + Vector2(w.ev.rules.defend_radius_m + 2.0, 0))
	EventLab.idle(w, 120)
	assert_eq(w.ev.defend_ticks, 0, "out of the ring: no progress")
	w.actors.set_pos(0, w.ev.pos(0))
	EventLab.idle(w, 20 * 60 - 1)
	assert_eq(w.shards, 0, "not yet")
	EventLab.idle(w, 2)
	var power := Offers.power_of(w.ev.roll_card[0])
	assert_gte(power, 0)
	assert_eq(RunPowers.copies(w, power), 1)
	assert_eq(w.shards, 0)
	EventLab.idle(w, 12)
	assert_eq(RunPowers.copies(w, power), 1)
	assert_eq(w.ev.state[0], Events.State.DONE)
	assert_eq(Events.spawn_haste(w), 0)


func test_beacon_reserves_the_last_rank_and_pays_the_preview_exactly_once() -> void:
	var w := _world(&"wandering_drone")
	EventLab.open(w)
	var power := Offers.power_of(w.ev.roll_card[0])
	for rank in RunPowers.CAP[power] - 1:
		assert_true(RunPowers.take(w, power))
	EventLab.pick(w, 1)
	assert_eq(w.ev.defend, 0)
	assert_false(RunPowers.can_take(w, power))
	assert_false(RunPowers.take(w, power))
	w.ev.defend_ticks = w.ev.defend_total - 1
	Events.advance(w)
	assert_eq(w.ev.defend, -1)
	assert_eq(RunPowers.copies(w, power), RunPowers.CAP[power])
	var counts := w.power_counts.duplicate()
	Events.advance(w)
	assert_eq(w.power_counts, counts)


func test_beacon_honours_the_accepted_power_after_a_form_change() -> void:
	var w := EventLab.world(SEED, 1, &"gun")
	EventLab.set_event(w, &"wandering_drone")
	EventLab.open(w)
	var power := RunPowers.Kind.NEEDLES
	w.ev.roll_card[0] = Offers.power_code(power)
	assert_true(RunPowers.can_take(w, power))
	EventLab.pick(w, 1)
	w.slot_table = WandCompiler.slots(EventLab.repo(), w.item_tables)
	assert_true(BuildSlots.take(w, Mx4World.item(w, &"gun_wave")))
	assert_false(RunPowers.can_take(w, power))
	w.ev.defend_ticks = w.ev.defend_total - 1
	Events.advance(w)
	assert_eq(RunPowers.copies(w, power), 1)
	assert_eq(w.ev.state[0], Events.State.DONE)


func test_cleansing_font_lifts_the_latest_curse() -> void:
	var w := _world(&"cleansing_font", [&"rooted", &"heavy_hands"])
	assert_eq(Curses.threat(w), 2)
	EventLab.open(w)
	assert_eq(Events.block(w, 0, 0), Events.NEED_SHARDS)
	var hp := w.actors.hp[0]
	EventLab.pick(w, 2)
	assert_eq(hp - w.actors.hp[0], w.actors.max_hp[0] / 5, "20 % HP")
	assert_eq(w.curses_owned, PackedInt32Array([EventLab.curse_index(w, &"rooted")]))
	assert_eq(Curses.threat(w), 1, "T falls")
	assert_eq(w.threat_peak, 2, "the peak stays")
	var v := _world(&"cleansing_font")
	EventLab.open(v)
	assert_eq(Events.block(v, 0, 1), Events.NEED_NOTHING_TO_GAIN, "nothing to cleanse")


func test_hp_costs_never_kill() -> void:
	var w := _world(&"unstable_core")
	w.actors.hp[0] = 3  # test setup
	EventLab.open(w)
	EventLab.pick(w, 1)
	assert_eq(w.actors.hp[0], 1, "at most down to 1 HP")
	assert_false(w.player_dead())


func test_same_seed_same_events_rolls_and_hash() -> void:
	var a := EventLab.world(99)
	var b := EventLab.world(99)
	assert_eq(a.ev.event, b.ev.event)
	assert_eq(a.state_hash(), b.state_hash())
	for w in [a, b]:
		EventLab.set_event(w, &"unstable_core")
		EventLab.open(w)
		EventLab.pick(w, 2)
	assert_eq(a.ev.roll_card, b.ev.roll_card, "same cards")
	assert_eq(a.curses_owned, b.curses_owned, "same curse")
	assert_eq(a.state_hash(), b.state_hash(), "same state")
	var c := EventLab.world(100)
	EventLab.set_event(c, &"unstable_core")
	EventLab.open(c)
	var differ := c.ev.roll_card != a.ev.roll_card or c.ev.roll_curse != a.ev.roll_curse
	var d := EventLab.world(101)
	EventLab.set_event(d, &"unstable_core")
	EventLab.open(d)
	differ = differ or d.ev.roll_card != a.ev.roll_card
	assert_true(differ, "other seeds roll other outcomes")


func test_events_and_curses_are_in_the_hash() -> void:
	var a := EventLab.world(7)
	var b := EventLab.world(7)
	b.ev.defend_ticks = 5
	assert_ne(a.state_hash(), b.state_hash(), "event state is hashed")
	var c := EventLab.world(7)
	Curses.add(c, 0)
	assert_ne(a.state_hash(), c.state_hash(), "curses are hashed")
	var plain := World.new(7, PlayerTable.starting_values())
	var plain2 := World.new(7, PlayerTable.starting_values())
	Events.setup(plain2, [] as Array[EventTable], [] as Array[CurseTable], null)
	assert_eq(plain.state_hash(), plain2.state_hash(), "a world without events hashes as before")


func test_the_press_goes_to_an_altar_or_chest_first() -> void:
	var w := _world(&"unstable_core")
	w.add_reward(RewardStore.Kind.ALTAR, w.ev.pos(0) + Vector2(0.3, 0), 0)  # test setup
	EventLab.open(w)
	assert_eq(w.ev.open, -1, "the altar took the press")
	assert_gte(w.choosing, 0)


func test_a_save_mid_defence_with_a_curse_restores_the_same_world() -> void:
	var w := _world(&"wandering_drone", [&"rooted"])
	EventLab.open(w)
	EventLab.pick(w, 1)
	EventLab.idle(w, 30)
	var snap := w.to_snapshot()
	var base := EventLab.world(SEED, 1, &"blade", [&"rooted"])
	EventLab.set_event(base, &"wandering_drone")
	assert_eq(WorldSnapshot.apply(base, snap), "", "the snapshot applies")
	assert_eq(base.state_hash(), w.state_hash(), "the same world, events and curses included")
	assert_eq(base.ev.events.size(), w.ev.events.size(), "its event tables are kept")
	assert_not_null(base.ev.events[0])
	for t in 60:
		w.step(InputFrame.new())
		base.step(InputFrame.new())
	assert_eq(base.state_hash(), w.state_hash(), "and it plays on the same")


## Audit G-6: a rolled mod that stopped working with the build (its ability is gone) is nothing to gain, by the
## shop's rule (Shop.can_apply).
func test_a_rolled_mod_that_no_longer_works_is_nothing_to_gain() -> void:
	var w := _world(&"scrap_heap")
	w.shards = 50  # test setup
	EventLab.open(w)
	assert_eq(Events.block(w, 0, 0), Events.OK, "the rolled mod works")
	var dead := -1
	for k in w.item_tables.size():
		if not ItemPool.usable(w, k) and CardLevels.can_take(w, k):
			dead = k
			break
	assert_gte(dead, 0, "a mod this build can't use (e.g. its ability was sold)")
	w.ev.roll_card[0] = dead  # test setup: e.g. its ability was sold since the roll
	assert_eq(Events.block(w, 0, 0), Events.NEED_NOTHING_TO_GAIN)


func _ability_index(w: World, id: StringName) -> int:
	for k in w.ability_tables.size():
		if w.ability_tables[k].id == id:
			return k
	return -1


func test_blood_price_never_offers_the_pulse_gun_and_levels_what_you_can_take() -> void:
	var w := EventLab.world(SEED, 1, &"gun")
	EventLab.set_event(w, &"blood_price")
	var gun := _ability_index(w, &"pulse_gun")
	assert_true(w.ability_owned.has(gun), "the gun build holds the Pulse Gun")
	assert_false(Events.needs_met(w, Events.Need.ABILITY), "only the Pulse Gun: nothing to level")
	EventLab.open(w)
	assert_eq(w.ev.roll_card[0], -1, "the Pulse Gun is not rolled as the reward")
	assert_ne(
		Events.block(w, 0, 0), Events.OK, "so the choice is shown as blocked, and nothing is paid"
	)
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	var aegis := _ability_index(w, &"aegis")
	assert_true(Abilities.grant(w, aegis), "test setup: the build gains Aegis")
	assert_true(Events.needs_met(w, Events.Need.ABILITY), "now an ability can level")
	w.ev.rolled[0] = 0
	EventLab.open(w)
	assert_eq(w.ev.roll_card[0], Offers.ability_code(aegis), "the reward is Aegis")
	var level := Abilities.level_of(w, aegis)
	EventLab.pick(w, 1)
	assert_eq(Abilities.level_of(w, aegis), level + 1, "taking it levels Aegis up")
	assert_eq(Abilities.level_of(w, gun), 1, "and the Pulse Gun stays as it was")


func test_no_event_reward_is_a_card_that_cannot_be_taken() -> void:
	for build: StringName in [&"blade", &"gun"]:
		var w := EventLab.world(SEED, 1, build)
		for t in w.ev.events.size():
			EventLab.set_event(w, w.ev.events[t].id)
			w.ev.rolled[0] = 0
			Events.roll(w, 0)
			for c in w.ev.events[t].choice_count():
				var code: int = w.ev.roll_card[c]
				if code < 0 or Offers.type_of(code) != Offers.ABILITY:
					continue
				assert_true(
					Abilities.can_take(w, Offers.ability_of(code)),
					"%s (%s): the ability card it rolled can be taken" % [w.ev.events[t].id, build]
				)


func test_canceled_pact_refreshes_an_owned_price_without_changing_the_card() -> void:
	var w := _world(&"wraith_pact")
	w.ev.curse_k = 0
	EventLab.open(w)
	var code := w.ev.roll_card[0]
	var cost := w.ev.roll_curse[0]
	assert_gte(cost, 0)
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	assert_true(Curses.add(w, cost), "a chest granted the old price before the player came back")
	assert_eq(Events.block(w, 0, 0), Events.NEED_NOTHING_TO_GAIN)
	EventLab.open(w)
	assert_eq(w.ev.roll_card[0], code)
	var other := w.ev.roll_curse[0]
	assert_gte(other, 0)
	assert_ne(other, cost)
	assert_eq(Events.block(w, 0, 0), Events.OK)
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	EventLab.open(w)
	assert_eq(w.ev.roll_curse[0], other, "a valid new price cannot be rerolled by walking away")
	EventLab.pick(w, 1)
	assert_eq(w.curses_owned, PackedInt32Array([cost, other]))
	assert_eq(w.ev.state[0], Events.State.DONE)


func test_exhausted_pact_cannot_give_a_free_stat_or_an_empty_prompt() -> void:
	var w := _world(&"wraith_pact")
	w.ev.curse_k = 0
	EventLab.open(w)
	var code := w.ev.roll_card[0]
	var price := w.ev.roll_curse[0]
	for curse in w.ev.curses.size():
		if w.ev.curses[curse].weight > 0:
			Curses.add(w, curse)
	var before := w.stat_values.duplicate()
	EventLab.pick(w, 1)
	assert_eq(w.stat_values, before, "a stale choice is denied even when already displayed")
	assert_eq(w.ev.state[0], Events.State.READY)
	EventLab.pick(w, InputFrame.PICK_CANCEL)
	assert_ne(Events.nearest(w), 0)
	assert_true(Curses.cleanse(w, price))
	EventLab.open(w)
	assert_eq(w.ev.open, 0)
	assert_eq(w.ev.roll_card[0], code)
	assert_eq(Events.block(w, 0, 0), Events.OK)
