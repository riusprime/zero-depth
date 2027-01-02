extends GutTest

const Encounter := preload("res://src/presentation/world_view/regional_boss_view.gd")
const Court := preload("res://src/presentation/world_view/regional_arena.gd")


func test_court_does_not_cover_doors_or_introduce_fake_solid_obstacles() -> void:
	var room := Rect2(-28, -22, 56, 44)
	var door := Rect2(-29, -1.5, 2, 3)
	for biome in Court.BIOMES:
		var stage := Court.new()
		add_child_autofree(stage)
		stage._rng.seed = 7026
		stage._clearances.assign([Vector2(28, 0), Vector2(-28, 0)])
		stage._install(biome, room, [room], [door], 0)
		var court := stage.get_node("Court") as MeshInstance3D
		assert_lt(court.position.y, 0.02)
		assert_lt(court.mesh.surface_get_array_len(0), 95000, biome)
		assert_lt((court.material_override as ShaderMaterial).render_priority, 0)
		assert_gt(stage._groups.size(), 0)
		for key: StringName in stage._groups:
			for t: Transform3D in stage._groups[key]:
				var at := SimPlane.to_sim(t.origin)
				assert_false(room.has_point(at))
				assert_false(door.grow(1.5).has_point(at))
				assert_gt(at.distance_to(Vector2(28, 0)), 1.5)


func _state(id: StringName) -> Dictionary:
	return {
		"id": id,
		"phase": 1,
		"center": Vector2.ZERO,
		"arena": Rect2(-9, -7, 18, 14),
		"origin": Vector2(-4, 0),
		"target": Vector2(0, 3),
		"state": &"windup",
		"age": 81,
		"duration": 120,
		"window_ticks": 39,
		"radius": 1.12,
		"spots": PackedVector2Array([Vector2(2, 0), Vector2(-1, 4)]),
		"active": 0,
		"solved": 0,
		"pos": Vector2(-3, 1),
		"stun": 0,
		"wind": Vector2.ZERO,
		"window": true,
		"attack": Encounter.ACTION[id],
		"pulse_tick": -1,
		"trigger_tick": -1
	}


func _build() -> Encounter:
	var view := Encounter.new()
	add_child_autofree(view)
	return view


func test_bait_alignment_both_pods_then_lock_and_strip() -> void:
	var v := _build()
	var d := _state(&"graftheart")
	v.show_state(d, Vector2.ZERO, 81)
	var flower := v.get_node("Target0") as Node3D
	var other := v.get_node("Target1/Window") as MeshInstance3D
	assert_true(other.visible)
	assert_eq(flower.position, SimPlane.to_3d(d.spots[0]))
	var ring := flower.get_node("Window") as MeshInstance3D
	assert_almost_eq(ring.scale.x / 1.4, float(d.radius), 0.001)
	d.window = false
	v.show_state(d, Vector2.ZERO, 82)
	assert_false(other.visible)
	assert_true(ring.visible)
	d.state = &"stunned"
	d.solved = 1
	d.stun = 120
	v.show_state(d, Vector2.ZERO, 140)
	var cable := flower.get_node("Tether") as MeshInstance3D
	assert_true(cable.visible)
	assert_gt(cable.position.y, 0.2)
	v.show_state({}, Vector2.ZERO, 141)
	assert_false(v.visible)


func test_chime_second_beat_and_gate_reset_do_not_leave_first_arrows_live() -> void:
	var v := _build()
	var d := _state(&"tollmaster")
	d.phase = 2
	d.active = 1
	d.solved = 1
	d.window = false
	v.show_state(d, Vector2.ZERO, 211)
	var room := v.get_node("Resonance") as MeshInstance3D
	assert_true(room.visible)
	assert_eq(room.scale, Vector3(9, 1, 7))
	var ring := v.get_node("Target1/Window") as MeshInstance3D
	var m := ring.material_override as ShaderMaterial
	assert_false(m.get_shader_parameter("lit"))
	d.window = true
	v.show_state(d, Vector2.ZERO, 241)
	assert_true(m.get_shader_parameter("lit"))
	d.state = &"gate"
	v.show_state(d, Vector2.ZERO, 300)
	assert_false((v.get_node("Target0") as Node3D).visible)
	assert_false(room.visible)
	assert_false((v.get_node("Guidance") as MeshInstance3D).visible)


