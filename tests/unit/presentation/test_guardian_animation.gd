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
