extends GutTest
## Exercise the same avatar factory, real compiled attacks and simulation clock as a campaign fight.

const GUARDIANS := [&"graftheart", &"tollmaster", &"silk_leviathan"]
const BASE := [&"idle", &"walk", &"rise", &"roar", &"shielded", &"stagger", &"flinch", &"death"]


func test_guardians_animate_each_named_attack_on_the_simulation_clock() -> void:
	for id in GUARDIANS:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, id)
		var table := BossAi.table_of(w, i)
		var avatar := BossAvatars.of_kind(table.kind)
		avatar.setup()
		add_child_autofree(avatar)
		avatar.set_process(false)
		assert_not_null(avatar.skeleton, id)
		if avatar.skeleton == null:
			continue
		var skel := avatar.skeleton
		assert_true(skel.find_bone(avatar._weak_bone()) >= 0)
		for clip in BASE:
			assert_true(avatar.animator.owner_has(clip), "%s %s" % [id, clip])
		for atk in table.attacks:
			assert_true(avatar.animator.owner_has(atk.id), atk.id)
			var fight := BossLab.world()
			fight.bosses.arena = Rect2(-11, -11, 22, 22)
			fight.actors.set_pos(0, Vector2(6, 0))
			var boss := BossLab.ready_boss(fight, id)
			fight.bosses.phase[0] = 2
			BossLab.start(fight, boss, atk.id)
			var reader := WorldReader.new(fight)
			var early := Vector3.ZERO
			for tick in atk.windup_ticks + 1:
				avatar.sync(reader, boss)
				avatar.advance(1.0 / 60.0)
				if tick == atk.windup_ticks / 2:
					early = avatar.weak_core.position
				if tick != atk.windup_ticks:
					CombatLab.idle(fight, 1)
			var action := avatar.animator.action_clip()
			assert_not_null(action, atk.id)
			if action == null:
				continue
			assert_eq(String(action.name).trim_suffix(BossAnimator.SHIELDED_SUFFIX), String(atk.id))
			assert_almost_eq(avatar.animator.action_time(), action.strike, 0.02, atk.id)
			assert_gt(early.distance_to(avatar.weak_core.position), 0.01, atk.id)
			for joint in skel.get_bone_count():
				assert_true(skel.get_bone_global_pose(joint).is_finite())


func test_graftheart_drives_forward_then_recoils_only_on_the_pin() -> void:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-11, -11, 22, 22)
	w.actors.set_pos(0, Vector2(6, 0))
	var i := BossLab.ready_boss(w, &"graftheart")
	var avatar := BossAvatars.of_kind(w.actors.kinds[i])
	avatar.setup()
	add_child_autofree(avatar)
	avatar.set_process(false)
	var reader := WorldReader.new(w)
	w.bosses.phase[0] = 1
	BossLab.start(w, i, &"seed_snare")
	var seed := reader.regional_boss()
	var pod: Vector2 = seed.spots[0]
	w.actors.set_pos(0, pod * 1.15)
	CombatLab.idle(w, seed.duration - seed.window_ticks)
	w.actors.set_pos(0, Vector2(0, 6))
	var samples := PackedFloat32Array()
	for t in seed.window_ticks + 33:
		avatar.sync(reader, i)
		avatar.advance(1.0 / 60.0)
		if t - seed.window_ticks in [0, 8, 32]:
			samples.append(avatar.weak_core.position.x)
		CombatLab.idle(w, 1)
	assert_true(reader.boss_stunned(i))
	assert_gt(samples[0] - samples[1], 0.18, "the caught lunge recoils")
	assert_gt(samples[2] - samples[1], 0.12, "the blossom sags forward over the pin")
