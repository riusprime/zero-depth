extends Node3D
## A visual companion only. Pin discovery, collection, damage and targeting
## never see this node. Position and light are reset at every discontinuity.

const Energy := preload("energy_ball.gd")
const Threads := preload("threads.gd")
const SHOULDER := 1.03
const SCREEN_RIGHT := Vector2(0.7071, 0.7071)
const BEHIND := Vector2(-0.7071, 0.7071)
var ball := Energy.new()
var crowded := false
var _lines := Threads.new()
var _last_tick := -1
var _last_pos := Vector2.INF
var _last_dir := Vector2.ZERO
var _trail := Vector2.ZERO
var _last_pin := Vector2.INF
var _pulse := -100
var _id := &""


func _init() -> void:
	name = "BoundSoulLight"
	add_child(_lines)
	add_child(ball)
	ball.build(true)


## An angled offset preserves a clear screen-space gap even on diagonals.
func height() -> float:
	return SHOULDER + (0.32 if crowded else 0.0)


func perch(reader: WorldReader, heading := Vector2.ZERO) -> Vector2:
	var facing := heading if not heading.is_zero_approx() else Kin.dir(reader.aim_angle())
	var back := -facing * 0.54
	var signum := 1.0 if back.dot(SCREEN_RIGHT) >= 0.0 else -1.0
	var shoulder := back + SCREEN_RIGHT * (0.53 * signum) + BEHIND * 0.12
	# Leave the Summoner's circling spirits below the light.
	if crowded:
		shoulder += BEHIND * 0.69
	return reader.follower_path(
		reader.player_pos() + shoulder.normalized() * (0.76 if crowded else 0.68)
	)


func sync(r: WorldReader, data: Dictionary) -> void:
	if _id != data.id:
		_id = data.id
		ball.tune(_id)
	var hero := r.player_pos()
	var tick := r.tick()
	var leap := hero.distance_squared_to(_last_pos) > 4.0 or r.blink_tick() == tick - 1
	var snap := (
		_last_tick < 0 or tick < _last_tick or tick - _last_tick > 12 or leap or r.transit_holds()
	)
	var dt := clampi(tick - _last_tick, 0, 12) / 60.0
	_last_tick = tick
	_last_pos = hero
	_lines.begin()
	visible = not r.player_dead() and not r.transit_holds()
	if not visible:
		_last_tick = -1
		_lines.end()
		return
	var calm := ViewPrefs.reduced_motion
	var t := tick / 60.0
	var motion := Vector2(r.move_intent()).normalized()
	if snap:
		_last_dir = Kin.dir(r.aim_angle())
	elif not motion.is_zero_approx():
		_last_dir = _last_dir.lerp(motion, 1.0 - exp(-dt * 7.0))
	var target := perch(r, _last_dir.normalized())
	var toward := Vector2.ZERO
	var flash := 0.0
	if _id == &"cartographer":
		toward = _sense(r, hero)
		flash = sin(clampf((tick - _pulse) / 53.0, 0.0, 1.0) * PI)
		if not calm:
			target += toward * 0.225 * flash
	if snap:
		_trail = target
	else:
		_trail = _trail.lerp(target, 1.0 - exp(-dt * (19.0 if calm else 12.0)))
		_trail = hero + (_trail - hero).limit_length(1.0)
	_trail = r.follower_path(_trail)
	var bob := sin(3.35 * t) * 0.054 + cos(1.77 * t) * 0.029
	ball.position = SimPlane.to_3d(_trail, height() + (0.0 if calm else bob))
	if snap:
		ball.reset_physics_interpolation()
	ball.visible = not data.spent
	if data.spent:
		var age := tick - int(data.sacrifice_tick)
		if data.sacrifice_tick >= 0 and age < 54:
			_fracture(SimPlane.to_3d(hero, 0.6), age / 54.0, calm)
		else:
			hide()
	elif _id == &"devourer" and data.devour_tick >= 0 and tick - data.devour_tick < 48:
		var age := (tick - int(data.devour_tick)) / 48.0
		flash = sin(age * PI)
		var from := SimPlane.to_3d(hero, 1.64)
		var v := ball.position
		_lines.curl(
			from.lerp(v, smoothstep(0.0, 0.8, age)),
			v,
			Vector3.UP * 0.28,
			age * 4.0,
			0.032,
			Color("#D1AEFF", flash)
		)
	ball.flow(t, flash, toward)
	_lines.end()


func _sense(r: WorldReader, hero: Vector2) -> Vector2:
	var closest := Vector2.INF
	var best := 6.25
	for spot in r.secret_spots():
		if spot.found:
			continue
		var d := hero.distance_to(spot.pos)
		if d < best:
			best = d
			closest = spot.pos
	if closest != _last_pin:
		_last_pin = closest
		if closest.is_finite():
			_pulse = r.tick()
	return (closest - hero).normalized() if closest.is_finite() else Vector2.ZERO


func _fracture(c: Vector3, u: float, calm: bool) -> void:
	var shade := Color("#FFF1D2", 1.0 - smoothstep(0.22, 1.0, u))
	var radius := 0.68 + (0.0 if calm else sin(u * PI) * 0.18)
	for k in 9:
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 9.0)
		var out := d * (0.0 if calm else u * u * 0.8)
		var prev := c + out + Vector3.UP * radius
		for j in range(1, 8):
			var a := PI * j / 7.0
			var axis := d.rotated(Vector3.UP, 0.13 if (j + k) % 2 else -0.07)
			var p := c + out + (axis * sin(a) + Vector3.UP * cos(a)) * radius
			_lines.line(prev, p, 0.035 * shade.a, shade)
			if j == 3:
				_lines.line(p, p + Vector3.UP.cross(d) * 0.24 - Vector3.UP * 0.06, 0.016, shade)
			prev = p
