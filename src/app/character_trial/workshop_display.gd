extends Node3D
## Pooled props. The sim owns the fuse, payloads, crystal and claw contacts.
const Drones := preload("drone_view.gd")
const Cut := preload("mason_cut.gd")
const Tools := preload("workshop_tools.gd")
const Gear := preload("workshop.gd")
const CYAN := Cut.MINT
const WHITE := Cut.BONE
const AMBER := Cut.GOLD
const RED := Color("#FF5830")

var _drones := Drones.new()
var _ball := Node3D.new()
var _drum: MeshInstance3D
var _halo: MeshInstance3D
var _lamp: MeshInstance3D
var _winch := Node3D.new()
var _rope: MeshInstance3D
var _jaws: Array[MeshInstance3D] = []
var _sparks: Array[MeshInstance3D] = []
var _flash: MeshInstance3D
var _lifted := {}


func build(actors: ActorViews) -> void:
	add_child(_drones)
	if actors:
		actors.hoisted = _lifted
	_bomb()
	_hook()
	var spark := Cut.new()
	spark.gem(Vector3.ZERO, Vector3(0.026, 0.077, 0.026), CYAN, 2.4, 4)
	var first := spark.finish(self, "Spark")
	_sparks.append(first)
	for i in 9:
		var bead := first.duplicate() as MeshInstance3D
		add_child(bead)
		_sparks.append(bead)
	var flash := Cut.new()
	for i in 14:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 14)
		ray.y = 0.08 + 0.08 * (i % 3)
		flash.sweep(
			[ray * 0.58, ray * 0.78, ray], [0.002, 0.026, 0.002], AMBER if i % 2 else WHITE, 1.6, 4
		)
	_flash = flash.finish(self, "Fragments")


func _bomb() -> void:
	add_child(_ball)
	var shell := Cut.new()
	shell.sweep(
		[
			Vector3.DOWN * 0.364,
			Vector3.DOWN * 0.164,
			Vector3.ZERO,
			Vector3.UP * 0.164,
			Vector3.UP * 0.364
		],
		[0.06, 0.279, 0.346, 0.279, 0.06],
		Cut.PINE,
		0.0,
		8,
		Vector3.RIGHT
	)
	for s: float in [-1, 1]:
		shell.orbit(Vector3.UP * s * 0.146, Vector3.UP, 0.298, 0.064, AMBER, 0.21, 0, TAU, 8)
		shell.key(Vector3.UP * s * 0.321, 0.133, 0.09)
	for i in 4:
		var v := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * i)
		shell.gem(v * 0.332, Vector3(0.066, 0.115, 0.066), RED, 0.84, 4)
		var axis := v.rotated(Vector3.UP, PI * 0.25)
		shell.gem(axis * 0.326, Vector3(0.094, 0.176, 0.094), WHITE, 0.0, 4)
	_drum = shell.finish(_ball, "RollingSeal")
	var light := Cut.new()
	light.gem(Vector3.ZERO, Vector3(0.082, 0.132, 0.082), RED, 1.65, 5)
	_lamp = light.finish(_ball, "Fuse", Vector3.UP * 0.494)
	var orbit := Cut.new()
	orbit.orbit(Vector3.ZERO, Vector3.UP, 0.496, 0.036, CYAN, 1.19)
	for i in 4:
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4)
		orbit.key(v * 0.492, 0.074, 0.128)
	_halo = orbit.finish(_ball, "ChargedRing")


