extends GutTest
## v0.9.0 EL views (read only, EI-07): the owner's three elite models posed in code (EliteAvatar: the windup raises,
## the punish window slumps, the Rift Hunter's vanish hides it); the elite's framed bar with its name (EliteBar, in
## place of G2 mockups: the owner judges it in play); the ability's mark on the ground (TelegraphViews, the slam's
## circle; the punch draws nothing there); the arrival, rift, beam and dust marks and the slam's camera thud near the
## hero only (EliteViews); the elites' sounds (AudioEvents).

const K := ActorStore.Kind


func _world() -> World:
	var w := CombatLab.world()
	w.actors.hp[0] = 1 << 20
	w.actors.max_hp[0] = 1 << 20
	return w


func test_the_owners_models_load_with_their_parts() -> void:
	var parts := {
		WorldReader.KIND_BREAKER: ["arm_r", "arm_l", "leg_l", "leg_r"],
		WorldReader.KIND_RIFT_HUNTER: ["blade_r", "blade_l", "shards"],
		WorldReader.KIND_CONDUIT: ["staff", "ring", "shards"],
	}
	for kind: int in parts:
		var a := EliteAvatar.new()
		add_child_autofree(a)
		a.setup(kind)
		assert_true(a.has_model(), "kind %d: the owner's model" % kind)
		for p: String in parts[kind]:
			assert_true(a.parts.has(p), "kind %d has its %s" % [kind, p])
		assert_gt(a.hit_pieces().size(), 0, "its body takes the hit flash")


func test_the_breaker_raises_its_fist_then_slumps_stuck() -> void:
	var a := EliteAvatar.new()
	add_child_autofree(a)
	a.setup(WorldReader.KIND_BREAKER)
	var base := {"tick": 0, "state": WorldReader.STATE_MOVE, "pick": WorldReader.ELITE_ABILITY}
	a.apply_state(base)
	a.advance(0.05)
	var arm := a.parts["arm_r"] as Node3D
	var rest := arm.rotation.z
	a.apply_state(base.merged({"state": WorldReader.STATE_WINDUP, "windup": 0.9}, true))
	for k in 10:
		a.advance(0.05)
	assert_gt(a.raise_pose(), 0.9, "raised by the windup's progress")
	assert_gt(arm.rotation.z, rest + 1.5, "the fist up overhead")
	var lit := a.glow_energy()
	a.apply_state(base.merged({"state": WorldReader.STATE_RECOVER, "vulnerable": true}, true))
	for k in 10:
		a.advance(0.05)
	assert_gt(a.slump_pose(), 0.9, "slumped into its stuck window")
	assert_lt(a.glow_energy(), lit, "the accent dims: open to hits")


func test_the_rift_hunter_is_gone_while_it_has_vanished() -> void:
	var a := EliteAvatar.new()
	add_child_autofree(a)
	a.setup(WorldReader.KIND_RIFT_HUNTER)
	a.apply_state(
		{
			"tick": 0,
			"state": WorldReader.STATE_WINDUP,
			"pick": WorldReader.ELITE_ABILITY,
			"vanished": true
		}
	)
	a.advance(0.05)
	assert_false(a.visible, "no body while it has vanished")
	a.apply_state({"tick": 1, "state": WorldReader.STATE_ACTIVE, "pick": WorldReader.ELITE_ABILITY})
	a.advance(0.05)
	assert_true(a.visible, "back on its mark")


func test_elite_reserve_reuses_body_and_resets_the_fall_and_flash() -> void:
	var views := ActorViews.new()
	add_child_autofree(views)
	views.elites.prepare(views.enemy_tint, ActorViews.role_glow_energy)
	var retired: Array[Node3D] = []
	for kind: int in EliteAvatar.HEIGHTS.keys() + EliteAvatar.Poses.HEIGHTS.keys():
		var prepared: EliteAvatar = views.elites._spares[kind]
		var root := views._make_actor(kind, false, 0.8)
		views.add_child(root)
		views.elites.add_bar(root, "Elite")
		var avatar: EliteAvatar = root.get_meta(&"enemy_avatar")
		assert_same(avatar, prepared)
		if avatar.posing != null:
			assert_true(avatar.has_model())
			assert_null(avatar.merged_rig)
			assert_eq(avatar._hit_pieces.size(), 1)
			avatar.apply_state({"state": WorldReader.STATE_ACTIVE, "age": 5})
			assert_ne(avatar.posing.rig.clip, &"idle")
		elif avatar.has_model():
			assert_not_null(avatar.merged_rig)
			assert_eq(avatar.merged_rig.get_meta(&"stats")["surfaces"], 1)
			assert_eq(avatar._hit_pieces.size(), 1)
		assert_false(avatar.is_processing())
		assert_false(root.get_meta(&"elite_bar").is_processing())
		avatar.show_hit(true)
		avatar.die()
		views.elites.animate(avatar, true)
		views._process(0.04)
		assert_lt(avatar.body.scale.x, 1.0)
		retired.append(root)
		views.elites.retire(root, avatar)
		var fresh := views._make_actor(kind, false, 0.8)
		views.add_child(fresh)
		assert_same(avatar, fresh.get_meta(&"enemy_avatar"))
		assert_false(avatar.dying())
		assert_true(avatar._fresh)
		if avatar.posing != null:
			assert_eq(avatar.posing.rig.clip, &"idle")
			assert_eq(avatar.posing.rig.at, 0.0)
		assert_eq(avatar._hit, EnemyLooks.HIT_OFF)
		assert_true(avatar.body.scale.is_equal_approx(Vector3.ONE))
	# Retirement queues the old actor and the skeleton's old physics helpers.
	await get_tree().process_frame
	for previous in retired:
		assert_false(is_instance_valid(previous))


