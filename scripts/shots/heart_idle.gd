extends "fold_review.gd"
## Ten seconds in the campaign's actual gameplay camera. The idle pause is
## extended for rehearsal only. No encounter state or profile survives.
## --fixed-fps 60 --write-movie D:/review/idle.avi --quit-after 820
## -s scripts/shots/heart_idle.gd -- void D:/review normal --boost-graphics
## Optional --entry stays on the approach. --clean hides the normal HUD.
const FRAMES := 600
const PRE_ROLL := 169


func _region() -> void:
	var args := OS.get_cmdline_user_args()
	var entry := args.has("--entry")
	var z := _world.boss_fight.abyss
	if z == null:
		_failed = true
		push_error("Missing Void destination")
		return
	_step(_world.boss_flow.arrive_left + 2)
	_put(z.center + (Vector2.UP * (z.arena_radius + 1.77) if entry else Vector2(5.2, -5.8)))
	# The first tick seals the door, then the newly active actor can
	# acquire the walker and advance its own intro clock.
	_step(7)
	if not entry:
		if z.state == AbyssState.Mode.RISE:
			_step(z.length - z.age + 3)
		if z.state != AbyssState.Mode.IDLE:
			_failed = true
			push_error("Did not reach the resting Heart")
			return
		z.length = z.age + FRAMES + PRE_ROLL + 41
	_main.ui.visible = not args.has("--clean")
	_main.fps_counter.hide()
	_main.view.rig.settle_follow()
	for i in PRE_ROLL:
		_step(1)
		await _draw()
	var rig := _main.view.rig
	print(
		"HEART IDLE start=",
		Engine.get_frames_drawn(),
		" frames=",
		FRAMES,
		" size=",
		rig.camera.size,
		" mode=",
		_reader.abyss().state
	)
	for frame in FRAMES:
		_step(1)
		await _draw()
	if z.state != (AbyssState.Mode.APPROACH if entry else AbyssState.Mode.IDLE):
		push_error("Unexpected transition during the rehearsal")
		_failed = true
	print("HEART IDLE end=", Engine.get_frames_drawn(), " age=", z.age)


func _draw() -> void:
	if DisplayServer.get_name() == "headless":
		await process_frame
	else:
		await RenderingServer.frame_post_draw
