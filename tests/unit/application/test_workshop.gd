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


func test_magnet_slides_into_the_next_press_and_respects_cover() -> void:
	var w := _build([P.MAGNET, P.HYDRAULICS])
	_victim(w, Vector2(2.8, 0))
	var start := w.actors.pos(1)
	_tick(w, CLICK)
	assert_eq(w.actors.pos(1), start)
	assert_eq(w.machine.upgrades.triggers[P.HYDRAULICS], 0)
	_wait(w, 10)
	var middle := w.actors.pos(1)
	assert_lt(middle.x, start.x)
	_wait(w, 10)
	assert_lt(w.actors.pos(1).x, middle.x)
	_wait(w, 42)
	assert_eq(w.machine.upgrades.triggers[P.HYDRAULICS], 1)
	var blocked := _build([P.MAGNET])
	_victim(blocked, Vector2(5.5, 2.4))
	var initial := blocked.actors.pos(1)
	_tick(blocked, CLICK, Vector2(3.5, 2.4))
	_wait(blocked, 36)
	assert_eq(blocked.actors.pos(1), initial)
	assert_eq(blocked.hits, 0)


func _fast_rails(w: Trial, count: int) -> void:
	w.machine.configure([P.MAGNET, P.ECHO], Parts.Form.SAW)
	Stats.grow(w, Stats.Stat.ATTACK_SPEED)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = 2700
	for k in count:
		var saw := WorkshopDevice.new(w.player_pos() + Vector2(1 + k, 0))
		saw.end = saw.pos + Vector2.RIGHT * 2.4
		w.machine.devices.append(saw)


func test_rail_magnet_slides_sideways_then_releases(rank = use_parameters([1, 2, 3])) -> void:
	var single := _build([])
	var pair := _build([])
	for w in [single, pair]:
		_fast_rails(w, 1 if w == single else 2)
		w.ranks[P.MAGNET] = rank
		_victim(w, Vector2(2.25, 1.4))
	var start := pair.actors.pos(1)
	var last := start
	var peak := 0.0
	for t in 21:
		_tick(pair)
		_tick(single)
		var now := pair.actors.pos(1)
		peak = maxf(peak, now.distance_to(last))
		assert_eq(now, single.actors.pos(1), "A second saw cannot stack its pull")
		last = now
	assert_almost_eq(last.x, start.x, 0.001, "No drag along the rail")
	assert_lt(last.y, start.y - 0.25)
	assert_lt(peak, 0.041)
	assert_gt(pair.machine.upgrades.triggers[P.ECHO], 0)
	if rank == 3:
		_wait(pair, 4)
		assert_eq(pair.actors.pos(1), last)
		_wait(pair, 12)
		var second := pair.actors.pos(1)
		assert_lt(second.y, last.y)
		assert_lt(second.distance_to(last), last.distance_to(start))
		last = second
	_wait(pair, 30)
	assert_eq(pair.actors.pos(1), last, "Even a reversing saw must let go")
	_wait(pair, 16)
	assert_lt(pair.actors.pos(1).y, last.y, "Magnet can engage again later")


func test_magnet_lets_an_enemy_chase_across_overlapping_tracks() -> void:
	var w := _build([])
	_fast_rails(w, 2)
	w.ranks[P.MAGNET] = 3
	var origin := w.player_pos()
	var idx := w.actors.index_of(w.add_enemy(ActorStore.Kind.SWARMER, origin + Vector2(2, 1)))
	w.actors.hp[idx] = 10000
	w.actors.invuln[idx] = 0
	w.actors.set_pos(0, origin + Vector2(2, -2.5))
	w.flood_nav()
	_wait(w, 68)
	assert_gt(w.machine.upgrades.triggers[P.MAGNET], 0)
	assert_lt(w.actors.pos(idx).y, origin.y - 0.25, "The swarm can run past the rail")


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
	w.machine.cells[0] = w.player_pos()
	_tick(w)
	assert_true(w.machine.carrying)
	_tick(w, CLICK)
	_tick(w)
	assert_true(w.machine.devices[0].powered)
	for pos: Vector2 in [Vector2.LEFT, Vector2.UP]:
		_wait(w, EngineerRig.REFILL)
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
	var n := Parts.NAMES.size()
	assert_eq(count, n * (n - 1) * (n - 2))


func test_two_placements_recharge_serially_at_seven_seconds_even_at_high_speed() -> void:
	var w := _build([])
	Stats.grow(w, Stats.Stat.ATTACK_SPEED)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = 2700
	w.stat_values[Stats.Stat.COOLDOWNS] = 500
	var m := w.machine
	assert_eq(m.charges, 2)
	_tick(w, CLICK)
	var first := m.devices[0]
	assert_eq(w.action_cd, 420)
	_tick(w, CLICK)
	assert_eq(m.charges, 1, "Invalid placement costs nothing")
	_tick(w, CLICK, Vector2.LEFT)
	assert_eq(m.charges, 0)
	assert_eq(w.action_cd, 418)
	_wait(w, 416)
	_tick(w, CLICK, Vector2.DOWN)
	assert_eq(first, m.devices[0])
	_tick(w, CLICK, Vector2.DOWN)
	assert_ne(first, m.devices[0])
	assert_eq(w.action_cd, 420)
	_wait(w, 839)
	assert_eq(m.charges, 1)
	_tick(w)
	assert_eq(m.charges, 2)
	assert_eq(w.action_cd, 0)


