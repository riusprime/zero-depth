extends GutTest
## The wordless vent cue in the real game, through real input only: swinging at Wardens raises heat to Hot, the soft
## ring at the vent radius and the glint to the Vent plate start (once, counted in the profile), and Vent ends them.

const MAX_FRAMES := 9000
const CLOSE_M := 1.5
const HOT_MARGIN := 8.0
const VENT_M := 1.7
const WARDENS := 12


func after_each() -> void:
	Input.action_release(&"primary")
	Input.action_release(&"vent")


func _nearest_enemy(r: WorldReader) -> int:
	var best := -1
	var best_d := INF
	for i in range(1, r.actor_count()):
		# v0.4.0 EN: a Shield Bearer blocks every swing from its front (no damage, so no heat); the bot leaves it be.
		if r.actor_dead(i) or r.actor_kind(i) == WorldReader.KIND_SHIELD_BEARER:
			continue
		var d := r.actor_pos(i).distance_to(r.player_pos())
		if d < best_d:
			best_d = d
			best = i
	return best


func _has_kind(r: WorldReader, kind: int) -> bool:
	for i in range(1, r.actor_count()):
		if not r.actor_dead(i) and r.actor_kind(i) == kind:
			return true
	return false


func _stick(e: E2e, x_axis: JoyAxis, y_axis: JoyAxis, dir: Vector2) -> void:
	var c := InputLatch.C45
	e.joy_axis(x_axis, (dir.x + dir.y) * c)
	e.joy_axis(y_axis, -(dir.y - dir.x) * c)


func _release(e: E2e) -> void:
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		e.joy_axis(axis, 0.0)
	e.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func _click(e: E2e, button: String) -> void:
	var b := e.main.get_node("UI/DevPanel").find_child(button, true, false) as Button
	assert_not_null(b, "the dev panel has %s" % button)
	await e.click_at(b.get_global_rect().get_center())


func test_hot_starts_the_wordless_vent_cue_once() -> void:
	var e := E2e.new(self)
	await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var r := WorldReader.new(w)
	var main: Main = e.main
	assert_not_null(main.teach, "the floor has its cues")
	assert_eq(main.hint_store.teach_plays(&"vent"), 0, "a fresh profile")
	await e.tap(KEY_QUOTELEFT)
	await _click(e, "God")
	var choice := main.get_node("UI/DevPanel").find_child("EnemyChoice", true, false) as Label
	for k in 64:
		if choice.text == tr("ENEMY_WARDEN"):
			break
		await _click(e, "NextEnemy")
		await e.frames(1)
	var wardens := 0
	var nav := NavField.new()
	nav.build(E2e.walk_walls(w, w.player_pos()))
	var trigger := false
	var charging := true
	var started := false
	for k in MAX_FRAMES:
		if wardens < WARDENS and charging and not _has_kind(r, WorldReader.KIND_WARDEN):
			await _click(e, "SpawnEnemy")
			wardens += 1
		var target := _nearest_enemy(r)
		var p := r.player_pos()
		var s := r.heat_state()
		if main.teach.vent_cue_live():
			started = true
			break
		if charging and float(s["heat"]) >= float(s["hot"]) + HOT_MARGIN:
			charging = false
		elif not charging and float(s["heat"]) < float(s["hot"]):
			charging = true
		if target >= 0:
			var to := r.actor_pos(target) - p
			if k % 20 == 0:
				nav.flood(r.actor_pos(target))
			var walk := Vector2.ZERO
			if to.length() > CLOSE_M:
				walk = to.normalized() if to.length() < 3.0 else nav.direction(p)
			_stick(e, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, walk)
			_stick(e, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, to.normalized())
			if trigger or not charging:
				e.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
				trigger = false
			elif r.swing_tick() == 0 and to.length() < CLOSE_M + 0.5:
				e.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
				trigger = true
		await e.frames(1)
	_release(e)
	assert_true(started, "real swings made the hero Hot and the cue began")
	if not started:
		return
	var fx: TeachWorldFx = main.teach.world_fx
	assert_true(fx.ring_live(), "the ring pulses around the hero")
	assert_almost_eq(fx.ring_radius(), r.vent_radius(), 1e-5, "at the vent radius")
	assert_eq(main.hint_store.teach_plays(&"vent"), 1, "counted in the profile")
	e.joy_button(JOY_BUTTON_B, true)
	await e.frames(3)
	e.joy_button(JOY_BUTTON_B, false)
	await e.frames(2)
	assert_false(main.teach.vent_cue_live(), "Vent ends the cue")
	assert_false(fx.ring_live(), "and the ring")
	assert_eq(main.hint_store.teach_plays(&"vent"), 1, "still one play")
