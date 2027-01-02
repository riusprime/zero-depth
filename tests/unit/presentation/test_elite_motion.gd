extends GutTest

const K := ActorStore.Kind
const S := EnemyAi.State
const DT := 1.0 / 60.0


func test_new_elites_display_their_rig_warning_and_live_attack() -> void:
	var warnings_by_kind := {
		K.IRON_DUELIST: &"elite_brace",
		K.RAMPART: &"elite_stamp",
		K.STANDARD_BEARER: &"elite_banner",
		K.HARPOONER: &"elite_draw"
	}
	var joints := {
		K.IRON_DUELIST: "BladeTip",
		K.RAMPART: "Brow",
		K.STANDARD_BEARER: "PoleBase",
		K.HARPOONER: "HookTip"
	}
	for kind: int in joints:
		var w := CombatLab.world()
		var r := WorldReader.new(w)
		var a := w.actors
		a.set_pos(0, Vector2(4, 0))
		var id := Elites.spawn(w, kind, Vector2.ZERO, Elites.Source.DEV)
		a.cd[1] = 0
		if kind == K.STANDARD_BEARER:
			w.add_enemy(K.CHARGER, Vector2(0, 3))
			a.cd[2] = 5000
		var views := ActorViews.new()
		var fx := EliteViews.new()
		fx.actors = views
		var tell := TelegraphViews.new()
		add_child_autofree(views)
		add_child_autofree(fx)
		add_child_autofree(tell)
		var audio := AudioEvents.new()
		audio.prime(r)
		views.sync(r)
		var node := views.actor_node(id)
		assert_true(node.has_meta(&"elite_bar"))
		var avatar := node.get_meta(&"enemy_avatar") as EliteAvatar
		assert_true(avatar.has_model())
		assert_null(avatar.merged_rig, "keep authored weights instead of merging rigid meshes")
		var skin := avatar.posing.rig
		assert_gte(skin.skeleton.find_bone(joints[kind]), 0)
		assert_gt(skin.mesh.skin.get_bind_count(), 10)
		assert_same(skin.mesh.get_node(skin.mesh.skeleton), skin.skeleton)
		assert_same(EliteAvatar.active(views, id), avatar)
		var cues := []
		var warnings := 0
		for tick in 155:
			w.step(InputFrame.new())
			var before := w.state_hash()
			for cue: Array in audio.collect(r):
				cues.append(cue[0])
			views.sync(r)
			views._process(DT)
			fx.sync(r)
			tell.sync(r)
			warnings = maxi(warnings, tell.count())
			assert_eq(w.state_hash(), before)
			if a.state[1] == S.ACTIVE:
				break
		assert_eq(a.state[1], S.ACTIVE)
		assert_true(cues.has(AudioEvents.elite_cue(kind, S.ACTIVE, true)))
		var warning: StringName = warnings_by_kind[kind]
		assert_eq(cues.count(warning), 1, String(warning))
		assert_does_not_have(cues, &"elite_raise", "Only the Breaker raises its fists")
		assert_does_not_have(cues, &"boss_twin_chain", "Only the twins burn the chain")
		if kind == K.HARPOONER:
			assert_eq(cues.count(&"elite_hook"), 1)
			assert_lt(cues.find(warning), cues.find(&"elite_hook"))
		if kind != K.STANDARD_BEARER:
			assert_gt(warnings, 0)
		if kind == K.HARPOONER:
			assert_eq(fx._links._ropes.size(), 1)
			var slack := r.elite_special(1)
			CombatLab.idle(w, 30)
			assert_gt(r.elite_special(1), slack)
		if kind == K.STANDARD_BEARER:
			assert_eq(fx._links._rings.size(), 1)
			assert_eq(fx._links._rings[0].scale.x, r.guard_radius(1))


