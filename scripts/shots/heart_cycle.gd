extends "fold_review.gd"
## Private rehearsal with the live campaign, normal camera and isolated profile.
## -s scripts/shots/heart_cycle.gd -- void D:/review normal --boost-graphics
## Add --loss for the collapse, --movie for every frame, --es for Spanish.
## Rehearsal shortcuts are confined here. Invulnerability is only for the hero,
## defense is entered directly, and target damage and dash positions are staged.

var _movie := false
var _loss := false


func _region() -> void:
	var args := OS.get_cmdline_user_args()
	_movie = args.has("--movie")
	_loss = args.has("--loss")
	if args.has("--es"):
		TranslationServer.set_locale("es")
	var z := _world.boss_fight.abyss
	if z == null:
		push_error("Missing Void destination")
		_failed = true
		return
	_step(_world.boss_flow.arrive_left + 2)
	_put(z.center + Vector2(5.1, -6.9))
	_step(_world.tuning.boss_intro_ticks + 8)
	_main.ui.show()
	_main.fps_counter.hide()
	_main.view.rig.settle_follow()
	if z.state != AbyssState.Mode.IDLE:
		push_error("Could not enter the Heart court")
		_failed = true
		return
	AbyssSiege.begin(_world, z)
	var ticks := 0
	var last := &""
	for frame in 2000:
		var mode := z.display_state()
		if mode != last:
			print("HEART_CYCLE frame=", frame, " mode=", mode, " intact=", z.shattered)
			last = mode
		if mode == &"defense" and not _loss:
			_protect(z)
		elif mode == &"consume":
			var count := AbyssAnchors.count(z.broken)
			if count < z.need and z.age > 57 and _world.dash_cooldown_left <= 0:
				_release(z, count)
		elif mode == &"rupture" and z.age == 62:
			_hit(_world.actors.index_of(z.actor_id), 320)
		_step(1)
		ticks += 1
		if _movie:
			if DisplayServer.get_name() == "headless":
				await process_frame
			else:
				await RenderingServer.frame_post_draw
		elif _sample(z):
			await _save("heart-%s-%04d" % [z.display_state(), ticks], 3)
		if _world.player_dead() or (z.state == AbyssState.Mode.RUPTURE and z.age > 210):
			break
	if _loss != _world.player_dead() or (not _loss and z.state != AbyssState.Mode.RUPTURE):
		push_error("Unexpected outcome in Heart rehearsal")
		_failed = true
	print("HEART_CYCLE end=", ticks, " dead=", _world.player_dead())


func _protect(z: AbyssState) -> void:
	for id in z.invaders:
		var i := _world.actors.index_of(id)
		if i <= 0 or _world.actors.dead[i]:
			continue
		if _world.actors.state[i] == AbyssSiege.STRIKE and _world.actors.state_t[i] == 50:
			_hit(i, 999999)


func _hit(i: int, amount: int) -> void:
	var id := _world.actors.ids[0]
	Damage.share(_world, i, amount, id, _world.actors.pos(i), &"echo")


func _release(z: AbyssState, side: int) -> void:
	var angle := side * 1024
	_put(z.anchor(_world, side) - Kin.dir(angle) * 2.67)
	var frame := InputFrame.new()
	frame.pressed = InputFrame.DASH
	frame.aim_angle = angle
	_world.step(frame)
	_main.driver.ticked.emit()


func _sample(z: AbyssState) -> bool:
	match z.display_state():
		&"defense":
			return z.age in [52, 191, 263, 416]
		&"consume":
			return z.age in [42, 84]
		&"rupture":
			return z.age in [54, 133]
		&"collapse":
			return z.age in [41, 101, 127, 148]
	return false