func test_an_elite_gets_its_framed_bar_with_its_name() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var w := _world()
	var id := Elites.spawn(w, K.BREAKER, Vector2(5, 0), Elites.Source.DEV)
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	views.sync(reader)
	var node := views.actor_node(id)
	assert_true(node.has_meta(&"elite_bar"), "its own bar")
	assert_true(node.get_meta(&"enemy_avatar") is EliteAvatar)
	var bar := node.get_meta(&"elite_bar") as EliteBar
	assert_eq(bar.name_text(), tr("ELITE_BREAKER"), "named")
	TranslationServer.set_locale(locale)
	assert_false(bar.visible, "not while it rises")
	for k in SimTick.SPAWN_IN_TICKS + 2:
		w.step(InputFrame.new())
	views.sync(reader)
	assert_true(bar.visible, "shown once it is out, before any hit")
	assert_false((node.get_meta(&"bar") as Node3D).visible, "the small bar never shows for it")
	var ordinary := node.get_meta(&"bar") as Node3D
	watch_signals(ordinary)
	var i := w.actors.index_of(id)
	var p := w.actors.pos(i)
	Damage.hit(
		w, i, w.actors.max_hp[i] / 2, w.actors.ids[0], w.actors.ids[0], w.take_root(), 0, p, p
	)
	views.sync(reader)
	assert_signal_not_emitted(ordinary, "visibility_changed")
	assert_almost_eq(bar.fraction(), 0.5, 0.01, "half its HP")
	assert_almost_eq(bar.chunk_fraction(), 1.0, 0.01, "the chunk holds where the hit took it")
	bar._process(1.0)
	bar._process(1.0)
	assert_almost_eq(bar.chunk_fraction(), 0.5, 0.01, "then drains")
	assert_gt(EliteBar.WIDTH, ActorViews.BAR_W * 2.0, "wider than an enemy's bar")


func test_the_slam_circle_is_on_the_ground_and_the_punch_is_not() -> void:
	var w := _world()
	var id := Elites.spawn(w, K.BREAKER, Vector2(2.8, 0), Elites.Source.DEV)
	var i := w.actors.index_of(id)
	w.actors.cd[i] = 0
	w.actors.fire_cd[i] = 1 << 20
	var reader := WorldReader.new(w)
	var tv := TelegraphViews.new()
	add_child_autofree(tv)
	var drawn := 0
	for k in 120:
		w.actors.set_pos(0, Vector2.ZERO)
		w.step(InputFrame.new())
		tv.sync(reader)
		drawn = maxi(drawn, tv.count())
	assert_eq(drawn, 1, "the slam's circle on the ground")
	var v := _world()
	var j := Elites.spawn(v, K.BREAKER, Vector2(2.0, 0), Elites.Source.DEV)
	var vi := v.actors.index_of(j)
	v.actors.cd[vi] = 1 << 20
	v.actors.fire_cd[vi] = 0
	var vr := WorldReader.new(v)
	var tv2 := TelegraphViews.new()
	add_child_autofree(tv2)
	var punch_drawn := 0
	for k in 120:
		v.actors.set_pos(0, Vector2.ZERO)
		v.step(InputFrame.new())
		tv2.sync(vr)
		punch_drawn = maxi(punch_drawn, tv2.count())
	assert_eq(punch_drawn, 0, "the punch is a body cue only")


