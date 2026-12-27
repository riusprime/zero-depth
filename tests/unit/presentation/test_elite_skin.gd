extends GutTest
## Regression coverage for the three painted models and the secondary hit effects.
const K := ActorStore.Kind
const DT := 1.0 / 60.0


func _make(kind: int) -> EliteAvatar:
	var a := EliteAvatar.new()
	add_child_autofree(a)
	a.setup(kind)
	a.set_process(false)
	var status := RigMerge.merge(a, kind)
	assert_false(status.is_empty())
	assert_true(a.merged_rig.has_meta(&"weighted"), "the packed skin matched the imported model")
	return a


func test_every_skin_is_normalised_and_coincident_vertices_share_influences() -> void:
	for kind: int in EliteAvatar.MODEL_IDS:
		var a := _make(kind)
		var rig := a.merged_rig
		var m := (rig.get_child(0) as MeshInstance3D).mesh
		var influenced := 0
		var bad := 0
		var seams := 0
		for surface in m.get_surface_count():
			var arrays := m.surface_get_arrays(surface)
			var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var existing := {}
			assert_eq(w.size(), pos.size() * 4)
			for i in pos.size():
				var total := 0.0
				var j := i * 4
				var blend := 0
				for o in 4:
					total += w[j + o]
					if w[j + o] > 0.0:
						blend += 1
						if bones[j + o] < 0 or bones[j + o] >= rig.nodes.size():
							bad += 1
				if absf(total - 1.0) > .0001:
					bad += 1
				if blend > 1:
					influenced += 1
				var prev: int = existing.get(pos[i], -1)
				if prev != -1:
					for o in 4:
						if w[prev + o] != w[j + o] or bones[prev + o] != bones[j + o]:
							seams += 1
				else:
					existing[pos[i]] = j
		assert_eq(bad, 0, "no missing joint and no vertex loses weight")
		assert_eq(seams, 0, "UV and hard-normal splits stay welded")
		assert_gt(influenced, 30, "the moving junctions use blended weights")
		var other := _make(kind)
		assert_same((other.merged_rig.get_child(0) as MeshInstance3D).mesh, m)
		assert_ne(other.merged_rig, rig, "two instances share no pose")


