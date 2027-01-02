extends GutTest
## Build real campaign visits, use the normal compressed save envelope, and give
## each interrupted victory its own in-memory profile or an isolated fixture.

const S := AbyssState.Mode
const ID := &"heart_of_the_abyss"
const PROFILE := "user://test_heart_continue_profile.json"
var _repo: ContentRepository
var _definition: RunDefinition


func before_all() -> void:
	_repo = SharedContent.repo()
	_definition = _repo.get_def(&"run", RunSaver.RUN_ID)


func after_each() -> void:
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))


func _plan(floor_number := 3, build := &"gun", seed_value := 42, old := false) -> FloorPlan:
	var run := SaveLab.run_state(seed_value, floor_number, build)
	run.routes[floor_number - 1] = Routes.Route.DEEP
	run.locked_cards.append(&"gun_void")
	var plan := FloorPlan.next_floor(run, _definition.biomes, {}, false)
	plan.repo = _repo
	if old:
		# Rebuild one pre-Heart guardian without mutating the shared definition.
		var local := ContentRepository.new()
		local.by_category = _repo.by_category.duplicate(true)
		var prev := _repo.get_def(&"biomes", &"void").duplicate() as BiomeDefinition
		prev.guardian_id = &""
		local.by_category["biomes"]["void"] = prev
		plan.repo = local
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _save(plan: FloorPlan) -> Dictionary:
	return RunSaver.payload_of(plan.world, plan.run, plan.stage_seed, PackedByteArray())


func _restore(payload: Dictionary) -> FloorPlan:
	var data := RunSaveStore.decode(RunSaveStore.encode(payload))
	assert_eq(data[1], "")
	var empty := FloorPlan.continued(RunSaver.RUN_ID, data[0].payload, false)
	empty.repo = _repo
	empty.build()
	assert_eq(empty.err, "")
	return empty


func _enter(w: World) -> void:
	w.boss_flow.arrive_left = 0
	w.actors.set_pos(0, w.floor_layout.boss_spawn + Vector2(9.5, 0.0))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	assert_true(w.boss_flow.door_sealed())
	assert_true(w.boss_alive())


func _burst(w: World) -> void:
	var z := w.boss_fight.abyss
	var i := w.actors.index_of(z.actor_id)
	Damage.share(w, i, w.actors.max_hp[i], w.actors.ids[0], z.center, &"echo")


func _final_hit(w: World) -> void:
	var z := w.boss_fight.abyss
	z.phase = 2
	z.shift(S.RUPTURE, 540)
	w.bosses.phase[0] = 2
	_burst(w)
	assert_eq(z.state, S.VICTORY)
	w.step(InputFrame.new())


func _skip(w: World) -> void:
	var frame := InputFrame.new()
	frame.pressed = InputFrame.INTERACT
	w.step(frame)


func test_effects_gallery_uses_the_selected_heart_phase_in_its_own_room() -> void:
	for late in [false, true]:
		var lab := PlaygroundScenario.build(_repo, &"gun", _repo.get_def(&"biomes", &"ruins"))
		var stage := EffectStage.new({"kind": &"sim"}, null)
		stage.world = lab
		stage.api = PlaygroundApi.new(lab)
		stage._home = lab.player_pos()
		stage._place_targets({"boss": BossLab.table_index(lab, ID), "late": late})
		assert_not_null(lab.boss_fight.abyss)
		if lab.boss_fight.abyss != null:
			var phase := 2 if late else 0
			assert_eq(lab.boss_fight.abyss.phase, phase)
			assert_eq(lab.bosses.phase[0], phase)
			CombatLab.idle(lab, lab.tuning.boss_intro_ticks + 26)
			assert_eq(lab.boss_fight.abyss.state, S.CHARGE)
			var slot := AbyssState.Move.WELLS if late else AbyssState.Move.PULSE
			assert_eq(lab.boss_fight.abyss.attack, slot)
		stage.free()


