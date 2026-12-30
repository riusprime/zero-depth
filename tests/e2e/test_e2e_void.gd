extends GutTest
## v0.9.0 VP (owner C §6.4, Q10; PLAN C54–C58) through the real game (main.tscn, input by Input.parse_input_event only):
## a Gun run walks to an altar and opens it with E; its Void card reads "Form"; Enter takes it and the Gun's shot is the
## Void. Holding the shoot button (right click) with the mouse on a group of enemies, the Void shots fly (drawn as
## lensing spheres, heard), pass through the one on their path hurting it, and the two beside the path drift toward it
## (subtly: still well off it). The old floor black hole is never offered.

## With eight biomes the default run starts in Wispwood, where pillars block the
## curved shot. This Ruins altar has room for both tests with the same offsets.
const VOID_SEED := 10


func after_each() -> void:
	Input.action_release(&"shoot")
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


func _item(w: World, id: StringName) -> int:
	return AttackScenario.item_index(w.item_tables, id)


## (as test_e2e_bomb.gd's)
## A spot `dist` m from the hero along one of 16 ways whose line from the hero crosses no wall (or INF).
static func clear_spot(w: World, dist: float) -> Vector2:
	var p := w.player_pos()
	for k in 16:
		var dir := Vector2.from_angle(TAU * k / 16.0)
		var to := p + dir * (dist + 1.0)
		var blocked := false
		for i in w.walls_along(p, to, 0.6):
			if (
				Collide.circle_vs_obb(p, 0.6, w.walls[i]) != Vector2.ZERO
				and Collide.circle_vs_obb(p + dir * 1.0, 0.6, w.walls[i]) == Vector2.ZERO
			):
				continue  # v0.9.5 SB: a prop the hero stands against (an altar), when the line leads away from it
			if Collide.sweep_vs_obb(p, to, 0.6, w.walls[i]) >= 0.0:
				blocked = true
				break
		if not blocked:
			return p + dir * dist
	return Vector2.INF


## A clear shot also needs space for the dummies on both sides, or for the
## homing shot to turn into its group. Solid props can displace the dummies.
static func _clear(w: World, a: Vector2, b: Vector2, r: float) -> bool:
	for i in w.walls_along(a, b, r):
		if Collide.sweep_vs_obb(a, b, r, w.walls[i]) >= 0.0:
			return false
	return true


static func void_lane(w: World, homing: bool) -> Vector2:
	var hero := w.player_pos()
	for k in 32:
		var dir := Vector2.from_angle(TAU * k / 32.0)
		var side := dir.orthogonal()
		var mid := hero + dir * 5.0
		if not _clear(w, hero, mid + dir, 0.6):
			continue
		if not homing:
			var a := mid - side * 1.9
			var b := mid + side * 1.9
			if _clear(w, a, b, 0.4) and not w.solids.blocks(a, b, 0.4):
				return dir
		else:
			var group := mid + dir * 0.3 + side * 3.3
			var turn := hero + dir * 3.0 + side * 0.5
			if _clear(w, hero, turn, 0.6) and _clear(w, turn, group, 0.9):
				if not w.solids.blocks(group, group, 0.9):
					return dir
	return Vector2.ZERO


## A synthetic mouse button defaults to screen position (0, 0). Press at
## the actual aim point so the first and all later shots use the same lane.
static func fire_at(e: E2e, pos: Vector2) -> void:
	var scale := await e._mouse_scale()
	await e.mouse_to(pos)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.position = pos / scale
	press.global_position = press.position
	e.send(press)


