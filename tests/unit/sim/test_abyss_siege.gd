extends GutTest
## Live 60 Hz combat and Continue at the striking, traversal, exposed and defeat beats.

const S := AbyssState.Mode
const M := AbyssState.Move
const T := AbyssState.Trial


func _room(ready := true) -> World:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-22, -22, 44, 44)
	w.actors.set_pos(0, Vector2(7.5, 6.0))
	w.actors.invuln[0] = 100000
	w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	# Exercise the saved pre-combined encounter. Fresh courts are covered by test_abyss_waves.
	w.boss_fight.abyss.defense_ticks = -1
	if ready:
		CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	return w


func _resume(w: World, steps: int) -> void:
	var snap: Dictionary = bytes_to_var(var_to_bytes(w.to_snapshot()))
	var copy := World.from_snapshot(snap, _room(false))
	assert_not_null(copy)
	if copy == null:
		return
	assert_eq(copy.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(copy), AbyssReader.read(w))
	CombatLab.idle(copy, steps)
	CombatLab.idle(w, steps)
	assert_eq(copy.state_hash(), w.state_hash(), "the next ticks match")
	assert_eq(AbyssReader.read(copy), AbyssReader.read(w))


func _hit(w: World, i: int, amount := 999999) -> void:
	var id := w.actors.ids[0]
	Damage.hit(
		w, i, amount, id, id, w.take_root(), SimEvent.TAG_MELEE, w.player_pos(), Vector2.ZERO
	)


func _guard(w: World, skipped := -1) -> void:
	var z := w.boss_fight.abyss
	for tick in z.length * 4 + 10:
		if z.trial != T.DEFENSE:
			break
		for slot in z.invaders.size():
			var i := w.actors.index_of(z.invaders[slot])
			if slot % 4 != skipped and i > 0 and w.actors.invuln[i] == 0 and not w.actors.dead[i]:
				_hit(w, i)
		w.step(InputFrame.new())
	assert_eq(z.state, S.CONSUME)
	assert_eq(w.actors.size(), 2)
	assert_false(AbyssAttacks.hostiles(w, z))


func _dash(w: World, side: int) -> void:
	var z := w.boss_fight.abyss
	var a := side * 1024
	w.actors.set_pos(0, z.anchor(w, side) - Kin.dir(a) * 2.8)
	w.vel = Vector2.ZERO
	w.dash_cooldown_left = 0
	var frame := InputFrame.new()
	frame.pressed = InputFrame.DASH
	frame.aim_angle = a
	w.step(frame)
	CombatLab.idle(w, w.player.dash_ticks + 2)


func test_isolated_opening_then_defense_snapshots_and_silent_rupture() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	assert_eq(z.cycle, 1)
	var hp := w.actors.hp[1]
	var casts := []
	var overlap := false
	for t in 1800:
		if z.trial == T.DEFENSE:
			break
		if z.state == S.CHARGE and z.age == 0:
			casts.append(z.attack)
			_hit(w, 1)
		if z.attack == M.RAY and (not z.well_pos.is_empty() or AbyssAttacks.hostiles(w, z)):
			overlap = true
		w.step(InputFrame.new())
	assert_eq(casts, [M.PULSE, M.WELLS, M.RAY])
	assert_false(overlap)
	assert_eq(z.trial, T.DEFENSE)
	if z.trial != T.DEFENSE:
		return
	assert_eq(AbyssReader.read(w).incursions.size(), 1)
	assert_eq(w.actors.size(), 2, "mouth warns before emergence")
	_resume(w, AbyssSiege.TELL)
	assert_eq(w.actors.size(), 3, "one Stalker first")
	assert_eq(z.need, 2)
	var side := AbyssSiege.point(z, 0)
	var i := w.actors.index_of(z.invaders[side])
	assert_gt(i, 1)
	assert_eq(WorldReader.new(w).actor_state(i), EnemyAi.State.SPAWN)
	_hit(w, 1)
	assert_eq(w.actors.hp[1], hp)
	assert_eq(w.damage_dealt, 0)
	for t in 420:
		if z.cracked:
			break
		w.step(InputFrame.new())
	assert_eq(z.cracked, 1 << side)
	_resume(w, 17)
	_guard(w, side)
	assert_eq(z.shattered, 1 << side)
	assert_eq(w.shards, 0)
	_dash(w, side)
	assert_eq(z.broken, 0, "cannot free a shattered core")
	_dash(w, (side + 1) % 4)
	_dash(w, (side + 2) % 4)
	assert_eq(AbyssAnchors.count(z.broken), 2)
	_resume(w, z.rules(w).active_ticks)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)
	assert_false(z.protected())
	assert_true(AbyssGuard.blocked(w, 0, w.player_pos()))
	_resume(w, 50)
	_hit(w, 1)
	assert_eq(w.actors.hp[1], w.actors.max_hp[1] * 350 / 1000)
	assert_eq(z.cycle, 2)
	assert_true(z.protected())
	assert_eq(z.shattered | z.broken | z.cracked, 0)
	assert_eq(z.invaders.size(), 0)