func _hook() -> void:
	add_child(_winch)
	var head := Cut.new()
	head.key(Vector3.ZERO, 0.207, 0.243)
	head.orbit(Vector3.ZERO, Vector3.UP, 0.275, 0.042, AMBER, 0.16, 0, TAU, 6)
	head.orbit(Vector3.DOWN * 0.09, Vector3.UP, 0.32, 0.03, CYAN, 0.93, 0, TAU, 6)
	head.finish(_winch, "BindingStone")
	for i in 3:
		var blade := Cut.new()
		var base := Vector3(0.312, -0.084, 0)
		var edge := Vector3(0.57, -0.465, 0)
		var tip := Vector3(0.33, -0.784, 0)
		blade.sweep(
			[base, edge, tip], [0.004, Vector2(0.145, 0.107), 0.001], WHITE, 0, 4, Vector3.BACK
		)
		blade.sweep(
			[edge, edge.lerp(tip, 0.25)],
			[Vector2(0.156, 0.126), Vector2(0.115, 0.086)],
			AMBER,
			0.15,
			4,
			Vector3.BACK
		)
		blade.gem(edge + Vector3.RIGHT * 0.096, Vector3(0.052, 0.109, 0.065), CYAN, 1.0, 4)
		_jaws.append(blade.finish(_winch, "BindingArc%d" % i))
	var line := Cut.new()
	line.sweep([Vector3.ZERO, Vector3.UP], [0.021, 0.021], CYAN, 0.94, 4)
	for i in range(1, 8):
		line.gem(Vector3.UP * i / 8.0, Vector3(0.043, 0.024, 0.043), AMBER, 0.47, 4)
	_rope = line.finish(self, "LumenTether")


func sync(host, battery: Node3D) -> void:
	var w = host.world
	var m: EngineerRig = w.machine
	var t := m.tool
	var calm := ViewPrefs.reduced_motion
	var tick: int = w.tick
	_drones.sync(host)
	_cells(host, m, battery, tick, calm)
	_lifted.clear()
	_ball.visible = t.get("kind") == &"bomb"
	_winch.visible = t.get("kind") in [&"zip", &"lift"]
	_rope.visible = _winch.visible
	_flash.hide()
	if _ball.visible:
		var pos: Vector2 = t.pos
		var ground: float = host._ground_height(pos)
		var pulse := 0.0 if calm else sin((tick - t.start) * 0.45)
		_ball.position = SimPlane.to_3d(pos, ground + 0.41)
		_drum.rotation = Vector3(0, 0, PI * 0.5 if calm else PI * 0.5 - t.turn)
		_halo.visible = t.loads > 0
		_halo.rotation.y = 0.0 if calm else -tick * 0.117
		_halo.scale = Vector3.ONE * (1.45 if t.form == Gear.Form.SAW else 1.0)
		_lamp.scale = Vector3.ONE * (1.15 + pulse * 0.33)
		host._ring(pos, 0.57, AMBER, 0.049, ground + 0.06)
		host._ring(pos, 0.72 * Tools.window(m, tick), WHITE, 0.04, ground + 0.06)
		host._ring(
			pos,
			Stats.area(w, Tools.BLAST + t.loads * 0.3),
			Color(AMBER, 0.32),
			0.044,
			ground + 0.08
		)
	elif _winch.visible:
		_cable(host, t, tick, calm)
	for h in m.hazards:
		host._ring(h.pos, 0.34 if h.mine else 1.6, RED, 0.066, host._ground_height(h.pos) + 0.08)
		host._ring(h.pos, 0.14, AMBER, 0.14, host._ground_height(h.pos) + 0.1)
	for fx in w.flashes:
		if fx.style not in [&"detonate", &"slam", &"machine_break"]:
			continue
		var u := clampf((tick - fx.at) / 22.0, 0, 1)
		if u >= 1:
			continue
		var floor_y: float = host._ground_height(fx.pos)
		var radius: float = fx.r * (1.0 - pow(1.0 - u, 3.0))
		host._ring(fx.pos, radius, Color(AMBER, 1 - u), 0.23 * (1 - u), floor_y + 0.1)
		host._ring(fx.pos, radius * 0.77, Color(RED, 1 - u), 0.15, floor_y + 0.13)
		_flash.visible = not calm and u < 0.62
		_flash.position = SimPlane.to_3d(fx.pos, floor_y + 0.18)
		_flash.scale = Vector3.ONE * maxf(0.01, radius)


