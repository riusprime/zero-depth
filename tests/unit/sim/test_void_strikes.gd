extends GutTest
## Native brain and strike integration. Drive authored data all the way through real world ticks.

const K := ActorStore.Kind
const S := EnemyAi.State


func _winding(kind: int, x: float) -> World:
	var w := CombatLab.world()
	w.add_enemy(kind, Vector2(x, 0.0))
	var ticks := CombatLab.until(
		w, func(world: World) -> bool: return world.actors.state[1] == S.WINDUP, 180
	)
	assert_gte(ticks, 0, "native windup started")
	return w


func _contact(w: World) -> void:
	var ticks := CombatLab.until(
		w, func(world: World) -> bool: return world.actors.state[1] == S.ACTIVE, 180
	)
	assert_gte(ticks, 0, "native strike began")


func test_stalker_pounces_on_lock_and_does_not_track_a_dodge() -> void:
	var w := _winding(K.VOID_STALKER, 3.5)
	var tell := WorldReader.new(w).telegraph_cue(1)
	assert_eq(tell.get("shape"), &"disc")
	var center: Vector2 = tell.get("center", Vector2.INF)
	assert_lt(center.distance_to(w.player_pos()), 1.0)
	var other := World.from_snapshot(WorldSnapshot.take(w), CombatLab.world())
	assert_not_null(other)
	if other == null:
		return
	other.actors.set_pos(0, Vector2(0, 3))
	_contact(w)
	_contact(other)
	assert_almost_eq(w.actors.pos(1), center, Vector2.ONE * 0.03)
	assert_almost_eq(other.actors.pos(1), center, Vector2.ONE * 0.03)
	assert_eq(CombatLab.player_damage(w).size(), 1)
	assert_eq(CombatLab.player_damage(other).size(), 0)


func test_closed_cover_cancels_the_locked_pounce() -> void:
	var w := _winding(K.VOID_STALKER, 3.5)
	w.add_wall_now(Obb.make(Vector2(1.7, 0.0), Vector2(0.2, 1.8), 0))
	_contact(w)
	assert_gt(w.actors.pos(1).x, 1.9)
	assert_eq(CombatLab.player_damage(w).size(), 0)


func test_sentry_commits_to_three_bolts_at_once() -> void:
	var w := _winding(K.VOID_SENTRY, 7.0)
	var reader := WorldReader.new(w)
	var lanes: Array = reader.telegraph(1).get("obbs", [])
	assert_eq(lanes.size(), 3)
	_contact(w)
	CombatLab.idle(w, 1)
	assert_eq(reader.projectile_count(), 3)
	if reader.projectile_count() == 3:
		var left := reader.projectile_vel(0).normalized()
		var right := reader.projectile_vel(2).normalized()
		assert_between(absf(rad_to_deg(left.angle_to(right))), 15.0, 38.0)


func test_knight_fists_do_not_close_the_escape_gap_or_retarget_on_continue() -> void:
	var w := _winding(K.VOID_KNIGHT, 5.2)
	var cue := WorldReader.new(w).telegraph_cue(1)
	assert_eq(cue.get("shape"), &"discs")
	var marks: PackedVector2Array = cue.get("centers", PackedVector2Array())
	assert_eq(marks.size(), 2)
	if marks.size() != 2:
		return
	var radius: float = cue["radius"]
	assert_gt(marks[0].distance_to(marks[1]) * 0.5, radius + w.actors.radius[0])
	CombatLab.idle(w, 45)
	var snap := WorldSnapshot.take(w)
	var other := World.from_snapshot(snap, CombatLab.world())
	assert_not_null(other)
	if other == null:
		return
	assert_eq(other.state_hash(), w.state_hash())
	assert_eq(WorldReader.new(other).telegraph_cue(1)["centers"], marks)
	w.actors.set_pos(0, marks[1])
	other.actors.set_pos(0, marks[0].lerp(marks[1], 0.5))
	_contact(w)
	_contact(other)
	CombatLab.idle(w, 8)
	CombatLab.idle(other, 8)
	assert_eq(CombatLab.player_damage(w).size(), 1, "one hit per slam")
	assert_eq(CombatLab.player_damage(other).size(), 0, "the middle remains clear")


func test_combined_native_pack_is_repeatable() -> void:
	var a := CombatLab.world()
	var b := CombatLab.world()
	for w: World in [a, b]:
		w.actors.invuln[0] = 1000
		w.add_enemy(K.VOID_STALKER, Vector2(-4.2, 0.5))
		w.add_enemy(K.VOID_SENTRY, Vector2(0, -7.5))
		w.add_enemy(K.VOID_KNIGHT, Vector2(5.5, 0))
		w.add_enemy(K.VOID_MOTE, Vector2(0, 6))
	CombatLab.idle(a, 450)
	CombatLab.idle(b, 450)
	assert_eq(a.state_hash(), b.state_hash())
