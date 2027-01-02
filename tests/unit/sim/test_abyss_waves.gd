extends GutTest
## Live action, capped rosters and exact Continue across independent clocks.

const S := AbyssState.Mode
const T := AbyssState.Trial


func _room() -> World:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-22, -22, 44, 44)
	w.actors.set_pos(0, Vector2(9, 6))
	w.actors.invuln[0] = 100000
	w.spawn_boss(BossLab.table_index(w, &"heart_of_the_abyss"), Vector2.ZERO)
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 1)
	assert_true(w.boss_fight.abyss.defending())
	assert_eq(w.boss_fight.abyss.defense_ticks, 0)
	return w


func _resume(w: World, steps: int) -> void:
	var snap: Dictionary = bytes_to_var(var_to_bytes(w.to_snapshot()))
	var copy := World.from_snapshot(snap, _room())
	assert_not_null(copy)
	if copy == null:
		return
	assert_eq(copy.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(copy), AbyssReader.read(w))
	CombatLab.idle(copy, steps)
	CombatLab.idle(w, steps)
	assert_eq(copy.state_hash(), w.state_hash())
	assert_eq(AbyssReader.read(copy), AbyssReader.read(w))


func _hit(w: World, i: int, amount := 999999) -> void:
	var id := w.actors.ids[0]
	Damage.hit(
		w, i, amount, id, id, w.take_root(), SimEvent.TAG_MELEE, w.player_pos(), w.actors.pos(i)
	)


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


func test_clock_tells_rosters_replacements_and_continue_at_second_44() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	w.freeze_ticks = 17
	CombatLab.idle(w, 17)
	w.shop.open = true
	CombatLab.idle(w, 6)
	w.shop.open = false
	assert_eq(z.defense_ticks, 0)
	assert_eq(AbyssReader.read(w).defense_left, 2700)
	var overlap := false
	var cap := 0
	var names := []
	for wave in 6:
		var info := AbyssReader.read(w)
		var side := (3 + wave) % 4
		assert_eq(info.wave_index, wave)
		assert_eq(info.defense_side, side)
		assert_eq(info.next_side, (side + 1) % 4 if wave < 5 else -1)
		assert_eq(info.warning_left, AbyssWaves.TELL)
		assert_true(info.incursions[0].portal)
		CombatLab.idle(w, AbyssWaves.TELL)
		var team: Array = AbyssWaves.SQUADS[wave % 4]
		assert_eq(w.actors.size(), team.size() + 2)
		assert_eq(w.actors.pos(w.actors.index_of(z.invaders[side])), info.incursions[0].mouth)
		# Every wave starts fresh when the previous hunters were defeated.
		for j in team.size():
			var slot: int = side if j == 0 else j + 3
			var i := w.actors.index_of(z.invaders[slot])
			assert_gt(i, 1)
			if i > 1:
				assert_eq(w.actors.kinds[i], team[j])
		for tick in range(AbyssWaves.TELL, AbyssWaves.WAVE - (60 if wave == 5 else 0)):
			if w.actors.size() > 2 and w.projectiles.owner.has(z.actor_id):
				overlap = true
			if z.attack >= 0 and not names.has(z.attack):
				names.append(z.attack)
			cap = maxi(cap, w.actors.size() - 2)
			if tick == 170:
				_hit(w, w.actors.index_of(z.invaders[side]))
				_hit(w, w.actors.index_of(z.invaders[4]))
			if tick == AbyssWaves.REFILL:
				assert_eq(w.actors.size(), team.size() + 1)
			if tick == 390 and wave != 5:
				for i in range(2, w.actors.size()):
					_hit(w, i)
			w.step(InputFrame.new())
	assert_eq(cap, 5)
	assert_true(overlap)
	assert_gte(names.size(), 3)
	assert_eq(z.defense_ticks, 2640)
	assert_eq(AbyssReader.read(w).defense_left, 60)
	assert_eq(z.shattered, 0)
	_resume(w, 59)
	assert_true(z.defending())
	assert_eq(AbyssReader.read(w).defense_left, 1)
	w.step(InputFrame.new())
	assert_true(z.traversing())
	assert_eq(w.actors.size(), 4)
	assert_eq(w.shards, 0)
	assert_eq(w.kills, 0)
	assert_false(AbyssGuard.blocked(w, 0, w.player_pos()))
	_resume(w, 112)
	assert_true(w.projectiles.owner.has(z.actor_id))
	_dash(w, 0)
	z.remaining = 1
	_resume(w, 1)
	assert_eq(z.failures, 1)
	assert_eq(z.broken, 1)
	assert_true(z.traversing())
	CombatLab.idle(w, w.freeze_ticks)
	_dash(w, 1)
	assert_eq(z.broken, 3)
	_resume(w, z.rules(w).active_ticks)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(w.actors.size(), 2)
	assert_false(AbyssAttacks.hostiles(w, z))
	assert_true(z.launch_at.is_empty())
	assert_true(z.well_pos.is_empty())
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)
	assert_true(AbyssGuard.blocked(w, 0, w.player_pos()))
	_resume(w, z.exposed - 1)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(w.actors.size(), 2)
	assert_false(AbyssAttacks.hostiles(w, z))
	assert_eq(w.shards, 0)
	w.step(InputFrame.new())
	assert_true(z.defending())
	assert_eq(z.defense_ticks, 0)
	assert_eq(z.need, 3)


