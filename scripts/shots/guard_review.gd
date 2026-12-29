extends "fold_sweep.gd"
## Capture the real guard passives through the normal sim and the live attack
## canvas. Renders 1600 x 900 with a regular and a close camera. The open
## room is staged, and the budget, orbit, glass panes and strikes are live.
## -- void D:/folder gun   or   -- starfall D:/folder blade

const K := RunPowers.Kind
const FOE := ActorStore.Kind
const DIAG := 512
var _center := Vector2.ZERO
var _across := Vector2(1, 1).normalized()
var _back := Vector2(-1, 1).normalized()
var _game := 16.8


func _build_id() -> StringName:
	return &"blade" if _variant.begins_with("blade") else &"gun"


func _region() -> void:
	_step(_world.boss_flow.arrive_left + 2)
	_game = _main.view.rig.view_size
	_center = _room_center()
	_put(_center)
	_step(2)
	_focus(_center, 7.7)
	if _build_id() == &"blade":
		await _blade()
	else:
		await _gun()


func _take(kind: int, n := 1) -> void:
	for k in n:
		Offers.apply(_world, Offers.power_code(kind))
	_main.driver.frame_ticked.emit()


func _press(key: int, angle: int) -> void:
	_world.step(InputFrame.make(Vector2i.ZERO, angle, 600, key, key))
	_main.driver.ticked.emit()
	_main.driver.frame_ticked.emit()


func _record(label: String, wait := 4) -> void:
	await _save(label, wait)
	var view := _main.view.attack_forms
	var layers := {}
	for p in view.power_fx.guard._pools:
		var b: AttackFormPool = view.power_fx.guard._pools[p]
		if b.used > 0:
			layers[p] = b.used
	var seen := []
	for row in _reader.power_effects():
		seen.append([row.id, row.phase, row.age, row.value])
	print(
		"GUARD ",
		label,
		" tick ",
		_world.tick,
		" marks ",
		seen,
		" pools ",
		layers,
		" threats ",
		view.budget.threats,
		" mesh total ",
		view.meshes_drawn()
	)
	if layers.is_empty() and not seen.is_empty():
		push_error("Missing visual for " + label)
		_failed = true


func _snap(label: String, at: Vector2, width: float, detailed := false) -> void:
	_focus(at, width)
	await _record(label)
	if not detailed:
		return
	_focus(_world.player_pos(), _game)
	await _record(label + "-game")
	_focus(at, width)
	ViewPrefs.effects_density = "low"
	ViewPrefs.reduced_motion = true
	await _record(label + "-calm")
	ViewPrefs.effects_density = "high"
	ViewPrefs.reduced_motion = false


func _gun() -> void:
	_take(K.VALVE, 3)
	_world.heat.milli = _world.heat.table.perfect_vent_milli
	_world.aim_angle = 1424
	_main.driver.frame_ticked.emit()
	await _snap("valve-ready", _center, 5.3, true)
	_press(InputFrame.VENT, 1424)
	_step(66)
	_press(InputFrame.SHOOT, 1424)
	for age in 27:
		if age in [0, 3, 8, 14, 21]:
			await _snap("steam-%02d" % age, _center + _back * 1.65, 8.8, age == 8)
		_step(1)
		await RenderingServer.frame_post_draw
	_take(K.HOSPITAL, 3)
	var orb := _center - _across * 0.96 + _back * 0.27
	_world.orbs.add(_world.take_root(), orb)
	_step(3)
	await _snap("shelter", orb, 5.9, true)
	var foe := _world.add_enemy(FOE.NEEDLE, _center + _back * 3.9)
	_step(2)
	_bullet(foe, orb, _across * -0.75 + _back)
	for age in 19:
		_step(1)
		if age in [0, 4, 10, 15]:
			await _snap("block-%02d" % age, orb, 5.9, age == 4)
		await RenderingServer.frame_post_draw
	_bullet(foe, orb, _across)
	_bullet(foe, orb, -_back)
	_step(5)
	await _snap("spent", orb, 5.9)
	_step(58)
	_world.add_enemy(FOE.VOID_KNIGHT, _center + _back * 3.1 + _across * 1.9)
	_world.add_enemy(FOE.VOID_SENTRY, _center + _back * 3.6 - _across * 1.9)
	_step(80)
	_bullet(foe, orb, -_across)
	_press(InputFrame.SHOOT, 1200)
	_step(6)
	await _snap("gun-stack", _center + _back * 0.92, 9.5, true)
	_main.ui.show()
	_focus(_center, _game)
	await _record("gun-stack-hud", 96)
	if _variant.ends_with("perf"):
		await _budget()


func _bullet(foe: int, from: Vector2, dir: Vector2) -> void:
	var v := dir.normalized()
	_world.projectiles.add(
		_world.take_root(), foe, ActorStore.TEAM_ENEMY, from + v * 3.0, -v * 1.6, 0.12, 9, 8
	)


func _blade() -> void:
	_take(K.CUT, 3)
	if _variant.ends_with("perf"):
		_world.player.crit_chance_permille = 1000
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
	await _snap("cut-ready", _center + _across * 0.44, 5.6, true)
	_press(InputFrame.PRIMARY, DIAG)
	for k in 47:
		var name := "cut-%02d" % k
		if k in [0, 3, 7, 10, 13, 17, 21, 24, 28, 33, 38, 42]:
			await _snap(name, _center + _across * 0.91, 6.3, k in [3, 17])
		_step(1)
		await RenderingServer.frame_post_draw
	_take(K.HOSPITAL, 2)
	_step(32)
	_put(_center)
	_world.orbs.add(_world.take_root(), _center + _across * 0.74 - _back * 0.6)
	_world.add_enemy(FOE.VOID_SENTRY, _center + _back * 3.3 - _across * 1.2)
	_step(63)
	i = a.index_of(victim)
	a.set_pos(i, _center + _across * 1.06)
	a.state[i] = EnemyAi.State.ACTIVE
	a.state_t[i] = 0
	a.fire_cd[i] = 0
	_world.move_intent = Vector2i(-90, -90)
	PowerGuard.sidestep(_world, _center + _across * 0.52)
	_press(InputFrame.PRIMARY, DIAG)
	_step(17)
	await _snap("cut-stack", _center + _across * 0.91, 7.5, true)
	if _variant.ends_with("perf"):
		_main.ui.show()
		_focus(_world.player_pos(), _game)
		await _record("cut-stack-hud", 96)
		await _budget()


## Alternate warmed passes on the same paused combat frame. Only the guard
## render marks are removed. Simulation, enemies and card state stay intact.
func _budget() -> void:
	var canvas := _main.view.attack_forms
	var fx := canvas.power_fx
	var keep := fx.marks
	await _gpu("prime")
	for active: bool in [true, false, false, true, true, false]:
		if active:
			fx.marks = keep
		else:
			fx.marks = []
		await _gpu("guard" if active else "no_guard")
	fx.marks = keep
