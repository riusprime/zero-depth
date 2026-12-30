extends GutTest
## Live 60 Hz simulation, compiled content and real movement. WorldReader provides
## the same launch rows, locked lines and flight coordinates as the renderer.

const ID := &"heart_of_the_abyss"
const S := AbyssState.Mode
const M := AbyssState.Move
const K := ActorStore.Kind.HEART_OF_THE_ABYSS


func _world(ready := true) -> World:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-22, -22, 44, 44)
	w.actors.set_pos(0, Vector2(9.5, 0))
	w.actors.invuln[0] = 0
	w.spawn_boss(BossLab.table_index(w, ID), Vector2.ZERO)
	# Frozen contract for pre-defense Continue and practice snapshots.
	w.boss_fight.abyss.cycle = 0
	if ready:
		CombatLab.idle(w, w.tuning.boss_intro_ticks + 1)
	return w


func _hit(w: World, amount := 99999, tags := SimEvent.TAG_MELEE) -> int:
	var id := w.actors.ids[0]
	return Damage.hit(w, 1, amount, id, id, w.take_root(), tags, w.player_pos(), Vector2.ZERO)


func _step(w: World, button: int, angle := 0) -> void:
	var frame := InputFrame.new()
	frame.pressed = button
	frame.aim_angle = angle
	w.step(frame)


func _events(w: World, kind: int, key := &"") -> int:
	var count := 0
	for e in w.events_since(0):
		if e.kind == kind and (key == &"" or key == e.effect_id):
			count += 1
	return count


func _copies(w: World, ticks := 60) -> void:
	var saved: Dictionary = bytes_to_var(var_to_bytes(w.to_snapshot()))
	var copy := World.from_snapshot(saved, _world(false))
	assert_not_null(copy)
	if copy == null:
		return
	assert_eq(w.state_hash(), copy.state_hash(), "resume at the exact live tick")
	assert_eq(AbyssReader.read(w), AbyssReader.read(copy))
	CombatLab.idle(copy, ticks)
	CombatLab.idle(w, ticks)
	assert_eq(w.state_hash(), copy.state_hash(), "same next ticks")


func _deliver(w: World) -> void:
	var z := w.boss_fight.abyss
	for j in z.need:
		w.actors.set_pos(0, Kin.dir(j * 1024) * (z.rules(w).distance_m - 3.0))
		w.vel = Vector2.ZERO
		w.dash_cooldown_left = 0
		_step(w, InputFrame.DASH, j * 1024)
		CombatLab.idle(w, w.player.dash_ticks)
		assert_eq(AbyssAnchors.count(z.broken), j + 1)
	assert_eq(z.state, S.CONSUME)
	assert_true(not AbyssReader.read(w).deadline_live)
	CombatLab.idle(w, z.rules(w).active_ticks)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(AbyssAnchors.count(z.consumed), z.need)
	assert_lt(w.dash_cooldown_left, 150, "the last credit survives the rupture")


func test_compiled_identity_and_unsealed_entry() -> void:
	var w := _world(false)
	var z := w.boss_fight.abyss
	assert_eq(z.table, 13)
	assert_eq(EnemyAi.role_of(K), EnemyAi.Role.BOSS)
	assert_eq(NativeKindTable.mode_of(K, null), NativeKindTable.Mode.SCRIPT)
	assert_eq(z.data(w).phase_threshold, PackedInt32Array([1000, 700, 350]))
	assert_eq(z.data(w).speed, 0.0)
	assert_eq(z.data(w).attacks[M.RAY].lock_ticks, 30)
	assert_eq(z.rules(w).recover_ticks, 300)
	w.actors.set_pos(0, Vector2(19, 0))
	CombatLab.idle(w, 90)
	assert_eq(z.state, S.APPROACH)
	assert_false(z.sealed())
	assert_eq(_hit(w), 0)
	w.actors.set_pos(0, Vector2(17, 0))
	CombatLab.idle(w, 1)
	assert_eq(z.state, S.RISE)
	assert_eq(_hit(w), 0)
	assert_false(w.blink_may_land(w.player_pos(), Vector2(18.5, 0)))
	_step(w, InputFrame.DASH)
	CombatLab.idle(w, 12)
	assert_lte(w.player_pos().x, 18.0 - w.player.radius_m + 0.001)
	assert_eq(w.actors.pos(1), z.center)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_rise"), 1)


func test_live_pulse_charge_and_shot_positions_are_one_contract() -> void:
	var w := _world()
	var z := w.boss_fight.abyss
	assert_eq(z.state, S.IDLE)
	CombatLab.idle(w, 24)
	var reader := WorldReader.new(w)
	var before := w.state_hash()
	var data := reader.abyss()
	assert_eq(data.state, &"charge")
	assert_eq(data.attack, &"pulse")
	assert_eq(data.length, 63)
	assert_eq(data.launches.size(), 14)
	assert_eq(w.state_hash(), before, "the reader is pure")
	if data.launches.is_empty():
		return
	assert_eq(data.launches[0].in_ticks, 63)
	_copies(w, 62)
	assert_eq(w.projectiles.size(), 0)
	assert_eq(reader.abyss().launches[0].in_ticks, 1)
	w.step(InputFrame.new())
	assert_eq(w.projectiles.size(), 14)
	for k in w.projectiles.size():
		var p := Vector2(w.projectiles.pos_x[k], w.projectiles.pos_y[k])
		assert_eq(p, data.launches[k].from)
		assert_eq(w.projectiles.cause[k], M.PULSE)
		assert_eq(w.projectiles.look[k], "abyss_pulse")
	assert_true(AbyssAttacks.hostiles(w, z))
	CombatLab.idle(w, 130)
	assert_eq(z.series, 1, "no hostile overlap during travel")


