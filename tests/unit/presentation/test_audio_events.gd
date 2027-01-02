extends GutTest
## Check how combat and state changes map to audio events without playing a stream.


func test_damage_kill_and_guard_events_pick_their_cues() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	var charger := w.actors.index_of(w.add_enemy(WorldReader.KIND_CHARGER, Vector2(6, 0)))
	w.actors.invuln[charger] = 0
	var me := w.actors.ids[0]
	ev.prime(r)
	Damage.hit(w, charger, 1, me, me, 0, SimEvent.TAG_PROJECTILE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"bolt_hit")
	Damage.hit(w, charger, 1, me, me, 0, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"enemy_hit")
	Damage.hit(w, charger, 999, me, me, 0, SimEvent.TAG_MELEE, Vector2.ZERO, Vector2(6, 0))
	assert_has(_ids(ev.collect(r)), &"enemy_death_charger")
	Damage.hit(w, 0, 5, 9, 9, 9, 0, Vector2(3, 0), Vector2.ZERO)
	assert_has(_ids(ev.collect(r)), &"hit_taken")


func test_a_swing_plays_its_slash_once() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var heard: Array = []
	w.step(InputFrame.make(Vector2i.ZERO, 0, 300, 0, InputFrame.PRIMARY))
	heard.append_array(_ids(ev.collect(r)))
	for k in 5:
		w.step(InputFrame.new())
		heard.append_array(_ids(ev.collect(r)))
	assert_eq(heard.count(&"blade_slash_1"), 1, "the first slash, once: %s" % [heard])


func test_swing_and_attack_cue_tables() -> void:
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_RIGHT_TO_LEFT, 0), &"blade_slash_1")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_LEFT_TO_RIGHT, 1), &"blade_slash_2")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SLASH_RIGHT_TO_LEFT, 2), &"blade_slash_3")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_THRUST, 2), &"blade_thrust")
	assert_eq(AudioEvents.swing_cue(WorldReader.MOTION_SPIN, 3), &"blade_spin")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_SLAM_RING), &"boss_slam")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_RAIL), &"boss_laser")
	assert_eq(AudioEvents.attack_cue(WorldReader.MOVE_BARRAGE), &"boss_mortar")
	for k: int in AudioEvents.BOSS_FLAVOUR:
		assert_true(
			ResourceLoader.exists("res://data/audio/cues/%s.tres" % AudioEvents.BOSS_FLAVOUR[k])
		)
	for k: int in AudioEvents.DEATHS:
		assert_true(ResourceLoader.exists("res://data/audio/cues/%s.tres" % AudioEvents.DEATHS[k]))


func test_a_boss_windup_plays_the_warning_and_its_flavour() -> void:
	var w := BossLab.world()
	var r := WorldReader.new(w)
	var i := BossLab.ready_boss(w, &"gatekeeper", Vector2(6, 0))
	var ev := AudioEvents.new()
	ev.prime(r)
	BossLab.start(w, i, &"fist_slam")
	var heard: Array = []
	for k in 240:
		w.step(InputFrame.new())
		heard.append_array(_ids(ev.collect(r)))
		if heard.has(&"gate_slam"):
			break
	assert_has(heard, &"boss_telegraph")
	assert_has(heard, &"boss_telegraph_gatekeeper")
	assert_has(heard, &"gate_slam", "the slam lands with its sound")


func test_low_hp_beats_a_heartbeat() -> void:
	var w := CombatLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	w.actors.hp[0] = r.player_max_hp() * 2 / 10
	var beats := 0
	for k in AudioEvents.HEARTBEAT_TICKS * 2:
		beats += _ids(ev.collect(r)).count(&"low_hp_heartbeat")
	assert_eq(beats, 2)
	w.actors.hp[0] = r.player_max_hp()
	assert_does_not_have(_ids(ev.collect(r)), &"low_hp_heartbeat")


func _ids(reqs: Array) -> Array:
	return reqs.map(func(q: Array) -> StringName: return q[0])


func test_heat_edges_ask_for_their_sounds_once() -> void:
	var cool := {"tier_tick": -1, "overheat_tick": -1, "vent_tick": -1, "tier": 0}
	assert_eq(AudioEvents._heat_edges({}), [-1, -1, -1, 0], "no heat: no edges")
	assert_eq(AudioEvents._heat_edges(cool), [-1, -1, -1, 0])
	var hot := {"tier_tick": 120, "overheat_tick": -1, "vent_tick": -1, "tier": 1}
	assert_eq(AudioEvents._heat_edges(hot), [120, -1, -1, 1])


