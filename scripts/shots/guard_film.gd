extends "guard_review.gd"
## Staged combat with normal controls and a live camera, one tick per frame.
## -- void FOLDER gun|blade --boost-graphics --film [--calm]
## Use guard_review for the matching detailed stills.

const Reel := preload("review_sequence.gd")
var _film := Reel.new()
var _phases := {}


func _region() -> void:
	if OS.get_cmdline_user_args().has("--calm"):
		ViewPrefs.effects_density = "low"
		ViewPrefs.reduced_motion = true
	_step(_world.boss_flow.arrive_left + 2)
	_game = _main.view.rig.view_size
	_center = _room_center()
	_put(_center)
	_step(2)
	_focus(_center, _game)
	if _build_id() == &"blade":
		await _counter()
	else:
		await _steam()
		await _shield()


func _frame(key := 0, angle := 1424) -> void:
	if key != 0:
		_press(key, angle)
	else:
		_step(1)
	for row in _reader.power_effects():
		if not _phases.has(row.phase):
			_phases[row.phase] = _world.tick
	await RenderingServer.frame_post_draw
	_film.write(root)


func _run(n: int) -> void:
	for i in n:
		await _frame()


func _finish_clip(phases: Array) -> void:
	_film.finish()
	print("GUARD FILM ", _world.tick, " ", _phases)
	for phase: StringName in phases:
		if not _phases.has(phase):
			push_error("Missing guard action " + phase)
			_failed = true
	_phases.clear()


func _steam() -> void:
	_take(K.VALVE, 3)
	_world.heat.milli = _world.heat.table.perfect_vent_milli
	_world.aim_angle = 1424
	_main.driver.frame_ticked.emit()
	for i in 12:
		await RenderingServer.frame_post_draw
	_film.begin(_out, "pressure_valve")
	await _frame(InputFrame.VENT)
	await _run(66)
	await _frame(InputFrame.SHOOT)
	await _run(58)
	_finish_clip([&"steam"])


func _shield() -> void:
	_take(K.HOSPITAL, 3)
	var orb := _center - _across * 0.96 + _back * 0.27
	_world.orbs.add(_world.take_root(), orb)
	var foe := _world.add_enemy(FOE.NEEDLE, _center + _back * 3.9)
	_film.begin(_out, "field_hospital")
	await _run(20)
	for dir: Vector2 in [_across * -0.75 + _back, _across, -_back]:
		_bullet(foe, orb, dir)
		await _run(19)
	await _run(55)
	_finish_clip([&"shelter", &"block"])


func _counter() -> void:
	_take(K.CUT, 3)
	var victim := _world.add_enemy(FOE.CHARGER, _center + _across)
	_step(38)
	var a := _world.actors
	var i := a.index_of(victim)
	a.set_pos(i, _center + _across * 1.06)
	a.state[i] = EnemyAi.State.ACTIVE
	a.state_t[i] = 0
	a.fire_cd[i] = 0
	a.hp[i] = 9000
	a.max_hp[i] = 9000
	_world.move_intent = Vector2i(-90, -90)
	PowerGuard.sidestep(_world, _center + _across * 0.52)
	_main.driver.frame_ticked.emit()
	for j in 12:
		await RenderingServer.frame_post_draw
	_film.begin(_out, "draw_cut")
	await _frame(InputFrame.PRIMARY, DIAG)
	await _run(82)
	_finish_clip([&"dash", &"slash"])
