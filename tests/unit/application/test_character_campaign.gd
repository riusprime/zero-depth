extends GutTest

const Roster := preload("res://src/app/character_trial/roster.gd")
const Hero := preload("res://src/app/character_trial/hero_world.gd")
var repo: ContentRepository


func before_all() -> void:
	repo = ContentRepository.load_all()


func _floor(id: StringName) -> FloorPlan:
	var plan := FloorPlan.new_run(Main.RUN_ID, 4404, id, true)
	plan.repo = repo
	plan.build()
	return plan


func test_locks_are_profile_local_and_survive_reopening() -> void:
	var profile := ProfileStore.new()
	assert_eq(Roster.selected(profile), &"gun")
	for id in Roster.IDS:
		assert_true(Roster.locks(profile).has(id))
		Roster.remember(profile, id)
		assert_eq(Roster.selected(profile), &"gun")
		assert_true(Roster.grant(profile, id))
		assert_false(Roster.grant(profile, id))
		assert_false(Roster.locks(profile).has(id))
		assert_true(Roster.locks(ProfileStore.new()).has(id))
		var copy := ProfileStore.new()
		copy.data = JSON.parse_string(JSON.stringify(profile.data))
		assert_eq(Roster.selected(copy), id)
	assert_true(Roster.locks(profile).has(&"blade"))
	assert_eq(Roster.portal_defs(repo).size(), 4)


func test_campaign_cards_replace_the_form_and_reorder_modifiers() -> void:
	for id in Roster.IDS:
		var plan := _floor(id)
		var w := plan.world as Hero
		assert_not_null(w)
		if not w:
			return
		assert_eq(w.status().form, Hero.BASE)
		assert_eq(w.mod_slots.size(), 0)
		assert_eq(Wand.read(w).weapon, id)
		assert_eq(AttackSlots.form_id(w), StringName(String(id) + "_base"))
		assert_eq(w.slot_table.form_cards[w.slot_table.default_form], -1)
		for k in 6:
			var idx := w.card_base + k
			assert_true(ItemPool.usable(w, idx))
			assert_true(BuildSlots.take(w, idx))
			w.refresh_forms()
			assert_eq(w.status().form, k)
			assert_eq(AttackSlots.form_id(w), Roster.code(id, k))
			assert_eq(w.mod_slots.size(), 1)
		for j in 3:
			assert_true(BuildSlots.take(w, w.card_base + 6 + j))
		w.refresh_forms()
		assert_eq(w.cached_row, PackedInt32Array([5, 6, 7, 8]))
		assert_true(Wand.move(w, 3, 1))
		w.refresh_forms()
		assert_eq(w.cached_row, PackedInt32Array([5, 8, 6, 7]))
		for code in ItemPool.available(w):
			if code < w.card_base:
				assert_false(w.item_tables[code].slot_category == AttackSlots.FORM)
		assert_true(BuildSlots.take(w, w.card_base + 6))
		w.refresh_forms()
		assert_eq(w.power_scale, 1000)
		assert_eq(w.rank(0), 2)
		var face := PickPanel.card_face(self, WorldReader.new(w), w.card_base + 6)
		assert_eq(face.get("form_line", ""), tr(String(Roster.key(id, 6)) + "_L3"))


func test_real_world_plays_saves_restores_and_carries_to_next_floor() -> void:
	for id in Roster.IDS:
		var plan := _floor(id)
		var w := plan.world as Hero
		assert_not_null(w)
		if not w:
			return
		var attack := InputFrame.PRIMARY
		for i in 200:
			w.step(InputFrame.new())
		w.add_dummy(w.player_pos() + Vector2.RIGHT * 1.35, 0.3, 9999)
		for t in 36:
			var pressed := attack if t == 0 else (InputFrame.SKILL if t == 20 else 0)
			w.step(InputFrame.make(Vector2i.ZERO, 0, 135, 0, pressed))
		assert_gt(w.hits, 0)
		assert_true(w.skill.active(w.tick))
		assert_eq(w.player_projectiles(), 0)
		var errors := PackedStringArray()
		WorldSnapshot.take(w, errors)
		assert_true(errors.is_empty(), str(errors))
		var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
		var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
		back.repo = repo
		back.build()
		assert_eq(back.err, "")
		if not back.world:
			return
		assert_eq(back.run.build_id, id)
		assert_eq(back.world.state_hash(), w.state_hash())
		for t in 12:
			w.step(InputFrame.new())
			back.world.step(InputFrame.new())
		assert_eq(back.world.state_hash(), w.state_hash())
		assert_true(BuildSlots.take(w, w.card_base + 2))
		w.refresh_forms()
		plan.run.finish_floor(w)
		var next := FloorPlan.next_floor(plan.run, plan.run_biomes, {}, true)
		next.repo = repo
		next.build()
		assert_eq(next.err, "")
		assert_eq(next.world.floor_index, 2)
		assert_eq((next.world as Hero).status().form, 2)
		assert_eq(next.world.mod_slots, w.mod_slots)
		plan.run.final_fight = true
		var last := FloorPlan.next_floor(plan.run, plan.run_biomes, {}, true)
		last.repo = repo
		last.build()
		assert_not_null(last.arena_def)
		assert_eq((last.world as Hero).status().form, 2)
		assert_eq(Wand.read(last.world).weapon, id)