func test_free_summon_cannot_bypass_the_room_or_grant_from_a_lab() -> void:
	var plan := _plan()
	var w := plan.world
	var api := DebugApi.new(w)
	var before := w.state_hash()
	api.boss_choice = w.boss_flow.boss_index
	api.request_boss()
	assert_eq(api.apply_pending(), -1)
	assert_eq(w.state_hash(), before, "the attempted summon did not clear the floor")
	for _j in w.boss_tables.size():
		api.next_boss()
		assert_ne(api.boss_choice, w.boss_flow.boss_index)
	_enter(w)
	var id := w.boss_id
	api.request_boss()
	assert_eq(api.apply_pending(), -1)
	assert_eq(w.boss_id, id)
	var lab := PlaygroundScenario.build(_repo, &"gun", _repo.get_def(&"biomes", &"ruins"))
	var pg := PlaygroundApi.new(lab)
	var k := BossLab.table_index(lab, ID)
	var center := lab.floor_layout.rooms[0].get_center()
	assert_false(pg.place_boss_now(k, lab.floor_layout.rooms[0].position + Vector2(4, 4)))
	assert_true(pg.place_boss_now(k, center + Vector2(6, 0)))
	assert_false(pg.place_boss_now(k, center))
	assert_true(pg.remove_at_now(center + Vector2(6, 0)))
	assert_null(lab.boss_fight.abyss)
	assert_true(pg.place_boss_now(k, center + Vector2(0, 6)))
	assert_eq(lab.boss_fight.abyss.center, center + Vector2(0, 6))
	var rect: Rect2 = AbyssReader.read(lab).rect
	assert_eq(rect.get_center(), lab.boss_fight.abyss.center)
	assert_eq(rect.size, Vector2(36.0, 36.0))
	CombatLab.idle(lab, lab.tuning.boss_intro_ticks + 2)
	_final_hit(lab)
	var main := Main.new()
	main.run = plan.run
	main.profile = ProfileStore.new("")
	MetaHooks.heart(main, lab, true)
	assert_false(MetaProgress.heart_cleared(main.profile))
	assert_false(MetaProgress.portal_travelled(main.profile))
	assert_true(main.run.locked_cards.has(&"gun_void"))
	main.free()


func test_all_void_visits_get_the_heart_and_a_clear_center_with_four_anchors() -> void:
	for floor_number in range(2, 6):
		var plan := _plan(floor_number, &"gun", 39 + floor_number)
		var w := plan.world
		var b := w.boss_flow
		assert_eq(w.boss_tables[b.boss_index].id, ID)
		assert_eq(b.ascension, floor_number == 5)
		assert_true(b.deep)
		assert_gte(b.epic_altar_id, 0)
		var state := WorldReader.new(w).abyss()
		assert_false(state.active)
		assert_true(state.rect.has_point(state.center))
		assert_eq(state.rect.get_center(), state.center)
		assert_eq(w.floor_layout.boss_spawn, state.center)
		assert_lt(Kin.length(state.rect.size - Vector2(44, 44)), 0.0001)
		for j in 4:
			var anchor: Vector2 = state.anchors[j]
			assert_eq(anchor, state.center + Kin.dir(j * 1024) * 12.5)
			assert_lt(w.wall_entry(state.center, anchor, w.player.radius_m), 0.0)
			assert_false(w.solids.blocks(state.center, anchor, w.player.radius_m))
		var saved := _restore(_save(plan))
		assert_eq(saved.world.state_hash(), w.state_hash())
		assert_eq(WorldReader.new(saved.world).abyss(), state)


func test_original_heart_restore_never_resizes_a_new_world_from_the_same_repository() -> void:
	var plan := _plan()
	var index := plan.world.boss_flow.boss_index
	var old := plan.world.boss_tables[index]
	var other := ContentCompiler.compile_bosses(_repo)[index]
	assert_false(AbyssState.restore_geometry(other, null))
	assert_false(AbyssState.restore_geometry(other, {"arena_radius": 18.0}))
	assert_true(AbyssState.restore_geometry(old, {"arena_radius": 13.0}))
	var lock := AbyssState.Move.CONSUMPTION
	var pulse := AbyssState.Move.PULSE
	assert_eq(old.arena_cells, Vector2i(3, 3))
	assert_eq(old.radius_m, 1.55)
	assert_eq(old.attacks[lock].radius_m, 13.0)
	assert_eq(old.attacks[lock].distance_m, 9.0)
	assert_eq(old.attacks[pulse].length_m, 12.0)
	for current: BossTable in [other, ContentCompiler.compile_bosses(_repo)[index]]:
		assert_eq(current.arena_cells, Vector2i(4, 5))
		assert_eq(current.radius_m, 2.45)
		assert_eq(current.attacks[lock].radius_m, 18.0)
		assert_eq(current.attacks[lock].distance_m, 12.5)
		assert_eq(current.attacks[pulse].length_m, 15.5)


