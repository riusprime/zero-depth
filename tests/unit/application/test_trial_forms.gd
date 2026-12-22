extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")
const ATTACK := InputFrame.PRIMARY
const POWER := InputFrame.SKILL
const USE := InputFrame.INTERACT

const Hunt := preload("res://src/app/character_trial/hunt.gd")
const Parts := preload("res://src/app/character_trial/workshop.gd")
const R := Hunt.Rune
const P := Parts.Part

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _make(mode: int, solo := false) -> Trial:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var trial: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	trial.prepare(mode, solo)
	trial.fights = false
	return trial


func _tick(w: Trial, press := 0, at := Vector2(3, 0), held := 0) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, Kin.angle_of(at), roundi(at.length() * 100), held, press))


func _wait(w: Trial, count: int) -> void:
	for i in count:
		_tick(w)


func test_lure_baits_an_enemy_shot_and_swaps_exactly_once() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var hero := w.player_pos()
	w.add_dummy(hero + Vector2.RIGHT * 3, 0.3, 800)
	w.dummy_fire_period = 1
	w.actors.fire_cd[1] = 2
	w.dummy_aim_spread = 0
	_tick(w, POWER, Vector2(3, 3))
	var to := w.skill.at
	assert_eq(w.player_pos(), hero)
	assert_gt(to.distance_to(hero), 3.0)
	_tick(w)
	assert_gt(w.projectiles.size(), 0)
	if w.projectiles.size() > 0:
		assert_gt(w.projectiles.vel_y[0], 0.0)
		assert_almost_eq(w.projectiles.vel_x[0], 0.0, 0.01)
	_tick(w, POWER)
	assert_eq(w.player_pos(), to)
	assert_eq(w.skill.at, hero)
	assert_gt(w.actors.invuln[0], 0)
	_tick(w, POWER)
	assert_eq(w.player_pos(), to)
	assert_eq(w.hits, 0)


func test_lure_cannot_cross_the_doorway_wall() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	_tick(w, POWER, Vector2(6, 3))
	_tick(w, POWER)
	assert_lt(w.player_pos().x, w.centre.x + 2.5)
	assert_eq(Collide.circle_vs_obb(w.player_pos(), w.actors.radius[0], w.props[1]), Vector2.ZERO)


func test_shard_pickups_save_time_without_charging_the_spirits() -> void:
	for kit in [Trial.Kit.CRESCENT, Trial.Kit.WORKSHOP]:
		var w := _make(kit)
		ShardDrops.drop(w, w.player_pos(), 4)
		_tick(w)
		assert_eq(w.skill.saved, 60)
		_tick(w, POWER)
		assert_eq(w.skill_cd, 420)
		ShardDrops.drop(w, w.player_pos(), 2)
		_tick(w)
		assert_eq(w.skill_cd, 359)
		assert_eq(w.skill.collected, 6)
		assert_eq(w.hunt.bank(), 0)


func test_shield_blocks_a_shot_and_pushes_without_direct_damage() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var hero := w.player_pos()
	w.add_dummy(hero + Vector2.RIGHT * 3, 0.34, 900)
	_tick(w, POWER)
	w.queue_projectile(
		w.actors.ids[1],
		ActorStore.TEAM_ENEMY,
		hero + Vector2.RIGHT * 3,
		Vector2.LEFT * 0.55,
		20,
		0.1,
		50,
		SimEvent.TAG_PROJECTILE
	)
	_wait(w, 10)
	assert_eq(w.skill.blocked, 1)
	assert_eq(w.actors.hp[0], w.actors.max_hp[0])
	_tick(w, POWER)
	_wait(w, 29)
	assert_gt(w.actors.pos(1).distance_to(hero), 5.0)
	assert_eq(w.hits, 0)
	_wait(w, 6)
	assert_null(w.skill.shield)


func test_stampede_pierces_on_the_way_out_and_back() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	w.hunt.configure(Hunt.Form.STAMPEDE, [], w.player_pos())
	for d in [2, 6]:
		w.add_dummy(w.player_pos() + Vector2.RIGHT * d, 0.37, 700)
	_tick(w, ATTACK)
	_wait(w, 21)
	var a := w.actors.hp[1]
	var b := w.actors.hp[2]
	assert_lt(a, 700)
	assert_lt(b, 700)
	_wait(w, 25)
	assert_lt(w.actors.hp[1], a)
	assert_lt(w.actors.hp[2], b)
	assert_eq(w.hunt.flight, 0)
	assert_eq(w.player_projectiles(), 0)


