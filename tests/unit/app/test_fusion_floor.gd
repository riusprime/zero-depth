extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")


func _floor(seed_value: int, n: int, loop: int, build := &"gun") -> FloorPlan:
	var repo := W.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(seed_value, ContentCompiler.compile_run(def), build)
	run.floor_index = n
	run.loop = loop
	var plan := FloorPlan.next_floor(run, def.biomes, {}, true)
	plan.repo = repo
	plan.stage_seed = seed_value
	plan.build()
	assert_eq(plan.err, "")
	return plan


func test_once_per_run_roll_and_safe_sites() -> void:
	var present := 0
	var floors := {}
	for seed_value in 4000:
		var n := FusionShrine.roll(seed_value, 5)
		if n > 0:
			present += 1
			floors[n] = true
	assert_between(present, 1880, 2120)
	assert_eq(floors.size(), 5)
	var rooms := {}
	for seed_value in range(1, 41):
		var n := FusionShrine.roll(seed_value, 5)
		var plan := _floor(seed_value, maxi(1, n), 1)
		var w := plan.world
		assert_eq(plan.run.fusion_floor, n)
		assert_eq(w.interactables.kind.count(Interactables.Kind.FUSION), int(n > 0))
		if n == 0:
			continue
		var room := plan.run.fusion_room
		rooms[room] = true
		var f := w.floor_layout
		var site := plan.run.fusion_site
		assert_eq(f.room_of(site), room)
		assert_eq(w.interactables.pos[w.forge.entry], site)
		for p in f.door_approaches(room):
			assert_gte(Kin.length(site - p), Gamble.DOOR_GAP_M)
		assert_eq(_floor(seed_value, n, 2).world.forge.entry, -1)
	assert_gt(rooms.size(), 2)


func test_only_supported_builds_install_a_shrine_even_when_no_recipe_is_ready() -> void:
	var gun := _floor(2, 3, 1).world
	var blade := _floor(2, 3, 1, &"blade").world
	var site: Vector2 = FusionShrine.read(gun).pos
	assert_eq(FusionShrine.read(blade).pos, site)
	assert_true(FusionShrine.recipes(gun).is_empty())
	assert_true(FusionShrine.recipes(blade).is_empty())
	assert_false(gun.sees(gun.floor_layout.start_pos, site), "the Gun plinth has its collider")
	for build: StringName in [&"summoner", &"engineer"]:
		var plan := _floor(2, 3, 1, build)
		var w := plan.world
		var reader := WorldReader.new(w)
		assert_eq(w.forge.entry, -1)
		assert_false(w.interactables.kind.has(Interactables.Kind.FUSION))
		assert_true(reader.fusion_shrine().is_empty(), "no shrine render or map location")
		assert_true(reader.fusion_recipes().is_empty())
		assert_true(
			w.sees(Gamble.front(site, w.floor_layout.start_pos), site), "no invisible plinth"
		)
		w.boss_flow.arrive_left = 0
		w.actors.set_pos(0, Gamble.front(site, w.floor_layout.start_pos))
		assert_ne(reader.interact_prompt_key(), &"FUSION_PROMPT")
		w.step(W.frame(InputFrame.INTERACT))
		assert_false(reader.fusion_open())
		assert_true(w.fusions.is_empty())


func test_continue_retires_an_old_personal_hero_plinth_and_preserves_later_devices() -> void:
	var gun := _floor(2, 3, 1).world
	var site := gun.floor_layout.start_pos + Vector2(1.9, -1.9)
	for build: StringName in [&"summoner", &"engineer"]:
		var plan := _floor(2, 3, 1, build)
		var old := plan.world
		var start := old.floor_layout.start_pos
		var nav_without_plinth := old.nav.blocked.duplicate()
		# Recreate the saved columns from the old unconditional floor setup.
		var entry := old.interactables.add(
			Interactables.Kind.FUSION, site, FusionShrine.REACH, old.floor_layout.start_room
		)
		old.forge.entry = entry
		old.forge.open = true
		var walls := old.walls.duplicate()
		walls.append(Gamble.collider(site))
		old.set_walls(walls)
		old.prepare_wall(old.floor_layout.boss_door_wall)
		var later := old.interactables.add(
			Interactables.Kind.BELL, start + Vector2.UP * 4.0, 1.0, 0
		)
		old.actors.set_pos(0, Gamble.front(site, start))
		assert_false(old.sees(start, site))
		assert_ne(old.nav.blocked, nav_without_plinth)
		var save := RunSaver.payload_of(old, plan.run, plan.stage_seed, PackedByteArray())
		var resumed := FloorPlan.continued(plan.run_id, save, true)
		resumed.repo = plan.repo
		resumed.build()
		assert_eq(resumed.err, "")
		if resumed.world == null:
			continue
		var w := resumed.world
		var reader := WorldReader.new(w)
		assert_true(reader.fusion_shrine().is_empty())
		assert_false(reader.fusion_open())
		assert_ne(reader.interact_prompt_key(), &"FUSION_PROMPT")
		assert_true(w.sees(start, site))
		assert_eq(w.nav.blocked, nav_without_plinth)
		assert_eq(w.interactables.enabled[entry], 0)
		assert_eq(w.interactables.ids[later], old.interactables.ids[later])
		assert_eq(w.interactables.enabled[later], 1)
		assert_eq(
			save.world.world.forge.entry, entry, "migration leaves the source snapshot intact"
		)
		assert_eq(save.world.world.interactables.enabled[entry], 1)
		var new_save := RunSaver.payload_of(w, resumed.run, resumed.stage_seed, PackedByteArray())
		var again := FloorPlan.continued(plan.run_id, new_save, true)
		again.repo = plan.repo
		again.build()
		assert_eq(again.err, "")
		if again.world != null:
			assert_eq(again.world.state_hash(), w.state_hash())


