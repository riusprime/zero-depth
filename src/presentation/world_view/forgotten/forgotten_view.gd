class_name ForgottenView
extends Node3D
## Only the reader drives these pictures. Rebuilding at any tick reproduces
## the stage of the summoning, or the three rising lights and their winner.

const Graveyard := preload("graveyard.gd")
const Reflection := preload("reflection.gd")
const Energy := preload("energy_ball.gd")
const Follower := preload("soul_light.gd")
const Threads := preload("threads.gd")
const Forge := preload("../device_forge.gd")
const PH := WorldReader.FORGOTTEN_PHASE
const M := WorldReader.FORGOTTEN_MOVE
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DEEP := Color("#281C3F")
const VIOLET := Color("#AD7CFF")
const FIRE := Color("#F588CD")
const PEARL := Color("#E0C9FF")

var follower: Follower
var grave: Graveyard
var reflection: Reflection
var rising: Array[Energy] = []
var _threads: Threads
var _signs: TelegraphViews
var _helpers: Array[Node3D] = []
var _strays: Array[MeshInstance3D] = []
var _lit := false
var _tracking := false
var _last_phase := -1


func setup(r: WorldReader, actors: ActorViews) -> void:
	name = "Forgotten"
	follower = Follower.new()
	follower.crowded = r.hero_status().get("id") == &"summoner"
	add_child(follower)
	follower.hide()
	var z := r.forgotten()
	if z.is_empty():
		return
	grave = Graveyard.new()
	add_child(grave)
	grave.setup(z)
	if z.phase == PH.CLEAR:
		return
	reflection = Reflection.new()
	add_child(reflection)
	reflection.setup(r, actors, z)
	_signs = TelegraphViews.new()
	add_child(_signs)
	_threads = Threads.new()
	add_child(_threads)
	for j in 3:
		var light := Energy.new()
		add_child(light)
		light.build(false)
		light.hide()
		rising.append(light)
	var material := Energy.emissive(VIOLET, 1.3)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.083, 0.17, 0.057)
	for j in 26:
		var shard := Energy.piece(self, prism, material)
		shard.hide()
		_strays.append(shard)
	if z.hero in [&"summoner", &"engineer"]:
		for k in 2 if z.hero == &"summoner" else 1:
			_helper(z.hero == &"engineer")


func sync(r: WorldReader, rig: IsoRig) -> void:
	if r.has_soul():
		follower.sync(r, r.bound_soul())
	else:
		follower.hide()
	if grave == null or _last_phase == PH.CLEAR:
		return
	var z := r.forgotten()
	if z.is_empty():
		grave.hide()
		return
	grave.sync(r, z)
	var dormant: bool = z.phase == PH.WAIT and _last_phase in [-1, PH.WAIT]
	_last_phase = z.phase
	if reflection == null or dormant:
		return
	reflection.sync(r, z)
	var calm := ViewPrefs.reduced_motion
	var intro: bool = z.phase == PH.INTRO
	var ending: bool = z.phase == PH.REVEAL
	var duel: bool = z.phase == PH.DUEL
	var age: int = z.elapsed
	_signs.draw_extra(z.warnings, &"")
	_threads.begin()
	for n in _strays:
		n.visible = false
	for n in _helpers:
		n.visible = false
	if intro and age >= 22:
		_weave(z.spawn, clampf((age - 22.0) / 123.0, 0.0, 1.0), calm)
	elif duel:
		_fight(z)
	elif ending and age < WorldReader.SOUL_RISE:
		_weave(z.fall, 1.0 - float(age) / WorldReader.SOUL_RISE, calm)
	if ending and age >= WorldReader.SOUL_RISE:
		_awaken(r, z, calm)
	else:
		for light in rising:
			light.hide()
		_lit = false
	_threads.end()
	_camera(rig, z, calm)


