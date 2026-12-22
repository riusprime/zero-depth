extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")

var _repo: ContentRepository


func before_all() -> void:
	InputDefaults.apply()
	_repo = ContentRepository.load_all()


func _driver(mode: int) -> SimDriver:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var world: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	world.prepare(mode, false)
	world.fights = false
	var driver := SimDriver.new()
	autofree(driver)
	driver.setup(world)
	driver.input_source = func() -> Array: return [Vector2.ZERO, Vector2.RIGHT, 3.0]
	return driver


func _lt(driver: SimDriver, amount: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_TRIGGER_LEFT
	motion.axis_value = amount
	driver._input(motion)
	driver.step_once()


func _first_squeeze(driver: SimDriver) -> void:
	_lt(driver, 0.05)
	assert_eq(driver.last_frame.pressed & InputFrame.SKILL, 0)
	_lt(driver, 0.32)
	assert_eq(driver.last_frame.pressed & InputFrame.SKILL, InputFrame.SKILL)
	var repeats := 0
	for pressure: float in [0.48, 0.91, 1.0, 0.98, 1.0, 0.59, 0.22, 0.18, 0.24, 0.82]:
		_lt(driver, pressure)
		if driver.last_frame.pressed & InputFrame.SKILL:
			repeats += 1
	assert_eq(repeats, 0, "One squeeze, including jitter across the actuation point")
	for i in 60:
		driver.step_once()
	_lt(driver, 0.96)
	assert_eq(driver.last_frame.pressed & InputFrame.SKILL, 0)
	_lt(driver, 0.0)
	assert_eq(driver.last_frame.held & InputFrame.SKILL, 0)


func test_decoy_waits_for_a_second_squeeze() -> void:
	var driver := _driver(Trial.Kit.CRESCENT)
	var w := driver.world as Trial
	var start := w.player_pos()
	_first_squeeze(driver)
	assert_true(w.skill.active(w.tick))
	assert_false(w.skill.swapped)
	assert_eq(w.player_pos(), start)
	var destination := w.skill.at
	assert_ne(destination, start)
	_lt(driver, 0.85)
	assert_true(w.skill.swapped)
	assert_eq(w.player_pos(), destination)


func test_wall_waits_for_a_second_squeeze() -> void:
	var driver := _driver(Trial.Kit.WORKSHOP)
	var w := driver.world as Trial
	_first_squeeze(driver)
	assert_false(w.skill.launched)
	assert_not_null(w.skill.shield)
	var location := w.skill.at
	_lt(driver, 0.89)
	assert_true(w.skill.launched)
	driver.step_once()
	assert_ne(w.skill.at, location)


func test_fast_second_press_can_swap_immediately_after_release() -> void:
	var driver := _driver(Trial.Kit.CRESCENT)
	var w := driver.world as Trial
	_lt(driver, 1.0)
	_lt(driver, 0.03)
	_lt(driver, 0.72)
	assert_true(w.skill.swapped)


func test_holding_through_expiry_and_cooldown_does_not_cast_again() -> void:
	var driver := _driver(Trial.Kit.WORKSHOP)
	var w := driver.world as Trial
	_lt(driver, 0.42)
	for i in 500:
		_lt(driver, 0.96 if i % 2 else 1.0)
	assert_eq(w.skill_cd, 0)
	assert_false(w.skill.active(w.tick))
	assert_false(w.skill.launched)
	_lt(driver, 0.0)
	_lt(driver, 0.82)
	assert_not_null(w.skill.shield)


func test_other_axes_do_not_rearm_lt_or_lose_the_primary_attack() -> void:
	var driver := _driver(Trial.Kit.WORKSHOP)
	var w := driver.world as Trial
	_lt(driver, 0.6)
	driver._input(InputDefaults.make_event([&"axis", JOY_AXIS_LEFT_X, 0.0]))
	driver._input(InputDefaults.make_event([&"axis", JOY_AXIS_TRIGGER_RIGHT, 0.87]))
	_lt(driver, 0.71)
	assert_eq(driver.last_frame.pressed & InputFrame.PRIMARY, InputFrame.PRIMARY)
	assert_eq(driver.last_frame.pressed & InputFrame.SKILL, 0)
	assert_false(w.skill.launched)


func test_rebinding_the_skill_to_a_button_preserves_two_button_presses() -> void:
	InputRebind.rebind(ProfileStore.new(""), &"skill", [&"button", JOY_BUTTON_Y])
	var driver := _driver(Trial.Kit.CRESCENT)
	var w := driver.world as Trial
	_lt(driver, 0.9)
	assert_false(w.skill.active(w.tick))
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_Y
	for down in [true, false, true]:
		button.pressed = down
		driver._input(button)
		driver.step_once()
	assert_true(w.skill.swapped)
	InputDefaults.apply()


func test_rt_pressure_changes_cannot_spend_the_second_charge() -> void:
	var driver := _driver(Trial.Kit.WORKSHOP)
	var w := driver.world as Trial
	for pressure: float in [0.37, 0.7, 0.98, 1.0, 0.18, 0.23, 0.55]:
		driver._input(InputDefaults.make_event([&"axis", JOY_AXIS_TRIGGER_RIGHT, pressure]))
		driver.step_once()
		driver.input_source = func() -> Array: return [Vector2.ZERO, Vector2.UP, 2.0]
	assert_eq(w.machine.charges, 1)
	driver._input(InputDefaults.make_event([&"axis", JOY_AXIS_TRIGGER_RIGHT, 0.0]))
	driver.step_once()
	driver._input(InputDefaults.make_event([&"axis", JOY_AXIS_TRIGGER_RIGHT, 0.75]))
	driver.step_once()
	assert_eq(w.machine.charges, 0)
