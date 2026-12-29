extends GutTest
## Exercise the same native clocks, body collisions and save columns as a floor.

const K := ActorStore.Kind
const S := EnemyAi.State


func _preparing(kind: int, x: float) -> World:
	var w := CombatLab.world()
	w.add_enemy(kind, Vector2(x, 0))
	_await_state(w, S.WINDUP)
	return w


func _await_state(w: World, mode: int) -> void:
	var ticks := CombatLab.until(
		w, func(game: World) -> bool: return game.actors.state[1] == mode, 180
	)
	assert_gte(ticks, 0, "native actor entered %s" % S.keys()[mode])


func _restore(w: World) -> World:
	var resumed := World.from_snapshot(WorldSnapshot.take(w), CombatLab.world())
	assert_not_null(resumed)
	if not resumed:
		return w
	assert_eq(resumed.state_hash(), w.state_hash())
	return resumed


func test_ray_commits_to_one_pass_and_resumes_mid_dive() -> void:
	var w := _preparing(K.VOID_RAY, 4.5)
	var cue := WorldReader.new(w).telegraph(1)
	assert_eq(cue.get("shape"), &"lane")
	assert_true(cue.get("ground", false))
	var lane: Obb = cue["obb"]
	assert_almost_eq(lane.half.y, w.actors.radius[1], 0.0001)
	var other := _restore(w)
	other.actors.set_pos(0, Vector2(0, 2.15))
	_await_state(w, S.ACTIVE)
	_await_state(other, S.ACTIVE)
	CombatLab.idle(other, 4)
	var saved := _restore(other)
	_await_state(w, S.RECOVER)
	_await_state(other, S.RECOVER)
	_await_state(saved, S.RECOVER)
	assert_eq(saved.state_hash(), other.state_hash())
	assert_lt(other.actors.pos(1).x, -2.0, "the dive continues past the old position")
	assert_almost_eq(other.actors.pos(1).y, 0.0, 0.05, "no course correction")
	assert_eq(CombatLab.player_damage(w).size(), 1)
	assert_eq(CombatLab.player_damage(other).size(), 0)


func test_ray_stops_before_a_newly_closed_barrier() -> void:
	var w := _preparing(K.VOID_RAY, 4.5)
	_await_state(w, S.ACTIVE)
	w.add_wall_now(Obb.make(Vector2(1.9, 0), Vector2(0.1, 1.8), 0))
	_await_state(w, S.RECOVER)
	assert_gte(w.actors.pos(1).x, 2.0 + w.actors.radius[1] - 0.001)
	assert_eq(CombatLab.player_damage(w).size(), 0)


func test_bloom_shelters_the_middle_and_respects_both_edges_of_its_tell() -> void:
	var w := _preparing(K.VOID_BLOOM, 2.5)
	var cue := WorldReader.new(w).telegraph_cue(1)
	assert_eq(cue.get("shape"), &"ring")
	var at: Vector2 = cue["center"]
	var inside: float = cue["inner"] - w.player.radius_m
	var outside: float = cue["outer"] + w.player.radius_m
	for r: float in [inside - 0.1, inside + 0.1, 2.5, outside - 0.1, outside + 0.1]:
		var other := _restore(w)
		other.actors.set_pos(0, at + Vector2.UP * r)
		_await_state(other, S.RECOVER)
		var expect := 1 if r >= inside and r <= outside else 0
		assert_eq(CombatLab.player_damage(other).size(), expect, "standing at %.2fm" % r)
	var behind := _restore(w)
	behind.add_wall_now(Obb.make(at + Vector2.LEFT * 1.2, Vector2(0.15, 1.35), 0))
	_await_state(behind, S.RECOVER)
	assert_eq(CombatLab.player_damage(behind).size(), 0)


func test_weaver_bolts_converge_at_the_lock_after_a_sidestep() -> void:
	var w := _preparing(K.VOID_WEAVER, 6.5)
	var lanes: Array = WorldReader.new(w).telegraph(1).get("obbs", [])
	assert_eq(lanes.size(), 2)
	if lanes.size() != 2:
		return
	var at := w.player_pos()
	var caster := w.actors.pos(1)
	var other := _restore(w)
	other.actors.set_pos(0, at + Vector2.DOWN * 2.4)
	_await_state(other, S.ACTIVE)
	CombatLab.idle(other, 1)
	var view := WorldReader.new(other)
	assert_eq(view.projectile_count(), 2)
	for k in mini(view.projectile_count(), 2):
		var lane: Obb = lanes[k]
		var dir := view.projectile_vel(k).normalized()
		assert_gt(dir.dot(lane.axis_u), 0.999)
		var src := lane.center - lane.axis_u * lane.half.x
		assert_almost_eq(src.distance_to(caster), 1.13, 0.001)
		assert_lt(absf((view.projectile_pos(k) - src).cross(dir)), 0.001)
		assert_lt(absf((at - src).cross(dir)), 0.015)
	CombatLab.idle(other, 60)
	assert_eq(CombatLab.player_damage(other).size(), 0)
	_await_state(w, S.ACTIVE)
	CombatLab.idle(w, 60)
	assert_eq(CombatLab.player_damage(w).size(), 1)


func test_weaver_cancels_the_bow_cut_off_from_its_body() -> void:
	var w := _preparing(K.VOID_WEAVER, 6.5)
	var view := WorldReader.new(w)
	w.add_wall_now(Obb.make(w.actors.pos(1) + Vector2.UP * 0.85, Vector2(0.6, 0.08), 0))
	assert_eq(view.telegraph(1).get("obbs", []).size(), 1)
	_await_state(w, S.ACTIVE)
	CombatLab.idle(w, 1)
	assert_eq(view.projectile_count(), 1)
	if view.projectile_count() == 1:
		assert_gt(view.projectile_pos(0).y, 0.4)