func test_breaker_ground_warning_and_both_crests_follow_sim_even_in_reduced_motion() -> void:
	var w := _world()
	var id := Elites.spawn(w, K.BREAKER, Vector2(2.8, 0), Elites.Source.DEV)
	var i := w.actors.index_of(id)
	w.actors.cd[i] = 0
	w.actors.fire_cd[i] = 1 << 20
	var reader := WorldReader.new(w)
	var ev := EliteViews.new()
	add_child_autofree(ev)
	ev.prepare()
	var old := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	var both := false
	var windup := false
	for tick in 230:
		w.step(InputFrame.new())
		ev.sync(reader)
		var mark := reader.breaker_waves(i)
		var visual := ev._waves[0]
		assert_eq(visual.visible, not mark.is_empty())
		if mark.is_empty():
			continue
		assert_eq(SimPlane.to_sim(visual.position), mark.origin)
		if w.actors.state[i] == EnemyAi.State.WINDUP:
			windup = true
		if mark.radii.y > 0.0 and mark.radii.x > 0.0:
			both = true
			for j in 2:
				assert_true(visual._ridges[j].visible)
				assert_almost_eq(
					visual._mats[j].get_shader_parameter("radius"), mark.radii[j], .001
				)
	ViewPrefs.reduced_motion = old
	assert_true(windup and both)
	assert_false(ev._waves[0].visible)


func test_elite_views_mark_the_arrival_the_rift_the_beam_and_thud_near_only() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var ev := EliteViews.new()
	add_child_autofree(ev)
	var rid := Elites.spawn(w, K.RIFT_HUNTER, Vector2(5, 0), Elites.Source.DEV)
	ev.sync(reader)
	assert_gt(ev.fx_count(), 0, "the arrival's sigil and burst")
	w.actors.cd[w.actors.index_of(rid)] = 0
	var marked := 0
	for k in 120:
		w.actors.set_pos(0, Vector2.ZERO)
		w.step(InputFrame.new())
		ev.sync(reader)
		marked = maxi(marked, ev.mark_count())
	assert_eq(marked, 1, "the rift on its mark")
	var c := _world()
	var cr := WorldReader.new(c)
	var cv := EliteViews.new()
	add_child_autofree(cv)
	var cid := Elites.spawn(c, K.CONDUIT, Vector2(8, 0), Elites.Source.DEV)
	c.actors.cd[c.actors.index_of(cid)] = 0
	c.actors.fire_cd[c.actors.index_of(cid)] = 1 << 20
	cv.sync(cr)
	cv._process(1.0)  # the arrival fades
	var beams := 0
	for k in 200:
		c.actors.set_pos(0, Vector2(0, 2))
		c.step(InputFrame.new())
		cv.sync(cr)
		if cr.elite_beam(c.actors.index_of(cid)) != null:
			beams = maxi(beams, cv.fx_count())
	assert_gt(beams, 0, "the beam flashes along its line")
	for far in [false, true]:
		var b := _world()
		var br := WorldReader.new(b)
		var bv := EliteViews.new()
		add_child_autofree(bv)
		var bid := Elites.spawn(b, K.BREAKER, Vector2(2.8, 0), Elites.Source.DEV)
		b.actors.cd[b.actors.index_of(bid)] = 0
		b.actors.fire_cd[b.actors.index_of(bid)] = 1 << 20
		var thud := false
		var hero := Vector2.ZERO
		for k in 120:
			b.actors.set_pos(0, hero)
			b.step(InputFrame.new())
			if far and b.actors.state[b.actors.index_of(bid)] == EnemyAi.State.WINDUP:
				hero = Vector2(-12, 0)  # walked well away during the windup
			bv.sync(br)
			thud = thud or bv.take_thud()
		assert_eq(thud, not far, "the slam thuds the camera only near the hero (far: %s)" % far)


func test_detached_elite_sigil_is_complete_before_the_first_arrival() -> void:
	var ev := EliteViews.new()
	autofree(ev)
	ev.prepare()
	assert_not_null(ev._sigil)
	if ev._sigil == null:
		return
	var sigil := ev._sigil
	assert_false(sigil._dirty)
	assert_gt(sigil._materials.size(), 0)
	var first := sigil._materials[0]
	assert_null(sigil.get_parent())
	assert_false(sigil.is_processing())
	add_child(ev)
	ev._arrival(Vector2.ZERO)
	assert_same(sigil.get_parent(), ev)
	assert_same(sigil._materials[0], first)
	assert_true(sigil.visible)
	ev.remove_child(sigil)
	remove_child(ev)