func test_a_mid_mooring_resume_draws_one_rope_and_points_at_the_next_anchor() -> void:
	var v := _build()
	var d := _state(&"silk_leviathan")
	d.solved = 1
	d.active = 1
	d.wind = Vector2(0.026, 0)
	v.show_state(d, Vector2.ZERO, 111)
	assert_true((v.get_node("Target0/Tether") as MeshInstance3D).visible)
	assert_false((v.get_node("Target1/Tether") as MeshInstance3D).visible)
	assert_true((v.get_node("Guidance") as MeshInstance3D).visible)
	var pref := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	v.show_state(d, Vector2.ZERO, 112)
	assert_false((v.get_node("Wind") as MeshInstance3D).visible)
	assert_true((v.get_node("Target1/Window") as MeshInstance3D).visible)
	ViewPrefs.reduced_motion = pref
	d.state = &"stunned"
	d.solved = 3
	d.stun = 30
	v.show_state(d, Vector2.ZERO, 125)
	assert_true((v.get_node("Target1/Tether") as MeshInstance3D).visible)
	assert_false((v.get_node("Guidance") as MeshInstance3D).visible)


func test_destination_follows_the_live_site_and_hides_on_activation() -> void:
	for id in Encounter.ACTION:
		var v := _build()
		var d := _state(id)
		v.show_state(d, Vector2.ZERO, 1)
		var destination := v.get_node("Target0/Destination") as Node3D
		var second := v.get_node("Target1/Destination") as Node3D
		assert_true(destination.visible)
		assert_eq(second.visible, id == &"graftheart")
		assert_true((destination.get_node("Glow") as MeshInstance3D).visible)
		var spot := SimPlane.to_sim(destination.global_position)
		if id == &"graftheart":
			assert_gt(spot.distance_to(d.origin), d.spots[0].distance_to(d.origin))
			assert_almost_eq((spot - d.origin).cross(d.spots[0] - d.origin), 0.0, 0.001)
			d.window = false
			v.show_state(d, spot, 33)
			assert_false(
				destination.visible or second.visible, "stop sending the hero into the locked lane"
			)
		else:
			assert_eq(spot, d.spots[0])
			assert_almost_eq(
				(destination.get_node("Beacon") as MeshInstance3D).scale.x, float(d.radius), .001
			)
			d.solved = 1
			d.active = 1
			v.show_state(d, spot, 33)
			assert_false(destination.visible)
			assert_true(second.visible)


func test_destination_timer_empties_at_the_exact_lock_and_counts_the_final_beat() -> void:
	for id in [&"graftheart", &"tollmaster"]:
		var v := _build()
		var d := _state(id)
		d.duration = 249 if id == &"graftheart" else 210
		d.window_ticks = 45 if id == &"graftheart" else 69
		d.window = id == &"graftheart"
		d.age = d.duration - d.window_ticks - 1
		v.show_state(d, Vector2.ZERO, 200)
		var ring := v.get_node("Target0/Window") as MeshInstance3D
		var m := ring.material_override as ShaderMaterial
		assert_lt(float(m.get_shader_parameter("time_left")), 0.01)
		d.age += 1
		d.window = not d.window
		v.show_state(d, Vector2.ZERO, 201)
		assert_eq(float(m.get_shader_parameter("time_left")), 1.0)
		d.age = d.duration - 1
		v.show_state(d, Vector2.ZERO, 245)
		assert_almost_eq(float(m.get_shader_parameter("time_left")), 1.0 / d.window_ticks, .001)