func test_moonwheel_steers_returns_and_replays_earlier_runes() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var pos := w.player_pos()
	w.hunt.configure(Hunt.Form.MOONWHEEL, [R.THREAD, R.ECHO, R.TRAIL], pos)
	w.add_dummy(pos + Vector2.RIGHT * 4, 0.36, 990)
	for i in 45:
		_tick(w, 0, Vector2(4, 0), ATTACK)
	assert_lt(w.hunt.centre.distance_to(pos + Vector2.RIGHT * 4), 0.05)
	assert_gt(w.hits, 0)
	assert_true(w.hunt.threaded(true))
	assert_false(w.hunt.past.is_empty())
	assert_false(w.hunt.embers.is_empty())
	_wait(w, 24)
	assert_lt(w.hunt.centre.distance_to(pos), 0.05)
	w.hunt.configure(Hunt.Form.MOONWHEEL, [R.ECHO, R.THREAD], pos)
	assert_false(w.hunt.threaded(true))
	assert_true(w.hunt.threaded(false))
	assert_true(w.hunt.embers.is_empty())


func test_dragging_a_saw_track_and_reversing_at_both_ends() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	w.machine.configure([P.COOLANT, P.SHATTER, P.ECHO], Parts.Form.SAW)
	var pos := w.player_pos()
	w.add_dummy(pos + Vector2.RIGHT * 4, 0.3, 999)
	_tick(w, ATTACK, Vector2.RIGHT, ATTACK)
	assert_true(w.machine.devices.is_empty())
	_tick(w, 0, Vector2.RIGHT * 6, ATTACK)
	_tick(w, 0, Vector2.RIGHT * 6)
	assert_eq(w.machine.devices.size(), 1)
	assert_eq(w.hits, 0)
	_wait(w, 48)
	assert_eq(w.machine.devices[0].direction, -1)
	assert_gt(w.machine.upgrades.triggers[P.SHATTER], 0)
	var total := w.hits
	_wait(w, 46)
	assert_gt(w.hits, total)
	assert_eq(w.machine.devices[0].direction, 1)


func test_prism_needs_hold_and_hits_a_lane_instead_of_a_disc() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	w.machine.configure([], Parts.Form.PRISM)
	var pos := w.player_pos()
	w.add_dummy(pos + Vector2.RIGHT * 5, 0.3, 700)
	w.add_dummy(pos + Vector2(1, 1.3), 0.3, 700)
	_tick(w, ATTACK, Vector2.RIGHT)
	_wait(w, 40)
	assert_eq(w.hits, 0)
	_tick(w, ATTACK, Vector2.RIGHT * 7, ATTACK)
	for i in 20:
		_tick(w, 0, Vector2.RIGHT * 7, ATTACK)
	assert_lt(w.actors.hp[1], 700)
	assert_eq(w.actors.hp[2], 700)
	assert_eq(w.machine.devices.size(), 1)
	var damage := w.hits
	_wait(w, 40)
	assert_eq(w.hits, damage)
	assert_false(w.machine.focus)


func test_shield_does_not_push_through_cover() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var dir := Vector2(6, 3).normalized()
	var pos := w.player_pos() + dir * 3
	w.add_dummy(pos, 0.3, 800)
	_tick(w, POWER, dir)
	_tick(w, POWER, dir)
	_wait(w, 34)
	assert_gt(w.actors.pos(1).x, pos.x)
	assert_lt(w.actors.pos(1).x, w.centre.x + 2.5)
	assert_eq(Collide.circle_vs_obb(w.actors.pos(1), 0.3, w.props[1]), Vector2.ZERO)


func test_press_during_hitstop_is_used_once_when_action_resumes() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	w.freeze_ticks = 2
	_tick(w, POWER)
	_wait(w, 3)
	assert_true(w.skill.active(w.tick))
	assert_false(w.skill.swapped)


