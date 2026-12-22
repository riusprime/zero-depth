extends Node3D
## Airborne constructs share the Mason's runic alphabet. Shape and accent color
## identify burst fire, healing and the suspended bomb at the gameplay camera.

const Cut := preload("mason_cut.gd")
const Wing := preload("drone_wing.gd")
const P := WorkshopParts.Part
const GREEN := Color("#47FFA0")
const RED := Cut.FIRE
const BLUE := Cut.BLUE
const BRASS := Cut.GOLD
const BONE := Cut.BONE
var _pool := {}


func _build(d: Dictionary) -> Dictionary:
	var hull := Node3D.new()
	hull.name = "Drone%d" % d.id
	add_child(hull)
	var cut := Cut.new()
	var pod: MeshInstance3D
	match d.kind:
		P.GUN_DRONE:
			_bolt(cut)
		P.MEDIC:
			_mender(cut)
		P.BOMBER:
			cut.key(Vector3.UP * 0.047, 0.209, 0.165, Cut.BASALT, 6)
			cut.orbit(Vector3.UP * 0.048, Vector3.UP, 0.256, 0.048, Cut.GOLD, 0.2, 0, TAU, 6)
			cut.mark(
				Vector3(-0.096, 0.209, 0),
				Vector3.RIGHT * 0.181,
				Vector3.BACK * 0.099,
				0.039,
				RED,
				1.22
			)
			var payload := Cut.new()
			payload.gem(Vector3.ZERO, Vector3(0.165, 0.235, 0.165), RED, 1.12, 6)
			payload.orbit(Vector3.ZERO, Vector3.UP, 0.169, 0.048, Cut.GOLD, 0.28, 0, TAU, 6)
			payload.gem(Vector3.DOWN * 0.184, Vector3(0.046, 0.084, 0.046), Cut.BONE, 0.91, 4)
			pod = payload.finish(self, "FallingEmber")
	cut.finish(hull, "Focus")
	var leaves := []
	for side: float in [-1, 1]:
		leaves.append(_leaf(hull, d.kind, side))
	return {"hull": hull, "leaves": leaves, "pod": pod}


func _bolt(cut: Cut) -> void:
	cut.sweep(
		[Vector3.LEFT * 0.222, Vector3.ZERO, Vector3.RIGHT * 0.318],
		[0.012, Vector2(0.135, 0.16), 0.004],
		Cut.JADE,
		0.04,
		4
	)
	cut.gem(Vector3.UP * 0.111, Vector3(0.192, 0.092, 0.081), BLUE, 0.9, 4)
	for s: float in [-1, 1]:
		var p := Vector3(0.04, -0.063, s * 0.091)
		cut.sweep(
			[p - Vector3.RIGHT * 0.185, p, p + Vector3.RIGHT * 0.336],
			[0.003, Vector2(0.081, 0.069), 0.002],
			Cut.GOLD,
			0.09,
			4
		)
		cut.sweep(
			[p + Vector3.RIGHT * 0.139, p + Vector3.RIGHT * 0.347], [0.052, 0.002], BLUE, 1.31, 4
		)


func _mender(cut: Cut) -> void:
	cut.key(Vector3.DOWN * 0.039, 0.219, 0.202, Cut.PINE)
	cut.orbit(Vector3.UP * 0.107, Vector3.UP, 0.211, 0.032, Cut.GOLD, 0.15, 0, TAU, 8)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var at := Vector3.UP * 0.194
		cut.line(at - axis * 0.114, at + axis * 0.114, 0.098, GREEN, 1.32)
	var front := Vector3.RIGHT * 0.191
	cut.gem(front, Vector3(0.055, 0.094, 0.072), GREEN, 1.12, 4)


func _leaf(parent: Node3D, kind: int, side: float) -> Node3D:
	var leaf := Cut.new()
	var root := Vector3(0, 0, 0.175 * side)
	var p: Vector3
	var tip: Vector3
	var glow: Color
	match kind:
		P.GUN_DRONE:
			p = Vector3(-0.096, 0.045, side * 0.146)
			tip = Vector3(-0.333, 0.15, side * 0.287)
			glow = BLUE
		P.MEDIC:
			p = Vector3(0, 0.02, side * 0.156)
			tip = Vector3(-0.065, 0.291, side * 0.076)
			glow = GREEN
		_:
			p = Vector3(0, -0.068, side * 0.149)
			tip = Vector3(0.015, -0.297, side * 0.035)
			glow = RED
	leaf.sweep(
		[Vector3.ZERO, p, tip], [0.026, Vector2(0.097, 0.132), 0.004], Cut.BONE, 0, 4, Vector3.RIGHT
	)
	leaf.sweep(
		[p, p.lerp(tip, 0.19)],
		[Vector2(0.109, 0.14), Vector2(0.09, 0.112)],
		Cut.GOLD,
		0.15,
		4,
		Vector3.RIGHT
	)
	leaf.gem(p + Vector3.RIGHT * 0.089, Vector3(0.047, 0.053, 0.05), glow, 0.99, 4)
	if kind == P.GUN_DRONE:
		var rear := p + Vector3(0.078, -0.043, 0)
		leaf.sweep(
			[rear, rear + Vector3(-0.187, -0.051, side * 0.171)], [0.084, 0.001], Cut.GOLD, 0.11, 4
		)
	return leaf.finish(parent, "Wing", root)