func test_third_and_later_windows_rebuild_and_require_three_even_after_a_loss() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	for n in 4:
		AbyssSiege.begin(w, z)
		assert_eq(z.need, 2 if n == 0 else 3)
		_guard(w, 3)
		assert_eq(z.shattered, 8)
		for j in z.need:
			_dash(w, j)
		CombatLab.idle(w, z.rules(w).active_ticks)
		assert_eq(z.state, S.RUPTURE)
		var hp := w.actors.hp[1]
		if n == 3:
			_hit(w, 1)
			break
		_hit(w, 1, 21)
		assert_lt(w.actors.hp[1], hp)
		CombatLab.idle(w, 590)
		assert_eq(z.cycle, n + 2)
		assert_eq(z.phase, mini(2, n + 1))
		assert_eq(z.shattered | z.cracked | z.broken | z.consumed, 0)
		assert_true(z.protected())
	assert_eq(z.state, S.VICTORY)
	assert_eq(w.actors.hp[1], 0)


func test_loss_swallows_hero_once_and_resume_never_rewinds_the_fall() -> void:
	for round_index in [1, 2]:
		var w := _room()
		var z := w.boss_fight.abyss
		z.cycle = round_index
		z.phase = round_index - 1
		AbyssSiege.begin(w, z)
		for t in z.length * 4 + 5:
			if z.trial != T.DEFENSE:
				break
			w.step(InputFrame.new())
		assert_eq(z.trial, T.COLLAPSE)
		if z.trial != T.COLLAPSE:
			return
		assert_eq(AbyssAnchors.count(z.shattered), 3 if round_index == 1 else 2)
		assert_eq(w.actors.size(), 2)
		var first := Kin.length(w.player_pos() - z.center)
		_resume(w, 64)
		assert_gt(first, Kin.length(w.player_pos() - z.center))
		_resume(w, AbyssSiege.SWALLOW - z.age)
		assert_eq(w.player_pos(), z.center)
		assert_false(w.player_dead())
		_resume(w, AbyssSiege.FOLD - z.age + 3)
		assert_true(w.player_dead())
		assert_eq(w.killer_kind, ActorStore.Kind.HEART_OF_THE_ABYSS)
		assert_eq(w.legendary_id, -1)


func test_old_continue_remains_on_the_threshold_encounter() -> void:
	var w := _room()
	w.boss_fight.abyss.cycle = 0
	var snap := w.to_snapshot()
	for key in AbyssState.NEW_FIELDS:
		snap.world[&"boss_fight"][&"abyss"].erase(key)
	var copy := World.from_snapshot(snap, _room(false))
	assert_not_null(copy)
	if copy == null:
		return
	assert_eq(copy.state_hash(), w.state_hash())
	_hit(copy, 1)
	assert_eq(copy.boss_fight.abyss.state, S.CONSUME)


func test_continue_in_six_slot_defense_preserves_the_original_sentry_and_stalker() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	AbyssSiege.begin(w, z)
	z.invaders = PackedInt32Array([0, 0, 0, 0, 0, 0])
	z.length = 3 * AbyssSiege.gap(w, z) + AbyssSiege.LEGACY_TELL + 510
	var side := AbyssSiege.point(z, 0)
	w.actors.set_pos(0, AbyssSiege.mouth(z, side, true) + Vector2.RIGHT * 3.2)
	w.actors.invuln[0] = 0
	_resume(w, AbyssSiege.LEGACY_TELL)
	assert_eq(w.actors.size(), 4)
	assert_true(AbyssReader.read(w).incursions[0].pair)
	CombatLab.idle(w, 284)
	var damage := 0
	for event in w.events_since(0):
		if event.kind != SimEvent.Kind.DAMAGE or event.target_id != w.actors.ids[0]:
			continue
		if event.owner_id == z.invaders[4]:
			damage += event.amount_applied
		assert_ne(event.owner_id, z.invaders[side])
	assert_gt(damage, 0)
	assert_eq(z.cracked, 1 << side)