func test_hook_socket_and_reel_stay_on_the_committed_lane() -> void:
	var w := CombatLab.world()
	w.actors.set_pos(0, Vector2(0, 6))
	Elites.spawn(w, K.HARPOONER, Vector2.ZERO, Elites.Source.DEV)
	var r := WorldReader.new(w)
	var a := w.actors
	a.cd[1] = 0
	var avatar := EliteAvatar.new()
	add_child_autofree(avatar)
	avatar.setup(K.HARPOONER)
	var fx := EliteViews.new()
	add_child_autofree(fx)
	CombatLab.idle(w, w.tuning.spawn_in_ticks + 2)
	assert_eq(a.state[1], S.WINDUP)
	var lane: Obb = r.telegraph(1).obb
	var wrist := (
		SimPlane.to_3d(a.pos(1))
		+ Basis(Vector3.UP, SimPlane.yaw_of(lane.angle)) * EliteAvatar.HOOK_START
	)
	var hand := SimPlane.to_sim(wrist)
	assert_almost_eq((hand - lane.center).dot(lane.axis_v), 0.0, .001)
	a.set_pos(0, Vector2(3, 6))
	var previous := INF
	var seen := 0
	for tick in 160:
		w.step(InputFrame.new())
		avatar.sync(r, 1)
		avatar.advance(DT)
		fx.sync(r)
		if a.state[1] == S.MOVE:
			break
		if a.state[1] == S.WINDUP:
			continue
		var socket := avatar.posing.rig.socket(&"HookTip")
		if a.state[1] == S.ACTIVE:
			assert_almost_eq(socket, EliteAvatar.HOOK_START, Vector3.ONE * .01)
		else:
			assert_eq(avatar.posing.rig.clip, &"miss")
		var tip := r.harpoon_tip(1, hand)
		assert_almost_eq((tip - lane.center).dot(lane.axis_v), 0.0, .001)
		var remaining := hand.distance_to(tip)
		assert_lte(remaining, previous + .001)
		assert_true(fx._links._ropes[0].visible)
		previous = remaining
		seen += 1
	assert_gt(seen, 60)
	assert_lt(previous, .2, "returns to the wrist")


func test_tether_follows_the_moving_stinger_through_brace_and_reel() -> void:
	var w := CombatLab.world()
	w.actors.set_pos(0, Vector2(-4, 5))
	var id := Elites.spawn(w, K.HARPOONER, Vector2(.5, .5), Elites.Source.DEV)
	w.actors.cd[1] = 0
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	var fx := EliteViews.new()
	fx.actors = views
	add_child_autofree(views)
	add_child_autofree(fx)
	var span := AABB()
	var seen := 0
	for tick in 220:
		w.step(InputFrame.new())
		views.sync(reader)
		views._process(DT)
		fx.sync(reader)
		if fx._links._ropes.is_empty():
			continue
		var rope: MeshInstance3D = fx._links._ropes[0]
		if not rope.visible:
			assert_gt(seen, 44)
			assert_gt(span.size.length(), .05, "stinger recoiled")
			return
		var avatar := EliteAvatar.active(views, id)
		var point := avatar.body.to_global(avatar.posing.rig.socket(&"HookTip"))
		if seen == 0:
			span = AABB(point, Vector3.ZERO)
		span = span.expand(point)
		var vertices: PackedVector3Array = rope.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_eq(vertices.size(), 26)
		var socket := rope.to_global((vertices[0] + vertices[1]) * .5)
		assert_almost_eq(socket, point, Vector3.ONE * .001)
		seen += 1
	fail_test("the hook should pull and release")


func test_planted_target_marks_only_the_hittable_pole_base() -> void:
	var w := CombatLab.world()
	var a := w.actors
	a.set_pos(0, Vector2(3, 3))
	Elites.spawn(w, K.STANDARD_BEARER, Vector2.ZERO, Elites.Source.DEV)
	a.cd[1] = 0
	w.add_enemy(K.CHARGER, Vector2(0, 3))
	a.cd[2] = 9999
	var fx := EliteViews.new()
	add_child_autofree(fx)
	var r := WorldReader.new(w)
	CombatLab.idle(w, w.tuning.spawn_in_ticks + 2)
	fx.sync(r)
	assert_true(fx._links._targets.is_empty())
	CombatLab.idle(w, a.windup[1])
	fx.sync(r)
	assert_eq(fx._links._targets.size(), 1)
	var marker: MeshInstance3D = fx._links._targets[0]
	var point := SimPlane.to_sim(marker.position)
	var offset := Kin.dir(a.facing[1]) * EliteAvatar.POLE_FORWARD
	assert_almost_eq(point, a.pos(1) + offset, Vector2.ONE * .001)
	assert_lt(offset.length() + (marker.mesh as TorusMesh).outer_radius, a.radius[1])
	assert_eq(marker.material_override, fx._links._rings[0].material_override)
	ElitePatterns.absorb(a, 1, ElitePatterns.banner_hp(a, 1))
	fx.sync(r)
	assert_false(marker.visible)
	assert_false(fx._links._rings[0].visible)


