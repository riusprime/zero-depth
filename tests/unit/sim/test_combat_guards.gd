extends GutTest
## Stress pass. Optimized dispatch must preserve exact steering, damage and guard rules.

const MX := preload("res://tests/support/mx4_world.gd")

const K := ActorStore.Kind
const M := AbyssState.Mode


func test_all_existing_boss_ids_have_their_original_classification() -> void:
	for kind in range(-1, K.size() + 1):
		var expected := (
			kind == K.GATEKEEPER
			or kind == K.BROOD_MOTHER
			or kind == K.SIEGE_ENGINE
			or kind == K.HEART_OF_THE_ABYSS
			or (kind >= K.WARLORD and kind <= K.FOUNDRY)
			or (kind >= K.COLOSSUS and kind <= K.TIDECALLER)
			or BossTwin.is_twin_kind(kind)
			or kind in [K.CLOCKWORK_JUDGE, K.LANTERN_SHADE]
			or (kind >= K.GRAFTHEART and kind <= K.SILK_LEVIATHAN)
		)
		assert_eq(BossAi.is_boss_kind(kind), expected, str(kind))


func test_immunity_leaves_direct_dot_share_and_critical_rng_untouched() -> void:
	for state in [M.APPROACH, M.RISE, M.CONSUME, M.VICTORY, M.CLEARED]:
		var w := CombatLab.world()
		w.player.crit_chance_permille = 500  # The lab otherwise never rolls a crit.
		var z := AbyssState.new()
		w.boss_fight.abyss = z
		z.state = state
		z.absorb_tick = w.tick
		var p := Vector2(4, 0)
		w.add_enemy(K.CHARGER, p)
		w.actors.kinds[1] = K.HEART_OF_THE_ABYSS
		w.add_enemy(K.CHARGER, p + Vector2.RIGHT)
		w.actors.invuln[0] = 0
		w.actors.invuln[1] = 0
		w.actors.invuln[2] = 0
		var owner := w.actors.ids[0]
		var hp := w.actors.hp[1]
		var seq := w.last_event_seq()
		var crit := w.rng_crit.state
		assert_eq(
			Damage.hit(w, 1, 100, owner, owner, 12, SimEvent.TAG_PROJECTILE, Vector2.ZERO, p), 0
		)
		assert_eq(Damage.tick_dot(w, 1, 100, owner, owner, &"burn"), 0)
		assert_eq(Damage.share(w, 1, 100, owner, p, &"passing_sentence"), 0)
		assert_eq(w.actors.hp[1], hp)
		assert_eq(w.last_event_seq(), seq)
		assert_eq(w.damage_dealt, 0)
		assert_eq(w.rng_crit.state, crit)
		assert_gt(
			Damage.hit(w, 2, 2, owner, owner, 15, SimEvent.TAG_PROJECTILE, Vector2.ZERO, p), 0
		)
		assert_ne(w.rng_crit.state, crit, "the ordinary target rolls normally")
		if state in [M.CONSUME, M.VICTORY]:
			assert_eq(
				Damage.hit(
					w,
					0,
					9,
					w.actors.ids[1],
					w.actors.ids[1],
					16,
					SimEvent.TAG_PROJECTILE,
					p,
					Vector2.ZERO
				),
				0
			)


func test_closed_ward_still_blocks_even_for_an_ordinary_row() -> void:
	var w := CombatLab.world()
	w.add_enemy(K.CHARGER, Vector2.RIGHT)
	w.actors.invuln[1] = 0
	var pid := w.actors.ids[0]
	w.boss_fight.fl_ward = 1
	w.boss_fight.fl_boss = w.actors.ids[1]
	assert_eq(Damage.hit(w, 1, 6, pid, pid, 3, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2.RIGHT), 0)
	w.boss_fight.fl_ward = 0
	assert_gt(Damage.hit(w, 1, 6, pid, pid, 4, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2.RIGHT), 0)


func test_shield_half_arc_uses_the_quantized_direction_at_both_edges() -> void:
	var w := CombatLab.world()
	var pos := Vector2(6.125, -1.25)
	w.add_enemy(K.CHARGER, pos)
	w.actors.facing[1] = 4068
	w.loop_shield_half_arc = 386
	w.loop_shield_permille = 620
	for offset in [-387, -386, -385, 0, 385, 386, 387]:
		var source := pos + Kin.dir((4068 + int(offset)) & 4095) * 2.67
		var guarded: bool = absi(offset) <= 386
		assert_eq(
			Damage.target_mult(w, 1, source),
			[620, SimEvent.TAG_ARMOURED] if guarded else [1000, 0],
			str(offset)
		)
	assert_eq(Damage.target_mult(w, 1, pos), [1000, 0])


func test_chain_compares_exact_lengths_before_resolving_equal_distances_by_row() -> void:
	# Two nearly equal distances collapse under Vector2.length()'s single precision.
	for y in [0.0002, 0.0]:
		var first := Vector2(2, 0)
		var lower := Vector2(3, y)
		var higher := Vector2(1, 0)
		var w := MX.world(&"gun", [], [[first, 99], [lower, 99], [higher, 99]])
		var a := w.actors
		w._actor_grid.build_circles(a.pos_x, a.pos_y, a.radius, w.queries)
		var spec := AttackSpec.new()
		spec.chains = 1
		spec.reach_m = 1.5
		var ctx := AttackContext.make(first, 0, 3, w.take_root(), SimEvent.TAG_CHAIN, &"")
		assert_eq(Attacks._chain(w, spec, ctx, 1), 1)
		assert_eq(w.chain_to, higher if y != 0.0 else lower)


