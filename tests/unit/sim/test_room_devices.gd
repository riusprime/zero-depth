extends GutTest

const Devices := preload("res://src/sim/world/room_devices.gd")
const K := Interactables.Kind


func _world(kind: int) -> World:
	var w := World.new(5, PlayerTable.starting_values(), Vector2.DOWN)
	var f := FloorLayout.new()
	f.rooms.append(Rect2(-12, -12, 24, 24))
	w.floor_layout = f
	Devices.place(w, kind, 0, Vector2.ZERO, Vector2.RIGHT * 8)
	return w


func test_generated_opportunities_are_unique_and_avoid_progression_rooms() -> void:
	var definition := SharedContent.repo().get_def(&"run", SaveLab.RUN_ID) as RunDefinition
	for biome in Devices.THEMES:
		var seed_value := 1
		var run := SaveLab.run_state(seed_value, 2)
		while definition.biomes[run.biome_of()] != biome and seed_value < 128:
			seed_value += 1
			run = SaveLab.run_state(seed_value, 2)
		assert_eq(definition.biomes[run.biome_of()], biome)
		var w := SaveLab.build_floor(run)
		var f := w.floor_layout
		var count := w.interactables.devices.size()
		assert_gt(count, 0, biome)
		assert_lte(count, Devices.MAX_ROOMS)
		Devices.setup(w, biome)
		assert_eq(w.interactables.devices.size(), count)
		var used := {}
		for site in w.interactables.devices:
			var r := w.interactables
			var i: int = site.slot
			var room := r.ref[i]
			assert_eq(r.kind[i], Devices.THEMES[biome])
			assert_eq(f.room_of(r.pos[i]), room)
			assert_false(used.has(room))
			used[room] = true
			assert_false(room in [f.boss_room, f.shop_room, f.start_room, f.portal_room])


func test_a_hero_cannot_trigger_a_device_through_the_wall() -> void:
	var w := _world(K.BELL)
	var walls: Array[Obb] = [Obb.make(Vector2(0, 0.51), Vector2(3.0, 0.04), 0)]
	w.set_walls(walls)
	assert_eq(WorldReader.new(w).interact_prompt_key(), &"")
	_press(w)
	assert_eq(w.interactables.state[0], 0)


func test_a_mid_effect_save_resumes_without_a_second_press() -> void:
	var w := _world(K.ROOTS)
	w.add_dummy(Vector2(3, 0), 0.3, 200)
	_press(w)
	CombatLab.idle(w, 60)
	var copy := _world(K.ROOTS)
	var snap := WorldSnapshot.take(w)
	assert_eq(WorldSnapshot.apply(copy, bytes_to_var(var_to_bytes(snap))), "")
	assert_eq(copy.state_hash(), w.state_hash())
	CombatLab.idle(w, 120)
	CombatLab.idle(copy, 120)
	assert_eq(copy.state_hash(), w.state_hash())
	assert_eq(copy.interactables.state[0], -1)


func _press(w: World) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, 0, 100, InputFrame.INTERACT, InputFrame.INTERACT))


func test_roots_take_one_press_and_pin_only_the_original_targets_without_freeze() -> void:
	var w := _world(K.ROOTS)
	var reader := WorldReader.new(w)
	assert_eq(reader.interact_prompt_key(), &"DEVICE_ROOTS")
	w.add_dummy(Vector2(3, 0), 0.3, 200)
	_press(w)
	assert_eq(reader.interact_prompt_key(), &"")
	var first := w.interactables.press_tick[0]
	_press(w)
	assert_eq(first, w.interactables.press_tick[0])
	CombatLab.idle(w, 46)
	assert_true(w.interactables.devices[0].targets.is_empty())
	w.step(InputFrame.new())
	var anchor := w.actors.pos(1)
	w.add_dummy(Vector2(4, 1), 0.3, 200)
	w.actors.set_pos(1, Vector2(6, 2))
	CombatLab.idle(w, 5)
	assert_eq(w.actors.pos(1), anchor)
	assert_eq(w.interactables.devices[0].targets.size(), 1)
	assert_false(reader.actor_frozen(1))
	var saved := WorldSnapshot.take(w)
	var restored := _world(K.ROOTS)
	assert_eq(WorldSnapshot.apply(restored, saved), "")
	assert_eq(w.state_hash(), restored.state_hash())
	CombatLab.idle(w, 120)
	CombatLab.idle(restored, 120)
	assert_eq(w.interactables.state[0], -1)
	assert_eq(w.state_hash(), restored.state_hash())


func test_bell_is_a_delayed_front_not_a_persistent_bullet_shield() -> void:
	var w := _world(K.BELL)
	var p := w.projectiles
	var at := Vector2(2, 0)
	p.add(w.take_id(), 99, ActorStore.TEAM_ENEMY, at, Vector2.ZERO, 0.08, 180)
	p.add(w.take_id(), 1, ActorStore.TEAM_PLAYER, at, Vector2.ZERO, 0.08, 180)
	_press(w)
	CombatLab.idle(w, 29)
	assert_eq(p.size(), 2)
	CombatLab.idle(w, 10)
	assert_eq(p.size(), 1)
	assert_eq(p.team[0], ActorStore.TEAM_PLAYER)
	p.add(w.take_id(), 99, ActorStore.TEAM_ENEMY, at, Vector2.ZERO, 0.08, 180)
	CombatLab.idle(w, 30)
	assert_eq(p.size(), 2)
	assert_eq(w.interactables.state[0], -1)


func test_drum_stops_on_new_walls_and_hits_each_enemy_once() -> void:
	var w := _world(K.CARGO)
	var walls: Array[Obb] = [Obb.make(Vector2(4.5, 0), Vector2(0.35, 3.0), 0)]
	w.set_walls(walls)
	w.add_dummy(Vector2(2, 0.1), 0.32, 200)
	w.add_dummy(Vector2(6, 0), 0.32, 200)
	w.dummy_speed = 0.0
	_press(w)
	CombatLab.idle(w, 45)
	assert_eq(w.actors.hp[1], 200 - Devices.DRUM_DAMAGE)
	assert_gt(absf(w.actors.pos(1).y), 0.9)
	assert_eq(w.actors.hp[2], 200)
	assert_eq(w.interactables.state[0], -1)