func test_overkill_closes_both_thresholds_and_stops_all_absorbed_procs() -> void:
	var w := _world()
	var z := w.boss_fight.abyss
	var hp := w.actors.hp[1]
	var id := w.actors.ids[0]
	w.dash_cooldown_left = 410
	_hit(w)
	assert_eq(z.state, S.CONSUME)
	assert_eq(z.need, 2)
	assert_eq(w.dash_cooldown_left, 150)
	assert_true(z.refund)
	assert_eq(w.actors.hp[1], hp * 7 / 10)
	var before := _events(w, SimEvent.Kind.HIT)
	var damage := w.damage_dealt
	for tag in [
		SimEvent.TAG_SKILL,
		SimEvent.TAG_AREA,
		SimEvent.TAG_MELEE,
		SimEvent.TAG_ABILITY,
		SimEvent.TAG_PROJECTILE,
		SimEvent.TAG_CHAIN
	]:
		assert_eq(_hit(w, 99999, tag), 0)
	assert_eq(Damage.tick_dot(w, 1, 9999, id, id, &"burn"), 0)
	assert_eq(Damage.share(w, 1, 9999, id, Vector2.ZERO, &"echo"), 0)
	assert_eq(Damage.share(w, 0, 9999, 0, w.player_pos(), &"danger"), 0)
	assert_eq(_events(w, SimEvent.Kind.HIT), before)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_absorb"), 1)
	assert_eq(w.damage_dealt, damage)
	assert_eq(w.actors.hp[1], hp * 7 / 10)
	_deliver(w)
	assert_eq(Damage.share(w, 1, 10, id, Vector2.ZERO, &"echo"), 15)
	assert_eq(z.phase, 1)
	Damage.tick_dot(w, 1, 99999, id, id, &"burn")
	assert_eq(z.state, S.CONSUME)
	assert_eq(z.need, 3)
	assert_eq(z.broken, 0)
	assert_eq(z.consumed, 0)
	assert_eq(z.exposed, 0)
	assert_eq(w.actors.hp[1], hp * 35 / 100)
	_deliver(w)
	assert_eq(z.phase, 2)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_core"), 5)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_rupture"), 2)
	_hit(w)
	assert_eq(w.actors.hp[1], 0)
	assert_eq(z.state, S.VICTORY)
	assert_eq(_hit(w), 0)
	assert_eq(w.damage_dealt, hp)
	assert_eq(_events(w, SimEvent.Kind.KILL), 1)
	assert_eq(_events(w, SimEvent.Kind.BOSS_DEFEATED), 0)
	assert_true(AbyssReader.read(w).active)
	_copies(w, 120)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_burst"), 1)
	_step(w, InputFrame.INTERACT)
	w.step(InputFrame.new())
	assert_eq(z.state, S.CLEARED)
	assert_eq(w.actors.size(), 1)
	assert_eq(_events(w, SimEvent.Kind.BOSS_DEFEATED), 1)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_gift"), 1)
	assert_false(AbyssReader.read(w).active)


func test_repeated_clear_plays_the_shorter_ending_and_respects_skip_threshold() -> void:
	var w := _world()
	var z := w.boss_fight.abyss
	z.first_clear = false
	z.phase = 2
	w.bosses.phase[0] = 2
	_hit(w)
	assert_eq(z.length, 75)
	_step(w, InputFrame.INTERACT)
	assert_eq(z.age, 1)
	CombatLab.idle(w, 74)
	assert_eq(z.state, S.CLEARED)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_burst"), 1)
	assert_eq(_events(w, SimEvent.Kind.STATUS_APPLY, &"abyss_gift"), 1)
	assert_eq(_events(w, SimEvent.Kind.BOSS_DEFEATED), 1)


func test_first_deadline_is_discounted_retry_keeps_progress_and_timeout_can_kill() -> void:
	var w := _world()
	var z := w.boss_fight.abyss
	var maximum := w.actors.max_hp[0]
	_hit(w)
	w.dash_cooldown_left = 0
	_step(w, InputFrame.DASH)
	CombatLab.idle(w, 55)
	assert_eq(z.consumed, 1)
	z.remaining = 1
	w.step(InputFrame.new())
	assert_eq(z.failures, 1)
	assert_eq(w.actors.hp[0], maximum - maximum * 18 / 100)
	assert_eq(z.consumed, 1)
	assert_eq(z.broken, 1)
	assert_eq(AbyssReader.read(w).retry_remaining, 120)
	assert_eq(z.remaining, z.duration)
	assert_gt(z.duration, w.dash_cooldown_left)
	_copies(w, 121 + w.freeze_ticks)
	assert_eq(AbyssReader.read(w).retry_remaining, 0)
	var first_hp := w.actors.hp[0]
	z.remaining = 1
	w.step(InputFrame.new())
	assert_eq(z.failures, 2)
	assert_eq(w.actors.hp[0], first_hp - maximum * 36 / 100)
	w.actors.hp[0] = 1
	z.remaining = 1
	CombatLab.idle(w, w.freeze_ticks + 1)
	assert_true(w.player_dead())
	assert_eq(BossCauses.key(w), &"CAUSE_ABYSS_CONSUMPTION")