func test_boot_anchor_is_stationary_through_slow_and_turn() -> void:
	var motion := EliteAvatar.Motion.new()
	var at := Vector3.ZERO
	var yaw := 0.0
	var anchor := motion.LEFT
	var contacts := [0, 0]
	for tick in 176:
		if tick > 52 and tick < 100:
			yaw += .013
		if tick > 0:
			at += Basis(Vector3.UP, yaw).x * (.021 if tick < 92 else .043)
		var contact := motion.track(at, yaw, S.MOVE, tick, false)
		var foot := at + Basis(Vector3.UP, yaw) * motion.feet[motion.support]
		if contact:
			contacts[motion.support] += 1
			anchor = foot
		assert_almost_eq(foot, anchor, Vector3.ONE * .0001)
	assert_gte(contacts[0], 3)
	assert_gte(contacts[1], 3)


func test_breaker_footfalls_and_shoulder_match_motion_and_damage() -> void:
	var w := CombatLab.world()
	var a := w.actors
	a.set_pos(0, Vector2(11, 0))
	Elites.spawn(w, K.BREAKER, Vector2.ZERO, Elites.Source.DEV)
	a.cd[1] = 125
	var r := WorldReader.new(w)
	var audio := AudioEvents.new()
	audio.prime(r)
	var gait := EliteAvatar.Motion.new()
	var impacts := 0
	var charges := 0
	var steps := 0
	for tick in 260:
		w.step(InputFrame.new())
		var heel := gait.sample(r, 1)
		var sounds := []
		for cue: Array in audio.collect(r):
			sounds.append(cue[0])
		assert_eq(sounds.has(&"rock_land"), heel)
		if heel:
			steps += 1
		if sounds.has(&"elite_shoulder"):
			charges += 1
			assert_true(r.breaker_charging(1))
			assert_eq(a.state[1], S.WINDUP)
		assert_false(sounds.has(&"elite_raise"), "No slam warning for a shoulder charge")
		if sounds.has(&"enemy_crush"):
			impacts += 1
			assert_true(r.breaker_connected(1))
			assert_lt(a.hp[0], a.max_hp[0])
		assert_false(sounds.has(&"elite_slam"))
	assert_eq(charges, 1)
	assert_eq(impacts, 1)
	assert_gt(steps, 3)


func test_breaker_knuckles_reach_the_far_edge_on_the_damage_frame() -> void:
	var w := CombatLab.world()
	w.actors.set_pos(0, Vector2(7.1, 0))
	Elites.spawn(w, K.BREAKER, Vector2.ZERO, Elites.Source.DEV)
	w.actors.cd[1] = 1000
	var reader := WorldReader.new(w)
	var avatar := EliteAvatar.new()
	add_child_autofree(avatar)
	avatar.setup(K.BREAKER)
	avatar.set_process(false)
	var glove := avatar.parts.elbow_r.get_child(0) as MeshInstance3D
	var edge := w.actors.radius[1] + EliteAi.table_of(w, 1).basic_range_m
	for tick in 230:
		w.step(InputFrame.new())
		avatar.position = SimPlane.to_3d(reader.actor_pos(1))
		avatar.rotation.y = SimPlane.yaw_of(reader.actor_facing(1))
		avatar.sync(reader, 1)
		avatar._process(DT)
		if w.actors.hp[0] == w.actors.max_hp[0]:
			continue
		assert_eq(reader.actor_state(1), S.ACTIVE)
		assert_eq(reader.elite_attack(1), WorldReader.ELITE_BASIC)
		var xf := avatar.global_transform.affine_inverse() * glove.global_transform
		var reach := 0.0
		for surface in glove.mesh.get_surface_count():
			var points: PackedVector3Array = glove.mesh.surface_get_arrays(surface)[
				Mesh.ARRAY_VERTEX
			]
			for v in xf * points:
				if absf(v.z) < 0.34 and v.y > 0.3 and v.y < 1.23:
					reach = maxf(reach, v.x)
		assert_gte(reach, edge - 0.025, "fist visibly reaches the end of the lane")
		assert_lte(reach, edge + 0.13, "no false reach beyond the damage lane")
		return
	fail_test("expected a full-range punch")