func test_guardian_volleys_have_themed_geometry_and_burst_once_on_contact() -> void:
	var shape := 0
	for id in [&"graftheart", &"tollmaster", &"silk_leviathan"]:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, id)
		w.actors.set_pos(0, Vector2(7, 0))
		w.actors.invuln[0] = 0
		BossLab.start(w, i, [&"petal_fan", &"bell_peal", &"broadside"][shape])
		var fan := BossAi.attack_of(w, i)
		CombatLab.idle(w, fan.windup_ticks + 3)
		var r := WorldReader.new(w)
		var view := ActorViews.new()
		add_child_autofree(view)
		var rig := IsoRig.new()
		add_child_autofree(rig)
		var feel := HitFeel.new(view, rig)
		add_child_autofree(feel)
		view.sync(r)
		assert_eq(r.projectile_count(), fan.count)
		if r.projectile_count() <= 0:
			continue
		var node := view.projectile_node(r.projectile_id(0))
		assert_not_null(node)
		assert_eq(node.get_meta(&"guardian_kind", -1), r.actor_kind(i))
		assert_true(node.has_node("Bolt"))
		var tail: ShaderMaterial = (node.get_node("Trail") as MeshInstance3D).material_override
		assert_eq(tail.get_shader_parameter("shape"), shape)
		w.actors.set_pos(0, r.projectile_pos(0) + r.projectile_vel(0).normalized() * 2.13)
		for j in 35:
			CombatLab.idle(w, 1)
			view.shots.sync(r)
			feel.sync(r)
			if not view.shots.guardians._sparks.is_empty():
				break
		var flashes := view.shots.guardians._sparks
		assert_eq(flashes.size(), 1, id)
		assert_false(node.visible)
		if flashes.size() == 1:
			var burst := flashes[0].material_override as ShaderMaterial
			assert_eq(burst.get_shader_parameter("shape"), shape)
			assert_lt(SimPlane.to_sim(flashes[0].position).distance_to(r.player_pos()), 1.)
			feel.sync(r)
			assert_eq(flashes.size(), 1)
			CombatLab.idle(w, 26)
			view.shots.sync(r)
			assert_false(flashes[0].visible)
		shape += 1


func test_two_collinear_anchors_stay_attached_to_opposite_wings() -> void:
	var v := _build()
	var d := _state(&"silk_leviathan")
	d.state = &"stunned"
	d.solved = 3
	d.pos = Vector2.ZERO
	d.wing = Vector3.BACK
	d.spots = PackedVector2Array([Vector2(3, 0), Vector2(6, 0)])
	v.show_state(d, Vector2.ZERO, 140)
	var ends := PackedVector3Array()
	for i in 2:
		var tether := v.get_node("Target%d/Tether" % i) as MeshInstance3D
		var m := tether.material_override as ShaderMaterial
		var length: float = m.get_shader_parameter("span")
		ends.append(tether.global_transform * (Vector3.UP * length))
	assert_true(ends[0].z * ends[1].z < 0.0)
	assert_gt(ends[0].distance_to(ends[1]), 2.0)


func test_falling_cargo_keeps_the_hero_visible_and_clears_on_impact() -> void:
	var v := _build()
	var d := _state(&"silk_leviathan")
	d.attack = &"cargo_rain"
	d.age = 119
	d.spots = PackedVector2Array()
	var positions := {"centers": PackedVector2Array([Vector2.ZERO, Vector2(4, 1)])}
	var previous := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	v.show_state(d, Vector2.ZERO, 85, positions)
	var near_box := v.get_node("Cargo0") as MeshInstance3D
	var far_box := v.get_node("Cargo1") as MeshInstance3D
	assert_gt(near_box.transparency, 0.6)
	assert_eq(far_box.transparency, 0.0)
	d.state = &"active"
	v.show_state(d, Vector2.ZERO, 86, positions)
	assert_false(near_box.visible or far_box.visible)
	ViewPrefs.reduced_motion = previous


func test_live_guardian_counters_signals_and_vulnerability() -> void:
	for id in Encounter.ACTION:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, id)
		w.bosses.phase[0] = 2
		w.bosses.arena = Rect2(-11, -11, 22, 22)
		w.actors.set_pos(0, Vector2(6, 0))
		w.actors.hp[0] = 10000
		var r := WorldReader.new(w)
		var view := BossSignatureViews.new()
		add_child_autofree(view)
		var audio := AudioEvents.new()
		audio.prime(r)
		BossLab.start(w, i, Encounter.ACTION[id])
		var heard := []
		for k in 430:
			var d := r.regional_boss()
			if d.stun > 0:
				break
			if id == &"graftheart":
				w.actors.set_pos(0, d.spots[0] * 1.15 if d.window else Vector2(0, 6))
			elif d.window and d.active >= 0:
				w.actors.set_pos(0, d.spots[d.active])
			w.step(InputFrame.new())
			view.sync(r)
			for cue: Array in audio.collect(r):
				heard.append(cue[0])
		assert_true(r.boss_stunned(i), id)
		assert_eq(BossBarTones.tone_of(r, i, false), BossBarTones.VULNERABLE, id)
		assert_eq(heard.count(&"boss_stagger"), 1, id)
		assert_false(heard.has(&"boss_laser"), id)
		var targets := view.get_node("RegionalEncounter") as Node3D
		assert_true(targets.visible)
		assert_true(targets.has_node("Target0/Housing/Heart"))
		if id == &"tollmaster":
			assert_false((targets.get_node("Resonance") as Node3D).visible)
		else:
			assert_true((targets.get_node("Target0/Tether") as Node3D).visible)
		audio.prime(r)
		assert_true(audio.collect(r).is_empty(), "a resumed stagger does not sound twice")