func _warned_hunters(w: World) -> int:
	for mark: Dictionary in AbyssReader.read(w).incursions:
		if mark.has("hunters"):
			return mark.hunters
	return 0


func test_refill_keeps_its_announced_slots_through_a_late_kill_and_continue() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	CombatLab.idle(w, 170)
	_hit(w, w.actors.index_of(z.invaders[z.lane]))
	_hit(w, w.actors.index_of(z.invaders[4]))
	CombatLab.idle(w, AbyssWaves.REFILL - AbyssWaves.TELL - 170)
	assert_eq(_warned_hunters(w), 1)
	CombatLab.idle(w, AbyssWaves.TELL - 2)
	_hit(w, w.actors.index_of(z.invaders[5]))
	w.step(InputFrame.new())
	assert_eq(z.defense_ticks, AbyssWaves.REFILL - 1)
	assert_eq(_warned_hunters(w), 1, "late loss cannot join the open rift")
	_resume(w, 1)
	assert_gt(w.actors.index_of(z.invaders[4]), 0, "announced replacement arrived")
	assert_eq(w.actors.index_of(z.invaders[5]), -1, "unannounced slot remains empty")
	CombatLab.idle(w, AbyssWaves.WAVE - AbyssWaves.REFILL)
	assert_gt(_warned_hunters(w), 0)
	CombatLab.idle(w, AbyssWaves.TELL - 1)
	assert_eq(w.actors.index_of(z.invaders[5]), -1)
	w.step(InputFrame.new())
	assert_gt(w.actors.index_of(z.invaders[5]), 0)


func test_dash_late_kill_waits_for_a_complete_tear_even_on_continue() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	CombatLab.idle(w, 170)
	z.defense_ticks = AbyssWaves.DURATION - 1
	w.step(InputFrame.new())
	assert_true(z.traversing())
	assert_eq(_warned_hunters(w), 0)
	CombatLab.idle(w, AbyssWaves.TELL - 2)
	_hit(w, w.actors.index_of(z.invaders[4]))
	w.step(InputFrame.new())
	assert_eq(_warned_hunters(w), 0)
	_resume(w, 1)
	assert_eq(w.actors.index_of(z.invaders[4]), -1)
	CombatLab.idle(w, AbyssWaves.DASH_WAVE - AbyssWaves.TELL)
	assert_eq(_warned_hunters(w), 1)
	CombatLab.idle(w, AbyssWaves.TELL - 1)
	assert_eq(w.actors.index_of(z.invaders[4]), -1)
	_resume(w, 1)
	assert_gt(w.actors.index_of(z.invaders[4]), 0)


func test_lift_before_force_ramp_release_and_dash_break() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	CombatLab.idle(w, 100)
	assert_gt(AbyssReader.read(w).lift, 0.0)
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)
	CombatLab.idle(w, 38)
	var halfway := Kin.length(AbyssBattle.pull(w))
	assert_gt(halfway, 0.0)
	CombatLab.idle(w, 20)
	var peak := Kin.length(AbyssBattle.pull(w))
	assert_almost_eq(peak, halfway * 2.0, 0.00001)
	assert_lt(peak, w.player.move_speed)
	z.pull_break = 18
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)
	CombatLab.idle(w, 112)
	assert_almost_eq(Kin.length(AbyssBattle.pull(w)), halfway, 0.00001)
	CombatLab.idle(w, 24)
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)


func test_ignored_attackers_destroy_the_required_cores_then_collapse_once() -> void:
	for phase in 3:
		var w := _room()
		var z := w.boss_fight.abyss
		z.phase = phase
		z.cycle = phase + 1
		AbyssWaves.begin(w, z)
		CombatLab.idle(w, 350)
		assert_gt(z.cracked, 0)
		_resume(w, 100)
		for tick in 1500:
			if z.trial == T.COLLAPSE:
				break
			w.step(InputFrame.new())
		assert_eq(z.trial, T.COLLAPSE)
		assert_eq(AbyssAnchors.count(z.shattered), 3 if phase == 0 else 2)
		assert_eq(w.actors.size(), 2)
		assert_false(AbyssAttacks.hostiles(w, z))
		_resume(w, AbyssSiege.FOLD)
		assert_true(w.player_dead())
		assert_eq(w.kills, 0)
		assert_eq(w.shards, 0)


