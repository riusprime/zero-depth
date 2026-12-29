extends GutTest
## Through main.tscn using the same keyboard dash and movement as in play.

## Run seed SEED: floor 1 holds a cracked wall (found with the floor plan, asserted below).
## v0.9.0 FV: five floors made floor 1 smaller (10-12 rooms; 2 of seeds 1-120 hold one): seed 22; v0.9.0 CF2: the
## Lockdowns take their rooms first, seed 40.
const SEED := 40


func after_each() -> void:
	E2e.center_sticks()


func test_dash_into_the_cracked_wall_and_walk_in() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot(null, null, SEED)
	await e.start_from_menu()
	var w := e.world()
	assert_true(w.breakables != null and w.breakables.has_crack(), "this floor has a cracked wall")
	if w.breakables == null or not w.breakables.has_crack():
		return
	var f := w.floor_layout
	var b := w.breakables
	var view := main.view.breakables
	assert_not_null(view, "the wall is drawn")
	assert_false(view.revealed, "the hidden room unseen")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	var goal := CrackLab.before_wall(w, 1.4)
	var to_wall := (f.door_centers[f.crack_door] - goal).normalized()
	assert_true(await e.walk_to(goal, 0.45), "walked up to the wall")
	assert_eq(b.crack_broken, 0, "approach did not open the secret")
	e.stick_toward(to_wall)
	await e.frames(3)
	await e.tap(KEY_SPACE)
	e.stick_toward(Vector2.ZERO)
	await e.frames(42)
	assert_eq(b.crack_broken, 1, "one dash opened the wall")
	assert_true(view.revealed, "the hidden room comes into sight")
	var reward := w.rewards.index_of(b.crack_reward_id)
	assert_true(await e.walk_to(w.rewards.pos(reward), 1.2), "walked through the gap to the reward")
	assert_eq(f.room_of(w.player_pos()), f.crack_room, "inside the hidden room")
	assert_true(main.view.rewards.node_of(b.crack_reward_id).visible, "its reward in sight")
	gut.p("CRACK_E2E| seed=%d uses=%d" % [SEED, 1])