func test_pre_heart_void_save_keeps_the_old_live_body_and_next_void_is_upgraded() -> void:
	var old := _plan(3, &"blade", 117, true)
	var w := old.world
	_enter(w)
	assert_null(w.boss_fight.abyss)
	var boss := w.boss_tables[w.boss_flow.boss_index].id
	assert_ne(boss, ID)
	var data := _save(old)
	data.world.world.boss_fight.erase(&"abyss")
	var resumed := _restore(data)
	assert_null(resumed.world.boss_fight.abyss)
	assert_eq(resumed.world.state_hash(), w.state_hash())
	assert_eq(resumed.world.boss_tables[resumed.world.boss_flow.boss_index].id, boss)
	var twice := _restore(_save(resumed))
	CombatLab.idle(w, 45)
	CombatLab.idle(twice.world, 45)
	assert_eq(twice.world.state_hash(), w.state_hash())
	# An exit committed in an older save cannot chain a second Void.
	twice.world.boss_flow.route_taken = Routes.Route.DEEP
	twice.run.finish_floor(twice.world)
	var next := FloorPlan.next_floor(twice.run, twice.run_biomes, {}, false)
	next.repo = _repo
	next.build()
	assert_eq(next.err, "")
	assert_false(next.run.is_void())
	assert_null(next.world.boss_fight.abyss)
	# A later visit still uses the updated boss.
	next.world.boss_flow.route_taken = Routes.Route.DEEP
	next.run.finish_floor(next.world)
	var later := FloorPlan.next_floor(next.run, next.run_biomes, {}, false)
	later.repo = _repo
	later.build()
	assert_eq(later.err, "")
	assert_true(later.run.is_void())
	assert_not_null(later.world.boss_fight.abyss)


func test_room_and_anchor_checkpoint_then_exact_close_and_continue_in_flight() -> void:
	var plan := _plan()
	var w := plan.world
	var z := w.boss_fight.abyss
	var store := RunSaveStore.new()
	var saver := RunSaver.new(store)
	saver.begin_floor(w, plan.run, plan.stage_seed)
	_enter(w)
	assert_true(saver.after_tick(w, plan.run, plan.stage_seed))
	AbyssAnchors.begin(w, w.actors.index_of(z.actor_id), z)
	var frame := InputFrame.new()
	frame.pressed = InputFrame.DASH
	w.step(frame)
	assert_true(saver.after_tick(w, plan.run, plan.stage_seed))
	var checked := false
	for t in w.player.dash_ticks:
		w.step(InputFrame.new())
		if saver.after_tick(w, plan.run, plan.stage_seed):
			checked = true
			break
	assert_true(checked, "the anchor triggers its own save after the shell closes")
	assert_eq(z.broken, 1)
	assert_eq(z.consumed, 0)
	CombatLab.idle(w, 21)
	assert_false(saver.after_tick(w, plan.run, plan.stage_seed))
	saver.close()
	var from_disk := RunSaver.new(store).usable()
	assert_eq(from_disk.tick, w.tick)
	var saved := _restore(from_disk)
	assert_eq(saved.world.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(saved.world), AbyssReader.read(w))
	CombatLab.idle(w, 38)
	CombatLab.idle(saved.world, 38)
	assert_eq(z.consumed, 1)
	assert_eq(saved.world.state_hash(), w.state_hash())
	z.remaining = 1
	w.step(InputFrame.new())
	assert_eq(z.failures, 1)
	var again := _restore(_save(plan))
	assert_eq(again.world.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(again.world).retry_remaining, 120)
	assert_eq(AbyssReader.read(again.world).timeout_damage, w.actors.max_hp[0] * 36 / 100)


