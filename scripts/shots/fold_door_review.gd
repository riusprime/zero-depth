extends "fold_review.gd"
## Render the shop and boss entrance in a live Floor 3 Void layout. Use
## -- void OUTPUT normal --boost-graphics [--film] to check the release look.


func _region() -> void:
	_step(_world.boss_flow.arrive_left + 155)
	if not _reader.shop_stall() or _reader.shop_layout() != &"shop_void":
		push_error("Void shop missing")
		_failed = true
		return
	var shop := _reader.shop_pos()
	var front := _reader.shop_front()
	_put(front)
	_step(2)
	_focus(shop, 16.8)
	await _save("counter", 24)
	_focus(shop, 8.6)
	await _save("merchant", 12)
	_put(shop + (front - shop).normalized() * 4.5)
	_step(2)
	_focus(shop, 10.1)
	await _save("stall", 24)

	var gate := _reader.boss_door_center()
	var door := _main.view.boss_door
	_put(_world.floor_layout.boss_door_outside(0.8))
	_step(3)
	_focus(gate, 16.8)
	await _save("approach", 20)
	_focus(gate, 7.55)
	await _save("clasps", 16)
	if door._clasps == null or not _reader.boss_door_in_reach():
		push_error("No accessible Void door")
		_failed = true
		return
	var film := preload("review_sequence.gd").new()
	film.begin(_out, "locks")
	var width := 10.4 if film.recording else 7.55
	if film.recording:
		_focus(gate, width)
		for _i in 28:
			await RenderingServer.frame_post_draw
			film.write(root)
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	var worst := 0.0
	for tick in BossFlow.DOOR_OPEN_TICKS + 24:
		_world.step(f)
		f.pressed = 0
		_main.driver.ticked.emit()
		_main.driver.frame_ticked.emit()
		_focus(gate, width)
		await RenderingServer.frame_post_draw
		var stored := door._clasps.multimesh.get_instance_custom_data(0).r
		worst = maxf(worst, absf(stored - _reader.boss_door_progress()))
		film.write(root)
		if tick in [24, 54, 87, 136, 179]:
			await _save("opening-%03d" % tick, 0)
	film.finish()
	print("DOOR worst drive difference ", worst, " opened ", door.open_amount)
	if worst > 0.001 or door._clasps.is_visible_in_tree() or door.open_amount < 1.0:
		push_error("The locks did not follow the threshold")
		_failed = true
