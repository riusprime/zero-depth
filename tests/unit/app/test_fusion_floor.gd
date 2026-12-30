extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")


func _floor(seed_value: int, n: int, loop: int) -> FloorPlan:
	var repo := W.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(seed_value, ContentCompiler.compile_run(def), &"gun")
	run.floor_index = n
	run.loop = loop
	var plan := FloorPlan.next_floor(run, def.biomes, {}, true)
	plan.repo = repo
	plan.stage_seed = seed_value
	plan.build()
	assert_eq(plan.err, "")
	return plan


func test_a_single_safe_accessible_shrine_in_each_loop() -> void:
	for loop in [1, 2, 5]:
		for seed_value in [7, 31337, 20261006]:
			var w := _floor(seed_value, 3, loop).world
			var f := w.floor_layout
			var shrine := FusionShrine.read(w)
			assert_false(shrine.is_empty(), "loop %d, seed %d" % [loop, seed_value])
			if shrine.is_empty():
				continue
			assert_eq(f.room_of(shrine.pos), f.start_room)
			var front := Gamble.front(shrine.pos, f.start_pos)
			assert_true(w.sees(f.start_pos, front))
			assert_eq(w.interactables.in_reach(front, w), w.forge.entry)
			assert_eq(w.interactables.kind.count(Interactables.Kind.FUSION), 1)
	assert_eq(_floor(7, 2, 1).world.forge.entry, -1)
	assert_eq(_floor(7, 4, 1).world.forge.entry, -1)


func test_commit_checkpoints_both_halves_and_the_spent_site_on_continue() -> void:
	var plan := _floor(7, 3, 1)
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