func test_elite_warnings_have_their_own_captions() -> void:
	for name in ["brace", "stamp", "banner", "draw", "hook", "shoulder"]:
		var path := "res://data/audio/cues/elite_%s.tres" % name
		assert_true(ResourceLoader.exists(path), name)
		if ResourceLoader.exists(path):
			var cue := load(path) as AudioCueDefinition
			assert_eq(cue.caption_key, StringName("CAPTION_ELITE_" + name.to_upper()))
	assert_eq(AudioEvents.elite_cue(K.RAMPART, WorldReader.STATE_WINDUP, false), &"elite_stamp")
	for kind in [K.IRON_DUELIST, K.STANDARD_BEARER]:
		assert_eq(AudioEvents.elite_cue(kind, WorldReader.STATE_ACTIVE, false), &"elite_sweep")


func test_the_elites_sounds() -> void:
	assert_eq(AudioEvents.elite_cue(K.BREAKER, WorldReader.STATE_ACTIVE, true), &"elite_slam")
	assert_eq(AudioEvents.elite_cue(K.RIFT_HUNTER, WorldReader.STATE_WINDUP, true), &"elite_rift")
	assert_eq(AudioEvents.elite_cue(K.RIFT_HUNTER, WorldReader.STATE_ACTIVE, true), &"elite_slash")
	assert_eq(AudioEvents.elite_cue(K.CONDUIT, WorldReader.STATE_WINDUP, true), &"elite_charge")
	assert_eq(AudioEvents.elite_cue(K.CONDUIT, WorldReader.STATE_ACTIVE, true), &"elite_beam")
	assert_eq(
		AudioEvents.elite_cue(K.CONDUIT, WorldReader.STATE_ACTIVE, false),
		&"arc_bolt",
		"the orb fan"
	)
	assert_eq(
		AudioEvents.elite_cue(K.BREAKER, WorldReader.STATE_ACTIVE, false),
		&"shield_bash",
		"the punch"
	)
	for id in [
		&"elite_arrive",
		&"elite_slam",
		&"elite_rift",
		&"elite_slash",
		&"elite_charge",
		&"elite_beam"
	]:
		assert_true(
			ResourceLoader.exists("res://data/audio/cues/%s.tres" % id), "%s has its cue" % id
		)
		assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % id), "and its sound")
	var w := _world()
	var reader := WorldReader.new(w)
	var ae := AudioEvents.new()
	ae.prime(reader)
	Elites.spawn(w, K.BREAKER, Vector2(5, 0), Elites.Source.DEV)
	var cues := []
	for c: Array in ae.collect(reader):
		cues.append(c[0])
	assert_has(cues, &"elite_arrive", "its arrival is heard")


func test_role_rows_follow_replacements_and_deaths_without_waiting_for_a_tick() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	assert_false(r.any_boss())
	assert_false(r.any_elite())
	for i in 4:
		w.add_enemy(K.SWARMER, Vector2(i + 2, 0))
	w.actors.kinds[1] = K.CONDUIT
	w.actors.kinds[2] = K.GATEKEEPER
	w.actors.kinds[3] = K.BREAKER
	w.actors.kinds[4] = K.FOUNDRY
	assert_eq(r.elite_indices(), PackedInt32Array([1, 3]))
	assert_eq(r.boss_indices(), PackedInt32Array([2, 4]))
	assert_eq(r.boss_index(), 2)
	w.actors.dead[2] = 1
	assert_eq(r.boss_index(), 4)
	assert_eq(r.boss_indices(), PackedInt32Array([2, 4]))
	var old := r.elite_indices()
	old.clear()
	assert_eq(r.elite_indices(), PackedInt32Array([1, 3]))
	w.actors.kinds[1] = K.SWARMER
	w.actors.kinds[4] = K.RIFT_HUNTER
	assert_eq(r.elite_indices(), PackedInt32Array([3, 4]))
	assert_eq(r.boss_indices(), PackedInt32Array([2]))
	assert_eq(r.boss_index(), -1)


func test_sustained_hits_cannot_keep_the_elite_bar_white() -> void:
	var bar := EliteBar.new()
	bar.setup("Breaker")
	add_child_autofree(bar)
	for i in 12:
		bar.set_fraction(1.0 - 0.05 * (i + 1))
		bar.advance_bar(0.05, false, Basis.IDENTITY)
		if i == 1:
			assert_eq(bar.chunk_fraction(), 1.0)
	assert_lt(bar.chunk_fraction(), 0.65)
	bar.advance_bar(0.201, false, Basis.IDENTITY)
	assert_almost_eq(bar.chunk_fraction(), 0.4, 0.001)
	bar.set_fraction(0.3)
	bar.set_fraction(0.7)
	assert_eq(bar.chunk_fraction(), 0.7)