func _flutter(body: Dictionary, bob: float, age: int) -> void:
	var kick := 0.0 if ViewPrefs.reduced_motion else 1.0 - smoothstep(0, 11, age)
	for i in 2:
		var side := 2.0 * i - 1.0
		var leaf: Node3D = body.leaves[i]
		leaf.rotation.x = side * (0.18 * bob - 0.45 * kick)
		leaf.rotation.y = side * 0.37 * kick
		leaf.position.y = bob * 0.026


func sync(host) -> void:
	var w = host.world
	var tick: int = w.tick
	var calm := ViewPrefs.reduced_motion
	for old: Dictionary in _pool.values():
		old.hull.hide()
		if old.pod:
			old.pod.hide()
	for d: Dictionary in w.machine.drones:
		if not _pool.has(d.id):
			_pool[d.id] = _build(d)
		var body: Dictionary = _pool[d.id]
		var hull: Node3D = body.hull
		var age: int = tick - d.fired
		var bob := 0.0 if calm else sin(tick * 0.083 + d.id * 2.4)
		var y: float = host._ground_height(d.pos) + 1.19 + 0.069 * bob
		hull.position = SimPlane.to_3d(d.pos, y)
		hull.rotation = Vector3(0.07 * bob, SimPlane.yaw_of(d.aim), -0.07)
		hull.show()
		host._shadow(d.pos, 0.28)
		_flutter(body, bob, age)
		match d.kind:
			P.BOMBER:
				_bomb(host, body.pod, hull.position, d, age)
			P.MEDIC:
				if age < 22:
					var end := SimPlane.to_3d(
						w.player_pos(), host._ground_height(w.player_pos()) + 0.74
					)
					_ray(host, hull.position, end, GREEN, 0.078 * (1.0 - age / 22.0))
			P.GUN_DRONE:
				if age < 4:
					var a := hull.position + hull.basis.x * 0.375 - Vector3.UP * 0.073
					a += hull.basis.z * (0.091 if d.rounds == 1 else -0.091)
					var b := SimPlane.to_3d(d.goal, host._ground_height(d.goal) + 0.49)
					var t := (age + 1) / 4.0
					_ray(host, a.lerp(b, maxf(0, t - 0.42)), a.lerp(b, t), BLUE, 0.043)


func _bomb(host, pod: MeshInstance3D, at: Vector3, d: Dictionary, age: int) -> void:
	pod.show()
	if d.due < 0:
		pod.position = at - Vector3.UP * 0.219
		pod.scale = Vector3.ONE * clampf((age - Wing.FLIGHT) / 15.0, 0.01, 1.0)
		return
	pod.scale = Vector3.ONE
	var t := float(age) / Wing.FLIGHT
	var start := SimPlane.to_3d(d.launch, host._ground_height(d.launch) + 0.98)
	var ground: float = host._ground_height(d.goal)
	var end := SimPlane.to_3d(d.goal, ground + 0.125)
	pod.position = start.lerp(end, t) + Vector3.UP * 4.7 * t * (1.0 - t)
	for dir: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		var v := dir * lerpf(0.21, 0.115, t)
		host._strip(d.goal - v, d.goal + v, 0.038, BRASS, ground + 0.06)


func _ray(host, a: Vector3, b: Vector3, tint: Color, size: float) -> void:
	var mesh: ImmediateMesh = host._line_mesh
	var axis := (b - a).cross(Vector3.UP).normalized()
	for layer in 2:
		var side := axis * size * (1.55 if layer == 0 else 0.46)
		mesh.surface_set_color(Color(tint, 0.47) if layer == 0 else tint.lerp(BONE, 0.65))
		for p: Vector3 in [a - side, a + side, b - side, b - side, a + side, b + side]:
			mesh.surface_add_vertex(p)
