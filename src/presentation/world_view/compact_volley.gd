extends Node3D
## Mesh-only shots beyond the shared particle budget. Keep the actual head,
## glow, orbits and authored mesh trail, including the tint and local poses.
## The source scene is sampled only once per look, never per projectile.

var count := 0
var _meshes: Array[MultiMesh] = []
var _offsets: Array[Transform3D] = []
var _materials: Array[ShaderMaterial] = []
var _speeds: Array[float] = []
var _poses: Array[Transform3D] = []
var _held := false
var _scale := 1.0


func prepare(pack: PackFx, id: StringName, colors: Dictionary, hide: Array) -> bool:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sample := PackFx.shot_sample(pack, id, colors)
	if sample == null:
		return false
	_scale = sample.scale.x
	for child in sample.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh == null or not part.visible or hide.has(String(part.name)):
			continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = part.mesh
		var layer := MultiMeshInstance3D.new()
		layer.name = part.name
		layer.multimesh = mesh
		layer.layers = part.layers
		layer.sorting_offset = part.sorting_offset
		layer.sorting_use_aabb_center = part.sorting_use_aabb_center
		layer.cast_shadow = part.cast_shadow
		layer.material_override = part.material_override
		var material := part.material_override as ShaderMaterial
		if material != null and material.get_shader_parameter(&"time_scale") != null:
			_materials.append(material)
			_speeds.append(material.get_shader_parameter(&"time_scale"))
		add_child(layer)
		_meshes.append(mesh)
		_offsets.append(part.transform)
	sample.free()
	return not _meshes.is_empty()


func put(pose: Transform3D) -> void:
	pose.basis *= _scale
	_poses.append(pose)


func finish(held: bool) -> void:
	if _held != held:
		_held = held
		for i in _materials.size():
			_materials[i].set_shader_parameter(&"time_scale", 0.0 if held else _speeds[i])
	if _poses.is_empty() and count == 0:
		return
	count = _poses.size()
	for i in _meshes.size():
		var mesh := _meshes[i]
		if count > mesh.instance_count:
			mesh.instance_count = maxi(16, maxi(count, mesh.instance_count * 2))
		for j in count:
			mesh.set_instance_transform(j, _poses[j] * _offsets[i])
		mesh.visible_instance_count = count
	_poses.clear()
