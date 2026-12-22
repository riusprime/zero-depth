extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")
const Gear := preload("res://src/app/character_trial/workshop.gd")
const Device := preload("res://src/sim/abilities/workshop_device.gd")
const P := Gear.Part
const F := Gear.Form
var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _build(kind := Gear.BASE, parts := []) -> Trial:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var w: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	w.prepare(Trial.Kit.WORKSHOP, false)
	w.fights = false
	w.machine.configure(parts, kind)
	return w


func _wait(w: Trial, ticks: int) -> void:
	for t in ticks:
		w.step(InputFrame.new())


func _place(w: Trial, delta: Vector2) -> Device:
	var unit := Device.new(w.player_pos() + delta)
	w.machine.devices.append(unit)
	return unit


func _shot(
	w: Trial, delta: Vector2, v: Vector2, damage := 9, team := ActorStore.TEAM_ENEMY
) -> void:
	w.projectiles.add(w.take_id(), 999, team, w.player_pos() + delta, v, 0.1, 25, damage)


func test_magnet_uses_the_same_range_and_speed_for_every_machine() -> void:
	var reference := PackedFloat32Array()
	for form in Gear.BASE + 1:
		var w := _build(form, [P.MAGNET])
		var unit := _place(w, Vector2.RIGHT * 1.4)
		var u := w.machine.upgrades
		w.add_dummy(unit.pos + Vector2.DOWN * 1.55, 0.28, 1000)
		w.add_dummy(unit.pos + Vector2.UP * 2.85, 0.28, 1000)
		if form in [F.SAW, F.PRISM]:
			unit.finish = unit.pos + Vector2.RIGHT * 1.25
		u.slam(w, w.machine.devices, unit, false)
		assert_eq(u.pulls.size(), 1, "Only the near target at level one")
		var path := PackedFloat32Array()
		for t in 22:
			w.tick += 1
			u.tick(w)
			path.append(w.actors.pos(1).y)
		assert_lt(path[-1], path[0])
		if reference.is_empty():
			reference = path
		assert_eq(path, reference, "Equal pull at form %s" % form)
		w.ranks[P.MAGNET] = 2
		u.slam(w, w.machine.devices, unit, false)
		assert_true(u.pulls.has(w.actors.ids[2]), "Rank two extends every form")


func test_crossfire_costs_a_plate_without_blocking_a_shot_at_the_hero() -> void:
	var w := _build()
	var unit := _place(w, Vector2.RIGHT * 2)
	var hp := w.actors.hp[0]
	_shot(w, Vector2.RIGHT * 3, Vector2.LEFT * 1.65)
	_wait(w, 1)
	assert_eq(unit.plates, 2)
	assert_eq(w.projectiles.size(), 1)
	assert_eq(w.status().feedback, "HERO_RIG_HIT")
	_wait(w, 1)
	assert_lt(w.actors.hp[0], hp)
	assert_eq(w.actors.size(), 1, "The machine is never added as an AI target")


func test_barrier_cover_and_earlier_player_contact_protect_the_chassis() -> void:
	var w := _build()
	var unit := _place(w, Vector2.RIGHT * 0.8)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 100, 0, InputFrame.SKILL))
	_shot(w, Vector2.RIGHT * 2.5, Vector2.LEFT * 2)
	_wait(w, 1)
	assert_eq(w.skill.blocked, 1)
	assert_eq(unit.plates, 3)
	_shot(w, Vector2.LEFT * 1.2, Vector2.RIGHT * 2.5)
	_wait(w, 1)
	assert_eq(unit.plates, 3)
	var b := _build()
	var behind := _place(b, Vector2(3.35, 2.4))
	_shot(b, Vector2(5.5, 2.4), Vector2.LEFT * 2.25)
	_wait(b, 1)
	assert_eq(behind.plates, 3)


func test_friendly_fire_telegraphs_and_the_saw_blade_cannot_damage_the_motor() -> void:
	var w := _build(F.SAW)
	var unit := _place(w, Vector2.RIGHT)
	unit.end = unit.pos + Vector2.RIGHT * 2.8
	_shot(w, Vector2(1, 1), Vector2.UP * 2, 9, ActorStore.TEAM_PLAYER)
	_shot(w, Vector2(1, 1), Vector2.UP * 2, 0)
	_shot(w, Vector2(3.8, 1), Vector2.UP * 2)
	_wait(w, 1)
	assert_eq(unit.plates, 3)
	_shot(w, Vector2(1, 1), Vector2.UP * 2)
	_wait(w, 1)
	assert_eq(unit.plates, 2)