func test_mechanical_hits_scale_with_stats_without_speeding_up_placement() -> void:
	var a := _build([])
	var b := _build([])
	Stats.grow(b, Stats.Stat.FAST_HANDS)
	b.stat_values[Stats.Stat.DAMAGE] = 2000
	b.stat_values[Stats.Stat.AREA] = 1500
	b.stat_values[Stats.Stat.ATTACK_SPEED] = 2000
	b.stat_values[Stats.Stat.FAST_HANDS] = 800
	for w in [a, b]:
		_victim(w)
		_tick(w, CLICK)
	assert_eq(b.hits, 2 * a.hits)
	assert_lt(b.machine.devices[0].next, a.machine.devices[0].next)
	assert_eq(b.action_cd, a.action_cd)
	assert_almost_eq(b.machine.upgrades.radius(b), a.machine.upgrades.radius(a) * 1.5, 0.001)


func test_bomb_borrows_each_machine_form_and_cannot_repeat_on_the_same_device() -> void:
	for form in Parts.BASE + 1:
		var w := _build([])
		w.machine.configure([], form)
		var unit := WorkshopDevice.new(w.player_pos() + Vector2.RIGHT * 1.45)
		w.machine.devices.append(unit)
		_tick(w, USE, Vector2.RIGHT * 4)
		for i in 11:
			_tick(w)
		assert_eq(w.machine.tool.form, form)
		assert_eq(w.machine.tool.loads, 1)
		_tick(w, USE)
		assert_true(w.machine.tool.is_empty())
		if form in [Parts.Form.MORTAR, Parts.Form.MINE]:
			assert_gt(w.machine.hazards.size(), 0)
		_wait(w, 27)


func test_bomb_works_without_a_machine_clears_enemy_fire_and_respects_cover() -> void:
	var w := _build([])
	_victim(w, Vector2(3.0, 0))
	w.dummy_fire_period = 1
	w.actors.fire_cd[1] = 1
	_tick(w, USE, Vector2.RIGHT * 3)
	_wait(w, 5)
	assert_gt(w.projectiles.size(), 0)
	w.actors.fire_cd[1] = 99
	_tick(w, USE)
	assert_eq(w.projectiles.size(), 0)
	assert_gte(w.hits, 92)
	_tick(w, USE)
	assert_true(w.machine.tool.is_empty())
	_wait(w, 832)
	_tick(w, USE)
	assert_false(w.machine.tool.is_empty())
	_wait(w, 78)
	assert_true(w.machine.tool.is_empty())


func test_crane_lifts_steers_and_drops_a_group() -> void:
	var w := _build([])
	w.machine.crane = true
	_victim(w, Vector2(3, 0))
	_victim(w, Vector2(3.2, 0.75))
	_tick(w, USE, Vector2(3, 0))
	assert_eq(w.machine.tool.kind, &"lift")
	assert_eq(w.machine.tool.cargo.size(), 2)
	for i in 16:
		_tick(w, 0, Vector2(0, 2))
	_tick(w, USE, Vector2(0, 2))
	assert_true(w.machine.tool.is_empty())
	assert_gt(w.actors.pos(1).y, w.player_pos().y + 1.0)
	assert_gte(w.hits, 84)
	assert_gt(w.machine.tool_cd, 0)


func test_hooking_a_wall_reels_the_player_without_passing_through() -> void:
	var w := _build([])
	w.machine.crane = true
	var start := w.player_pos()
	_tick(w, USE, Vector2(5, 3))
	assert_eq(w.machine.tool.kind, &"zip")
	_wait(w, 16)
	assert_gt(w.player_pos().x, start.x + 1.5)
	assert_lt(w.player_pos().x, w.centre.x + 2.15)
	assert_true(w.sees(start, w.player_pos()))


func test_pickup_radius_and_automatic_install_skip_powered_machines() -> void:
	var w := _build([])
	var m := w.machine
	var origin := w.player_pos()
	m.cells[0] = origin + Vector2.UP * 1.8
	var a := WorkshopDevice.new(origin + Vector2.LEFT)
	a.powered = true
	m.devices.append(a)
	_tick(w)
	assert_false(m.carrying)
	Stats.grow(w, Stats.Stat.PICKUP)
	w.stat_values[Stats.Stat.PICKUP] = 2000
	_tick(w)
	assert_true(m.carrying)
	assert_true(w.status().cell_hint)
	assert_eq(m.refill[0], w.tick + 419)
	var b := WorkshopDevice.new(origin + Vector2.RIGHT * 2.45)
	m.devices.append(b)
	_tick(w)
	assert_false(m.carrying)
	assert_true(b.powered)
	assert_true(w.status().installed)
	assert_eq(m.tool_cd, 0)


func test_blast_and_cells_cannot_cross_closed_walls() -> void:
	var w := _build([])
	var p := w.player_pos()
	var walls := w.walls.duplicate()
	walls.append(Obb.make(p + Vector2(0.7, 0), Vector2(0.09, 2), 0))
	w.set_walls(walls)
	w.machine.cells[0] = p + Vector2.RIGHT
	_victim(w, Vector2(2, 0))
	_tick(w, USE, Vector2(3, 0))
	_tick(w, USE)
	assert_false(w.machine.carrying)
	assert_eq(w.hits, 0)


func test_crane_miss_is_free_and_boss_is_an_anchor() -> void:
	var w := _build([])
	w.machine.crane = true
	var empty: Array[Obb] = []
	w.set_walls(empty)
	_tick(w, USE)
	assert_true(w.machine.tool.is_empty())
	assert_eq(w.machine.tool_cd, 0)
	var pos := w.player_pos() + Vector2.RIGHT * 5
	_victim(w, Vector2.RIGHT * 5)
	w.actors.kinds[1] = ActorStore.Kind.GATEKEEPER
	w.machine.Tools.step(w, w.machine)
	assert_eq(w.machine.tool.get("kind"), &"zip")
	assert_eq(w.actors.pos(1), pos)
	assert_eq(w.machine.tool_cd, 300)