func _camera(rig: IsoRig, z: Dictionary, calm: bool) -> void:
	var age: int = z.elapsed
	var weight := 0.0
	if not calm:
		if z.phase == PH.INTRO:
			weight = smoothstep(13.0, 75.0, age) * (1.0 - smoothstep(113.0, 151.0, age))
		elif z.phase == PH.REVEAL:
			weight = smoothstep(0.0, 42.0, age) * (1.0 - smoothstep(84.0, 138.0, age))
	if weight > 0.0:
		_tracking = true
		rig.target = rig.target.lerp(SimPlane.to_3d(z.spawn, 0.47), weight * 0.49)
		rig.reveal_zoom = 1.0 - 0.09 * weight
	elif _tracking:
		rig.reveal_zoom = 1.0
		_tracking = false


## Shards retrace paths from three old robes to a rising hem, then unpick it.
func _weave(point: Vector2, u: float, calm: bool) -> void:
	var focus := SimPlane.to_3d(point)
	var amt := sin(u * PI)
	var count := 12 if ViewPrefs.effects_density == "low" else _strays.size()
	for j in count:
		var a := j * 2.399
		var axis := X.rotated(Y, a)
		var drift := 0.16 * sin(j * 18.42)
		var t := smoothstep((j % 6) * 0.064, 0.61 + (j % 8) * 0.055, u)
		var start: Vector3 = grave.rests[j % 3] + axis * 0.48 + Y * 0.2
		var finish := focus + Y * (0.1 + float(j % 11) * 0.106) + axis * 0.22
		var bow := Y * (0.67 + drift) + axis * 0.79
		if calm:
			start = finish + Y * 0.1
			bow *= 0.03
		var span := finish - start
		var pos := start + span * t + bow * sin(t * PI)
		var shard := _strays[j]
		shard.visible = t > 0.01 and t < 0.993
		shard.position = pos
		shard.rotation = Vector3(a + t * 3.4, a, -t * 1.72)
		shard.scale = Vector3.ONE * maxf(0.04, sin(t * PI))
		if j < 8:
			var colour := Color(PEARL if j % 3 == 0 else VIOLET, amt * 0.91)
			var to := focus + Y * (0.04 + u * 1.12) + axis * 0.15
			_threads.curl(start.lerp(pos, t), to, bow * 0.44, 6.0 * u + a, 0.019, colour)
		elif shard.visible:
			var tail := pos - (span + bow * cos(t * PI) * PI) * 0.08
			_threads.line(tail, pos, 0.009, Color(VIOLET, amt))


func _awaken(r: WorldReader, z: Dictionary, calm: bool) -> void:
	var age: int = z.elapsed
	var lift := smoothstep(WorldReader.SOUL_RISE, WorldReader.SOUL_IGNITE - 8, age)
	var u := clampf(
		float(age - WorldReader.SOUL_IGNITE) / (WorldReader.SOUL_REVEAL - WorldReader.SOUL_IGNITE),
		0.0,
		1.0
	)
	var time := r.tick() / 60.0
	for k in 3:
		var orb := rising[k]
		var win: bool = k == z.winner
		var start := grave.rests[k]
		var high := start + Y * (0.19 + lift * (0.81 + 0.12 * k))
		var pos := high
		var burst := 0.0
		var size := smoothstep(0.0, 0.37, lift)
		if u > 0.0 and win:
			if not _lit:
				orb.tune(z.pending)
				_lit = true
			burst = sin(smoothstep(0.0, 0.6, u) * PI)
			size = 1.0 + burst * 0.57
			var goal := SimPlane.to_3d(follower.perch(r), follower.height())
			if calm:
				pos = high.lerp(goal, smoothstep(0.12, 0.92, u))
			else:
				var p := smoothstep(0.04, 1.0, u)
				var arc := (goal - SimPlane.to_3d(r.player_pos(), follower.height())).rotated(
					Y, TAU * (p - 1.0)
				)
				var radial := arc * (1.0 + sin(p * PI) * 0.65)
				var circle := SimPlane.to_3d(r.player_pos(), follower.height()) + radial
				pos = high.lerp(circle, smoothstep(0.0, 0.45, p)) + Y * sin(p * PI) * 0.53
				var tint := Color(SoulStyle.color(z.pending), sin(u * PI))
				_threads.curl(high.lerp(pos, p), pos, arc * 0.36, p * TAU, 0.025, tint)
		else:
			if win:
				orb.tune(&"")
			size *= 1.0 - smoothstep(0.0, 0.35, u)
			if u > 0.0 and not calm:
				pos += Y * u
			_threads.line(start + Y * 0.14, pos, 0.011, Color(SoulStyle.DIM, 0.37 * sin(lift * PI)))
		orb.visible = size > 0.02
		orb.position = pos
		orb.scale = Vector3.ONE * maxf(0.01, size)
		orb.flow(time, burst)