func test_a_barrage_breaks_a_machine_in_stages_then_replacement_costs_a_charge() -> void:
	var w := _build()
	w.step(InputFrame.make(Vector2i.ZERO, 0, 200, 0, InputFrame.PRIMARY))
	var u := w.machine.devices[0]
	_shot(w, Vector2(2, 1), Vector2.UP * 2)
	_wait(w, 1)
	assert_eq(u.plates, 3, "New placement has a grace period")
	_wait(w, 119)
	for n in 3:
		for k in 6:
			_shot(w, Vector2(2, 1), Vector2.UP * 2)
		_wait(w, 1)
		assert_eq(u.plates, 2 - n)
		if n < 2:
			_shot(w, Vector2(2, 1), Vector2.UP * 2)
			_wait(w, 1)
			assert_eq(u.plates, 2 - n)
			_wait(w, Device.HIT_GUARD - 2)
	assert_true(w.machine.devices.is_empty())
	assert_eq(w.status().feedback, "HERO_RIG_LOST")
	assert_eq(w.machine.charges, 2, "The first charge returned at seven seconds")
	w.step(InputFrame.make(Vector2i.ZERO, 0, 200, 0, InputFrame.PRIMARY))
	assert_eq(w.machine.devices[0].plates, 3)
	assert_eq(w.machine.charges, 1)


func test_holding_focus_cannot_spend_a_charge_after_the_last_machine_breaks() -> void:
	for kind in [F.PRISM, F.ROVER]:
		var w := _build(kind)
		var unit := _place(w, Vector2.RIGHT * 2)
		unit.plates = 1
		var held := InputFrame.PRIMARY
		w.step(InputFrame.make(Vector2i.ZERO, 0, 200, held, held))
		for t in 24:
			if t == 12:
				_shot(w, Vector2(2, 1), Vector2.UP * 2)
			w.step(InputFrame.make(Vector2i.ZERO, 0, 200, held, 0))
		assert_true(w.machine.devices.is_empty())
		assert_eq(w.machine.charges, 2)
		w.step(InputFrame.new())
		assert_true(w.machine.devices.is_empty())


func test_combat_wear_is_independent_of_fire_rate_and_pack_size() -> void:
	for fast in [false, true]:
		var w := _build(F.PRESS)
		var u := _place(w, Vector2.RIGHT)
		if fast:
			Stats.grow(w, Stats.Stat.ATTACK_SPEED)
			w.stat_values[Stats.Stat.ATTACK_SPEED] = 2700
		for i in 4 if fast else 1:
			w.add_dummy(u.pos + Vector2.DOWN * (i - 1) * 0.7, 0.25, 1000000)
		_wait(w, Device.PLATE_TIME)
		assert_eq(u.plates, 3)
		_wait(w, 1)
		assert_eq(u.plates, 2)
		assert_eq(w.status().feedback, "HERO_RIG_WEAR")
		assert_eq(u.wear, 0)


func test_idle_traps_last_and_an_unattended_turret_eventually_breaks() -> void:
	var idle := _build(F.PRESS)
	var press := _place(idle, Vector2.RIGHT)
	idle.add_dummy(press.pos + Vector2.LEFT * 6, 0.28, 100000)
	_wait(idle, Device.PLATE_TIME + 1)
	assert_eq(press.wear, 0)
	assert_eq(press.plates, 3)
	var w := _build()
	var unit := _place(w, Vector2.RIGHT)
	w.add_dummy(unit.pos + Vector2.RIGHT, 0.28, 100000)
	_wait(w, Device.PLATE_TIME * 3 + 1)
	assert_true(w.machine.devices.is_empty())


func test_one_dash_restores_one_plate_and_a_power_cell_fully_repairs() -> void:
	var w := _build()
	var unit := _place(w, Vector2.RIGHT)
	unit.plates = 1
	w.step(InputFrame.make(Vector2i.RIGHT * 100, 0, 300, 0, InputFrame.DASH))
	_wait(w, 12)
	assert_eq(unit.plates, 2)
	assert_false(unit.powered)
	assert_eq(unit.charged_until, 0, "Repair alone never grants Dynamo")
	w.actors.set_pos(0, unit.pos)
	w.machine.carrying = true
	_wait(w, 1)
	assert_true(unit.powered)
	assert_eq(unit.plates, 3)
	assert_eq(unit.wear, 0)