func test_save_without_wave_clock_keeps_older_siege_director() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	AbyssSiege.begin(w, z)
	CombatLab.idle(w, 88)
	var snap := w.to_snapshot()
	var data: Dictionary = snap.world[&"boss_fight"][&"abyss"]
	data.erase(&"defense_ticks")
	data.erase(&"lane")
	var copy := World.from_snapshot(snap, _room())
	assert_not_null(copy)
	if copy != null:
		assert_eq(w.state_hash(), copy.state_hash())
		CombatLab.idle(w, 140)
		CombatLab.idle(copy, 140)
		assert_eq(w.state_hash(), copy.state_hash())
		assert_eq(copy.actors.size(), 3)


func test_two_strong_or_three_modest_openings_end_in_one_victory() -> void:
	for strong in [false, true]:
		var w := _room()
		var z := w.boss_fight.abyss
		var cycles := 2 if strong else 3
		for n in cycles:
			assert_eq(z.cycle, n + 1)
			assert_true(z.defending())
			assert_eq(z.need, 2 if n == 0 else 3)
			# Stage the last tick of a successful defense. Use actual flight and damage.
			z.defense_ticks = AbyssWaves.DURATION - 1
			w.step(InputFrame.new())
			assert_true(z.traversing())
			for side in z.need:
				_dash(w, side)
			CombatLab.idle(w, z.rules(w).active_ticks)
			assert_eq(z.state, S.RUPTURE)
			var hp := w.actors.max_hp[1]
			assert_eq(AbyssGuard.scale(w, 1, 100), 180)
			if strong:
				_hit(w, 1)
			else:
				for second in 8:
					if z.state != S.RUPTURE:
						break
					_hit(w, 1, hp / 32)
					CombatLab.idle(w, 60)
				if z.state == S.RUPTURE:
					CombatLab.idle(w, z.exposed)
		assert_eq(z.state, S.VICTORY)
		assert_eq(w.actors.hp[1], 0)
		_resume(w, z.length)
		assert_eq(z.state, S.CLEARED)
		assert_eq(w.actors.size(), 1)
		assert_eq(z.cycle, cycles)


func test_final_flight_clears_stragglers_and_only_allows_friendly_fire() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	z.defense_ticks = AbyssWaves.DURATION - 1
	w.step(InputFrame.new())
	var invader := w.add_enemy(ActorStore.Kind.VOID_SENTRY, Vector2(5, 0))
	_dash(w, 0)
	_dash(w, 1)
	CombatLab.idle(w, z.rules(w).active_ticks)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(w.actors.index_of(invader), -1)
	assert_eq(w.kills, 0)
	assert_eq(w.shards, 0)
	w.queue_enemy(ActorStore.Kind.VOID_KNIGHT, Vector2(3, 5))
	for team in [ActorStore.TEAM_PLAYER, ActorStore.TEAM_ENEMY]:
		var owner := w.actors.ids[0] if team == ActorStore.TEAM_PLAYER else z.actor_id
		w.queue_projectile(
			owner, team, Vector2(6, 0), Vector2.LEFT, 9, 0.1, 60, SimEvent.TAG_PROJECTILE
		)
	w.step(InputFrame.new())
	assert_eq(w.actors.size(), 2)
	assert_false(w.has_pending_enemies())
	assert_eq(w.projectiles.size(), 1)
	assert_eq(w.projectiles.team[0], ActorStore.TEAM_PLAYER)


func test_third_successful_defense_breaks_the_shell_permanently_even_on_continue() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	for cycle in range(1, 4):
		assert_eq(z.cycle, cycle)
		assert_true(z.defending())
		z.defense_ticks = AbyssWaves.DURATION - 1
		w.step(InputFrame.new())
		for side in z.need:
			_dash(w, side)
		CombatLab.idle(w, z.rules(w).active_ticks)
		assert_eq(z.state, S.RUPTURE)
		assert_eq(AbyssReader.read(w).broken_shell, cycle == 3)
		if cycle < 3:
			CombatLab.idle(w, z.exposed)
	assert_false(z.protected())
	var before := w.actors.hp[1]
	_resume(w, 60 * 15)
	assert_eq(z.state, S.RUPTURE)
	assert_eq(z.cycle, 3)
	assert_eq(w.actors.size(), 2, "no fourth wave")
	assert_eq(w.projectiles.size(), 0)
	assert_eq(w.actors.hp[1], before, "the player still has to land the last hit")
	assert_eq(AbyssGuard.scale(w, 1, 100), 180)
	_resume(w, 12)
	_hit(w, 1)
	assert_eq(z.state, S.VICTORY)
	assert_false(AbyssReader.read(w).broken_shell)


func test_older_saves_do_not_grow_an_endless_third_opening() -> void:
	var w := _room()
	var z := w.boss_fight.abyss
	z.cycle = 3
	z.defense_ticks = -1
	z.phase = 2
	z.exposed = 6
	z.shift(S.RUPTURE, 6)
	assert_false(AbyssWaves.broken_shell(z))
	CombatLab.idle(w, 6)
	assert_ne(z.state, S.RUPTURE)
	assert_eq(z.cycle, 4)