func test_campaign_forms_and_parts_drop_and_work_with_shared_upgrades() -> void:
	for id in Roster.IDS:
		var plan := _floor(id)
		var w := plan.world as Hero
		var drops := {}
		for i in 280:
			for code in Offers.draw(w, false, 3):
				if code >= w.card_base and code < w.item_tables.size():
					drops[code] = true
		var forms := 0
		for idx in drops:
			if idx < w.card_base + 6:
				forms += 1
		assert_eq(forms, 6, "All six forms can drop on floor one")
		assert_gt(drops.size() - forms, 0, "The hero has its own modifier offers")
		var before := w.machine.upgrades.radius(w)
		Stats.add_card(w, Stats.Stat.AREA, 1)
		assert_gt(w.machine.upgrades.radius(w), before)
		for j in w.card_base:
			if w.item_tables[j].id == &"ember_core":
				assert_true(ItemPool.usable(w, j))
				assert_true(BuildSlots.take(w, j))
				break
		var at := w.player_pos() + Vector2.RIGHT
		var target := w.actors.index_of(w.add_dummy(at, 0.3, 9999))
		for k in 6:
			w.strike(target, 10, at, w.take_root())
		assert_gt(w.actors.burn_stacks[target], 0)


func test_every_element_pair_survives_a_form_change_and_real_hits() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		var point := w.player_pos() + Vector2.RIGHT
		var dummy := w.actors.index_of(w.add_dummy(point, 0.30, 999999))
		for pair in ElementPairs.COUNT:
			while not w.mod_slots.is_empty():
				BuildSlots.drop(w, 0)
			var cards := ElementPairs.card_ids(pair)
			var gun := Mx4World.world(&"gun", cards)
			for card in cards:
				var idx := Mx4World.item(w, card)
				assert_true(ItemPool.usable(w, idx), String(card))
				assert_true(BuildSlots.take(w, idx))
			assert_true(BuildSlots.take(w, w.card_base + pair % 6))
			w.refresh_forms()
			var expected := Modifiers.bolt(gun).elements
			assert_eq(Modifiers.bolt(w).elements, expected, str(cards))
			assert_eq(w.pair_mask, 1 << pair, str(cards))
			for j in 8:
				assert_true(w.strike(dummy, 10, point, w.take_root()))
			assert_true(BuildSlots.take(w, w.card_base + (pair + 1) % 6))
			w.refresh_forms()
			assert_eq(Modifiers.bolt(w).elements, expected)
			assert_eq(w.pair_mask, 1 << pair)
			if pair == ElementPairs.X1:
				assert_gt(Mx4World.damage(w, Engines.EFFECT_THERMAL_BREAK).size(), 0)
				assert_gt(w.actors.slow_t[dummy], 0)


func test_runes_rank_up_and_the_pack_survives_continue() -> void:
	var plan := _floor(Roster.SPIRIT)
	var w := plan.world as Hero
	for code in [6, 7, 8, 7]:
		assert_true(BuildSlots.take(w, w.card_base + code))
		w.refresh_forms()
	assert_eq(w.hunt.host.size(), 4)
	assert_ne(w.hunt.host[0].kind, w.hunt.host[1].kind)
	for i in 200:
		w.step(InputFrame.new())
	var target := w.player_pos() + Vector2.RIGHT * 1.35
	w.add_dummy(target, 0.3, 9999)
	for t in 92:
		w.step(InputFrame.new())
	assert_gt(w.hunt.bank(), 0)
	var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
	var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
	back.repo = repo
	back.build()
	assert_eq(back.err, "")
	if back.world == null:
		return
	assert_eq(back.world.state_hash(), w.state_hash())
	for t in 16:
		w.step(InputFrame.new())
		back.world.step(InputFrame.new())
	assert_eq(back.world.state_hash(), w.state_hash())


