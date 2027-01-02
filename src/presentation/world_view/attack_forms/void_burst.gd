extends RefCounted
## Dense builds still draw every core, lens and ground pull. A fixed number
## of trails up front and these three MultiMeshes bound the cost of Split.
## Per-shot phase lives in custom data, so disks never orbit in lockstep.

var count := 0
var core: MultiMesh
var disk: MultiMesh
var ring: MultiMesh
var material: ShaderMaterial


func setup(
	parent: Node3D,
	ball: MeshInstance3D,
	lens: MeshInstance3D,
	ground: MeshInstance3D,
	capacity: int
) -> void:
	material = lens.material_override.duplicate()
	material.set_shader_parameter(&"batched", true)
	core = _layer(parent, ball.mesh, ball.material_override, capacity)
	disk = _layer(parent, lens.mesh, material, capacity, true)
	ring = _layer(parent, ground.mesh, ground.material_override, capacity)


func _layer(
	parent: Node3D, mesh: Mesh, surface: Material, capacity: int, state := false
) -> MultiMesh:
	var layer := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = state
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	layer.multimesh = mm
	layer.material_override = surface
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(layer)
	return mm


func put(
	k: int,
	pos: Vector2,
	dimensions: Vector3,
	phase: float,
	impact: float,
	fresh: bool,
	before: Variant,
	flight := Vector2.ZERO
) -> void:
	var xf := Transform3D(Basis.IDENTITY, SimPlane.to_3d(pos, SimPlane.CORE_HEIGHT))
	disk.set_instance_custom_data(k, Color(phase, impact, flight.x, flight.y))
	if before != null and before != pos:
		var old := Transform3D(Basis.IDENTITY, SimPlane.to_3d(before, SimPlane.CORE_HEIGHT))
		_place(k, old, dimensions)
		_reset(k)
		_place(k, xf, dimensions)
	else:
		_place(k, xf, dimensions)
		if fresh:
			_reset(k)


func _reset(k: int) -> void:
	core.reset_instance_physics_interpolation(k)
	disk.reset_instance_physics_interpolation(k)
	ring.reset_instance_physics_interpolation(k)


func _place(k: int, xf: Transform3D, dimensions: Vector3) -> void:
	xf.basis = Basis.from_scale(Vector3.ONE * dimensions.x)
	core.set_instance_transform(k, xf)
	xf.basis = Basis.from_scale(Vector3.ONE * dimensions.y)
	disk.set_instance_transform(k, xf)
	xf.basis = Basis.from_scale(Vector3(dimensions.z, 1.0, dimensions.z))
	xf.origin.y = 0.06
	ring.set_instance_transform(k, xf)


func finish(n: int) -> void:
	if n != count:
		count = n
		core.visible_instance_count = n
		disk.visible_instance_count = n
		ring.visible_instance_count = n