func test_every_form_can_hurt_gatekeeper_without_gunfire() -> void:
	for kit in [Trial.Kit.CRESCENT, Trial.Kit.WORKSHOP]:
		for kind in 6:
			var w := _make(kit, true)
			w.fights = true
			if kit == Trial.Kit.CRESCENT:
				w.hunt.configure(kind, [], w.player_pos())
			else:
				w.machine.configure([], kind)
			for t in 330:
				var aim := Vector2(6, 0)
				if w.boss_alive():
					aim = w.actors.pos(w.actors.index_of(w.boss_id)) - w.player_pos()
				var press := ATTACK if t % 60 == 0 else 0
				var held := ATTACK if kit == Trial.Kit.CRESCENT or kind == Parts.Form.PRISM else 0
				if kit == Trial.Kit.CRESCENT and kind == Hunt.Form.AMBUSH and t % 60 > 20:
					held = 0
				_tick(w, press, aim, held)
			assert_gt(w.hits, 0, "kit %d form %d" % [kit, kind])
			assert_eq(w.player_projectiles(), 0)


func test_phantoms_inherit_only_prior_lanterns_and_reins() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var h := w.hunt
	h.configure(Hunt.Form.MOONWHEEL, [R.REINS, R.ECHO, R.LANTERNS], w.player_pos())
	_wait(w, 30)
	assert_eq(h.lines.size(), 4)
	assert_eq(h.lanterns.size(), 2)
	h.configure(Hunt.Form.MOONWHEEL, [R.LANTERNS, R.ECHO, R.REINS], w.player_pos())
	_wait(w, 30)
	assert_eq(h.lines.size(), 2)
	assert_eq(h.lanterns.size(), 4)
	h.configure(Hunt.Form.MOONWHEEL, [R.WIDE], w.player_pos())
	_tick(w)
	assert_almost_eq(h.pair[0].pos.distance_to(h.centre), 2.6, 0.02)


func test_summoner_draft_uses_three_distinct_picks_and_keeps_form() -> void:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var w: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	w.prepare(Trial.Kit.CRESCENT, false, true)
	w.hunt.configure(Hunt.Form.STAMPEDE, [], w.player_pos())
	for i in 6:
		if i % 2 == 0:
			assert_true(w.choosing_part)
			var offer := w.offer()
			assert_eq(offer.size(), 3)
			for id in offer:
				assert_false(w.hunt.parts.has(id))
			assert_true(w.pick_part(offer[0]))
			assert_eq(w.hunt.parts.size(), i / 2 + 1)
			assert_eq(w.hunt.form, Hunt.Form.STAMPEDE)
		_wait(w, 92)
		assert_eq(w.wave, i + 1)
		for k in range(1, w.actors.size()):
			w.actors.dead[k] = 1
		_tick(w)
	assert_true(w.complete)
	assert_true(w.machine.upgrades.parts.is_empty())


func test_prism_magnet_pulls_to_ray_and_aftershock_stays_on_original_ray() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var origin := w.player_pos()
	var m := w.machine
	m.configure([P.MAGNET, P.HYDRAULICS, P.ECHO], Parts.Form.PRISM)
	_tick(w, ATTACK, Vector2.RIGHT)
	w.add_dummy(origin + Vector2(4, 0.85), 0.34, 900)
	_tick(w, ATTACK, Vector2.RIGHT * 6, ATTACK)
	for i in 11:
		_tick(w, 0, Vector2.RIGHT * 6, ATTACK)
	var first := w.actors.pos(1).y - origin.y
	assert_between(first, 0.70, 0.85)
	assert_eq(m.upgrades.triggers[P.HYDRAULICS], 0)
	for i in 17:
		_tick(w, 0, Vector2.UP * 5, ATTACK)
	assert_lt(absf(w.actors.pos(1).y - origin.y), 0.4)
	assert_almost_eq(w.actors.pos(1).x, origin.x + 4, 0.001)
	assert_eq(m.upgrades.triggers[P.ECHO], 1)
	assert_eq(m.upgrades.triggers[P.HYDRAULICS], 1)