func test_floor_five_grants_at_defeat_resumes_before_gift_and_keeps_one_altar_and_final() -> void:
	var plan := _plan(5)
	var main := Main.new()
	main.run = plan.run
	main.profile = ProfileStore.new(PROFILE)
	var w := plan.world
	var epic := w.boss_flow.epic_altar_id
	var z := w.boss_fight.abyss
	MetaHooks.heart(main, w, true)
	assert_false(MetaProgress.portal_travelled(main.profile))
	assert_eq(w.locked_items.size(), 1)
	_enter(w)
	_final_hit(w)
	MetaHooks.heart(main, w)
	assert_true(z.first_clear)
	assert_eq(z.length, 180)
	assert_true(MetaProgress.heart_cleared(main.profile))
	assert_true(MetaProgress.portal_travelled(main.profile))
	assert_eq(main.run.locked_cards.size(), 0)
	assert_eq(w.locked_items.size(), 0)
	assert_ne(main.toast.current_id(), &"unlock_void")
	assert_eq(w.legendary_id, -1)
	assert_true(w.boss_flow.door_sealed())
	CombatLab.idle(w, 112)
	var copy := _restore(_save(plan))
	assert_eq(copy.world.state_hash(), w.state_hash())
	main.profile = ProfileStore.open(PROFILE)
	main.run = copy.run
	w = copy.world
	MetaHooks.heart(main, w, true)
	assert_eq(w.boss_fight.abyss.length, 180, "the current victory stays full length")
	assert_true(w.boss_fight.abyss.first_clear)
	assert_ne(main.toast.current_id(), &"unlock_void")
	_skip(w)
	MetaHooks.heart(main, w)
	assert_eq(main.toast.current_id(), &"unlock_void")
	assert_eq(main.toast.queued_ids().size(), 0)
	var past_gift := _restore(_save(copy))
	main.run = past_gift.run
	main.profile = ProfileStore.open(PROFILE)
	w = past_gift.world
	MetaHooks.heart(main, w, true)
	assert_eq(main.toast.queued_ids().size(), 0, "the gift never queues a duplicate")
	w.step(InputFrame.new())
	MetaHooks.heart(main, w)
	assert_eq(w.boss_fight.abyss.state, S.CLEARED)
	assert_eq(w.boss_flow.state, BossFlow.State.OPEN)
	assert_true(w.boss_flow.ascension)
	assert_eq(w.boss_flow.epic_altar_id, epic)
	var prize := w.legendary_id
	assert_eq(
		w.legendary_picks, w.legendary_table.extra_picks(w.loop), "first clear gives the unlock"
	)
	assert_gte(prize, 0)
	BossReward.advance(w)
	assert_eq(w.legendary_id, prize)
	assert_false(MetaProgress.take_heart_toast(main.profile))
	CombatLab.idle(w, Ascension.length_ticks(w.boss_flow.loop_unlocked) + 1)
	assert_eq(w.boss_flow.reveal_tick, -1)
	w.boss_flow.enter_ascension(w, Ascension.Choice.ASCENSION)
	main.run.finish_floor(w)
	assert_true(main.run.final_fight)
	var final_plan := FloorPlan.next_floor(main.run, past_gift.run_biomes, {}, false)
	final_plan.repo = _repo
	final_plan.build()
	assert_eq(final_plan.err, "")
	assert_null(final_plan.world.boss_fight.abyss)
	assert_eq(final_plan.biome.id, main.run.table.final_arena)
	assert_has(main.run.bosses_beaten, ID)
	main.free()


func test_legacy_entitlement_is_respected_and_only_a_repeat_heart_uses_the_short_cut() -> void:
	var plan := _plan(4, &"blade")
	var main := Main.new()
	main.run = plan.run
	main.profile = ProfileStore.new("")
	main.profile.section("progress")["portal"] = true
	assert_true(MetaProgress.locked_cards(_repo, main.profile).is_empty())
	var w := plan.world
	MetaHooks.heart(main, w, true)
	assert_true(w.boss_fight.abyss.first_clear)
	_enter(w)
	_final_hit(w)
	MetaHooks.heart(main, w)
	CombatLab.idle(w, 155)
	MetaHooks.heart(main, w)
	assert_true(MetaProgress.heart_cleared(main.profile))
	assert_ne(main.toast.current_id(), &"unlock_void")
	var repeat := _plan(3, &"gun", 73)
	main.run = repeat.run
	w = repeat.world
	MetaHooks.heart(main, w, true)
	assert_false(w.boss_fight.abyss.first_clear)
	_enter(w)
	_final_hit(w)
	MetaHooks.heart(main, w)
	assert_eq(w.boss_fight.abyss.length, 75)
	CombatLab.idle(w, 64)
	MetaHooks.heart(main, w)
	assert_ne(main.toast.current_id(), &"unlock_void")
	assert_true(main.run.locked_cards.is_empty())
	main.free()