func test_one_portal_and_one_target_until_both_attackers_are_stopped() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	var reader := WorldReader.new(w)
	AbyssSiege.begin(w, z)
	var start := z.clock
	for n in 4:
		var side := (3 + n) % 4
		var data := reader.abyss()
		assert_eq(data.clock, z.clock)
		assert_eq(data.wave_index, n)
		assert_eq(data.defense_side, side)
		assert_eq(data.next_side, (side + 1) % 4 if n < 3 else -1)
		assert_eq(data.wave_age, 0)
		assert_eq(data.warning_left, data.wave_tell)
		assert_eq(data.warning_left, AbyssSiege.TELL)
		assert_eq(data.wave_left, AbyssSiege.WAVE)
		assert_eq(data.incursions.size(), 1)
		assert_eq(w.actors.size(), 2)
		var gate: Dictionary = data.incursions[0]
		assert_true(gate.portal)
		assert_false(gate.pair)
		assert_false(gate.alive)
		assert_eq(gate.side, side)
		assert_eq(gate.portal_end, AbyssSiege.TELL + AbyssSiege.FOLLOW)
		CombatLab.idle(w, AbyssSiege.TELL - 1)
		assert_eq(reader.abyss().warning_left, 1)
		assert_eq(w.actors.size(), 2)
		w.step(InputFrame.new())
		assert_eq(w.actors.size(), 3)
		assert_eq(w.actors.pos(2), gate.mouth)
		CombatLab.idle(w, AbyssSiege.FOLLOW - 1)
		assert_eq(w.actors.size(), 3)
		_resume(w, 1)
		data = reader.abyss()
		assert_eq(data.incursions.size(), 2)
		assert_eq(data.wave_left, AbyssSiege.WAVE - gate.portal_end)
		assert_eq(w.actors.size(), 4)
		assert_eq(w.actors.pos(3), gate.mouth)
		for k in 2:
			var row: Dictionary = data.incursions[k]
			assert_eq(row.portal, k == 0)
			assert_false(row.pair)
			assert_eq(row.side, side)
			assert_eq(row.mouth, gate.mouth)
			assert_eq(w.actors.kinds[2 + k], ActorStore.Kind.VOID_STALKER)
		CombatLab.idle(w, w.tuning.spawn_in_ticks + 6)
		_hit(w, 2)
		w.step(InputFrame.new())
		assert_eq(reader.abyss().defense_side, side)
		assert_eq(w.actors.size(), 3)
		_hit(w, 2)
		w.step(InputFrame.new())
		assert_eq(w.actors.size(), 2)
	assert_lt(z.clock - start, 4 * AbyssSiege.WAVE)
	assert_eq(reader.abyss().defense_side, -1)
	assert_eq(reader.abyss().next_side, -1)
	assert_eq(z.state, S.CONSUME)
	assert_eq(z.shattered, 0)
	assert_eq(w.shards, 0)


func test_expiry_retires_survivors_and_warns_before_the_next_lane() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	AbyssSiege.begin(w, z)
	CombatLab.idle(w, AbyssSiege.TELL + AbyssSiege.FOLLOW)
	for i in [2, 3]:
		w.actors.frozen_t[i] = AbyssSiege.WAVE
	CombatLab.idle(w, z.length - z.age - 1)
	assert_eq(w.actors.size(), 4)
	assert_eq(AbyssReader.read(w).wave_left, 1)
	_resume(w, 1)
	assert_eq(w.actors.size(), 2)
	assert_eq(z.shattered | z.cracked, 0)
	assert_eq(AbyssReader.read(w).defense_side, 0)
	assert_eq(AbyssReader.read(w).warning_left, AbyssSiege.TELL)
	assert_eq(w.kills, 0)
	assert_eq(w.shards, 0)