func test_every_form_can_recall_empty_and_summon_a_guardian_with_hits() -> void:
	for kind in Hunt.BASE + 1:
		var w := _make(Trial.Kit.CRESCENT)
		var origin := w.player_pos()
		w.hunt.configure(kind, [], origin)
		w.add_dummy(origin + Vector2.RIGHT * 1.1, 0.64, 99999)
		_tick(w, USE)
		_wait(w, Hunt.RETURN)
		assert_gt(w.hits, 0, "empty recall %d" % kind)
		assert_gt(w.hunt.recall_cd, 0)
		assert_eq(w.hunt.guard_until, 0)
		for t in 450:
			var held := ATTACK if kind != Hunt.Form.AMBUSH or t % 70 < 17 else 0
			_tick(w, ATTACK if t % 47 == 0 else 0, Vector2.RIGHT * 1.1, held)
			if w.hunt.bank() == 6 and w.hunt.recall_cd == 0:
				break
		assert_eq(w.hunt.bank(), 6, "charge %d" % kind)
		_tick(w, USE)
		_wait(w, Hunt.RETURN - 1)
		assert_gt(w.hunt.guard_until, w.tick, "guardian %d" % kind)
		assert_eq(w.hunt.bank(), 0)


func test_bomb_leaves_machines_in_place_and_ram_still_powers_them() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var m := w.machine
	m.configure([P.RELAY], Parts.Form.PRESS)
	_tick(w, ATTACK, Vector2.RIGHT * 3)
	var unit := m.devices[0]
	var origin := unit.pos
	_tick(w, USE, Vector2.RIGHT * 5)
	assert_eq(m.tool_cd, 840)
	assert_eq(unit.pos, origin)
	assert_lt(unit.surge_until, w.tick)
	_tick(w, POWER)
	_tick(w, POWER)
	_wait(w, 27)
	assert_gt(unit.charged_until, w.tick)
	assert_eq(unit.ram_id, w.skill.until)
	assert_eq(unit.pos, origin)
	assert_false(unit.powered)


func test_holding_primary_preserves_form_controls_without_overdrive() -> void:
	for kind in Parts.BASE + 1:
		var w := _make(Trial.Kit.WORKSHOP)
		var m := w.machine
		m.configure([], kind)
		_tick(
			w,
			ATTACK,
			Vector2.RIGHT * 2,
			ATTACK if kind in [Parts.Form.PRISM, Parts.Form.ROVER] else 0
		)
		for i in 60:
			_tick(w, 0, Vector2.RIGHT * 4, ATTACK)
		assert_eq(m.devices.size(), 1, "one unit %d" % kind)
		assert_eq(m.tool_cd, 0)
		assert_eq(m.charges, 1)
		assert_eq(m.devices[0].surge_until, 0)
		if kind in [Parts.Form.PRISM, Parts.Form.ROVER]:
			assert_true(m.focus)


func test_nearby_saw_does_not_consume_or_repeat_the_special() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var m := w.machine
	m.configure([], Parts.Form.SAW)
	_tick(w, ATTACK, Vector2.RIGHT * 1.35)
	var unit := m.devices[0]
	var next := unit.next
	_tick(w, USE, Vector2.RIGHT * 4)
	assert_eq(m.tool.kind, &"bomb")
	_tick(w, USE, Vector2.RIGHT * 4)
	assert_true(m.tool.is_empty())
	assert_lt(unit.driven, 0)
	assert_eq(unit.next, next)
	assert_eq(m.tool_cd, 839)


func test_summoner_heat_uses_attack_time_with_one_or_many_targets() -> void:
	var totals: Array[int] = []
	var contacts: Array[int] = []
	for n in [1, 6]:
		var w := _make(Trial.Kit.CRESCENT)
		Heat.enable(w, ContentCompiler.compile_heat(_repo.get_def(&"heat", &"overclock")))
		w.hunt.configure(Hunt.Form.STAMPEDE, [], w.player_pos())
		for j in n:
			w.add_dummy(w.player_pos() + Vector2.RIGHT * (2.0 + j), 0.3, 900)
		for j in 55:
			_tick(w, ATTACK if j == 0 else 0, Vector2(8, 0), ATTACK)
		totals.append(w.heat.milli)
		contacts.append(w.hits)
		assert_eq(w.heat.milli, 55 * w.heat.table.max_milli() / w.heat.table.gun_fill_ticks)
	assert_gt(contacts[1], contacts[0])
	assert_eq(totals[1], totals[0])