func _helper(turret: bool) -> void:
	var node := Node3D.new()
	add_child(node)
	_helpers.append(node)
	node.hide()
	var f := Forge.new()
	if turret:
		f.lathe(Y * 0.11, [[-0.11, 0.39], [-0.07, 0.44], [0.06, 0.34], [0.21, 0.28]], DEEP, Y, 8)
		f.disc(Y * 0.34, 0.29, 0.044, FIRE, Y, 0.1, 1.5)
		f.oval(Y * 0.51, 0.51, 0.234, VIOLET)
		for s in [-1, 1]:
			var root: Vector3 = Y * 0.51 + Z * (s * 0.19)
			f.block(root + X * 0.16, Vector3(0.61, 0.19, 0.129), DEEP)
			f.disc(root + X * 0.47, 0.076, 0.05, FIRE, X, 0.2, 2.1)
	else:
		# The hostile summons are angular, predatory shards. The reward
		# lights use a completely separate spherical silhouette.
		f.oval(Y * 0.54, 0.74, 0.295, DEEP, X)
		for s in [-1, 1]:
			var root: Vector3 = Y * 0.54 + Z * (s * 0.146)
			f.pole(
				root + X * 0.25, root - X * 0.51 + Y * 0.319 + Z * (s * 0.153), 0.117, VIOLET, 0.002
			)
			f.oval(root + X * 0.25, 0.29, 0.057, FIRE, X, 1.31)
			f.pole(root, root - X * 0.63 - Y * 0.34, 0.065, DEEP, 0.004)
		f.oval(Y * 0.59 + X * 0.31, 0.18, 0.077, PEARL, Y, 1.53)
	f.put(node, "Wraith")


func _fight(z: Dictionary) -> void:
	var t := int(z.age) - WorldReader.DOUBLE_TELL
	var pos := SimPlane.to_3d(z.pos, 0.052)
	for j in z.echoes.size():
		var echo: Dictionary = z.echoes[j]
		var ally := _helpers[j]
		ally.visible = true
		ally.position = SimPlane.to_3d(echo.pos)
		var a: Vector2 = z.start - echo.pos
		ally.rotation.y = SimPlane.yaw_of(z.aim) if z.move == M.MINE else a.angle()
		var p := ally.position + Y * 1.03
		var span := Vector3(0.29, 0, -0.29)
		_threads.line(p - span, p + span, 0.026, Color(DEEP, 0.8))
		_threads.line(p - span, p - span + span * 2.0 * (float(echo.hp) / echo.max_hp), 0.024, FIRE)
	if z.move == M.CUT and t < 0:
		_threads.line(pos, SimPlane.to_3d(z.end, 0.046), 0.024, VIOLET)
	if z.move == M.BEAM and t >= 0:
		var beam: Obb = z.warnings.back().obbs[0]
		var end := beam.center + Kin.dir(beam.angle) * beam.half.x
		var at := SimPlane.to_3d(z.start, 0.65)
		_threads.line(at, SimPlane.to_3d(end, 0.65), beam.half.y, Color(VIOLET, 0.69))
		_threads.line(at, SimPlane.to_3d(end, 0.65), 0.051, PEARL)
	# Enemy chevrons distinguish the corruption from the player's silhouette.
	for k in 4:
		var axis := X.rotated(Y, k * PI * 0.5 + 0.7)
		var arm := axis.cross(Y)
		var tip := pos + axis * 0.43
		for side in [-1, 1]:
			_threads.line(tip, tip + axis * 0.15 + arm * (side * 0.12), 0.027, Color(FIRE, 0.83))