func test_shadow_uses_the_moving_skeleton_and_disappears_with_the_hunter() -> void:
	for kind: int in EliteAvatar.MODEL_IDS:
		var a := _make(kind)
		var proxy := EnemyShadows.apply(a, a, a, kind, .9, "proxy") as MeshInstance3D
		var body := a.merged_rig.get_child(0) as MeshInstance3D
		assert_same(proxy.mesh, body.mesh)
		assert_same(proxy.skin, body.skin)
		assert_same(proxy.get_node(proxy.skeleton), a.merged_rig)
		assert_eq(proxy.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if kind == K.RIFT_HUNTER:
			a.apply_state({"state": WorldReader.STATE_WINDUP, "vanished": true})
			a._process(DT)
			assert_false(proxy.is_visible_in_tree())


func test_strike_is_visible_on_contact_even_when_a_draw_frame_skips_active() -> void:
	for kind: int in EliteAvatar.MODEL_IDS:
		for skip in [false, true]:
			var a := _make(kind)
			for f in 60:
				a.apply_state(
					{
						"state": WorldReader.STATE_WINDUP,
						"pick": WorldReader.ELITE_ABILITY,
						"windup": f / 60.0,
						"vanished": kind == K.RIFT_HUNTER and f > 41
					}
				)
				a._process(DT)
			a.apply_state(
				{
					"state": WorldReader.STATE_RECOVER if skip else WorldReader.STATE_ACTIVE,
					"pick": WorldReader.ELITE_ABILITY
				}
			)
			a._process(DT)
			assert_true(a.visible)
			assert_almost_eq(a._snap, 1.0, .001, "no extra anticipation past contact")
			a.apply_state({"state": WorldReader.STATE_RECOVER, "pick": WorldReader.ELITE_ABILITY})
			for frame in 36:
				a._process(DT)
			assert_gt(a._slump, .9)
			if kind == K.CONDUIT:
				assert_eq(a._float, 0.0)
			a.reset_pose()
			assert_almost_eq(a._orbit, .0, .001)
			assert_eq(a._slump, .0)


func test_live_strikes_fire_once_even_if_the_view_repeats_a_tick() -> void:
	for kind: int in EliteAvatar.MODEL_IDS:
		var w := CombatLab.world()
		var range_m := 2.85 if kind == K.BREAKER else 5.0
		var id := Elites.spawn(w, kind, Vector2(range_m, 0), Elites.Source.DEV)
		var i := w.actors.index_of(id)
		w.actors.cd[i] = 0
		w.actors.fire_cd[i] = 1 << 20
		w.actors.invuln[0] = 1 << 20
		var reader := WorldReader.new(w)
		var effects := EliteViews.new()
		add_child_autofree(effects)
		effects.prepare()
		effects.set_process(false)
		var hit := false
		var center := Vector2.ZERO
		for tick in 174:
			w.actors.set_pos(0, Vector2.ZERO)
			w.step(InputFrame.new())
			var tg := reader.telegraph(i)
			if tg.has("center"):
				center = tg.center
			effects.sync(reader)
			if reader.actor_state(i) == WorldReader.STATE_ACTIVE:
				hit = true
				var count := effects.fx_count()
				effects.sync(reader)
				effects.sync(reader)
				assert_eq(effects.fx_count(), count)
				assert_eq(count, 1)
				if kind != K.CONDUIT:
					var contact: Node3D = effects._fx[0][0]
					assert_almost_eq(SimPlane.to_sim(contact.position), center, Vector2.ONE * .001)
				assert_eq(effects.take_thud(), kind == K.BREAKER)
				assert_false(effects.take_thud())
				break
			effects._process(DT)
		assert_true(hit)
		effects._process(2.)
		assert_eq(effects.fx_count(), 0)
		for use: StringName in EliteViews.PREFILL:
			assert_eq(effects.idle_rings(use), int(EliteViews.PREFILL[use]))


func test_hunter_vanishes_with_its_footprint_crown_and_carried_gem() -> void:
	var w := CombatLab.world()
	var id := Elites.spawn(w, K.RIFT_HUNTER, Vector2(5, 0), Elites.Source.DEV)
	var i := w.actors.index_of(id)
	w.actors.cd[i] = 0
	w.actors.invuln[0] = 1 << 20
	var reader := WorldReader.new(w)
	var actors := ActorViews.new()
	var drops := CoreViews.new()
	var events := EventPedestalViews.new()
	for v: Node in [actors, drops, events]:
		add_child_autofree(v)
	events.setup(reader)
	var states := {}
	for t in 140:
		w.actors.set_pos(0, Vector2.ZERO)
		w.step(InputFrame.new())
		actors.sync(reader)
		drops.sync(reader)
		events.sync(reader)
		var phase := (
			2
			if reader.actor_state(i) == WorldReader.STATE_ACTIVE
			else int(reader.elite_vanished(i))
		)
		if states.has(phase):
			continue
		states[phase] = true
		var show_body := phase != 1
		var feet := actors.actor_node(id).get_meta(&"elite_feet") as Node3D
		assert_eq(feet.visible, show_body)
		assert_eq(events.crown_count(), int(show_body))
		if drops._gems.has(id):
			assert_eq((drops._gems[id] as Node3D).visible, show_body)
	assert_eq(states.size(), 3)


func test_joining_prism_or_nemesis_never_replays_an_old_core_over_the_hero() -> void:
	var w := FinalLab.arena(FinalLab.run_state(9))
	FinalLab.past_rise(w)
	var reader := WorldReader.new(w)
	var watching := CoreViews.new()
	add_child_autofree(watching)
	watching.sync(reader)
	var saved := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	for body in 2:
		var id := reader.actor_id(reader.boss_index())
		var gem := (watching._gems[id] as Node3D).position
		var previous := reader.steal_tick()
		FinalLab.end_segment(w)
		FinalLab.through_shatter(w)
		assert_gte(reader.steal_tick(), 0, "a prior segment dropped a core")
		watching.sync(reader)
		if reader.steal_tick() != previous:
			assert_true(watching._burst.visible)
			assert_eq(watching._burst.position, gem)
			var start := watching._burst.scale.x
			watching._process(CoreViews.BURST_S * 0.5)
			assert_gt(watching._burst.scale.x, start)
			watching._process(CoreViews.BURST_S * 0.5)
		assert_false(watching._burst.visible)
		var joined := CoreViews.new()
		add_child_autofree(joined)
		joined.sync(reader)
		joined._process(DT * (25 if body == 0 else 28))
		assert_false(joined._burst.visible)
		assert_eq(joined._burst_left, 0.0)
	ViewPrefs.reduced_motion = saved


func test_fresh_core_chips_stay_at_the_carrier_and_fade_once() -> void:
	var w := EventLab.world(717, 1, &"blade")
	if w.elite_rules == null:
		w.elite_rules = EliteRules.new()
	w.elite_rules.core_drop_permille = 1000
	var id := Elites.spawn(w, K.BREAKER, w.player_pos() + Vector2(3, 0), Elites.Source.DEV)
	var a := w.actors
	var i := a.index_of(id)
	a.invuln[i] = 0
	var reader := WorldReader.new(w)
	var live := CoreViews.new()
	add_child_autofree(live)
	live.sync(reader)
	var at := (live._gems[id] as Node3D).position
	Damage.hit(w, i, a.max_hp[i] * 10, a.ids[0], a.ids[0], w.take_root(), 0, a.pos(i), a.pos(i))
	w.step(InputFrame.new())
	var before := w.state_hash()
	var saved := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	live.sync(reader)
	assert_true(live._burst.visible)
	assert_eq(live._burst.position, at)
	assert_eq(live._burst_mat.emission, CoreViews.card_color(reader, reader.steal_card()))
	assert_eq(live._burst.mesh.get_surface_count(), 1)
	var points: PackedVector3Array = live._burst.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var inner := INF
	var outer := 0.0
	for p in points:
		inner = minf(inner, Vector2(p.x, p.z).length())
		outer = maxf(outer, p.length())
	assert_gt(outer, 0.4)
	assert_lte(outer, 0.5, "the envelope stays inside the previous flare")
	assert_gt(inner, 0.18, "no cap over the centre")
	var size := live._burst.scale
	var alpha := live._burst_mat.albedo_color.a
	live._process(CoreViews.BURST_S * 0.5)
	assert_eq(live._burst.scale, size)
	assert_lt(live._burst_mat.albedo_color.a, alpha)
	live.sync(reader)
	live._process(CoreViews.BURST_S * 0.5)
	assert_false(live._burst.visible, "a second sync must not restart the burst")
	ViewPrefs.reduced_motion = saved
	assert_eq(w.state_hash(), before)


func test_original_conduit_beam_stays_straight_and_reuses_its_pool() -> void:
	var pack := PackFx.new()
	add_child_autofree(pack)
	var id := BossPackHold.beam_id(EliteViews.BEAM)
	assert_eq(id, &"bx_beam_04")
	assert_true(EliteViews.pack_ids().has(id))
	var beam := pack.spawn(id, Vector3.ZERO, 1.0, {}, EliteViews.BEAM_S)
	var other := pack.spawn(id, Vector3.ZERO, 1.0, {}, EliteViews.BEAM_S)
	assert_not_null(beam)
	assert_not_null(other)
	if beam == null or other == null:
		return
	var a := Vector3(1, 0.9, -1)
	var b := a + Vector3(3, 0, 4)
	BossPackHold.beam_place(beam, a, b, 0.6)
	BossPackHold.beam_place(other, a, a + Vector3(8, 0, 0), 0.5)
	assert_eq(float(other.get("beam_length")), 8.0)
	var tip := beam.global_transform * Vector3(0, 0, -float(beam.get("beam_length")))
	assert_true(tip.is_equal_approx(b))
	pack.advance(EliteViews.BEAM_S + 0.1)
	assert_eq(pack.live_count(&"beam"), 0)
	var reused := pack.spawn(id, b, 1.0, {}, EliteViews.BEAM_S)
	assert_true(reused == beam or reused == other)
	if reused != null:
		BossPackHold.beam_place(reused, b, b + Vector3.LEFT * 2.0, 0.6)
		assert_eq(float(reused.get("beam_length")), 2.0)
		assert_true((-reused.global_transform.basis.z).is_equal_approx(Vector3.LEFT))