func test_blade_and_pole_cross_the_middle_of_the_warning_at_contact() -> void:
	for swing in [1, -1, 0]:
		var blade: bool = swing != 0
		var kind := K.IRON_DUELIST if blade else K.STANDARD_BEARER
		var w := CombatLab.world()
		var a := w.actors
		var r := WorldReader.new(w)
		var rig := EliteAvatar.new()
		add_child_autofree(rig)
		rig.setup(kind)
		rig.set_process(false)
		a.set_pos(0, Vector2(4.5 if blade else 2.1, 0))
		var id := Elites.spawn(w, kind, Vector2.ZERO, Elites.Source.DEV)
		if swing < 0:
			w.elites.left_sweeps.append(id)
		a.cd[1] = 0
		a.fire_cd[1] = 9999
		var hit := false
		var first := false
		for t in 265:
			w.step(InputFrame.new())
			rig.sync(r, 1)
			rig._process(DT)
			var skin := rig.posing.rig
			if blade and not first and a.hp[0] < a.max_hp[0]:
				first = true
				assert_eq(skin.clip, &"charged" if swing > 0 else &"rise")
				assert_almost_eq(skin.at, 84.0, .001)
				var sword := skin.socket(&"BladeTip")
				assert_between(sword.y, .90, 1.25)
				assert_almost_eq(sword.z, 0.0, .03)
				assert_between(sword.x, 2.0, 2.4)
			if a.state[1] != S.ACTIVE or a.pick[1] != EliteAi.Attack.BASIC:
				continue
			hit = true
			var tip := rig.posing.rig.socket(&"BladeTip" if blade else &"PoleTip")
			var target := Kin.dir(ElitePatterns.SWEEP_TURN * swing) if blade else Vector2.RIGHT
			if blade:
				assert_true(first)
				assert_eq(skin.clip, &"cut" if swing > 0 else &"reverse")
				assert_almost_eq(skin.at, 48.0, .001)
			var point := SimPlane.to_sim(tip)
			var radius := 2.1 if blade else 3.15
			assert_gt(point.dot(target), radius - .34, "weapon reaches the leading edge")
			assert_lt(absf(point.cross(target)), .19, "through the center at contact")
			assert_between(tip.y, .45, 1.28, "waist to shoulder")
			break
		assert_true(hit)


func test_sweep_stroke_matches_the_last_mark_and_does_not_repeat_in_hit_stop() -> void:
	for kind in [K.IRON_DUELIST, K.STANDARD_BEARER]:
		var blade: bool = kind == K.IRON_DUELIST
		var use := &"sword" if blade else &"staff"
		var w := CombatLab.world()
		var a := w.actors
		var r := WorldReader.new(w)
		var fx := EliteViews.new()
		add_child_autofree(fx)
		fx.prepare()
		a.set_pos(0, Vector2(4.5 if blade else 2.1, 0))
		Elites.spawn(w, kind, Vector2.ZERO, Elites.Source.DEV)
		a.cd[1] = 0
		a.fire_cd[1] = 9999
		var mark := {}
		for t in 265:
			w.step(InputFrame.new())
			if a.pick[1] != EliteAi.Attack.BASIC:
				continue
			if a.state[1] == S.WINDUP:
				mark = r.telegraph(1)
				assert_true(r.elite_sweep(1).is_empty())
			if a.state[1] == S.ACTIVE:
				break
		assert_false(mark.is_empty())
		assert_eq(a.state[1], S.ACTIVE)
		var before := w.state_hash()
		for frame in 5:
			fx.sync(r)
		assert_eq(w.state_hash(), before)
		assert_eq(fx.idle_rings(use), 0)
		var node: Node3D
		for e: Array in fx._fx:
			if e[3] == &"sweep":
				assert_null(node)
				node = e[0]
		assert_not_null(node)
		if node == null:
			return
		assert_eq(SimPlane.to_sim(node.position), mark.center)
		assert_almost_eq(node.scale.x, mark.reach if blade else mark.radius, .00001)
		assert_almost_eq(node.scale.z, node.scale.x, .00001)
		if blade:
			var dir := Kin.dir(mark.angle)
			assert_gt(SimPlane.to_sim(node.basis.x).normalized().dot(dir), .999)
		fx._process(.21)
		assert_eq(fx.idle_rings(use), 1)
		fx.sync(r)
		assert_eq(fx.idle_rings(use), 1)
		var later := EliteViews.new()
		add_child_autofree(later)
		later.prepare()
		# A skipped frame or Continue can observe recovery first.
		for t in 12:
			if a.state[1] == S.RECOVER:
				break
			w.step(InputFrame.new())
		later.sync(r)
		assert_eq(later.idle_rings(use), 0)
		CombatLab.idle(w, 6)
		assert_true(r.elite_sweep(1).is_empty())