func test_perfect_vent_has_its_own_original_lower_chime() -> void:
	var w := World.new(5, PlayerTable.starting_values())
	Heat.enable(w, HeatTable.new())
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	events.prime(reader)
	Heat.add(w, w.heat.table.perfect_vent_milli)
	assert_true(Heat.vent(w))
	var heard := events.collect(reader)
	assert_has(heard, [&"dash_refund", null, 0.8])
	assert_does_not_have(_ids(heard), &"combo_unlock")
	assert_does_not_have(_ids(events.collect(reader)), &"dash_refund")


## v0.9.5 SS: the Fortune shrine has its own cues: a fail cracks (gamble_fail, no longer Vent's click), a win chimes.
func test_the_gamble_shrine_fail_and_win_have_their_own_cues() -> void:
	var w := World.new(5, PlayerTable.starting_values())
	w.gamble_id = w.take_root()
	w.gamble_pos = Vector2(0.8, 0)
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	w.shards = 100
	w.gamble_table.fail_permille = 1000
	w.input_buffer[3] = 1
	assert_false(Gamble.interact(w), "this use fails")
	var heard := _ids(ev.collect(r))
	assert_has(heard, &"gamble_fail")
	assert_does_not_have(heard, &"vent_cold", "no longer Vent's click")
	w.gamble_table.fail_permille = 0
	w.input_buffer[3] = 1
	w.tick += 1
	assert_true(Gamble.interact(w), "this use wins")
	heard = _ids(ev.collect(r))
	assert_has(heard, &"gamble_win")
	assert_does_not_have(_ids(ev.collect(r)), &"gamble_win", "once")


func test_materials_and_biome_deaths_follow_the_enemy_that_was_hit() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	var cases := {
		WorldReader.KIND_WARDEN: [&"armor_hit", &"enemy_death_warden"],
		WorldReader.KIND_SHIELD_BEARER: [&"armor_hit", &"enemy_death_shield_bearer"],
		WorldReader.KIND_RUBBLE_WARDEN: [&"rock_hit", &"enemy_death_rubble_warden"],
		WorldReader.KIND_FROST_SPITTER: [&"ice_hit", &"enemy_death_frost_spitter"],
		WorldReader.KIND_LENS_DRONE: [&"armor_hit", &"enemy_death_lens_drone"]
	}
	for kind: int in cases:
		var i := w.actors.index_of(w.add_enemy(kind, Vector2(4, 0)))
		events.prime(reader)
		var id := w.actors.ids[i]
		var at := w.actors.pos(i)
		var d := w.emit_event(SimEvent.Kind.DAMAGE, 1, 1, id, at)
		d.tags = SimEvent.TAG_PROJECTILE
		w.emit_event(SimEvent.Kind.KILL, 1, 1, id, at)
		var ids := _ids(events.collect(reader))
		assert_has(ids, cases[kind][0])
		assert_has(ids, cases[kind][1])
		assert_false(_ids(events.collect(reader)).has(cases[kind][1]))


func test_new_elites_each_play_one_defeat_after_a_lethal_hit() -> void:
	var cases := {
		WorldReader.KIND_IRON_DUELIST: &"enemy_death_iron_duelist",
		WorldReader.KIND_RAMPART: &"enemy_death_rampart",
		WorldReader.KIND_STANDARD_BEARER: &"enemy_death_standard_bearer",
		WorldReader.KIND_HARPOONER: &"enemy_death_harpooner"
	}
	for kind: int in cases:
		var w := CombatLab.world()
		var reader := WorldReader.new(w)
		var events := AudioEvents.new()
		var at := Vector2(4, 0)
		var id := Elites.spawn(w, kind, at, Elites.Source.DEV)
		var i := w.actors.index_of(id)
		var me := w.actors.ids[0]
		w.actors.invuln[i] = 0
		events.prime(reader)
		Damage.hit(w, i, 100000, me, me, 0, SimEvent.TAG_PROJECTILE, Vector2.ZERO, at)
		var heard := _ids(events.collect(reader))
		assert_eq(heard.count(cases[kind]), 1, String(cases[kind]))
		assert_does_not_have(heard, &"enemy_crush", "A kill cannot sound like the Breaker's punch")
		assert_does_not_have(_ids(events.collect(reader)), cases[kind])