func test_commit_checkpoints_both_halves_and_the_spent_site_on_continue() -> void:
	var plan := _floor(2, 3, 1)
	var w := plan.world
	if w.forge.entry < 0:
		fail_test("missing fusion shrine")
		return
	w.boss_flow.arrive_left = 0
	var shrine := FusionShrine.read(w)
	w.actors.set_pos(0, Gamble.front(shrine.pos, w.floor_layout.start_pos))
	assert_true(BuildSlots.take(w, W.item(w, &"gun_laser")))
	assert_true(BuildSlots.take(w, W.item(w, &"storm_core")))
	var saver := RunSaver.new(RunSaveStore.new())
	saver.begin_floor(w, plan.run, plan.stage_seed)
	w.step(W.frame(InputFrame.INTERACT))
	assert_true(w.forge.open)
	assert_false(saver.after_tick(w, plan.run, plan.stage_seed))
	F.pick(w, InputFrame.PICK_FUSION_BASE + FusionRecipes.Recipe.LIVE_RAIL)
	assert_true(saver.after_tick(w, plan.run, plan.stage_seed))
	saver.close()
	var resumed := FloorPlan.continued(plan.run_id, saver.usable(), true)
	resumed.repo = plan.repo
	resumed.build()
	assert_eq(resumed.err, "")
	if resumed.world == null:
		return
	assert_eq(resumed.world.state_hash(), w.state_hash())
	assert_eq(resumed.world.fusions, w.fusions)
	assert_eq(resumed.world.mod_slots.size(), 1)
	assert_eq(resumed.world.interactables.enabled[w.forge.entry], 0)
	assert_eq(FusionShrine.read(resumed.world).result, &"fusion_live_rail")


func test_before_the_old_shrine_only_future_floors_can_win_the_single_roll() -> void:
	var plan := _floor(42, 1, 1)
	var definition: RunDefinition = plan.repo.get_def(&"run", RunSaver.RUN_ID)
	var old := RunSaver.payload_of(plan.world, plan.run, plan.stage_seed, PackedByteArray())
	for key in ["exploration_from", "fusion_floor", "fusion_site", "fusion_room", "pact_floors"]:
		old.run.erase(key)
	for floor_no in range(1, 6):
		old.run.floor_index = floor_no
		var loaded := RunSaver.run_from(old, plan.run.table)
		assert_eq(loaded.exploration_from, floor_no + 1)
		assert_eq(loaded.fusion_floor, -1 if floor_no < 3 else 0)
		if floor_no >= 3:
			continue
		var next := floor_no + 1
		var expected := FusionShrine.roll(42, 5, next)
		assert_between(expected, next, 5)
		loaded.floor_index = next
		loaded.routes.resize(next)
		var result := FloorPlan.next_floor(loaded, definition.biomes, {}, false)
		result.repo = plan.repo
		result.build()
		assert_eq(result.err, "")
		assert_eq(loaded.fusion_floor, expected)
		assert_eq(result.world.forge.entry >= 0, expected == next)
		var fresh := RunSaver.payload_of(result.world, loaded, result.stage_seed, PackedByteArray())
		var again := RunSaver.run_from(fresh, loaded.table)
		assert_eq(again.fusion_floor, expected)
		assert_eq(again.fusion_site, loaded.fusion_site)
	for seed_value in 1000:
		var all := FusionShrine.roll(seed_value, 5)
		var future := FusionShrine.roll(seed_value, 5, 3)
		assert_eq(all == 0, future == 0, "same 50% roll")
		assert_true(future == 0 or future >= 3, "no retroactive visit")
	assert_eq(FusionShrine.roll(42, 5, 6), 0)
