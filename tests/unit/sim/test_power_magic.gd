extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const K := RunPowers.Kind
const NEUTRAL := [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]


func _world(
	items: Array = [], enemies: Array = [[Vector2(4, 0), 90000]], build := &"gun", seed_value := 75
) -> World:
	var w := W.world(build, items, enemies, [], false, seed_value)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.loop = 2
	return w


func _spell(w: World, k: int, n := 1) -> void:
	for i in n:
		Offers.apply(w, Offers.spell_code(k))


func _rows(w: World, phase: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in WorldReader.new(w).power_effects():
		if row.phase == phase:
			out.append(row)
	return out


func _direct(w: World, i: int, amount: int, at: Vector2, effect := &"", proc := 100) -> void:
	var pid := w.actors.ids[0]
	Damage.hit(
		w,
		i,
		amount,
		pid,
		pid,
		w.take_root(),
		SimEvent.TAG_PROJECTILE,
		w.player_pos(),
		at,
		effect,
		proc
	)


func test_neutral_spells_have_reserved_indices_exact_cooldowns_and_four_shared_slots() -> void:
	var w := _world([&"ember_core"])
	var expected := [720, 600, 840]
	for j in NEUTRAL.size():
		var k: int = NEUTRAL[j]
		assert_eq(k, 25 + j)
		var t := Spells.table(w, k)
		assert_eq(t.element_item, -1)
		assert_eq(t.element, Spells.ELEMENT_NEUTRAL)
		assert_eq(t.id, SpellDefinition.NEUTRAL[j])
		assert_eq(t.cooldown_ticks, expected[j])
		assert_eq(t.level_keys.size(), 5)
		assert_eq(Spells.weight_of(w, t), 3)
		assert_true(Spells.can_offer(w, k))
		_spell(w, k)
	_spell(w, Spells.FIREBALL)
	assert_eq(Spells.slots(w), 4)
	assert_true(Spells.full(w))
	W.run(w, 1)
	assert_eq(w.spell_cd.slice(0, 3), PackedInt32Array(expected))
	assert_true(not w.powers.beetle.is_empty())
	_spell(w, Spells.METEOR)
	assert_eq(w.spell_slots.size(), 4)
	assert_false(Spells.held(w, Spells.RUNE_BEETLE))
	assert_true(w.powers.beetle.is_empty())
	var empty := _world([], [])
	for k: int in NEUTRAL:
		_spell(empty, k)
	W.run(empty, 5)
	assert_eq(empty.spell_cd, PackedInt32Array([0, 0, 0]), "a quiet room does not spend the cast")


func test_direct_grants_respect_campaign_slots_weapon_eligibility_and_existing_caps() -> void:
	var w := _world()
	w.player.weapons = 0
	_spell(w, Spells.SECOND_HAND)
	for k in range(15, 25):
		Spells.take(w, k)
	assert_true(w.spell_slots.is_empty())
	assert_null(w.powers)
	w.loop = 1
	_spell(w, Spells.FAULT_LINE, 5)
	assert_eq(Spells.level(w, Spells.FAULT_LINE), Spells.cap(w))
	assert_eq(w.spell_slots.size(), 1)
	W.run(w, 1)
	var cd := w.spell_cd[0]
	var before := w.state_hash()
	_spell(w, Spells.FAULT_LINE)
	assert_eq(w.spell_cd[0], cd)
	assert_eq(w.state_hash(), before, "a capped grant cannot reset the spell")
	w.loop = 2
	_spell(w, Spells.FAULT_LINE)
	assert_eq(w.spell_slots.size(), 1)
	assert_eq(w.spell_cd[0], cd, "a rank-up preserves its remaining cooldown")


func test_rune_beetle_rolls_uncoated_then_inherits_only_successful_distinct_applications() -> void:
	var w := _world(
		[&"ember_core", &"frost_core", &"shared_bleed"],
		[[Vector2(4, 0), 90000], [Vector2(7, 0), 90000], [Vector2(10, 0), 90000]]
	)
	_spell(w, Spells.RUNE_BEETLE)
	W.run(w, 1)
	var shell := _rows(w, &"ram")
	assert_eq(shell.size(), 1)
	assert_true(shell[0].elements.is_empty())
	assert_eq(shell[0].pos, w.player_pos())
	W.run(w, 4)
	var active := _rows(w, &"ram")
	assert_eq(active[0].uid, shell[0].uid)
	assert_gt(active[0].pos.x, shell[0].pos.x)
	assert_lt(active[0].pos.x, active[0].end.x)
	W.run(w, 40)
	assert_eq(W.damage(w, &"spell_rune_beetle").size(), 2)
	assert_true(w.powers.beetle.is_empty())
	Engines.add_burn(w, 1, 0, w.take_root(), &"test")
	assert_true(w.powers.coatings.is_empty())
	Engines.add_burn(w, 1, 1, w.take_root(), &"test")
	Engines.add_frost(w, 2, 1, w.take_root(), Engines.EFFECT_FROST)
	assert_eq(w.powers.coatings, PackedStringArray(["fire"]))
	_spell(w, Spells.RUNE_BEETLE, 3)
	Engines.add_burn(w, 1, 1, w.take_root(), &"test")
	Engines.add_bleed(w, 1, 1, w.take_root())
	Engines.add_frost(w, 2, 1, w.take_root(), Engines.EFFECT_FROST)
	assert_eq(w.powers.coatings, PackedStringArray(["fire", "bleed"]))
	w.spell_cd[0] = 0
	W.run(w, 1)
	assert_eq(_rows(w, &"ram")[0].elements, w.powers.coatings)
	W.run(w, 60)
	assert_gt(w.actors.burn_stacks[3], 0)
	assert_gt(w.actors.bleed_stacks[3], 0)
	assert_eq(W.damage(w, &"spell_rune_beetle").size(), 5)
	var next := _world()
	RunCarry.apply(next, RunCarry.take(w, 0))
	assert_true(next.powers.beetle.is_empty())
	assert_eq(next.powers.coatings, w.powers.coatings)


func test_beetle_cannot_ram_through_cover() -> void:
	var w := _world()
	w.set_walls([Obb.make(Vector2(2, 0), Vector2(0.3, 10), 0)])
	_spell(w, Spells.RUNE_BEETLE, 5)
	W.run(w, 70)
	assert_true(W.damage(w, &"spell_rune_beetle").is_empty())
	assert_eq(w.spell_cd[0], 0)
	assert_true(w.powers.beetle.is_empty())


func _fault_world() -> World:
	var w := _world(
		[],
		[
			[Vector2(0, -4), 90000],
			[Vector2(6, 0), 90000],
			[Vector2(7, 0), 90000],
			[Vector2(8, 0), 90000]
		]
	)
	w.set_walls([Obb.make(Vector2(3, 0), Vector2(0.6, 1.8), 0)])
	return w


func test_fault_line_seeks_the_densest_pack_turns_on_edges_and_branches_are_deterministic() -> void:
	var w := _fault_world()
	_spell(w, Spells.FAULT_LINE, 5)
	W.run(w, 1)
	assert_eq(w.powers.cracks.size(), 4)
	var path: PackedVector2Array = w.powers.cracks[0].path
	assert_gte(path.size(), 3)
	assert_eq(path[-1], Vector2(6, 0), "the closest point in the dense group")
	var prev := w.player_pos()
	for p in path:
		assert_true(w.sees(prev, p), "each fissure segment stays in open space")
		prev = p
	var other := _fault_world()
	var snap := w.to_snapshot()
	assert_eq(WorldSnapshot.apply(other, snap), "")
	var branches := {}
	for j in 128:
		W.run(w, 1)
		W.run(other, 1)
		for r in _rows(w, &"eruption"):
			branches[r.index] = true
		if j % 8 == 0:
			assert_eq(w.state_hash(), other.state_hash())
	assert_eq(branches.size(), 4)
	assert_gt(W.damage(w, &"spell_fault_line").size(), 0)
	assert_true(w.powers.cracks.is_empty())


func test_fault_line_cannot_cross_a_sealed_corner_or_damage_through_cover() -> void:
	var w := _world()
	w.set_walls(
		[
			Obb.make(Vector2(3, 0), Vector2(0.25, 2), 0),
			Obb.make(Vector2(3, 2), Vector2(2, 0.3), 0),
			Obb.make(Vector2(3, -2), Vector2(2, 0.3), 0)
		]
	)
	_spell(w, Spells.FAULT_LINE, 5)
	W.run(w, 90)
	assert_true(W.damage(w, &"spell_fault_line").is_empty())


func test_second_hand_records_three_seconds_merges_before_rounding_and_replays_in_reverse() -> void:
	var w := _world([], [[Vector2(3, 0), 90000], [Vector2(6, 0), 90000]])
	_spell(w, Spells.SECOND_HAND)
	W.run(w, 1)
	assert_eq(w.powers.record_until - w.powers.clock, 180)
	var a := w.actors.pos(1)
	var b := w.actors.pos(2)
	_direct(w, 1, 60, a)
	_direct(w, 2, 11, b)
	_direct(w, 2, 89, b + Vector2(0.1, 0))
	_direct(w, 2, 50, b, &"treasure_fleet", 0)
	assert_eq(_rows(w, &"mark").size(), 2)
	assert_eq(_rows(w, &"mark")[1].value, 35, "sum then round once")
	W.run(w, 179)
	assert_true(_rows(w, &"strike").is_empty())
	W.run(w, 1)
	assert_eq(_rows(w, &"strike")[0].end, b + Vector2(0.1, 0))
	assert_eq(_rows(w, &"mark").size(), 1)
	W.run(w, 8)
	var hits := W.damage(w, &"spell_second_hand")
	assert_eq(hits.size(), 2)
	assert_eq(hits[0].target_id, w.actors.ids[2])
	assert_eq(hits[1].target_id, w.actors.ids[1])
	assert_eq(hits[0].amount_applied, 35)
	assert_eq(hits[1].amount_applied, 21)
	assert_true(w.powers.hands.is_empty())
	assert_eq(w.powers.record_until, 0)


func test_highest_rank_records_twelve_recent_positions_and_zero_proc_hits_are_excluded() -> void:
	var w := _world()
	_spell(w, Spells.SECOND_HAND, 5)
	W.run(w, 1)
	for i in 50:
		_direct(w, 1, 10, Vector2(i, 1))
	_direct(w, 1, 100, Vector2(500, 0), &"", 0)
	var marks := _rows(w, &"mark")
	assert_eq(marks.size(), 12)
	assert_eq(marks[0].end, Vector2(38, 1))
	assert_eq(marks[-1].end, Vector2(49, 1))
	assert_false(Spells.can_offer(w, Spells.SECOND_HAND))