func test_continue_inside_defense_keeps_invaders_and_their_pending_strikes() -> void:
	var plan := _plan()
	var w := plan.world
	var z := w.boss_fight.abyss
	_enter(w)
	AbyssSiege.begin(w, z)
	CombatLab.idle(w, AbyssSiege.TELL + 180)
	var side := AbyssSiege.point(z, 0)
	var i := w.actors.index_of(z.invaders[side])
	assert_gt(i, 0)
	assert_eq(w.actors.state[i], AbyssSiege.STRIKE)
	var saved := _restore(_save(plan))
	assert_eq(saved.world.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(saved.world), AbyssReader.read(w))
	CombatLab.idle(w, 152)
	CombatLab.idle(saved.world, 152)
	assert_eq(saved.world.state_hash(), w.state_hash())
	assert_eq(z.shattered, 1 << side)


func test_combined_continue_preserves_final_second_then_enters_traversal_once() -> void:
	var plan := _plan()
	var w := plan.world
	_enter(w)
	var z := w.boss_fight.abyss
	w.actors.invuln[0] = 100000
	for tick in 2700:
		if z.defense_ticks >= 2640:
			break
		var attacker := w.actors.index_of(z.invaders[z.lane])
		if attacker > 0 and not w.actors.invuln[attacker]:
			Damage.share(w, attacker, 99999, w.actors.ids[0], w.actors.pos(attacker), &"echo")
		w.step(InputFrame.new())
	assert_eq(z.defense_ticks, 2640)
	assert_gt(w.actors.size(), 2)
	var resumed := _restore(_save(plan)).world
	assert_eq(resumed.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(resumed), AbyssReader.read(w))
	CombatLab.idle(w, 60)
	CombatLab.idle(resumed, 60)
	assert_eq(resumed.state_hash(), w.state_hash())
	assert_true(z.traversing())
	assert_eq(z.remaining, z.duration)
	assert_eq(z.failures, 0)


func test_returning_to_the_heart_with_three_lit_pillars_earns_one_more_pick_once() -> void:
	var plan := _plan()
	var w := plan.world
	var f := w.floor_layout
	w.boss_flow.arrive_left = 0
	w.actors.invuln[0] = 10000
	w.boss_fight.abyss.first_clear = false
	for room in f.pillar_rooms:
		w.actors.set_pos(0, f.rooms[room].get_center() + Vector2.RIGHT * 1.5)
		CombatLab.idle(w, VoidPillars.CHARGE_TICKS)
	CombatLab.idle(w, VoidPillars.PAN_TICKS + 1)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPEN)
	assert_false(BossReward.heart_bonus(w), "opening the gate alone earns nothing")
	_enter(w)
	_final_hit(w)
	assert_true(AbyssReader.read(w).bonus_pick)
	w.boss_fight.abyss.first_clear = true
	assert_false(BossReward.heart_bonus(w), "the first clear earns the permanent unlock")
	w.boss_fight.abyss.first_clear = false
	w.boss_flow.pillar_ticks[0] -= 1
	assert_false(BossReward.heart_bonus(w), "an incomplete gate never pays")
	w.boss_flow.pillar_ticks[0] += 1
	var restored := _restore(_save(plan))
	w = restored.world
	assert_true(AbyssReader.read(w).bonus_pick)
	CombatLab.idle(w, w.boss_fight.abyss.length)
	assert_eq(w.legendary_picks, 1)
	var prize := w.legendary_id
	assert_gte(prize, 0)
	restored = _restore(_save(restored))
	w = restored.world
	BossReward.advance(w)
	assert_eq(w.legendary_picks, 1, "Continue keeps a single bonus")
	w.actors.set_pos(0, w.floor_layout.boss_spawn + Vector2.RIGHT * 0.6)
	var pick := InputFrame.new()
	pick.pick = 1
	for k in 2:
		var store := RunSaveStore.new()
		var saver := RunSaver.new(store)
		saver.begin_floor(w, restored.run, restored.stage_seed)
		w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
		assert_eq(w.choosing, prize, "the same altar opens twice")
		saver.after_tick(w, restored.run, restored.stage_seed)
		w.step(pick)
		assert_true(saver.after_tick(w, restored.run, restored.stage_seed))
		saver.close()
		restored = _restore(RunSaver.new(store).usable())
		assert_eq(restored.world.state_hash(), w.state_hash(), "each pick survives Continue")
		w = restored.world
		assert_eq(w.legendary_picks, 0)
		assert_eq(w.rewards.index_of(prize) >= 0, k == 0)
	BossReward.advance(w)
	assert_eq(w.rewards.index_of(prize), -1, "no third offer or duplicate altar")