func test_variant_deaths_all_use_their_own_three_takes() -> void:
	var used := {}
	for kind: int in AudioEvents.DEATHS:
		var id: StringName = AudioEvents.DEATHS[kind]
		assert_false(used.has(id), String(id))
		used[id] = true
		var cue := load("res://data/audio/cues/%s.tres" % id) as AudioCueDefinition
		assert_eq(cue.takes, 3)
		assert_eq(cue.voice_group, &"enemy_down")
	assert_eq(used.size(), 62)
	for id in [&"enemy_death_void_ray", &"enemy_death_void_bloom", &"enemy_death_void_weaver"]:
		assert_true(used.has(id))
	assert_eq(
		AudioEvents.elite_cue(WorldReader.KIND_BREAKER, WorldReader.STATE_WINDUP, true),
		&"elite_raise"
	)


func test_a_drone_blast_belongs_to_the_landing_and_does_not_play_twice() -> void:
	var w := CombatLab.world()
	var id := w.add_enemy(WorldReader.KIND_BOMB_DRONE, Vector2(6, 0))
	var i := w.actors.index_of(id)
	var reader := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(reader)
	var threw := false
	var heard := false
	for tick in 300:
		w.step(InputFrame.new())
		var reqs := ev.collect(reader)
		for req: Array in reqs:
			if req[0] == &"bomb_lob":
				threw = true
			if req[0] == &"drone_blast":
				var tg := reader.telegraph_cue(i)
				assert_true(threw)
				assert_eq(tg.get("progress", -1), 1000)
				assert_eq(req[1], tg.get("to"))
				assert_does_not_have(_ids(reqs), &"enemy_fire")
				assert_does_not_have(_ids(ev.collect(reader)), &"drone_blast")
				heard = true
		if heard:
			break
	assert_true(heard)


func test_a_gravity_well_only_sounds_when_the_hero_enters_its_pull() -> void:
	var w := CombatLab.world()
	var id := w.add_enemy(WorldReader.KIND_GRAVITY_NODE, Vector2(10, 0))
	EnemyAi.enter_state(w.actors, w.actors.index_of(id), EnemyAi.State.MOVE)
	var reader := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(reader)
	w.actors.set_pos(0, Vector2(8, 0))
	assert_has(_ids(ev.collect(reader)), &"warp_windup")
	assert_does_not_have(_ids(ev.collect(reader)), &"warp_windup")
	ev.prime(reader)
	assert_does_not_have(_ids(ev.collect(reader)), &"warp_windup")


func test_frost_blob_and_kiln_burst_sound_at_their_delayed_contacts() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	var enemy := w.add_enemy(WorldReader.KIND_FROST_SPITTER, Vector2(6, 0))
	var beetle := w.add_enemy(WorldReader.KIND_KILN_BEETLE, Vector2(4, 4))
	EnemyAi.enter_state(w.actors, w.actors.index_of(enemy), EnemyAi.State.MOVE)
	w.actors.cd[w.actors.index_of(enemy)] = 0
	events.prime(reader)
	CanyonShore.on_death(w, w.actors.index_of(beetle))
	var heard := []
	var blob := Vector2.INF
	for tick in 160:
		w.step(InputFrame.new())
		var blobs := reader.ice_blobs()
		if not blobs.is_empty():
			blob = blobs[0][1]
		for req: Array in events.collect(reader):
			heard.append(req[0])
			if req[0] == &"ice_crush":
				assert_eq(req[1], blob)
				assert_true(blobs.is_empty())
			if req[0] == &"mine_blast":
				assert_eq(req[1], Vector2(4, 4))
				assert_true(reader.kiln_bursts().is_empty())
	assert_eq(heard.count(&"mine_blast"), 1)
	assert_eq(heard.count(&"ice_crush"), 1)


func test_a_vent_warns_then_bursts_on_the_actual_post_step_read() -> void:
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	var events := AudioEvents.new()
	var id := w.add_enemy(WorldReader.KIND_CINDER_PRIEST, Vector2(5, 0))
	EnemyAi.enter_state(w.actors, w.actors.index_of(id), EnemyAi.State.MOVE)
	events.prime(reader)
	var heard := []
	for tick in 260:
		w.step(InputFrame.new())
		var calls := events.collect(reader)
		heard.append_array(_ids(calls))
		for req: Array in calls:
			if req[0] == &"rune_erupt":
				var vent: Array = reader.lava_vents()[0]
				assert_eq(req[1], vent[0])
				assert_lte(int(vent[3]), 1)
				assert_does_not_have(_ids(events.collect(reader)), &"rune_erupt")
	assert_eq(heard.count(&"fire_windup"), 1)
	assert_eq(heard.count(&"rune_erupt"), 1)