func test_all_seeker_steering_combinations_with_a_generic_extra_modifier() -> void:
	for mask in 8:
		var ids := [&"gun_seekers", &"gun_pierce"]
		if mask & 1:
			ids.append(&"orbit_rounds")
		if mask & 2:
			ids.append(&"gun_mine")
		if mask & 4:
			ids.append(&"halo_shot")
		var w := MX.world(&"gun", ids)
		MX.run(w, 1, 0, MX.S)
		var p := w.projectiles
		assert_gt(p.size(), 0)
		var row := SeekerMods.row_of(w.mx, p.ids[0])
		assert_gte(row, 0)
		var lap := 60 if mask & 1 else 0
		var hold := 36 if mask & 2 else 0
		var straight := 18 if mask & 4 else 0
		for age in [0, 59, 60, 95, 96, 113, 114]:
			w.tick = w.mx.sk_born[row] + age
			p.vel_x[0] = 1.0
			p.vel_y[0] = 1.0
			assert_eq(SeekerMods.steer(w, 0), age < lap + hold + straight, str([ids, age]))
			var v := Vector2(p.vel_x[0], p.vel_y[0])
			if age < lap:
				var at := Vector2(p.pos_x[0], p.pos_y[0])
				assert_almost_eq((at + v - w.player_pos()).length(), 2.5, 0.001)
			elif age < lap + hold:
				assert_eq(v, Vector2.ZERO)
			elif age == lap + hold and lap + hold > 0:
				assert_almost_eq(v.length(), float(p.speed[0]), 0.001)


func test_seek_uses_the_same_exact_distance_and_row_order_as_further_jumps() -> void:
	var source := Vector2(2, 0)
	var other := Vector2(1, 0)
	for y: float in [0.0002, 0.0]:
		var lower := Vector2(3, y)
		for excluded: int in [-1, 1, 2]:
			var w := MX.world(&"gun", [], [[lower, 99], [other, 99]])
			var spec := AttackSpec.new()
			spec.reach_m = 1.5
			var ctx := AttackContext.make(source, 0, 3, w.take_root(), SimEvent.TAG_CHAIN, &"")
			ctx.exclude = excluded
			assert_true(Attacks._seek(w, spec, ctx))
			var second := excluded == 1 or (excluded < 0 and y != 0.0)
			assert_eq(w.chain_to, other if second else lower)
			assert_eq(w.actors.hp[1 if second else 2], 99)


func test_source_less_hits_leave_every_stack_and_proc_mark_for_the_next_chain() -> void:
	var w := MX.world(&"gun", [], [[Vector2.RIGHT, 99]])
	w.item_mods.shock_chain = 1
	w.item_mods.shock_threshold = 4
	w.item_mods.shock_ticks = 40
	var root := w.take_root()
	var start := w.state_hash()
	var seq := w.last_event_seq()
	var dash := SimEvent.TAG_DASH | SimEvent.TAG_PROJECTILE | SimEvent.TAG_CHAIN
	for tags: int in [0, SimEvent.TAG_AREA, dash]:
		assert_eq(Engines.source_of(tags, &""), Engines.SRC_NONE)
		Engines.on_hit(w, 1, root, tags, &"")
	assert_eq(w.state_hash(), start)
	assert_eq(w.last_event_seq(), seq)
	assert_eq(w.engine_bolt_hits, 0)
	Engines.on_hit(w, 1, root, SimEvent.TAG_CHAIN, &"")
	assert_eq(w.actors.shock_stacks[1], 1)
	assert_eq(w.actors.shock_t[1], 40)
	Engines.on_hit(w, 1, root, SimEvent.TAG_CHAIN, &"")
	assert_eq(w.actors.shock_stacks[1], 1, "same root still cannot feed twice")


func test_area_overclock_and_vent_push_remain_separate_on_named_blasts() -> void:
	for effect: StringName in [&"", Heat.EFFECT_VENT, Heat.EFFECT_MELTDOWN]:
		var w := CombatLab.world()
		Heat.enable(w, HeatTable.new())
		Heat.add(w, 80 * HeatTable.MILLI)
		w.heat.vent_tick = w.tick
		w.heat.vent_pos = Vector2.ZERO
		w.heat.vent_radius = 2.5
		w.add_enemy(K.CHARGER, Vector2.RIGHT)
		w.actors.hp[1] = 100
		w.actors.max_hp[1] = 100
		w.actors.invuln[1] = 0
		var owner := w.actors.ids[0]
		var tags := SimEvent.TAG_AREA | SimEvent.TAG_PROJECTILE
		var got := Damage.hit(
			w, 1, 8, owner, owner, w.take_root(), tags, Vector2.ZERO, Vector2.RIGHT, effect
		)
		assert_eq(got, 10 if effect == &"" else 8, str(effect))
		assert_eq(Heat.points(w), 80)
		assert_eq(w.blade.k_ids.has(w.actors.ids[1]), effect == Heat.EFFECT_VENT, str(effect))