func test_brief_stun_at_threshold_adds_only_the_outstanding_ticks() -> void:
	var free := _world()
	var stunned := _world()
	stunned.cs.stun_t = 27
	_hit(free)
	_hit(stunned)
	var z := stunned.boss_fight.abyss
	assert_eq(z.duration, free.boss_fight.abyss.duration + 27)
	assert_eq(z.remaining, z.duration)
	assert_eq(AbyssAnchors.attraction(stunned, z), Vector2.ZERO)


func test_blink_constrained_dashes_last_crystal_in_flight_and_exact_exposure() -> void:
	var w := _world()
	var z := w.boss_fight.abyss
	w.player.utility = PlayerTable.Utility.BLINK
	w.dash_cooldown_left = 20
	_hit(w)
	assert_eq(w.dash_cooldown_left, 20)
	assert_false(z.refund)
	w.dash_cooldown_left = 0
	_step(w, InputFrame.UTILITY)
	assert_eq(w.blink_tick, w.tick - 1)
	assert_eq(z.broken, 1)
	assert_eq(z.consumed, 0)
	CombatLab.idle(w, 46)
	w.actors.set_pos(0, Vector2(0, 10.8))
	w.player.dash_ticks = 0
	z.remaining = 1
	_step(w, InputFrame.DASH, 1024)
	assert_eq(z.broken, 3)
	assert_eq(z.consumed, 1)
	assert_eq(z.failures, 0)
	assert_eq(z.remaining, 1)
	assert_eq(w.dash_ticks_left, 0)
	assert_false(AbyssReader.read(w).deadline_live)
	var crystals: Array = AbyssReader.read(w).crystals
	assert_eq(crystals.size(), 1)
	if crystals.is_empty():
		return
	var launch: Vector2 = crystals[0].from
	CombatLab.idle(w, 20)
	crystals = AbyssReader.read(w).crystals
	assert_lt(Kin.length(crystals[0].pos - launch), 3.0)
	CombatLab.idle(w, 25)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(z.exposed, 300)
	CombatLab.idle(w, 299)
	assert_eq(z.exposed, 1)
	w.step(InputFrame.new())
	assert_eq(z.exposed, 0)
	assert_eq(z.failures, 0)


func test_debug_kill_cannot_bypass_or_repeat_thresholds_and_bar_is_continuous() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var z := w.boss_fight.abyss
	var api := DebugApi.new(w)
	if not CoreTheft.has_core(w, 1):
		w.cores.add(w.actors.ids[1], 0, true)
	assert_false(r.core_indices().has(1))
	assert_eq(r.actor_core(1), -1)
	assert_false(r.actor_core_boss(1))
	assert_eq(WorldReader.new(BossLab.world()).abyss_sound(), {})
	assert_eq(r.boss_shields_left(1), 0)
	assert_eq(r.boss_phase_thresholds(1).size(), 0)
	assert_eq(r.boss_phase_permille(1), 1000)
	for fill in [700, 350]:
		assert_false(r.boss_invulnerable(1))
		api.kill_boss()
		assert_true(api.should_step())
		assert_eq(z.state, S.CONSUME)
		assert_eq(r.boss_phase_permille(1), fill)
		assert_true(r.boss_invulnerable(1))
		var sound := r.abyss_sound()
		assert_eq(sound.size(), 12)
		var data := r.abyss()
		for key in sound:
			assert_eq(sound[key], data[key])
		api.kill_boss()
		assert_true(api.should_step())
		assert_eq(z.state, S.CONSUME)
		assert_eq(z.broken, 0)
		_deliver(w)
		assert_eq(r.boss_phase_permille(1), fill, "the bar never refills")
	w.queue_projectile(
		z.actor_id,
		ActorStore.TEAM_ENEMY,
		w.player_pos(),
		Vector2.RIGHT,
		9,
		0.2,
		30,
		SimEvent.TAG_PROJECTILE
	)
	assert_true(AbyssAttacks.hostiles(w, z))
	api.kill_boss()
	assert_true(api.should_step())
	assert_eq(z.state, S.VICTORY)
	assert_eq(r.boss_phase_permille(1), 0)
	assert_true(r.boss_invulnerable(1))
	assert_eq(_events(w, SimEvent.Kind.KILL), 1)
	w.step(InputFrame.new())
	assert_false(AbyssAttacks.hostiles(w, z))
	assert_eq(w.damage_taken, 0)