## Takes card `id` at the nearest altar (its offer forced: TEST HELPER), checking its slot tag. True when taken.
func take_at_altar(e: E2e, main: Main, id: StringName, others: Array) -> bool:
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var i := E2e.nearest_reward(w, RewardStore.Kind.ALTAR)
	assert_gte(i, 0, "an altar on the floor")
	if i < 0:
		return false
	var offer := PackedInt32Array([_item(w, id)])
	for o: StringName in others:
		offer.append(_item(w, o))
	w.rewards.set_offer(i, offer)
	assert_true(await e.walk_to(w.rewards.pos(i), w.reward_table.interact_radius_m * 0.6))
	await e.tap(KEY_E)
	await e.frames(2)
	var panel := hud.pick_panel()
	assert_true(panel.is_open(), "E opened the altar")
	for k in 240:
		if panel.deal.done():
			break
		await e.frames(1)
	assert_eq(panel.slot(0).slot_text(), tr("UI_SLOT_FORM"), "the card wears the Form tag")
	await e.tap(KEY_1)
	await e.tap(KEY_ENTER)
	await e.frames(70)
	return w.items_owned.has(_item(w, id))


## The distance from `p` to the line from `a` along `dir` (unit).
static func _off(p: Vector2, a: Vector2, dir: Vector2) -> float:
	var d := p - a
	return absf(d.x * dir.y - d.y * dir.x)


func test_the_void_taken_at_an_altar_hurts_its_path_and_tugs_the_group() -> void:
	var e := E2e.new(self)
	# Start with a completed Heart and its first-clear toast already seen.
	var profile := ProfileStore.new("")
	assert_true(MetaProgress.clear_heart(profile))
	MetaProgress.take_heart_toast(profile)
	var main: Main = await e.boot(profile, null, VOID_SEED)
	await e.start_from_menu(&"gun")
	var w := e.world()
	assert_true(ItemPool.usable(w, _item(w, &"gun_void")))
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	await e.frames(2)
	assert_true(
		await take_at_altar(e, main, &"gun_void", [&"gun_twin", &"ember_core"]), "took the Void"
	)
	assert_eq(AttackSlots.form_id(w), &"void", "the Gun's shot is the Void now")
	assert_does_not_have(
		ItemPool.available(w),
		AttackScenario.item_index(w.item_tables, &"gravity_well"),
		"the old floor black hole is never offered"
	)
	# TEST HELPER: isolate the three dummies from other enemies' separation pushes.
	for i in range(1, w.actors.size()):
		if w.actors.teams[i] == ActorStore.TEAM_ENEMY:
			w.actors.dead[i] = 1
	var dir := void_lane(w, false)
	assert_ne(dir, Vector2.ZERO, "room for the shot and both side dummies")
	if dir == Vector2.ZERO:
		return
	var hero := w.player_pos()
	var at := hero + dir * 5.0
	var side := dir.orthogonal()
	w.dummy_speed = 0.0
	var group: Array[int] = []
	for off in [0.0, 1.9, -1.9]:
		group.append(w.add_dummy(at + side * off, 0.35, 5000))
	var cam := main.view.rig.camera
	var drawn := 0
	await fire_at(e, cam.unproject_position(SimPlane.to_3d(at, SimPlane.CORE_HEIGHT)))
	for k in 150:
		await e.frames(1)
		if k == 5:
			assert_gt(Kin.dir(w.aim_angle).dot(dir), 0.99, "aim follows the real mouse position")
		drawn = maxi(drawn, main.view.voids.voids)
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	var a := w.actors
	var mid := a.index_of(group[0])
	assert_lt(a.hp[mid], a.max_hp[mid], "the one on the path is hurt")
	var drift := []
	for k in [1, 2]:
		var j := a.index_of(group[k])
		drift.append(1.9 - _off(a.pos(j), hero, dir))
	(
		gut
		. p(
			(
				"VP e2e: on-path dummy hp %d / %d; the side ones drifted %.2f m and %.2f m toward the path in 150 frames"
				% [a.hp[mid], a.max_hp[mid], drift[0], drift[1]]
			)
		)
	)
	for d: float in drift:
		assert_gt(d, 0.1, "a side dummy drifted toward the path")
		assert_lt(d, 1.4, "subtly: it isn't dragged onto it")
	assert_gt(drawn, 0, "a Void shot is drawn in flight")
	assert_true(main.audio.played_log.has(&"void_hum"), "its hum is heard")
