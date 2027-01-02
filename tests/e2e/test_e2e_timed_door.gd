extends GutTest
## v0.9.0 TD (owner W §2: "1. The player discovers the closed door. 2. Two interactive switches … must be activated.
## 3. Activating both opens the door … 6. The player must reach the entrance before the timer expires"; Q20; Q23)
## through main.tscn with real input only: run seed SEED's floor 1 holds a timed door (asserted below). God from the
## dev panel (clicked with the mouse: the dev route, so the walk is safe), then the stick walks to each rune switch,
## the shared prompt reads "Activate", E switches it on (v0.9.5 TS, owner Q7: they sit in two other rooms, 1-2 rooms
## from the door, and the timer is 20 s); the second opens the door and the secret room comes into
## sight; the hero walks through the doorway into it before the timer runs out, and the door stays open while the
## hero is inside.

## The eight-biome campaign puts a timed door on seed 99's first floor, in Wispwood.
const SEED := 99


func after_each() -> void:
	E2e.center_sticks()


func test_press_both_switches_and_walk_in_before_the_timer() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot(null, null, SEED)
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	assert_not_null(w.timed, "this floor has a timed door")
	if w.timed == null:
		return
	var f := w.floor_layout
	var view := main.view.timed_door
	assert_not_null(view, "the door and its switches are drawn")
	assert_false(view.revealed, "the secret room unseen")
	assert_true(view.uses_model, "the owner's door: its frame and its slab")
	assert_true(view.slab.visible, "shut: the slab stands")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	for k in 2:
		var at := f.timed_switches[k]
		assert_true(await e.walk_to(at, 0.6), "walked up to switch %d" % k)
		await e.frames(2)
		assert_eq(hud.interact.prompt_text(), tr("TIMED_SWITCH_PROMPT"), "the shared prompt by it")
		await e.tap(KEY_E)
		await e.frames(2)
		assert_eq(w.interactables.state[w.timed.switches[k]], 1, "E switched it on")
	assert_eq(w.timed.state, TimedDoor.State.OPEN, "both: the door opens")
	var distance := w.player_pos().distance_to(f.door_centers[f.timed_door])
	assert_eq(main.audio.played_log.count(&"pylon_lock"), 2, "both nearby locks are audible")
	assert_gte(distance, 30.0, "the second switch is far from the opening door")
	assert_false(main.audio.played_log.has(&"boss_door_opening"), "the distant grind is silent")
	assert_false(main.audio.played_log.has(&"timer_beep"), "the distant timer is silent")
	assert_false(main.audio._door_mixer._last.has(&"boss_door_opening"), "no tower boost")
	assert_true(view.revealed, "and the secret room comes into sight")
	await e.frames(int(TimedDoorView.SINK_S * 60.0) + 10)
	assert_false(view.slab.visible, "the owner's slab sank into the floor")
	assert_true(view.has_node("Door/Frame/Blocks"), "its frame of the walls' blocks stands")
	var t0 := w.timed.open_tick
	var inside := f.rooms[f.timed_room].get_center()
	assert_true(await e.walk_to(inside, 1.0), "walked through the doorway into the secret room")
	assert_lt(w.tick - t0, w.timed.timer_ticks, "before the timer ran out")
	assert_eq(f.room_of(w.player_pos()), f.timed_room, "inside")
	gut.p("TIMED_E2E| seed=%d walk_in_ticks=%d timer=%d" % [SEED, w.tick - t0, w.timed.timer_ticks])
	while w.tick - t0 < w.timed.timer_ticks + 30:
		await e.frames(10)
	assert_eq(w.timed.state, TimedDoor.State.HELD, "time's up with the hero inside: it stays open")
	assert_true(main.view.rewards.node_of(w.timed.reward_id).visible, "the room's reward in sight")