func _cable(host, t: Dictionary, tick: int, calm: bool) -> void:
	var p: Vector2 = host.world.player_pos()
	var tip: Vector2 = t.pos
	var from := SimPlane.to_3d(p, host._ground_height(p) + 0.96)
	var lift: bool = t.kind == &"lift"
	var amount := 1.0 if calm else smoothstep(0, 11, tick - t.start)
	var floor_y: float = host._ground_height(tip)
	var target := SimPlane.to_3d(tip, floor_y + (1.11 + 0.76 * amount if lift else 0.79))
	_winch.position = from.lerp(target, 1.0 if calm else smoothstep(0, 5, tick - t.start))
	var span := _winch.position - from
	_rope.visible = span.length_squared() > 0.002
	if _rope.visible:
		_rope.position = from
		_rope.basis = Basis(Quaternion(Vector3.UP, span.normalized())).scaled_local(
			Vector3(1, span.length(), 1)
		)
	for i in _jaws.size():
		_jaws[i].rotation = Vector3(0, i * TAU / 3, 0.37 - 0.58 * amount)
	if lift:
		for id in t.cargo:
			_lifted[id] = 0.67 * amount
		host._ring(tip, Stats.area(host.world, Tools.SLAM), AMBER, 0.068, floor_y + 0.08)
		host._ring(tip, 0.86, CYAN, 0.058, floor_y + 0.25 + 0.58 * amount)


## A cell spirals up to the shoulder, arcs into the socket, then breaks
## into a crown of sparks. All positions are derived from simulation ticks.
func _cells(host, m: EngineerRig, battery: Node3D, tick: int, calm: bool) -> void:
	var p: Vector2 = host.world.player_pos()
	var phase := 0.0 if calm else tick * 0.074
	var hand := SimPlane.to_3d(p, host._ground_height(p) + 1.57 + 0.055 * sin(phase))
	hand += Vector3(-0.3, 0, 0.3)
	var collected := tick - m.pickup_tick
	var age := tick - maxi(m.install_tick, m.pickup_tick + 13)
	var arriving := not calm and collected < 13
	var docking := not calm and not m.carrying and age >= 0 and age < 15
	var was_visible := battery.visible
	battery.visible = m.carrying or arriving or docking
	var dest := SimPlane.to_3d(m.dock, host._ground_height(m.dock) + 0.91)
	var at := hand
	var scale_now := 0.83
	if arriving:
		var t := smoothstep(0, 13, collected)
		var start := SimPlane.to_3d(m.source, host._ground_height(m.source) + 0.67)
		at = start.lerp(hand, t) + Vector3.UP * 0.38 * sin(t * PI)
	elif docking:
		var t := smoothstep(0, 15, age)
		at = hand.lerp(dest, t) + Vector3.UP * 0.53 * sin(t * PI)
		scale_now += 0.35 * sin(t * PI)
	var snap := not was_visible or at.distance_squared_to(battery.position) > 4.0
	battery.position = at
	battery.rotation.y = phase * 2.4
	battery.scale = Vector3.ONE * scale_now
	if snap and battery.visible and is_inside_tree():
		battery.reset_physics_interpolation()
	var spark := not m.carrying and age >= 15 and age < 35
	for i in _sparks.size():
		var bead := _sparks[i]
		bead.visible = not calm and (arriving or docking or spark)
		if not bead.visible:
			continue
		var angle := TAU * i / _sparks.size()
		var dir := Vector3.RIGHT.rotated(Vector3.UP, angle + phase * 1.8)
		if spark:
			var u := float(age - 15) / 20
			bead.position = (
				dest + dir * (0.25 + 0.71 * u) + Vector3.UP * sin(PI * u) * (0.44 + (i % 3) * 0.18)
			)
			bead.scale = Vector3.ONE * (1.0 - u) * 1.65
		else:
			bead.position = at + dir * 0.24 + Vector3.UP * sin(phase * 2 + angle) * 0.19
			bead.scale = Vector3.ONE * 0.84
	if spark:
		host._ring(
			m.dock, 0.88, Color(CYAN, (35 - age) / 20.0), 0.087, dest.y - 0.4 + (age - 15) * 0.047
		)