func test_sequential_lanes_match_live_boxes_and_play_each_beat_once() -> void:
	for roots in [true, false]:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, &"graftheart" if roots else &"silk_leviathan")
		w.bosses.phase[0] = 1
		w.actors.set_pos(0, Vector2(6, 0))
		w.actors.invuln[0] = 500
		var r := WorldReader.new(w)
		var view := _build()
		var audio := AudioEvents.new()
		audio.prime(r)
		BossLab.start(w, i, &"root_bloom" if roots else &"silk_chord")
		var d := r.regional_boss()
		view.show_state(d, w.player_pos(), w.tick)
		var line := view.get_node("Lanes/Line2") as MeshInstance3D
		var lane: Obb = d.sequence[2].lane
		assert_eq(line.position, SimPlane.to_3d(lane.center, .053))
		assert_eq(line.scale.z, lane.half.y)
		assert_true(view.get_node("Lanes/Wisp").visible)
		var heard := 0
		var active_ticks := PackedInt32Array([0, 0, 0, 0, 0])
		for j in d.duration + 121:
			w.step(InputFrame.new())
			var state := r.regional_boss()
			view.show_state(state, w.player_pos(), w.tick)
			for row: Dictionary in state.get("sequence", []):
				var marker := view.get_node("Lanes/Line%d" % row.index) as MeshInstance3D
				var shader := marker.material_override as ShaderMaterial
				assert_true(marker.is_visible_in_tree())
				assert_eq(marker.position, SimPlane.to_3d(row.lane.center, .053))
				assert_eq(shader.get_shader_parameter("live"), row.left <= 0)
				if row.left <= 0:
					active_ticks[row.index] += 1
			for cue: Array in audio.collect(r):
				if cue[0] == (&"rune_erupt" if roots else &"silk_sweep"):
					heard += 1
		assert_eq(heard, 5)
		for ticks in active_ticks:
			assert_eq(ticks, RegionalBoss.PLUCK_TICKS, "each strike lasts for its damage window")
		assert_false(view.get_node("Lanes").visible)


func test_attacks_use_their_own_release_and_do_not_use_the_default_laser() -> void:
	for row in [
		[&"graftheart", &"thorn_lance", &"rune_erupt", &"gh_thorns"],
		[&"tollmaster", &"mallet_drop", &"gate_slam", &"tm_mallet"],
		[&"silk_leviathan", &"cargo_rain", &"container_break", &"sl_cargo"]
	]:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, row[0])
		w.actors.set_pos(0, Vector2(4, 0))
		var r := WorldReader.new(w)
		var view := BossSignatureViews.new()
		add_child_autofree(view)
		var audio := AudioEvents.new()
		audio.prime(r)
		var impacts := BossStrikeViews.new()
		add_child_autofree(impacts)
		var landed := false
		BossLab.start(w, i, row[1])
		var attack := BossAi.attack_of(w, i)
		var heard := []
		for k in attack.windup_ticks + attack.active_ticks:
			w.step(InputFrame.new())
			impacts.sync(r)
			for hit: Array in impacts.strikes():
				landed = landed or hit[0] == row[3]
			view.sync(r)
			for cue: Array in audio.collect(r):
				heard.append(cue[0])
		assert_true(landed, row[1])
		assert_has(heard, row[2])
		assert_false(heard.has(&"boss_laser"))
		assert_false(heard.has(&"boss_mortar"))
