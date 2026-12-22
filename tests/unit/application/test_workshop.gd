extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")
const Parts := preload("res://src/app/character_trial/workshop.gd")
const P := Parts.Part
const CLICK := InputFrame.PRIMARY
const USE := InputFrame.INTERACT

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _build(row: Array) -> Trial:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var trial: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	trial.prepare(Trial.Kit.WORKSHOP, false)
	trial.fights = false
	trial.machine.configure(row)
	return trial


func _tick(w: Trial, press := 0, at := Vector2.RIGHT) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, Kin.angle_of(at), roundi(at.length() * 100), 0, press))


func _wait(w: Trial, count: int) -> void:
	for t in count:
		_tick(w)


func _victim(w: Trial, delta := Vector2.RIGHT) -> void:
	w.add_dummy(w.player_pos() + delta, 0.28, 900)


func test_echo_only_repeats_modifiers_to_its_left() -> void:
	var a := _build([P.HYDRAULICS, P.ECHO])
	var b := _build([P.ECHO, P.HYDRAULICS])
	for w in [a, b]:
		_victim(w)
		_tick(w, CLICK)
		_wait(w, 40)
		assert_eq(w.machine.upgrades.triggers[P.ECHO], 1)
		assert_eq(Heat.points(w), 3)
	assert_eq(a.machine.upgrades.triggers[P.HYDRAULICS], 2)
	assert_eq(b.machine.upgrades.triggers[P.HYDRAULICS], 1)
	assert_gt(a.hits, b.hits)


func test_magnet_enables_centre_damage_and_respects_cover() -> void:
	var w := _build([P.MAGNET, P.HYDRAULICS])
	_victim(w, Vector2(3.9, 0))
	_tick(w, CLICK)
	assert_eq(w.machine.upgrades.triggers[P.HYDRAULICS], 1)
	var blocked := _build([P.MAGNET])
	_victim(blocked, Vector2(5.5, 2.4))
	var initial := blocked.actors.pos(1)
	_tick(blocked, CLICK, Vector2(3.5, 2.4))
	assert_eq(blocked.actors.pos(1), initial)
	assert_eq(blocked.hits, 0)


func test_coolant_is_consumed_by_shatter_and_reverse_order_waits() -> void:
	var w := _build([P.COOLANT, P.SHATTER])
	_victim(w)
	_tick(w, CLICK)
	assert_true(w.machine.upgrades.chilled.is_empty())
	assert_eq(w.machine.upgrades.triggers[P.SHATTER], 1)
	var b := _build([P.SHATTER, P.COOLANT])
	_victim(b)
	_tick(b, CLICK)
	assert_eq(b.machine.upgrades.triggers[P.SHATTER], 0)
	_wait(b, 50)
	assert_eq(b.machine.upgrades.triggers[P.SHATTER], 1)


func test_dash_powers_link_between_presses_once_then_expires() -> void:
	var w := _build([P.DYNAMO, P.RELAY])
	_tick(w, CLICK, Vector2.LEFT)
	_wait(w, 54)
	_tick(w, CLICK, Vector2.RIGHT * 5.7)
	_victim(w, Vector2.RIGHT * 2.35)
	_tick(w, InputFrame.DASH, Vector2.UP)
	assert_gt(w.machine.upgrades.triggers[P.RELAY], 0)
	assert_gt(w.hits, 0)
	_wait(w, 247)
	assert_false(w.machine.devices[0].live(w.tick))
	assert_eq(w.machine.upgrades.triggers[P.DYNAMO], 1)


func test_salvage_transfers_installed_cell_and_rack_obeys_capacity() -> void:
	var w := _build([P.SALVAGE, P.RACK])
	_tick(w, USE)
	_tick(w, CLICK)
	_tick(w, USE)
	for pos: Vector2 in [Vector2.LEFT, Vector2.UP]:
		_wait(w, 54)
		_tick(w, CLICK, pos)
	assert_eq(w.machine.devices.size(), 3)
	_wait(w, 54)
	_victim(w)
	_tick(w, CLICK, Vector2.DOWN)
	assert_true(w.machine.devices[2].powered)
	assert_gt(w.hits, 0)
	w.machine.configure([])
	assert_eq(w.machine.devices.size(), 2)
	assert_eq(w.machine.upgrades.radius(), 2.45)


func test_six_wave_draft_holds_ticks_and_offers_one_choice_per_pair() -> void:
	var w := _build([])
	w.gauntlet = true
	w.choosing_part = true
	w.fights = true
	for i in 6:
		if i % 2 == 0:
			var clock := w.tick
			_tick(w, CLICK)
			assert_eq(w.tick, clock)
			assert_eq(w.offer().size(), 3)
			assert_false(w.pick_part(-1))
			assert_true(w.pick_part(w.offer()[1]))
		_wait(w, 92)
		assert_eq(w.wave, i + 1)
		for k in range(1, w.actors.size()):
			w.actors.dead[k] = 1
		_tick(w)
	assert_true(w.complete)
	assert_eq(w.machine.upgrades.parts.size(), 3)


func test_three_unique_slots_and_all_presets_are_valid() -> void:
	assert_false(Parts.valid([P.RELAY, P.RELAY]))
	assert_false(Parts.valid([P.RACK, P.RELAY, P.COOLANT, P.MAGNET]))
	assert_false(Parts.valid([90]))
	for preset in Parts.PRESETS:
		assert_true(Parts.valid(preset))


func test_every_ordered_triple_resolves_a_normal_impact() -> void:
	var w := _build([])
	w.add_dummy(w.player_pos() + Vector2.RIGHT, 0.28, 1000000)
	_tick(w, CLICK)
	_wait(w, 53)
	_tick(w, CLICK, Vector2.LEFT)
	var rig := w.machine
	var unit := rig.devices[0]
	unit.powered = true
	var count := 0
	for first in Parts.NAMES.size():
		for second in Parts.NAMES.size():
			for third in Parts.NAMES.size():
				var row := [first, second, third]
				if not Parts.valid(row):
					continue
				unit.next = w.tick + 60
				_tick(w)
				rig.configure(row)
				rig.upgrades.chilled.clear()
				w.flashes.clear()
				assert_true(rig.upgrades.slam(w, rig.devices, unit, false, false))
				assert_eq(unit.echo_at >= 0, P.ECHO in row)
				count += 1
	assert_eq(count, 11 * 10 * 9)
