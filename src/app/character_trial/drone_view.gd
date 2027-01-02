extends Node3D
## Rigid flight controls with separate joints for fins, rotor and payload.

const Surface := preload("summon_surface.gd")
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
	var drone := Skeleton3D.new()
	drone.name = "Drone%d" % d.id
	drone.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(drone)
	var pod: MeshInstance3D
	var focus: MeshInstance3D
	var bones := ["Hull", "Port", "Starboard"]
	match d.kind:
		P.GUN_DRONE:
			focus = Surface.attach(
				drone,
				"Focus",
				preload("res://assets/models/summons/bolt.res"),
				preload("res://assets/models/summons/bolt.jpg")
			)
			drone.scale = Vector3.ONE * 0.86
		P.MEDIC:
			focus = Surface.attach(
				drone,
				"Focus",
				preload("res://assets/models/summons/medic.res"),
				preload("res://assets/models/summons/medic.jpg")
			)
			bones.append("Rotor")
			drone.scale = Vector3.ONE * 0.87
		P.BOMBER:
			var Paint := preload("res://assets/models/summons/bomber.jpg")
			focus = Surface.attach(
				drone, "Focus", preload("res://assets/models/summons/bomber.res"), Paint
			)
			pod = Surface.attach(
				self, "FallingEmber", preload("res://assets/models/summons/payload.res"), Paint
			)
			pod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	Surface.bind(drone, focus, bones)
	return {"hull": drone, "kind": d.kind, "pod": pod, "paint": focus.material_override}


func _flutter(body: Dictionary, bob: float, age: int, tick := 0) -> void:
	var calm := ViewPrefs.reduced_motion
	var kick := 0.0 if calm else 1.0 - smoothstep(0, 11, age)
	var drone := body.hull as Skeleton3D
	var recoil := Vector3.UP * 0.056 if body.kind == P.BOMBER else Vector3.LEFT * 0.044
	var base := Transform3D(Basis.IDENTITY, recoil * kick)
	drone.set_bone_pose(0, base)
	body.paint.emission_energy_multiplier = 0.18 + kick * 0.26
	for j in 2:
		var side := 1.0 if j == 0 else -1.0
		var pin := Vector3(-0.02, 0.008, 0.174 * side)
		var angles := Vector3(0, side * (0.095 * bob + 0.28 * kick), -0.18 * kick)
		if body.kind == P.MEDIC:
			pin = Vector3(0.0, -0.13, 0.22 * side)
			angles = Vector3(side * (0.21 * bob - 0.44 * kick), 0, 0.12 * bob)
		elif body.kind == P.BOMBER:
			angles = Vector3(side * (0.12 * bob + 0.29 * kick), side * 0.058 * bob, 0)
		drone.set_bone_pose(
			j + 1, base * Transform3D(Basis.from_euler(angles), pin).translated_local(-pin)
		)
	if body.kind == P.MEDIC:
		var hub := Vector3(0.018, 0.286, 0)
		var rotor := Basis(Vector3.UP, 0.0 if calm else tick * 0.23)
		drone.set_bone_pose(3, base * Transform3D(rotor, hub).translated_local(-hub))


func sync(host) -> void:
	var w = host.world
	var tick: int = w.tick
	var calm := ViewPrefs.reduced_motion
	for old: Dictionary in _pool.values():
		old.hull.hide()
		if old.pod:
			old.pod.hide()
	for d: Dictionary in w.machine.drones:
		var fresh := not _pool.has(d.id)
		if fresh:
			_pool[d.id] = _build(d)
		var body: Dictionary = _pool[d.id]
		var hull: Node3D = body.hull
		var age: int = tick - d.fired
		var bob := 0.0 if calm else sin(tick * 0.055 + d.id * 2.4)
		var y: float = host._ground_height(d.pos) + 1.19 + 0.069 * bob
		var next := SimPlane.to_3d(d.pos, y)
		var snap := fresh or hull.position.distance_squared_to(next) > 4.0
		hull.position = next
		hull.rotation = Vector3(0.07 * bob, SimPlane.yaw_of(d.aim), -0.07)
		hull.show()
		host._shadow(d.pos, 0.28)
		_flutter(body, bob, age, tick)
		if snap and is_inside_tree():
			hull.reset_physics_interpolation()
		match d.kind:
			P.BOMBER:
				_bomb(host, body.pod, hull.transform, d, age)
				# After detonation the next pod appears at the drone, never across the room.
				if is_inside_tree() and (snap or (d.due < 0 and age <= Wing.FLIGHT + 1)):
					body.pod.reset_physics_interpolation()
			P.MEDIC:
				if age < 22:
					var end := SimPlane.to_3d(
						w.player_pos(), host._ground_height(w.player_pos()) + 0.74
					)
					_ray(host, hull.position, end, GREEN, 0.078 * (1.0 - age / 22.0))
			P.GUN_DRONE:
				if age < 4:
					var a := hull.transform * Vector3(0.49, -0.062, 0)
					var b := SimPlane.to_3d(d.goal, host._ground_height(d.goal) + 0.49)
					var t := (age + 1) / 4.0
					_ray(host, a.lerp(b, maxf(0, t - 0.42)), a.lerp(b, t), BLUE, 0.043)


func _bomb(host, pod: MeshInstance3D, at: Transform3D, d: Dictionary, age: int) -> void:
	pod.show()
	if d.due < 0:
		var loaded := smoothstep(0, 15, age - Wing.FLIGHT)
		pod.transform = at.translated_local(Vector3(0.125, -0.185 - 0.13 * loaded, 0))
		pod.scale = Vector3.ONE * maxf(0.01, loaded)
		return
	pod.scale = Vector3.ONE
	pod.rotation = Vector3(
		0, SimPlane.yaw_of(d.aim), 0.0 if ViewPrefs.reduced_motion else age * 0.12
	)
	var t := float(age) / Wing.FLIGHT
	var start := SimPlane.to_3d(d.launch, host._ground_height(d.launch) + 0.88) + at.basis.x * 0.125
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