func test_bottom_corner_displays_the_action_recast_and_charge() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		var reader := WorldReader.new(w)
		var bar := AbilitySquares.new()
		add_child_autofree(bar)
		bar.sync(reader)
		assert_eq(bar._slots[2].action, &"interact")
		if id == Roster.RIG:
			assert_eq(bar._slots[1].icon, &"engineer_barrier")
		w.skill.until = w.tick + 80
		w.skill_cd = 230
		w.hunt.pair[0].charge = 3
		w.hunt.recall_cd = 20
		bar.sync(reader)
		assert_true(bar._slots[1].has("window"))
		if id == Roster.SPIRIT:
			assert_eq(bar._slots[1].icon, &"spirit_swap")
			assert_eq(bar._slots[2].pips, 3)
			assert_true(bar._slots[2].cooling)
		else:
			assert_eq(bar._slots[1].icon, &"engineer_ram")
			assert_eq(bar._slots[2].icon, &"engineer_bomb")
			assert_eq(bar._slots[0].pips, 2)
			w.machine.carrying = true
			w.machine.devices.append(Hero.Machines.Device.new(w.player_pos()))
			w.machine.charges = 1
			w.action_cd = 150
			bar.sync(reader)
			assert_eq(bar._slots[2].icon, &"engineer_bomb")
			assert_true(bar._slots[0].cell)
			assert_eq(bar._slots[0].pips, 1)
			assert_false(bar._slots[0].cooling)
			assert_true(bar._slots[0].has("window"))
			for hint in ["HERO_RIG_HIT", "HERO_RIG_WEAR", "HERO_RIG_LOST"]:
				w.say(hint)
				bar.sync(reader)
				assert_eq(bar.engineer_prompt.text, tr(hint))
				assert_ne(tr(hint), hint)
		var count := Hero.Hunt.NAMES.size() if id == Roster.SPIRIT else WorkshopParts.NAMES.size()
		for j in Roster.FORMS + count:
			var icon := Roster.code(id, j)
			assert_true(ResourceLoader.exists("res://assets/ui/card_icons/icon_%s.png" % icon))


func test_engineer_resumes_mid_slide_and_discards_old_instant_pulls() -> void:
	var plan := _floor(Roster.RIG)
	var w := plan.world as Hero
	for i in 200:
		w.step(InputFrame.new())
	var magnet := w.card_base + 6
	assert_true(BuildSlots.take(w, w.card_base + WorkshopParts.Form.SAW))
	assert_true(BuildSlots.take(w, magnet))
	CardLevels.set_level(w, magnet, 3)
	w.refresh_forms()
	var at := w.player_pos()
	var id := w.add_dummy(at + Vector2(1.7, 1.4), 0.3, 9999)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 250, 0, InputFrame.PRIMARY))
	for t in 8:
		w.step(InputFrame.new())
	assert_true(w.machine.upgrades.pulls.has(id))
	var rig := w.machine.devices[0]
	rig.plates = 2
	rig.wear = 77
	rig.engaged_until = w.tick + 30
	rig.protected_until = w.tick + 90
	var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
	var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
	back.repo = repo
	back.build()
	assert_eq(back.err, "")
	if not back.world:
		return
	assert_eq(back.world.state_hash(), w.state_hash())
	for t in 42:
		w.step(InputFrame.new())
		back.world.step(InputFrame.new())
	assert_eq(back.world.state_hash(), w.state_hash())
	save.world.world.machine.upgrades.pulls = [{"due": w.tick, "a": at, "b": at}]
	Roster.upgrade_snapshot(w, save.world)
	assert_eq(save.world.world.machine.upgrades.pulls, {})


func test_engineer_saves_mid_throw_or_lift_with_an_active_refill() -> void:
	for crane in [false, true]:
		var plan := _floor(Roster.RIG)
		var w := plan.world as Hero
		for i in 200:
			w.step(InputFrame.new())
		w.machine.crane = crane
		w.add_dummy(w.player_pos() + Vector2.RIGHT * 3.2, 0.3, 900)
		w.step(InputFrame.make(Vector2i.ZERO, 0, 149, 0, InputFrame.PRIMARY))
		w.step(InputFrame.make(Vector2i.ZERO, 0, 317, 0, InputFrame.INTERACT))
		for t in 9:
			w.step(InputFrame.make(Vector2i.ZERO, 0, 317, 0, 0))
		assert_eq(w.machine.charges, 1)
		assert_eq(w.machine.tool.get("kind"), &"lift" if crane else &"bomb")
		var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
		var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
		back.repo = repo
		back.build()
		assert_eq(back.err, "")
		if not back.world:
			return
		assert_eq(back.world.state_hash(), w.state_hash())
		for t in 84:
			var frame := InputFrame.make(Vector2i.ZERO, 260, 231, 0, 0)
			w.step(frame)
			back.world.step(frame)
		assert_true(w.machine.tool.is_empty())
		assert_eq(back.world.state_hash(), w.state_hash())
